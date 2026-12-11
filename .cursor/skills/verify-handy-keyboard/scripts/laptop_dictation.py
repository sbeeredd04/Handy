#!/usr/bin/env python3
"""Exercise Handy's real Android IME and laptop bridge on a disposable Google APIs AVD."""
import argparse
import contextlib
import hashlib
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

    def new_contact(self):
        # Create a fresh unsaved draft even when rerunning on the same test AVD.
        self.shell("am", "force-stop", "com.google.android.contacts")
        self.shell("am", "start", "-W", "-a", "android.intent.action.INSERT",
                   "-t", "vnd.android.cursor.dir/contact")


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


def packets(path, jfk_excerpt):
    with wave.open(str(path), "rb") as wav:
        if wav.getsampwidth() != 2 or wav.getnchannels() != 1:
            raise ValueError("The input fixture must be mono 16-bit PCM")
        rate = wav.getframerate()
        format = emu.AudioFormat(samplingRate=rate, channels=emu.AudioFormat.Mono,
                                 format=emu.AudioFormat.AUD_FMT_S16)
        if jfk_excerpt:
            if hashlib.sha256(path.read_bytes()).hexdigest() != "59dfb9a4acb36fe2a2affc14bacbee2920ff435cb13cc314a08c13f66ba7860e":
                raise ValueError("Use the unmodified whisper.cpp samples/jfk.wav with --jfk-excerpt")
            wav.setpos(round(7.85 * rate))
        speech = wav.readframes(wav.getnframes())
        if jfk_excerpt:
            # Three repetitions of the complete final clause, with a short pause.
            speech = (speech + bytes(round(0.3 * rate) * 2)) * 3
        size = (rate // 50) * 2
        pad = emu.AudioPacket(format=format, audio=bytes(size))
        for _ in range(50):
            yield pad
        for offset in range(0, len(speech), size):
            yield emu.AudioPacket(format=format, audio=speech[offset:offset + size])
        for _ in range(100):
            yield pad


def start_audio(stub, args, metadata):
    return stub.injectAudio.future(packets(args.wav, args.jfk_excerpt), timeout=35, metadata=metadata)


def emulator_endpoint(args):
    if args.emulator_ini is None:
        return args.grpc_port, ()
    config = dict(line.split("=", 1) for line in args.emulator_ini.read_text().splitlines() if "=" in line)
    if args.serial != "emulator-" + config.get("port.serial", ""):
        raise ValueError("Discovery INI belongs to a different AVD")
    if not config.get("grpc.token"):
        raise ValueError("Start this emulator with -grpc-use-token")
    return int(config["grpc.port"]), (("authorization", "Bearer " + config["grpc.token"]),)


def expect_transcript(device, expected, path, timeout=150):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        nodes = device.nodes()
        field = next((n for n in nodes if n.get("class") == "android.widget.EditText"
                      and n.get("package", "").endswith(".contacts") and n.get("focused") == "true"), None)
        text = "" if field is None else field.get("text", "")
        if expected.casefold() in text.casefold():
            device.screenshot(path)
            return text
        status = next((n.get("text", "") for n in nodes
                       if n.get("resource-id") == PACKAGE + ":id/status"), "")
        if status and not any(state in status for state in ("Listening", "Recording", "Transcribing")):
            device.screenshot(path.with_name("failed-" + path.name))
            raise RuntimeError(f"Expected {expected!r} in Contacts, found {text!r}. Keyboard: {status}")
    raise RuntimeError("Dictation timed out")


def verify(args):
    device = Device(args.adb, args.serial)
    port, metadata = emulator_endpoint(args)
    channel = grpc.insecure_channel(f"127.0.0.1:{port}")
    stub = EmulatorControllerStub(channel)
    stub.getStatus(Empty(), timeout=5, metadata=metadata)
    if stub.getMicrophoneState(Empty(), timeout=5, metadata=metadata).realAudioEnabled:
        raise RuntimeError("Disable the emulator's host microphone before verifying")
    args.evidence.mkdir(parents=True, exist_ok=True)
    subprocess.run(device.command + ["install", "--no-incremental", "-r", args.apk], check=True, timeout=60)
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
            device.new_contact()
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
            time.sleep(0.8)
            start_audio(stub, args, metadata).result()
            device.tap(device.find(id="record", text="Finish"))
            text = expect_transcript(device, args.expect, args.evidence / "external-field.png")
            print("Transcribed audio into the focused Contacts field:", text, flush=True)
        if args.check_phone:
            # The bridge has exited, so this path cannot use laptop inference.
            device.tap(device.find(id="settings"))
            device.tap(device.find(id="phone"))
            device.new_contact()
            device.tap(device.find(text="Last name", field=True))
            record = device.find(id="record")
            if record.get("enabled") == "true":
                device.tap(record)
                # The recognizer may close the guest mic as soon as it detects
                # the first sentence. A pending injection then needs cancellation.
                time.sleep(0.6)
                audio = start_audio(stub, args, metadata)
                try:
                    text = expect_transcript(device, args.expect, args.evidence / "phone-result.png", timeout=35)
                finally:
                    audio.cancel()
                print("On-device transcript:", text, flush=True)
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
    parser.add_argument("--jfk-excerpt", action="store_true", help="repeat the final clause of the official whisper.cpp JFK fixture")
    parser.add_argument("--expect", default="country")
    parser.add_argument("--evidence", type=Path, required=True)
    verify(parser.parse_args())
