# DOTTO — A Living Pixel Robot

DOTTO is a full-screen, landscape-only Flutter/Android digital companion. The phone becomes DOTTO's head: a living 64x30 LED-style pixel face rendered with `CustomPainter`, driven by a single ticker, and controlled by natural gestures and device motion.

## Features
- Full-screen immersive landscape Android app (no menus/settings panels)
- 64x30 logical LED matrix with square pixels, glow+crisp two-pass rendering
- 12 distinct pixel expressions with smooth brightness-matrix transitions
- Single ticker animation loop (frame-rate independent)
- Gesture engine: tap (surprised+boop), double-tap (love+hearts), petting/stroking (purr+hearts)
- Motion engine: tilt follow, extreme tilt reaction, shake/dizzy, violent shake/KO+reboot, face-down sleep, face-up wake
- Procedural audio via `flutter_soloud` (square/triangle waveforms), ON by default
- Tiny in-canvas mute icon (only visible control)
- Haptics via `HapticFeedback`
- Wake lock after boot, lifecycle-safe sensor/audio suspension

## Project structure
See `lib/` for modular components:
- `app/` app bootstrap/lifecycle/orientation gate
- `core/` controller, state machine, expression manager, personality, animation clock
- `rendering/` LED grid, pixel patterns, painter, colors, pixel font
- `interaction/` gesture + motion engines
- `effects/` particle pool
- `audio/` procedural sound engine

## Requirements
- Flutter SDK (stable) with Android toolchain
- Android SDK / platform-tools
- JDK compatible with your Flutter/AGP setup

## Setup & run
```bash
flutter pub get
flutter run
```

## Build release APK
```bash
flutter build apk --release
```
Expected output:
`build/app/outputs/flutter-apk/app-release.apk`

The first release build may download the Android NDK automatically (required by `flutter_soloud`'s native library).

## Validation commands
```bash
flutter doctor -v
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Notes / physical-device verification
Motion (accelerometer), haptics, wake-lock behavior, and true 60fps smoothness should be validated on a physical Android device. Emulator/sensor simulation may not represent real behavior.
