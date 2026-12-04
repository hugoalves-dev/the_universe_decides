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

  test('digit mapping rejects values outside supported d20 faces', () {
    expect(() => diceDigitsForValue(21), throwsRangeError);
  });

  test('d6 and d20 values map to unique inset texture atlas cells', () {
    for (final (sides, columns, rows) in [(6, 3, 2), (20, 5, 4)]) {
      final cells = [
        for (var value = 1; value <= sides; value++)
          diceAtlasCellForValue(value, columns: columns, rows: rows),
      ];
      expect(
        cells.map((cell) => (cell.column, cell.row)).toSet(),
        hasLength(sides),
      );
      for (final cell in cells) {
        expect(cell.left, greaterThanOrEqualTo(0));
        expect(cell.top, greaterThanOrEqualTo(0));
        expect(cell.right, lessThanOrEqualTo(1));
        expect(cell.bottom, lessThanOrEqualTo(1));
        expect(cell.left, lessThan(cell.right));
        expect(cell.top, lessThan(cell.bottom));
      }
    }
    expect(
      () => diceAtlasCellForValue(21, columns: 5, rows: 4),
      throwsRangeError,
    );
  });

  test('d6 top and bottom face UVs fit their texture cells', () {
    final top = [
      vm.Vector3(-0.5, 0.5, -0.5),
      vm.Vector3(-0.5, 0.5, 0.5),
      vm.Vector3(0.5, 0.5, 0.5),
      vm.Vector3(0.5, 0.5, -0.5),
    ];
    final bottom = [
      vm.Vector3(-0.5, -0.5, 0.5),
      vm.Vector3(-0.5, -0.5, -0.5),
      vm.Vector3(0.5, -0.5, -0.5),
      vm.Vector3(0.5, -0.5, 0.5),
    ];

    _expectUvsInsideCell(
      diceFaceAtlasUvs(
        top,
        diceOutwardFaceNormal(top),
        diceAtlasCellForValue(1, columns: 3, rows: 2),
      ),
      diceAtlasCellForValue(1, columns: 3, rows: 2),
    );
    _expectUvsInsideCell(
      diceFaceAtlasUvs(
        bottom,
        diceOutwardFaceNormal(bottom),
        diceAtlasCellForValue(6, columns: 3, rows: 2),
      ),
      diceAtlasCellForValue(6, columns: 3, rows: 2),
    );
  });

  test('all d20 triangular face UVs fit their own atlas cells', () {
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

    for (var index = 0; index < d20FaceIndices.length; index++) {
      final points = d20FaceIndices[index]
          .map((vertex) => vertices[vertex])
          .toList();
      final cell = diceAtlasCellForValue(index + 1, columns: 5, rows: 4);
      _expectUvsInsideCell(
        diceFaceAtlasUvs(points, diceOutwardFaceNormal(points), cell),
        cell,
      );
    }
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

void _expectUvsInsideCell(List<vm.Vector2> uvs, DiceAtlasCell cell) {
  expect(uvs.length, greaterThanOrEqualTo(3));
  final us = uvs.map((uv) => uv.x).toList();
  final vs = uvs.map((uv) => uv.y).toList();
  expect(
    us.every((u) => u >= cell.left - 1e-6 && u <= cell.right + 1e-6),
    isTrue,
    reason: 'U values $us outside $cell',
  );
  expect(
    vs.every((v) => v >= cell.top - 1e-6 && v <= cell.bottom + 1e-6),
    isTrue,
    reason: 'V values $vs outside $cell',
  );
  expect(us.reduce(math.max) - us.reduce(math.min), greaterThan(0));
  expect(vs.reduce(math.max) - vs.reduce(math.min), greaterThan(0));
}
