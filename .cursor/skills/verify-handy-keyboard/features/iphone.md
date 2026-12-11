# iPhone dictation and keyboard

## Sub-features

Offline speech in the containing app, pairing confirmation, pinned laptop transcription, and inserting the most recently shared transcript in another app. Handy never requests Full Access.

## How to get to it (user POV)

Open Handy and choose **This iPhone** or **My laptop**. Record, finish and send the result to the keyboard. Add Handy in iOS keyboard settings. Open a text field in another app, select Handy using the globe key and tap **Insert transcript**.

## Driving it with Xcode

Use a Mac with Xcode, an installed iOS 17+ simulator runtime, Python 3.9+, OpenSSL and whisper.cpp. Start in the checkout root. Create a dedicated simulator using a device type and installed runtime shown by `xcrun simctl list`. Preserve the scratch folder containing the XCTest evidence.

```sh
xcrun simctl list devicetypes
xcrun simctl list runtimes
# Set IOS_TYPE and IOS_RUNTIME to identifiers from those lists.
UDID=$(xcrun simctl create HandyVerification "$IOS_TYPE" "$IOS_RUNTIME")
EVIDENCE=$(mktemp -d -t handy-iphone)
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
project=companion/ios/HandyPhone.xcodeproj
xcodebuild build -project "$project" -scheme HandyPhone -destination "id=$UDID" -derivedDataPath "$EVIDENCE/build"
xcrun simctl install "$UDID" "$EVIDENCE/build/Build/Products/Debug-iphonesimulator/HandyPhone.app"
```

Use the same model and public JFK recording as the Android verification instructions. Set `MODEL` and `JFK_WAV` to their absolute paths. Start the real bridge, then wait for its fixture file. The helper keeps the live pairing out of XCTest arguments and logs.

```sh
python3 companion/ios/scripts/live_bridge_fixture.py --simulator "$UDID" --model "$MODEL" --wav "$JFK_WAV" >"$EVIDENCE/fixture.log" 2>&1 &
fixture_pid=$!
app_data=$(xcrun simctl get_app_container "$UDID" com.sbeeredd04.handy.phone data)
for i in $(seq 1 30); do
  test -f "$app_data/Library/Caches/HandyBridgeVerification/pairing.txt" && break
  sleep 1
done
test -f "$app_data/Library/Caches/HandyBridgeVerification/pairing.txt"
xcodebuild test -project "$project" -scheme HandyPhone -destination "id=$UDID" -parallel-testing-enabled NO -derivedDataPath "$EVIDENCE/build" -resultBundlePath "$EVIDENCE/HandyPhone.xcresult"
xcrun xcresulttool get test-results tests --path "$EVIDENCE/HandyPhone.xcresult"
```

For laptop cleanup, add `--cleanup-model "$LOCAL_OLLAMA_MODEL"` when starting the helper. The server must have that on-disk model available in Ollama. The iPhone XCTest sends a sentence with a leading filler and checks the answer contains the requested object and removes the filler. The fixture marker opts this test in.

On iPhone enable **Clean up transcript**, record a short sentence with a filler, then check **Original** and **Cleaned** and insert the selected version. With the laptop cleanup service unavailable, check that you can send the original transcript.

The live bridge test must pass and transcribe the public clip. A mismatched certificate must fail. The UI test opens keyboard setup, checks the scanner’s exit path, cancels a pairing, confirms it, relaunches the app and forgets the laptop. Exercise the external-editor fixture with XcodeGen installed. This helper creates its own simulator, drives iOS Settings to enable the shipped keyboard, opens an independent editor, selects Handy using the globe and verifies the entire field value. Its result bundle includes a screenshot and survives simulator cleanup.

```sh
python3 .cursor/skills/verify-handy-keyboard/scripts/ios_keyboard.py "$EVIDENCE/editor-drive"
```

On a physical iPhone, use an offline language supported by the device, disconnect from networks, say a known phrase, tap **Finish recording**, then verify the transcript can be inserted in Notes. Repeat over Wi-Fi using the laptop’s QR and verify the text. Record the device, OS, locale, spoken phrase and observed output. Check cancellation leaves the editor unchanged.

```sh
kill -INT "$fixture_pid"
wait "$fixture_pid"
xcrun simctl shutdown "$UDID"
xcrun simctl delete "$UDID"
test -d "$EVIDENCE/HandyPhone.xcresult"
```

## Recorder and keyboard design checks

Run the scheme’s `DesignUITests` on the same simulator. Check that Record is reachable at the largest accessibility text size, keyboard setup opens, and a pairing confirmation shows only the laptop address. Capture the recorder in light and dark appearances. While recording, speak and pause to check that input level follows the microphone and elapsed time stops on Finish. Review Original and Cleaned, send the selected version and confirm the external editor receives that exact text. Check the keyboard in portrait and landscape.

## Gotchas

Run the tests on the same simulator without parallel cloning so they see the staged fixture. Simulator camera and offline language assets vary. A simulator-based transcription using a prerecorded clip verifies the speech transport. Successful live capture, QR optics and offline recognition on a physical phone need separate evidence. Keep real pairing codes out of screenshots.
