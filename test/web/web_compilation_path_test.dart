import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the two directions of the cross-platform split.
///
/// `dart:io` and Android-only plugins do not compile for the browser, and
/// `dart:js_interop` / `package:web` do not compile for Android or iOS. Either
/// mistake only surfaces at build time on the platform that was not touched,
/// which is exactly the kind of break that reaches the Play Store or the
/// GitHub Pages deploy unnoticed.
void main() {
  late List<File> libraryFiles;

  setUpAll(() {
    libraryFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
  });

  test('no shared library pulls dart:io into the web build', () {
    final offenders = libraryFiles
        .where((file) => file.readAsStringSync().contains("import 'dart:io'"))
        .map((file) => file.path)
        .toList();

    expect(
      offenders,
      isEmpty,
      reason:
          'dart:io is unavailable in the browser. Use kIsWeb and '
          'defaultTargetPlatform, or a conditional import, instead.',
    );
  });

  test('browser-only libraries stay off the mobile compilation path', () {
    const webOnlyImports = [
      "import 'dart:js_interop'",
      "import 'dart:js_interop_unsafe'",
      "import 'dart:ui_web'",
      "import 'package:web/web.dart'",
    ];

    final offenders = libraryFiles
        .where((file) => webOnlyImports.any(file.readAsStringSync().contains))
        .map((file) => file.path)
        .toList();

    expect(
      offenders,
      isEmpty,
      reason:
          'These libraries do not compile for Android or iOS. Put them '
          'behind a conditional import if a browser-only path is needed.',
    );
  });

  test('every platform rolls the same 3D dice', () {
    final renderer = File('lib/dice/dice_renderer.dart').readAsStringSync();

    expect(renderer, contains("import 'dice_scene_renderer.dart';"));
    expect(
      renderer,
      isNot(contains('dart.library.js_interop')),
      reason:
          'polyhedral_dice runs on the web too (Rapier as WebAssembly, '
          'flutter_scene on WebGL2), so the browser needs no separate host.',
    );
  });
}
