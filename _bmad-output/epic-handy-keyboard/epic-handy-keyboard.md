---
type: epic
title: Dictate with Handy on a phone
refined: true
---

# Dictate with Handy on a phone

A phone user can put speech into the editor they already use. The keyboard defaults to on-device recognition. The user can explicitly pair their laptop when they want to run Whisper there.

| Story                        | Acceptance example                                                                                                                                                                                                         |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Install and switch keyboards | Install the public APK, grant microphone permission, enable the input method, open a text field, and switch back to the previous keyboard.                                                                                 |
| Dictate on the phone         | Select **This phone** on a supported Android device. With network access disabled and a suitable offline language model installed, speech appears in the current editor. A device without a recognizer offers laptop mode. |
| Dictate through the laptop   | Start the bridge, scan or paste its pairing, speak into Handy in a second app, and see the locally processed transcript in that field. An invalid pairing yields no transcript.                                            |
| Keep the user in control     | Cancel or switch fields during recording. The next editor receives no text. Password fields disable recording. Stopping the bridge revokes the session pairing.                                                            |

The first release is an Android voice input method, a separate laptop bridge, and a downloadable APK. The [verification map](../../.cursor/skills/verify-handy-keyboard/features/README.md) identifies the observable result for each flow.

## iPhone companion

Record in the foreground app. For phone processing, require local recognition for the current language. For laptop processing, confirm the bridge’s address and verify its certificate before uploading audio. Finish, send the transcript, switch to Handy in an external editor and tap **Insert transcript**. Only the latest explicitly sent text is available and it expires after ten minutes. [iPhone acceptance checks](../../.cursor/skills/verify-handy-keyboard/features/iphone.md)

## Post-processing

A user can opt into desktop-style transcript cleanup on their selected device, compare the original to the cleaned version, and send their choice to the keyboard. Laptop cleanup uses a local language model on the paired machine. A missing model, an older bridge, cancellation or a failed cleanup leaves the original available.
