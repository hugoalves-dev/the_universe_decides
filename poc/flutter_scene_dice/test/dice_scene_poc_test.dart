import 'package:flutter_test/flutter_test.dart';
import 'package:dice_scene_poc/main.dart';
import 'package:dice_scene_poc/dice_geometry.dart';

void main() {
  test('PoC exposes the two dice shapes and their side counts', () {
    expect(DieKind.d6.sides, 6);
    expect(DieKind.d20.sides, 20);
  });

  test('d20 mesh has exactly twenty triangular faces', () {
    expect(d20FaceIndices, hasLength(20));
    expect(
      d20FaceIndices
          .expand((face) => face)
          .every((index) => index >= 0 && index < 12),
      isTrue,
    );
  });
}
