# Cancel and preserve the active field

## Sub-features

Cancel during capture, focus changes, keyboard dismissal, protected editors and late results.

## How to get to it (user POV)

Start dictating in an editor. Tap **Cancel**, move focus to another field, or switch keyboards before the result arrives.

## Driving it with Android

The laptop driver uses separate Contacts fields to exercise cancel and focus changes. Verify their contents remain empty. To exercise late delivery, start a clip, tap **Finish**, then switch fields while the keyboard says **Transcribing**. Neither field should receive the pending result. Open the masked pairing input and verify **Dictate** is disabled there.

## Gotchas

Check both the original and new editor. A status change alone cannot establish that a late callback was discarded.
