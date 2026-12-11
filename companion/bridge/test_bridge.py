import hashlib
import http.client
import io
import json
import os
from pathlib import Path
import ssl
import subprocess
import sys
import threading
import unittest
from urllib.parse import urlsplit
import wave

import bridge


def wav(frames=160, channels=1, sample=b"\x01\x00"):
    data = io.BytesIO()
    with wave.open(data, "wb") as out:
        out.setparams(
            (channels, 2, bridge.SAMPLE_RATE, frames, "NONE", "not compressed")
        )
        out.writeframes(sample * (frames * channels))
    return data.getvalue()


def send_clip(port, pin, token, body, **overrides):
    # Paired private CA identity: verify the exact live leaf before sending credentials.
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    conn = http.client.HTTPSConnection("127.0.0.1", port, context=context, timeout=145)
    try:
        conn.connect()
        actual = hashlib.sha256(conn.sock.getpeercert(binary_form=True)).hexdigest()
        if pin != actual:
            raise ValueError("certificate pin mismatch")
        headers = {"Authorization": "Bearer " + token, "Content-Type": "audio/wav"}
        headers.update(overrides)
        conn.request("POST", "/v1/transcribe", body=body, headers=headers)
        result = conn.getresponse()
        return result.status, json.load(result)
    finally:
        conn.close()


class ProtocolTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.context, cls.pin = bridge.session_identity()

    def setUp(self):
        self.audio_received = []

        def transcribe(audio):
            self.audio_received.append(audio)
            return "Testing Handy."

        self.server = bridge.Bridge(("127.0.0.1", 0), self.context, transcribe)
        thread = threading.Thread(
            target=self.server.serve_forever, kwargs={"poll_interval": 0.01}
        )
        thread.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)

    def request(self, body, *, token=None, **headers):
        return send_clip(
            self.server.server_port,
            self.pin,
            token or self.server.token,
            body,
            **headers,
        )

    def test_pair_and_transcribe(self):
        clip = wav()
        self.assertEqual(self.request(clip), (200, {"text": "Testing Handy."}))
        self.assertEqual(self.audio_received, [clip])

    def test_pairing_and_format_fail_before_inference(self):
        self.assertEqual(self.request(wav(), token="expired")[0], 401)
        with self.assertRaisesRegex(ValueError, "pin mismatch"):
            send_clip(self.server.server_port, "0" * 64, self.server.token, wav())
        self.assertEqual(self.request(wav(), **{"Content-Type": "text/plain"})[0], 415)
        self.assertEqual(self.request(b"not a wav")[0], 422)
        self.assertEqual(self.request(wav()[:-3])[0], 422)
        self.assertEqual(self.request(wav(channels=2))[0], 422)
        self.assertEqual(self.request(wav(sample=b"\x00\x00"))[0], 422)
        self.assertEqual(self.request(wav(bridge.MAX_FRAMES + 1))[0], 422)
        self.assertEqual(self.request(b"", **{"Content-Length": "9900000"})[0], 413)
        self.assertEqual(self.audio_received, [])

    def test_busy_limit_and_recovery(self):
        with self.server.inference:
            self.assertEqual(self.request(wav())[0], 503)
        self.server.recent_requests.extend([bridge.time.monotonic()] * 30)
        self.assertEqual(self.request(wav())[0], 429)
        self.server.recent_requests.clear()
        self.assertEqual(self.request(wav())[0], 200)

    def test_whisper_blank_audio_marker(self):
        for marker in ("[BLANK_AUDIO]", " [blank_audio]\n [BLANK_AUDIO] "):
            with self.subTest(marker=marker):
                self.server.transcribe = lambda _: marker
                self.assertEqual(self.request(wav()), (422, {"error": "no_transcript"}))
        sentence = "The clip is marked [BLANK_AUDIO] here."
        self.server.transcribe = lambda _: sentence
        self.assertEqual(self.request(wav()), (200, {"text": sentence}))

    def test_timeout_and_empty_result_produce_no_transcript(self):
        def timeout(_):
            raise subprocess.TimeoutExpired("whisper-cli", 120)

        self.server.transcribe = timeout
        self.assertEqual(
            self.request(wav()), (504, {"error": "transcription_timed_out"})
        )
        self.server.transcribe = lambda _: ""
        self.assertEqual(self.request(wav()), (422, {"error": "no_transcript"}))


@unittest.skipUnless(
    os.environ.get("HANDY_VERIFY_MODEL") and os.environ.get("HANDY_VERIFY_WAV"),
    "supply a GGML model and whisper.cpp's jfk.wav for live inference",
)
class RealWhisperTests(unittest.TestCase):
    def test_cli_pairing_and_jfk_speech(self):
        command = [
            sys.executable,
            str(Path(__file__).with_name("bridge.py")),
            "--port",
            "0",
            "--model",
            os.environ["HANDY_VERIFY_MODEL"],
            "--language",
            "en",
        ]
        with subprocess.Popen(command, stdout=subprocess.PIPE, text=True) as process:
            try:
                process.stdout.readline()  # User instruction before the pairing link.
                link = urlsplit(process.stdout.readline().strip())
                self.assertEqual((link.scheme, link.hostname), ("handy", "127.0.0.1"))
                pin, token = link.fragment.split(".")
                status, result = send_clip(
                    link.port,
                    pin,
                    token,
                    Path(os.environ["HANDY_VERIFY_WAV"]).read_bytes(),
                )
                self.assertEqual(status, 200, result)
                self.assertIn("your country", result["text"].lower())
            finally:
                process.terminate()
                process.wait(timeout=10)


if __name__ == "__main__":
    unittest.main()
