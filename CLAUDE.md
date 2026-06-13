# Project rules

- **Never launch Android emulators on this machine** — the laptop cannot handle them (they crash under load). For running or verifying the Flutter app, use the USB-attached physical Android device (`adb devices`) with `adb reverse tcp:3001 tcp:3001` and `--dart-define=API_BASE_URL=http://127.0.0.1:3001`, since the default base URL `10.0.2.2` only works on emulators.
