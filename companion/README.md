# Handy Keyboard

**On iPhone**, record in Handy, optionally clean up the text on your phone or paired laptop, and send your chosen version to the keyboard. [Install and use the iPhone companion](ios/README.md).

**On Android**, Handy Keyboard puts a **Dictate** button in your Android keyboard picker. It inserts your words into the current text field. Use **Switch keyboard** to return to typing.

[Download Handy Keyboard and the laptop bridge](https://github.com/sbeeredd04/Handy/releases/tag/companion-v0.1.0)

## Set up Android

1. Open the release on an Android 8 or newer phone. Download and open **Handy-Keyboard-0.1.0.apk**. If Android asks, allow the browser or file manager to install this APK.
2. Open **Handy Keyboard**. Tap **Allow microphone**, then **Enable Handy Keyboard**. Android asks you to confirm enabling a keyboard. Return to Handy and tap **Choose keyboard**.
3. Under **Transcribe on**, choose **This phone** or **My laptop**.
4. Tap the practice field or open an editor in another app. Tap **Dictate**, speak, then tap **Finish**. **Cancel** discards the current session. Password fields disable dictation.

| Mode       | What you need                                                                                           | Where speech goes                                   |
| ---------- | ------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| This phone | Android 12+ with an available on-device recognition service and offline support for the device language | Android’s on-device recognizer                      |
| My laptop  | Android 8+, microphone, phone and laptop on the same network, and the bridge running                    | Directly to your paired laptop over encrypted HTTPS |

**This phone** is the default. If the phone reports that on-device speech is unavailable, select **My laptop** to use the bridge. Some devices need an offline language pack installed through their speech settings.

## Pair a laptop

Download and extract **Handy-Bridge-0.1.0.zip** from the same release.

- **Mac with Homebrew** — Open **Start Handy Bridge.command** in Terminal. On first run it offers to install Whisper and a QR encoder and download a 148 MB multilingual model. It reuses a compatible local Handy Whisper model if installed.
- **Windows, Linux or manual Mac setup** — Follow the [bridge instructions](bridge/README.md) to run the included Python script with your local Whisper model.

Keep the terminal open. In the phone app select **My laptop**, then scan the code and confirm **Save pairing**, or paste the full private pairing string. Allow the bridge to accept connections on your private network if your laptop firewall asks. A bridge restart creates a new pairing. Choose **Forget laptop** before pairing again.

The bridge runs alongside desktop Handy as a separate program. It processes one clip at a time. Transcripts are inserted into the originating editor. The companion keeps no dictation history. There is no subscription or account.

## Build from source

With JDK 17 and Android SDK platform 35 installed, run:

```sh
cd companion/android
./gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

On Windows use `gradlew.bat`. The debug APK uses the developer machine’s debug signing key. Installing a locally built variant over the published version requires uninstalling the published app first, which clears its pairing.

[Preview verification results](VERIFICATION.md) · [Verification workflow](../.cursor/skills/verify-handy-keyboard/SKILL.md) · [MIT license](../LICENSE) · [Third-party licenses](android/THIRD_PARTY.md)
