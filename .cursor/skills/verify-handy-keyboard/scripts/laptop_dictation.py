#!/usr/bin/env python3
"""Exercise Handy's real Android IME and laptop bridge on a disposable Google APIs AVD."""
import argparse
import contextlib
from pathlib import Path
import re
import signal
import subprocess
import sys
import time
import wave
import xml.etree.ElementTree as ET

import grpc
from google.protobuf.empty_pb2 import Empty
import emulator_controller_pb2 as emu
from emulator_controller_pb2_grpc import EmulatorControllerStub

PACKAGE = "com.handy.keyboard"
KEYBOARD = PACKAGE + "/.HandyKeyboard"
ROOT = Path(__file__).resolve().parents[4]
DUMP = "/data/local/tmp/handy-verification.xml"


class Device:
    def __init__(self, adb, serial):
        if not re.fullmatch(r"emulator-\d+", serial):
            raise ValueError("Provide an emulator serial")
        self.command = [adb, "-s", serial]
        if self.shell("getprop", "ro.kernel.qemu") != "1":
            raise ValueError("This verifier requires a disposable emulator")

    def shell(self, *args):
        return subprocess.check_output(self.command + ["shell", *args], timeout=20).decode().strip()

    def nodes(self):
        self.shell("uiautomator", "dump", "--windows", DUMP)
        return list(ET.fromstring(self.shell("cat", DUMP)).iter("node"))

    def find(self, *, id=None, text=None, field=False, seconds=16):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            for node in self.nodes():
                if id and node.get("resource-id", "").split("/")[-1] != id:
                    continue
                if text and text.casefold() not in node.get("text", "").casefold():
                    continue
                if field and (node.get("class") != "android.widget.EditText"
                              or not node.get("package", "").endswith(".contacts")):
                    continue
                return node
        raise RuntimeError(f"Could not find control {id or text}")

    def tap(self, node):
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        self.shell("input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))

    def screenshot(self, path):
        path.write_bytes(subprocess.check_output(self.command + ["exec-out", "screencap", "-p"], timeout=10))


@contextlib.contextmanager
def bridge(args):
    with subprocess.Popen([sys.executable, "-u", str(ROOT / "companion/bridge/bridge.py"),
                           "--model", args.model, "--whisper-cli", args.whisper_cli,
                           "--advertise", "10.0.2.2", "--language", "en", "--port", "0"],
                          stdout=subprocess.PIPE, text=True) as process:
        try:
            pairing = next((line.strip() for line in process.stdout if line.startswith("handy://")), None)
            if not pairing:
                raise RuntimeError("Bridge did not start")
            yield pairing
        finally:
            if process.poll() is None:
                process.send_signal(signal.SIGINT)
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()


def feed_audio(stub, path, metadata):
    with wave.open(str(path), "rb") as wav:
        if wav.getsampwidth() != 2 or wav.getnchannels() != 1:
            raise ValueError("The input fixture must be mono 16-bit PCM")
        rate = wav.getframerate()
        format = emu.AudioFormat(samplingRate=rate, channels=emu.AudioFormat.Mono,
                                 format=emu.AudioFormat.AUD_FMT_S16, mode=emu.AudioFormat.MODE_REAL_TIME)

        def packets():
            # Real-time mode needs one 20 ms block per 20 ms of wall time.
            start = time.monotonic()
            frames = 0
            for chunk in iter(lambda: wav.readframes(rate // 50), b""):
                time.sleep(max(0, start + frames / rate - time.monotonic()))
                yield emu.AudioPacket(format=format, audio=chunk)
                frames += len(chunk) // 2
            time.sleep(0.3)

        stub.injectAudio(packets(), timeout=45, metadata=metadata)


def emulator_endpoint(args):
    if args.emulator_ini is None:
        return args.grpc_port, ()
    config = dict(line.split("=", 1) for line in args.emulator_ini.read_text().splitlines() if "=" in line)
    if args.serial != "emulator-" + config.get("port.serial", ""):
        raise ValueError("Discovery INI belongs to a different AVD")
    if not config.get("grpc.token"):
        raise ValueError("Start this emulator with -grpc-use-token")
    return int(config["grpc.port"]), (("authorization", "Bearer " + config["grpc.token"]),)


def verify(args):
    device = Device(args.adb, args.serial)
    port, metadata = emulator_endpoint(args)
    channel = grpc.insecure_channel(f"127.0.0.1:{port}")
    stub = EmulatorControllerStub(channel)
    stub.getStatus(Empty(), timeout=5, metadata=metadata)
    if stub.getMicrophoneState(Empty(), timeout=5, metadata=metadata).realAudioEnabled:
        raise RuntimeError("Disable the emulator's host microphone before verifying")
    args.evidence.mkdir(parents=True, exist_ok=True)
    subprocess.run(device.command + ["install", "-r", args.apk], check=True, timeout=60)
    # Isolated test fixture. Reset Handy on the selected AVD, never touch other apps' data.
    device.shell("pm", "clear", PACKAGE)
    previous_ime = device.shell("settings", "get", "secure", "default_input_method")
    show_soft = device.shell("settings", "get", "secure", "show_ime_with_hard_keyboard")
    try:
        device.shell("settings", "put", "secure", "show_ime_with_hard_keyboard", "1")
        device.shell("ime", "enable", KEYBOARD)
        device.shell("ime", "set", KEYBOARD)
        device.shell("am", "start", "-W", "-n", PACKAGE + "/.SetupActivity")
        detail = device.find(id="mode_detail").get("text", "")
        print("Phone mode on this image:", detail, flush=True)
        device.screenshot(args.evidence / "phone-mode.png")
        device.tap(device.find(id="mic"))
        device.tap(device.find(id="permission_allow_foreground_only_button"))
        device.tap(device.find(id="laptop"))
        with bridge(args) as pairing:
            device.tap(device.find(id="pairing"))
            stub.setClipboard(emu.ClipData(text=pairing), timeout=5, metadata=metadata)
            device.shell("input", "keyevent", "KEYCODE_PASTE")
            device.shell("input", "keyevent", "KEYCODE_BACK")
            device.tap(device.find(id="save"))
            device.find(id="forget")
            stub.setClipboard(emu.ClipData(text=""), timeout=5, metadata=metadata)
            print("Saved pairing through Setup", flush=True)
            device.shell("am", "start", "-W", "-a", "android.intent.action.INSERT",
                         "-t", "vnd.android.cursor.dir/contact")
            device.tap(device.find(text="First name", field=True))
            record = device.find(id="record", text="Dictate")
            device.tap(record)
            device.find(id="status", text="Recording for your laptop")
            device.tap(device.find(id="cancel"))
            device.find(id="status", text="Laptop dictation")
            device.find(text="First name", field=True)
            print("Cancelled recording left the field empty", flush=True)
            device.tap(device.find(id="record"))
            device.find(id="status", text="Recording for your laptop")
            device.tap(device.find(text="Last name", field=True))
            device.find(id="status", text="Laptop dictation")
            device.find(text="First name", field=True)
            device.find(text="Last name", field=True)
            print("Changing fields cancelled recording", flush=True)
            device.tap(device.find(text="First name", field=True))
            device.tap(device.find(id="record"))
            device.find(id="status", text="Recording for your laptop")
            feed_audio(stub, args.wav, metadata)
            device.tap(device.find(id="record", text="Finish"))
            word = device.find(text=args.expect, field=True, seconds=150)
            if word.get("focused") != "true":
                raise AssertionError("Transcript was not inserted in the focused field")
            device.screenshot(args.evidence / "external-field.png")
            print("Transcribed audio into the focused Contacts field:", word.get("text"), flush=True)
        if args.check_phone:
            # The bridge has exited, so this path cannot use laptop inference.
            device.tap(device.find(id="settings"))
            device.tap(device.find(id="phone"))
            device.shell("am", "start", "-W", "-a", "android.intent.action.INSERT",
                         "-t", "vnd.android.cursor.dir/contact")
            device.tap(device.find(text="Last name", field=True))
            record = device.find(id="record")
            if record.get("enabled") == "true":
                device.tap(record)
                feed_audio(stub, args.wav, metadata)
                status = device.find(id="status")
                if "Listening" in status.get("text", ""):
                    device.tap(device.find(id="record"))
                deadline = time.monotonic() + 45
                while time.monotonic() < deadline:
                    nodes = device.nodes()
                    text = next((n.get("text", "") for n in nodes if n.get("class") == "android.widget.EditText"
                                 and n.get("focused") == "true"), "")
                    status = next((n.get("text", "") for n in nodes if n.get("resource-id", "").endswith("/status")), "")
                    if args.expect.casefold() in text.casefold():
                        print("On-device transcript:", text, flush=True)
                        break
                    if status and "Listening" not in status and "Transcribing" not in status:
                        raise RuntimeError(f"On-device speech returned no matching transcript. Status: {status}")
                else:
                    raise RuntimeError("On-device dictation timed out")
            else:
                print("On-device speech unavailable:", device.find(id="status").get("text"), flush=True)
            device.screenshot(args.evidence / "phone-result.png")
    finally:
        stub.setClipboard(emu.ClipData(text=""), timeout=5, metadata=metadata)
        if previous_ime and previous_ime != "null":
            device.shell("ime", "set", previous_ime)
        if show_soft == "null":
            device.shell("settings", "delete", "secure", "show_ime_with_hard_keyboard")
        else:
            device.shell("settings", "put", "secure", "show_ime_with_hard_keyboard", show_soft)
        device.shell("rm", "-f", DUMP)
        channel.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__ + " Resets Handy data on this AVD.")
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial", required=True)
    endpoint = parser.add_mutually_exclusive_group(required=True)
    endpoint.add_argument("--emulator-ini", type=Path, help="discovery INI for a -grpc-use-token AVD")
    endpoint.add_argument("--grpc-port", type=int, help="port for a private loopback AVD without gRPC auth")
    parser.add_argument("--check-phone", action="store_true", help="also exercise This phone after stopping the bridge")
    parser.add_argument("--apk", required=True)
    parser.add_argument("--model", required=True)
    parser.add_argument("--whisper-cli", default="whisper-cli")
    parser.add_argument("--wav", type=Path, required=True)
    parser.add_argument("--expect", default="country")
    parser.add_argument("--evidence", type=Path, required=True)
    verify(parser.parse_args())
