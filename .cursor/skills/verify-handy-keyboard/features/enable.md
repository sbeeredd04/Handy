# Enable Handy Keyboard

## Sub-features

Microphone permission, enabling the IME in system settings, choosing it, and switching back to typing.

## How to get to it (user POV)

Open the installed Handy Keyboard app. Allow microphone access, enable Handy in Android settings, return and select it with **Choose keyboard**.

## Driving it with Android

In a clean AVD launch `adb -s emulator-5580 shell am start -n com.handy.keyboard/.SetupActivity`. Tap the three setup controls, then the practice box. Verify the **Dictate** button and **Switch keyboard**. Choose the previous keyboard and check that its regular keys appear. The laptop automation uses Android’s IME commands for the enable/select steps.

## Gotchas

Android requires the user to enable third-party keyboards. If microphone access was permanently denied, the permission control opens app settings.
