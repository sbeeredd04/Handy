# Handy for iPhone

Handy records up to one minute at a time. Choose **This iPhone** for Apple’s offline speech recognition or **My laptop** to transcribe with Whisper on your own computer. The preview supports iOS 17 and later. Phone-only recognition also needs a supported device and offline language.

![Handy recorder, cleaned transcript in dark mode, and the keyboard preview in a separate editor](../screenshots/iphone-companion.png)

[Download the iPhone 0.3.0 source](https://github.com/sbeeredd04/Handy/releases/tag/iphone-v0.3.0)

## Use it

1. Open **Handy**. In iPhone Settings, open **General → Keyboard → Keyboards → Add New Keyboard** and select **Handy** or **Handy Keyboard**. Leave Full Access off.
2. In Handy, choose **This iPhone**, tap **Record** and allow microphone and speech recognition when prompted. The timer shows how long you’ve recorded, and the input meter responds to your voice. Tap **Finish recording** when you’re done. Keep Handy in the foreground until the transcript appears. **Cancel** discards the current recording.
3. Tap **Send to Keyboard**. Return to your text field, hold the globe key, choose **Handy Keyboard** and tap **Insert transcript**. The keyboard holds the last transcript you sent for ten minutes. Use **Copy** in Handy to paste into an app that disables custom keyboards.

iOS supplies microphone input to the containing app. Switching away while recording cancels that recording. Secure fields use Apple’s system keyboard. [Apple’s custom keyboard guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)

## Clean up a transcript

Turn on **Clean up transcript** before recording. Handy cleans the text on the same device you chose for transcription. When the wording changes, you can switch between **Original** and **Cleaned** before copying or sending to the keyboard. Cleanup is optional. If it fails, your original words are still available.

- **This iPhone** uses Apple’s on-device language model when available. Apple Intelligence must be enabled, its model must be ready and the language must be supported. Basic English cleanup also works on older phones without a model download or an API key. Other languages keep their original text when the model is unavailable.
- **My laptop** uses a local Ollama text model and the updated Handy bridge. The bridge can reuse an installed model. [Laptop setup and custom prompts](../bridge/README.md)

## Use your laptop

1. Download and unpack the [Handy laptop bridge](https://github.com/sbeeredd04/Handy/releases/download/iphone-v0.2.0/Handy-Bridge-0.2.0.zip). On macOS with Homebrew, open **Start Handy Bridge.command** and keep its Terminal window open. [Windows, Linux and manual setup](../bridge/README.md)
2. Connect the iPhone and laptop to the same Wi-Fi. In Handy select **My laptop → Scan laptop QR code**, or copy the private pairing link and tap **Paste**. Confirm the laptop’s address and allow Local Network access when iOS asks.
3. Tap **Record**, speak, then tap **Finish recording**. The paired laptop returns the transcript directly over encrypted HTTPS. If you restart the bridge, pair again using its new code.

Laptop credentials stay in the host app’s device-only Keychain. Only the text you explicitly send is shared with the keyboard in a separate device-only Keychain group. Audio is temporary and Handy keeps no transcript history. The keyboard requests no Full Access.

## Install from source

This preview is distributed as open source. Use a Mac with Xcode and an iOS 17+ SDK. The project and shared scheme are checked in.

1. Download the source or clone this fork’s companion branch. Open **companion/ios/HandyPhone.xcodeproj** in Xcode.
2. Select the **HandyPhone** project. For your own developer team, change the project-level **HANDY_BUNDLE_ID** build setting to a unique reverse-DNS ID. Both targets derive their identifiers and shared Keychain group from that setting.
3. Under **Signing & Capabilities**, select the same team for **HandyPhone** and **HandyKeyboard** and keep automatic signing enabled.
4. Select the **HandyPhone** scheme and your connected, unlocked iPhone. Enable Developer Mode on the phone if Xcode requests it, then press **Run**.

To try the interface on a Mac without signing, choose an iPhone Simulator in Xcode and press **Run**. The laptop speech test can use an audio fixture. The optical scanner and microphone depend on hardware. Regenerate the project with `xcodegen generate` after changing `project.yml` or adding target files.

[Verification results](../VERIFICATION.md) · [Repeatable verification workflow](../../.cursor/skills/verify-handy-keyboard/features/iphone.md) · [MIT license](../../LICENSE)
