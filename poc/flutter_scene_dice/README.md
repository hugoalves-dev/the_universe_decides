# Native Dice Scene PoC

This standalone Flutter app tests flutter_scene rendering with the
flutter_scene_rapier rigid-body backend. It renders d6 and d20 meshes with
purple textured faces and gold numerals inspired by the production WebView,
lets you drop 1–200 dice into a shared physics world, reads the top face after
the dice settle, and shows an FPS counter. Each face uses a generated texture
atlas and a glossy material; its number stays attached and matches the result
summary throughout the roll.

Results use Dart's local secure random source in this prototype. They are not
requested from RANDOM.ORG and are not suitable as a replacement for the main
app's randomness flow. The prototype is for evaluating rendering and physics.

## Forced results

The tune button opens a menu that forces the shown faces, for measuring the
cost of predetermined results like the WebView's RANDOM.ORG values. Random
picks a value per die and Fixed shows one value on every die. The roll is
first simulated headlessly in a separate Rapier world built in the same order,
then each die's mesh is rotated by a symmetry of the solid so the target face
sits where the landed face is. The collider is unchanged, so the live roll
replays the same trajectory. The live roll stops on the exact step the
pre-simulation read, so piles that never settle still match. The status line
shows the pre-simulation time and steps, the roll duration and how many dice
matched their target.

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
