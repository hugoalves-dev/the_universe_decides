# Native Dice Scene PoC

This standalone Flutter app tests flutter_scene rendering with the
flutter_scene_rapier rigid-body backend. It renders colored d6 and d20 meshes,
lets you drop 1–20 dice into a shared physics world, reads the top face after
the dice settle, and shows an FPS counter. The current prototype shows face
values in the roll summary; it does not print numerals onto the 3D faces.

Results use Dart's local secure random source in this prototype. They are not
requested from RANDOM.ORG and are not suitable as a replacement for the main
app's randomness flow. The prototype is for evaluating rendering and physics.

## Requirements

- Flutter 3.50.0 or newer.
- Android GPU rendering enabled with io.flutter.embedding.android.EnableFlutterGPU.
- flutter_scene and flutter_scene_rapier are experimental and may change APIs.

## Build

From this directory:

    flutter pub get
    flutter test
    flutter analyze
    flutter build apk --release --target-platform android-arm64 --split-per-abi

The arm64 APK is written to
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk.
