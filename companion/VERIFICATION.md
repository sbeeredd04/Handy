# Handy Keyboard 0.1.0 preview verification

## iPhone

The signed iOS app and embedded keyboard passed signature verification and installed on a physical iPhone 15 Pro running iOS 27.2. The app launched and remained running on the unlocked device.

| Surface                | Observed result                                                                                                                                                                                                                                                                                                              |
| ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Laptop transcription   | The iOS Simulator client sent a public speech recording to a local whisper.cpp bridge and received a transcript containing “country.” A different certificate pin failed before the server received an HTTP request.                                                                                                         |
| Keyboard insertion     | The app’s production handoff saved a synthetic sentence in the shared device-only Keychain. In a separate editor with no Handy entitlements, the enabled keyboard inserted the exact text after a tap. Full Access stayed off.                                                                                               |
| Pairing and storage    | UI tests rejected and confirmed pairing, persisted the selection across relaunch, and forgot the laptop. Tests checked Keychain replacement, expiry, clearing and malformed links.                                                                                                                                           |
| Recording format       | Tests checked bytes against a 16 kHz mono PCM WAV, capped input at 60 seconds and rejected silence and the wrong sample rate.                                                                                                                                                                                                |
| Phone-only recognition | On the iPhone 15 Pro, a tester selected **This iPhone**, recorded the prompted phrase and confirmed a transcript appeared after **Finish recording**. The app requires on-device recognition in this mode. The iOS 27 simulator’s offline recognizer failed to initialize. Optical QR scanning still needs a hardware check. |

<img src="screenshots/iphone-keyboard.png" alt="Handy Keyboard inserted the test sentence in a separate iPhone Simulator text editor" width="280">

[Run the iPhone checks](../.cursor/skills/verify-handy-keyboard/features/iphone.md)

## Android

| Surface                  | Observed result                                                                                                                                                                                                                                   |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Installation and setup   | The signed APK installed on Android 11 and 15 emulators. On Android 11 the microphone permission, Android keyboard enablement and system picker completed. The keyboard explained that local recognition was unavailable and offered laptop mode. |
| Pairing                  | The embedded scanner decoded a pairing QR from an emulated camera, showed the expected laptop address and saved it after confirmation. Forget removed the pairing. Pasting a live bridge link worked in the laptop dictation test.                |
| Laptop dictation         | The Android 15 keyboard captured injected speech and inserted the transcript in a Google Contacts field. In a three-phrase test, the text in the editor matched an independent Whisper decode of the audio received by the bridge.                |
| Cancel and focus changes | Cancelling recording and moving to a second Contacts field left the text fields empty.                                                                                                                                                            |
| Laptop service           | The Mac launcher downloaded a checksum-verified model, started a LAN listener and transcribed a real recording. Six bridge tests passed, including live inference through its HTTPS endpoint and handling Whisper’s silence marker.               |
| Build                    | The release APK passed Android signature verification. Android lint reported zero errors. All three spacing tests passed. Linux CI also built the Android app and transcribed the JFK sample with a locally built whisper.cpp.                    |

The repeatable JFK recording check inserted “what you can do for your country” in Contacts. The tiny English model transcribed the preceding word “Ask” as “Asp” in this run.

<img src="screenshots/laptop-dictation.png" alt="Handy Keyboard and the inserted laptop transcript in Google Contacts on the test emulator" width="280">

The Android microphone and camera checks used emulator inputs. A physical phone’s microphone, camera and vendor offline language packs still need device testing. With the bridge shut down, the Android 15 on-device recognizer returned “No speech detected” for the injected audio and left the field empty. Successful phone-only dictation remains unverified.

[Run the verification skill](../.cursor/skills/verify-handy-keyboard/SKILL.md) · [Android build and live Linux bridge checks](https://github.com/sbeeredd04/Handy/actions/runs/48741517029)
