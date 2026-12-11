# Handy Keyboard 0.1.0 preview verification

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
