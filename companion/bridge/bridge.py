#!/usr/bin/env python3
"""Pair an Android Handy Keyboard with a local whisper.cpp installation."""

import argparse
from collections import deque
import hashlib
import hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
from pathlib import Path
import re
import secrets
import shutil
import socket
import ssl
import struct
import subprocess
import sys
import tempfile
import threading
import time
import wave


SAMPLE_RATE = 16_000
MAX_FRAMES = 60 * SAMPLE_RATE
MAX_BODY = MAX_FRAMES * 2 + 4096
INFERENCE_TIMEOUT = 120


def canonical_wav(data):
    """Extract bounded PCM and generate a fresh WAV to pass to the decoder."""
    try:
        with wave.open(io.BytesIO(data), "rb") as audio:
            frames = audio.getnframes()
            if (
                audio.getnchannels() != 1
                or audio.getsampwidth() != 2
                or audio.getframerate() != SAMPLE_RATE
                or audio.getcomptype() != "NONE"
                or not 0 < frames <= MAX_FRAMES
            ):
                raise ValueError("unsupported audio")
            pcm = audio.readframes(frames + 1)
            if len(pcm) != frames * 2:
                raise ValueError("incomplete audio")
            if not any(pcm):
                raise ValueError("silent audio")
    except (wave.Error, EOFError, struct.error, RuntimeError) as exc:
        raise ValueError("invalid WAV") from exc
    result = io.BytesIO()
    with wave.open(result, "wb") as output:
        output.setparams((1, 2, SAMPLE_RATE, frames, "NONE", "not compressed"))
        output.writeframes(pcm)
    return result.getvalue()


def whisper_transcriber(executable, model, language):
    def transcribe(audio):
        # A non-dash output prefix enables live text on stdout for stdin input.
        # No output format flag is set, so whisper-cli never creates an output file.
        run = subprocess.run(
            [
                executable,
                "-m",
                str(model),
                "-l",
                language,
                "-nt",
                "-np",
                "-of",
                "dictation",
                "-",
            ],
            input=audio,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            timeout=INFERENCE_TIMEOUT,
            check=True,
        )
        return " ".join(run.stdout.decode("utf-8").split())

    return transcribe


def session_identity():
    # Load the key into SSLContext, then remove the temporary OpenSSL files.
    with tempfile.TemporaryDirectory(prefix="handy-keyboard-") as folder:
        key = Path(folder) / "key.pem"
        cert = Path(folder) / "cert.pem"
        subprocess.run(
            [
                "openssl",
                "req",
                "-x509",
                "-newkey",
                "rsa:2048",
                "-sha256",
                "-nodes",
                "-keyout",
                str(key),
                "-out",
                str(cert),
                "-days",
                "30",
                "-subj",
                "/CN=Handy Keyboard",
            ],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=20,
            check=True,
        )
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.minimum_version = ssl.TLSVersion.TLSv1_2
        context.load_cert_chain(cert, key)
        fingerprint = hashlib.sha256(
            ssl.PEM_cert_to_DER_cert(cert.read_text())
        ).hexdigest()
    return context, fingerprint


class Bridge(ThreadingHTTPServer):
    # Finish in-flight requests and reap their short-lived child processes on exit.
    daemon_threads = False

    def __init__(self, address, context, transcribe):
        self.context = context
        self.transcribe = transcribe
        self.token = secrets.token_urlsafe(32)
        self.connections = threading.BoundedSemaphore(4)
        self.inference = threading.Lock()
        self.recent_requests = deque()
        super().__init__(address, Handler)

    def process_request(self, request, client_address):
        if self.connections.acquire(blocking=False):
            try:
                super().process_request(request, client_address)
            except Exception:
                self.connections.release()
                raise
        else:
            self.shutdown_request(request)

    def process_request_thread(self, request, client_address):
        try:
            request.settimeout(10)
            # Perform the TLS handshake in this bounded worker, off the accept loop.
            with self.context.wrap_socket(request, server_side=True) as connection:
                self.finish_request(connection, client_address)
                self.shutdown_request(connection)
        except OSError:
            pass  # A peer closed, timed out or failed its TLS handshake.
        finally:
            request.close()
            self.connections.release()

    def within_rate_limit(self):
        # Called with the inference lock held. Only authenticated audio consumes quota.
        now = time.monotonic()
        while self.recent_requests and self.recent_requests[0] <= now - 60:
            self.recent_requests.popleft()
        if len(self.recent_requests) >= 30:
            return False
        self.recent_requests.append(now)
        return True


class Handler(BaseHTTPRequestHandler):
    def setup(self):
        super().setup()
        # Bound total upload time even if a peer sends just before each read timeout.
        self.upload_deadline = threading.Timer(20, self.close_slow_upload)
        self.upload_deadline.daemon = True
        self.upload_deadline.start()

    def close_slow_upload(self):
        try:
            self.connection.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass

    def finish(self):
        self.upload_deadline.cancel()
        super().finish()

    def log_message(self, format, *args):
        # The pairing credentials and the user's dictation stay out of logs.
        pass

    def reply(self, status, **payload):
        data = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(data)
        self.close_connection = True

    def do_POST(self):
        if self.path != "/v1/transcribe":
            return self.reply(404, error="unknown_path")
        expected = ("Bearer " + self.server.token).encode("ascii")
        provided = self.headers.get("Authorization", "").encode("latin-1")
        if not hmac.compare_digest(expected, provided):
            return self.reply(401, error="pair_again")
        if self.headers.get_content_type() != "audio/wav":
            return self.reply(415, error="expected_wav")
        lengths = self.headers.get_all("Content-Length", [])
        if len(lengths) != 1 or "Transfer-Encoding" in self.headers:
            return self.reply(411, error="expected_content_length")
        if (
            not re.fullmatch(r"[0-9]{1,7}", lengths[0])
            or not 0 < int(lengths[0]) <= MAX_BODY
        ):
            return self.reply(413, error="clip_too_large")
        length = int(lengths[0])
        data = self.rfile.read(length)
        self.upload_deadline.cancel()
        if len(data) != length:
            return self.reply(400, error="incomplete_clip")
        try:
            audio = canonical_wav(data)
        except ValueError:
            return self.reply(422, error="invalid_clip")
        if not self.server.inference.acquire(blocking=False):
            return self.reply(503, error="laptop_busy")
        try:
            if not self.server.within_rate_limit():
                return self.reply(429, error="too_many_clips")
            text = self.server.transcribe(audio)
        except subprocess.TimeoutExpired:
            return self.reply(504, error="transcription_timed_out")
        except (OSError, subprocess.CalledProcessError, UnicodeError):
            return self.reply(500, error="transcription_failed")
        finally:
            self.server.inference.release()
        # Whisper can emit its silence marker once per segment of a quiet recording.
        if all(word.casefold() == "[blank_audio]" for word in text.split()):
            return self.reply(422, error="no_transcript")
        self.reply(200, text=text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--model", required=True, type=Path, help="local whisper.cpp GGML .bin file"
    )
    parser.add_argument(
        "--whisper-cli", default="whisper-cli", help="path to the whisper.cpp CLI"
    )
    parser.add_argument(
        "--language", default="auto", help="Whisper language code, e.g. en"
    )
    parser.add_argument(
        "--host", default="127.0.0.1", help="local IPv4 address to listen on"
    )
    parser.add_argument("--port", default=8765, type=int)
    parser.add_argument(
        "--advertise", help="address the phone uses to reach this laptop"
    )
    args = parser.parse_args()
    advertised = args.advertise or args.host
    if advertised == "0.0.0.0" or not re.fullmatch(r"[a-zA-Z0-9.-]+", advertised):
        parser.error(
            "supply the laptop's Wi-Fi IPv4 address or hostname with --advertise"
        )
    if not 0 <= args.port <= 65535:
        parser.error("--port must be between 0 and 65535")
    if not re.fullmatch(r"[a-z]{2,3}|auto", args.language):
        parser.error("--language must be auto or a Whisper language code")
    try:
        with args.model.expanduser().open("rb") as model_file:
            if model_file.read(4) != b"lmgg":
                parser.error("select a whisper.cpp GGML model (.bin)")
    except OSError as exc:
        parser.error(f"cannot open model: {exc}")
    executable = shutil.which(args.whisper_cli)
    if not executable:
        parser.error("install whisper-cli or pass the binary path with --whisper-cli")
    if not shutil.which("openssl"):
        parser.error("OpenSSL is required on PATH to generate the pairing certificate")
    try:
        context, fingerprint = session_identity()
        with Bridge(
            (args.host, args.port),
            context,
            whisper_transcriber(executable, args.model.expanduser(), args.language),
        ) as server:
            print(
                "Paste this private pairing link into Handy Keyboard on your phone.",
                flush=True,
            )
            pairing = f"handy://{advertised}:{server.server_port}/#{fingerprint}.{server.token}"
            print(pairing, flush=True)
            if sys.stdout.isatty() and shutil.which("qrencode"):
                try:
                    subprocess.run(
                        ["qrencode", "-t", "ANSIUTF8"],
                        input=pairing.encode(),
                        stderr=subprocess.DEVNULL,
                        timeout=3,
                        check=True,
                    )
                except (OSError, subprocess.SubprocessError):
                    pass  # The pasteable link remains available above.
            print(
                "Listening for dictation. Press Ctrl+C to revoke this pairing.",
                flush=True,
            )
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                pass
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"Could not start Handy Keyboard bridge: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
