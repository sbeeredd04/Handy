#!/usr/bin/env python3
"""Run the real laptop bridge and provision its integration test on one iOS Simulator."""
import argparse
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
from threading import Event


def app_cache(simulator, bundle_id):
    result = subprocess.run(
        ["xcrun", "simctl", "get_app_container", simulator, bundle_id, "data"],
        capture_output=True, text=True,
    )
    if result.returncode != 0:
        return None
    return Path(result.stdout.strip()) / "Library/Caches/HandyBridgeVerification"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", required=True, help="UDID of the disposable test simulator")
    parser.add_argument("--model", required=True, type=Path, help="local whisper.cpp GGML model")
    parser.add_argument("--wav", required=True, type=Path, help="whisper.cpp samples/jfk.wav")
    parser.add_argument("--whisper-cli", default="whisper-cli")
    parser.add_argument("--cleanup-model", help="installed local Ollama model to verify laptop cleanup")
    parser.add_argument("--bundle-id", default="com.sbeeredd04.handy.phone")
    args = parser.parse_args()
    if not args.wav.is_file():
        parser.error("The WAV fixture must exist")

    # The link is an active credential. Pipe it directly to a private simulator file.
    os.umask(0o077)
    bridge = Path(__file__).resolve().parents[2] / "bridge" / "bridge.py"
    command = [sys.executable, "-u", str(bridge), "--model", str(args.model), "--whisper-cli",
               args.whisper_cli, "--host", "127.0.0.1", "--port", "0", "--language", "en"]
    if args.cleanup_model:
        command.extend(["--cleanup-model", args.cleanup_model])
    stop = Event()
    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, lambda *_: stop.set())
    installed = set()
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True) as server:
        link = None
        try:
            link = next((line.strip() for line in server.stdout if line.startswith("handy://")), None)
            if not link:
                raise SystemExit("Could not start the laptop bridge")
            print("Waiting for the test app on the specified simulator.", flush=True)
            while not stop.is_set():
                if server.poll() is not None:
                    raise SystemExit("The laptop bridge exited")
                cache = app_cache(args.simulator, args.bundle_id)
                if cache and (cache not in installed or not (cache / "pairing.txt").exists()):
                    cache.mkdir(mode=0o700, parents=True, exist_ok=True)
                    shutil.copyfile(args.wav, cache / "jfk.wav")
                    temporary = cache / "pairing.tmp"
                    temporary.write_text(link, encoding="utf-8")
                    if args.cleanup_model:
                        (cache / "cleanup").touch()
                    temporary.replace(cache / "pairing.txt")
                    installed.add(cache)
                    print("Live fixture ready. Run HandyPhoneTests on this simulator. Press Ctrl-C to clean up.", flush=True)
                stop.wait(1)
        finally:
            if server.poll() is None:
                server.send_signal(signal.SIGINT)
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill()
            for cache in installed:
                pairing = cache / "pairing.txt"
                if pairing.exists() and pairing.read_text(encoding="utf-8") == link:
                    pairing.unlink()
                    (cache / "jfk.wav").unlink(missing_ok=True)
                    (cache / "cleanup").unlink(missing_ok=True)
                    if not any(cache.iterdir()):
                        cache.rmdir()


if __name__ == "__main__":
    main()
