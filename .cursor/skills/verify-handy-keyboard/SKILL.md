---
name: verify-handy-keyboard
description: Verify Handy on a disposable iPhone Simulator or Android emulator. Exercise phone and laptop dictation, explicit keyboard insertion and cancellation.
---

# Verify Handy Keyboard

For iPhone, run the [iPhone drive](features/iphone.md) from the checkout root. It covers simulator setup, Whisper transcription, local Ollama post-processing, app and extension checks, and teardown.

For Android, run from the checkout root. Use a dedicated Android Virtual Device (AVD). The driver clears Handy Keyboard data there and temporarily selects its IME. Use English for the Contacts and permission-dialog selectors.

## Launch

Install JDK 17, Android command-line tools, Python 3.9+, OpenSSL and whisper.cpp with `whisper-cli` on PATH. Set `ANDROID_HOME` to your SDK. These shell commands use an Apple Silicon Mac. For an Intel or AMD verification machine select the corresponding x86_64 system image.

```bash
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export VERIFY_TMP="$(mktemp -d)"
export ANDROID_AVD_HOME="$VERIFY_TMP/avd"
export EVIDENCE="$(mktemp -d -t handy-keyboard-evidence)"
mkdir -p "$ANDROID_AVD_HOME"
sdkmanager 'emulator' 'platform-tools' 'platforms;android-35' 'build-tools;35.0.0' 'system-images;android-35;google_apis;arm64-v8a'
echo no | avdmanager create avd -n HandyPreview -k 'system-images;android-35;google_apis;arm64-v8a' -d pixel_6
emulator -avd HandyPreview -port 5580 -grpc 8556 -grpc-use-token -no-window -no-boot-anim -no-snapshot >"$VERIFY_TMP/emulator.log" 2>&1 &
export EMULATOR_PID=$!
adb -s emulator-5580 wait-for-device
until [ "$(adb -s emulator-5580 shell getprop sys.boot_completed | tr -d '\r')" = 1 ]; do sleep 2; done
(cd companion/android && ./gradlew testDebugUnitTest lintRelease assembleDebug)
export APK="$PWD/companion/android/app/build/outputs/apk/debug/app-debug.apk"
```

For release acceptance, set `APK` to the downloaded, signed APK and use a clean AVD. The bridge starts on a fresh loopback port for each drive. The Android emulator reaches it at 10.0.2.2. A physical phone uses the laptop’s Wi-Fi address.

## Doctor

```bash
adb -s emulator-5580 shell getprop ro.build.version.sdk
adb -s emulator-5580 shell cmd package resolve-activity -a android.intent.action.INSERT -t vnd.android.cursor.dir/contact
command -v whisper-cli
rg 'Started GRPC server' "$VERIFY_TMP/emulator.log"
```

Expect API 35, a Contacts editor, a decoder executable and a local gRPC service with token authentication. On macOS the discovery file is normally under the following directory. On Linux consult `emulator -help-grpc-use-token` for the discovery directory. Select the file for the serial under test.

```bash
export EMULATOR_INI="$(rg -l '^port.serial=5580$' "$HOME/Library/Caches/TemporaryItems/avd/running" | head -1)"
test -r "$EMULATOR_INI"
```

## Drive

Install the emulator client and prepare the public speech fixture. The Android SDK supplies the matching RPC definitions. The bridge check uses the whole recording. The keyboard driver verifies the fixture checksum and repeats its closing clause through the emulator microphone.

```bash
python3 -m venv "$VERIFY_TMP/venv"
export VERIFY_PY="$VERIFY_TMP/venv/bin/python"
"$VERIFY_PY" -m pip install grpcio-tools
"$VERIFY_PY" -m grpc_tools.protoc -I "$ANDROID_HOME/emulator/lib" --python_out="$VERIFY_TMP" --grpc_python_out="$VERIFY_TMP" "$ANDROID_HOME/emulator/lib/emulator_controller.proto"
curl -fL -o "$VERIFY_TMP/jfk.wav" https://raw.githubusercontent.com/ggml-org/whisper.cpp/master/samples/jfk.wav
curl -fL -o "$VERIFY_TMP/model.bin" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.en.bin
HANDY_VERIFY_MODEL="$VERIFY_TMP/model.bin" HANDY_VERIFY_WAV="$VERIFY_TMP/jfk.wav" python3 -m unittest discover -s companion/bridge -v
PYTHONPATH="$VERIFY_TMP" "$VERIFY_PY" .cursor/skills/verify-handy-keyboard/scripts/laptop_dictation.py --serial emulator-5580 --emulator-ini "$EMULATOR_INI" --apk "$APK" --model "$VERIFY_TMP/model.bin" --wav "$VERIFY_TMP/jfk.wav" --jfk-excerpt --expect 'what you can do for your country' --evidence "$EVIDENCE"
```

Add `--check-phone` to exercise the on-device recognizer after the bridge closes. Record the outcome separately. A system image can advertise the service while lacking the language model. Consult the [feature map](features/README.md) for physical-device, QR and error paths.

## Evidence

Check that **what you can do for your country** appears in the external Contacts editor after the keyboard finishes. Keep the harness output, final editor screenshot, APK SHA-256 and device API level in `$EVIDENCE`. Verify that cancel and changing fields leave their destination empty. Pairing screenshots must omit the private link and QR. An injected public recording exercises Android’s microphone path. Real microphone acoustics, a hardware camera and physical Wi-Fi require a separate phone run.

## Cleanup

The helper closes its bridge, clears the emulator clipboard and restores the previous keyboard selection. Stop the emulator started by this run and remove only the scratch directory created above.

```bash
adb -s emulator-5580 emu kill
wait "$EMULATOR_PID" || true
test -n "$VERIFY_TMP" && rm -rf "$VERIFY_TMP"
ls -lh "$EVIDENCE"
```

## Helpers

`scripts/laptop_dictation.py` drives the installed app through the microphone permission prompt, pairing screen and Android Contacts. It injects PCM via the emulator microphone and waits for the real keyboard to return text. The invocation above shows all required arguments. It accepts a different local Whisper executable via `--whisper-cli`.
