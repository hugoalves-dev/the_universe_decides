import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:dice_scene_poc/main.dart';
import 'package:dice_scene_poc/dice_geometry.dart';
import 'package:vector_math/vector_math.dart' as vm;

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

  test('all supported die values map to their printed digits', () {
    final labels = [
      for (var value = 1; value <= 20; value++) diceDigitsForValue(value),
    ];

    expect(labels.first, [1]);
    expect(labels[8], [9]);
    expect(labels[9], [1, 0]);
    expect(labels.last, [2, 0]);
    expect(labels, hasLength(20));
  });

  test('seven-segment digits use the expected strokes', () {
    final expected = [
      {0, 1, 2, 3, 4, 5},
      {1, 2},
      {0, 1, 3, 4, 6},
      {0, 1, 2, 3, 6},
      {1, 2, 5, 6},
      {0, 2, 3, 5, 6},
      {0, 2, 3, 4, 5, 6},
      {0, 1, 2},
      {0, 1, 2, 3, 4, 5, 6},
      {0, 1, 2, 3, 5, 6},
    ];
    for (var digit = 0; digit <= 9; digit++) {
      expect(diceSegmentsForDigit(digit), expected[digit]);
      expect(
        diceSegmentsForDigit(digit).every((segment) => segment < 7),
        isTrue,
      );
    }
  });

  test('digit mapping rejects values outside supported d20 faces', () {
    expect(() => diceDigitsForValue(21), throwsRangeError);
    expect(() => diceSegmentsForDigit(10), throwsRangeError);
  });

  test('face normal is the outward cross product regardless of winding', () {
    final points = [
      vm.Vector3(-0.5, 0.5, -0.5),
      vm.Vector3(-0.5, 0.5, 0.5),
      vm.Vector3(0.5, 0.5, 0.5),
    ];

    for (final winding in [
      points,
      [points[0], points[2], points[1]],
    ]) {
      final normal = diceOutwardFaceNormal(winding);
      expect(normal.x, closeTo(0, 1e-6));
      expect(normal.y, closeTo(1, 1e-6));
      expect(normal.z, closeTo(0, 1e-6));
      expect(normal.length, closeTo(1, 1e-6));
    }
  });

  test('all d20 face normals point outward from the die center', () {
    final phi = (1 + math.sqrt(5)) / 2;
    final vertices = [
      vm.Vector3(-1, phi, 0),
      vm.Vector3(1, phi, 0),
      vm.Vector3(-1, -phi, 0),
      vm.Vector3(1, -phi, 0),
      vm.Vector3(0, -1, phi),
      vm.Vector3(0, 1, phi),
      vm.Vector3(0, -1, -phi),
      vm.Vector3(0, 1, -phi),
      vm.Vector3(phi, 0, -1),
      vm.Vector3(phi, 0, 1),
      vm.Vector3(-phi, 0, -1),
      vm.Vector3(-phi, 0, 1),
    ];

    for (final indices in d20FaceIndices) {
      final face = indices.map((index) => vertices[index]).toList();
      final center =
          face.fold(vm.Vector3.zero(), (sum, point) => sum..add(point)) /
          face.length.toDouble();
      final windingNormal = (face[1] - face[0]).cross(face[2] - face[0])
        ..normalize();
      final normal = diceOutwardFaceNormal(face);

      expect(windingNormal.dot(center), greaterThan(0));
      expect(normal.length, closeTo(1, 1e-6));
      expect(normal.dot(center), greaterThan(0));
    }
  });
}
