# Tapwise

A little tap. A lot less effort. Tapwise is a menu-bar app for Apple silicon MacBooks that turns a
**double tap** or **triple tap** on the body of the Mac into one of 50 actions.

## How it works
- `MotionSensor.swift` reads the MacBook's built-in accelerometer (`AppleSPUHIDDevice`, usage page
  0xFF00 / usage 3) at ~800 Hz through IOKit HID. No admin rights needed.
- `TapDetector.swift` high-pass filters the signal, finds sharp spikes, and groups them into double or
  triple taps. It rejects single bumps, slow taps, bursts of bumps, and spikes buried in background motion.
- `TapEngine.swift` ignores gestures that overlap typing or trackpad clicks, then runs the action.
- `ActionRunner.swift` performs the 50 actions (system shortcuts, media keys, Accessibility window
  control, CoreWLAN, IOBluetooth, Shortcuts, etc).

## Features
- **7 gestures:** single, double, triple tap, left/right double tap (beta), tap and hold (beta), and a custom knock rhythm
- **67 actions in 13 categories**, including Presenter, Apple Intelligence (summarize screen, translate, proofread,
  dictation), Developer (shell script, webhook, Raycast, Alfred), Smart home (Home scenes via Shortcuts), and Accessibility
- **Chains:** one gesture runs several actions in a row with pauses between them
- **Profiles** (Everyday, Work, Gaming, Presenting, or your own) that switch from the menu bar, on a schedule, or with Focus
- **Per-app actions:** the same gesture does something different in a chosen app
- **Smart pause:** while typing/clicking, during calls (microphone in use), while presenting, in full-screen apps
- **Feedback:** on-screen badge, choice of sound, trackpad haptic, spoken action names
- **Calibration:** guided 3-step setup, live sensor graph, side teaching, hold sensitivity, test mode
- **Stats:** taps per day, top actions, gestures, estimated time saved
- **Sync & backup:** JSON export/import and iCloud Drive sync
- **Widget** (toggle + profile switcher) and **Control Center** button; `tapwise://` URL commands
- **Accessibility mode:** gentle taps, up to 1.2 s between taps, large confirmation, speech, one-hand scan menu
- **Compatibility check** on launch (model, chip, sensor)

## Layout
- `Sources/Tapwise` — the menu-bar app. `TapDetector` (signal → tap sequences/holds), `TapEngine` (classification,
  smart pause, feedback), `ActionRunner` + `AIActions` + `DeveloperActions` (actions), `AppState` (settings/profiles),
  `Services` (stats, sync, widget bridge, compatibility, Focus).
- `Sources/TapwiseWidget` — WidgetKit extension with the widget and Control Center control. Reads
  `~/Library/Application Support/Tapwise/widget.json`, written by the app.

## Build
Requires Xcode (the build script picks its toolchain automatically).

    ./scripts/make-signing.sh       # once: stable local signing so permissions survive rebuilds
    ./scripts/build-app.sh          # build/Tapwise.app (+ widget extension)
    ./scripts/make-installer.sh     # build/Tapwise-2.0.pkg

`TAPWISE_SNAPSHOT_DIR=/some/dir build/Tapwise.app/Contents/MacOS/Tapwise` renders a PNG of every
screen and quits (handy for checking layout).

See `installer/How to Install.txt` for install steps and troubleshooting.
