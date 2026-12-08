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

  test('face glyphs read left-to-right in the left-handed scene view', () {
    // flutter_scene builds views with right = up x forward (left-handed), so
    // a viewer facing a die face sees world +x on the left of the +z face.
    final faces = [
      for (final indices in d20FaceIndices)
        indices.map((index) => _icoVertex(index)).toList(),
      [
        vm.Vector3(-0.5, -0.5, 0.5),
        vm.Vector3(0.5, -0.5, 0.5),
        vm.Vector3(0.5, 0.5, 0.5),
        vm.Vector3(-0.5, 0.5, 0.5),
      ],
    ];
    final cell = diceAtlasCellForValue(1, columns: 5, rows: 4);

    for (final points in faces) {
      final normal = diceOutwardFaceNormal(points);
      final uvs = diceFaceAtlasUvs(points, normal, cell);
      final forward = -normal;
      var viewUp = vm.Vector3(0, 1, 0) - normal * normal.y;
      if (viewUp.length2 < 1e-6) viewUp = vm.Vector3(0, 0, -1);
      viewUp.normalize();
      final screenRight = viewUp.cross(forward)..normalize();

      for (var a = 0; a < points.length; a++) {
        for (var b = 0; b < points.length; b++) {
          final dx = (points[b] - points[a]).dot(screenRight);
          if (dx > 1e-6) {
            expect(uvs[b].x, greaterThan(uvs[a].x), reason: 'mirrored U');
          }
          final dy = (points[b] - points[a]).dot(viewUp);
          if (dy > 1e-6) {
            expect(uvs[b].y, lessThan(uvs[a].y), reason: 'flipped V');
          }
        }
      }
    }
  });

  test('top face uses the rendered rotation without mutating normals', () {
    final normals = [
      vm.Vector3(0, 1, 0),
      vm.Vector3(0, -1, 0),
      vm.Vector3(1, 0, 0),
      vm.Vector3(-1, 0, 0),
      vm.Vector3(0, 0, 1),
      vm.Vector3(0, 0, -1),
    ];
    final originals = normals.map((normal) => normal.clone()).toList();
    final rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2);
    final rendered = vm.Matrix4.compose(
      vm.Vector3.zero(),
      rotation,
      vm.Vector3.all(1),
    ).getRotation();

    final index = diceTopFaceIndex(normals, rotation);

    expect(rendered.transformed(normals[index]).y, closeTo(1, 1e-6));
    expect(index, 2);
    for (var i = 0; i < normals.length; i++) {
      expect(normals[i], originals[i], reason: 'normal $i was mutated');
    }
    expect(diceTopFaceIndex(normals, rotation), index);
  });

  test('face alignment is a symmetry that relabels the landed d20 face', () {
    final vertices = List.generate(12, _icoVertex);
    final faces = [
      for (final indices in d20FaceIndices)
        [for (final index in indices) vertices[index]],
    ];
    final normals = faces.map(diceOutwardFaceNormal).toList();

    for (var landed = 0; landed < faces.length; landed++) {
      final body = vm.Quaternion.fromTwoVectors(
        normals[landed],
        vm.Vector3(0, 1, 0),
      );
      expect(diceTopFaceIndex(normals, body), landed);
      for (var wanted = 0; wanted < faces.length; wanted++) {
        final alignment = diceFaceAlignment(
          faces[wanted],
          normals[wanted],
          faces[landed],
          normals[landed],
        );
        final matrix = alignment.asRotationMatrix();
        for (final vertex in vertices) {
          final moved = matrix.transformed(vertex);
          expect(
            vertices.any((v) => (v - moved).length < 1e-6),
            isTrue,
            reason: 'face $wanted -> $landed is not a symmetry',
          );
        }
        expect(
          diceTopFaceIndex(normals, body * alignment),
          wanted,
          reason: 'face $wanted should show on top after landing $landed',
        );
      }
    }
  });

  test('face alignment is a symmetry of the d6 cube', () {
    final faces = [
      for (final axis in [0, 1, 2])
        for (final sign in [1.0, -1.0]) _cubeFace(axis, sign),
    ];
    final normals = faces.map(diceOutwardFaceNormal).toList();
    final corners = [
      for (final x in [-0.5, 0.5])
        for (final y in [-0.5, 0.5])
          for (final z in [-0.5, 0.5]) vm.Vector3(x, y, z),
    ];
    for (var landed = 0; landed < faces.length; landed++) {
      for (var wanted = 0; wanted < faces.length; wanted++) {
        final matrix = diceFaceAlignment(
          faces[wanted],
          normals[wanted],
          faces[landed],
          normals[landed],
        ).asRotationMatrix();
        expect(
          matrix.transformed(normals[wanted]).dot(normals[landed]),
          closeTo(1, 1e-6),
        );
        for (final corner in corners) {
          final moved = matrix.transformed(corner);
          expect(corners.any((c) => (c - moved).length < 1e-6), isTrue);
        }
      }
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

vm.Vector3 _icoVertex(int index) {
  final phi = (1 + math.sqrt(5)) / 2;
  return [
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
  ][index];
}

List<vm.Vector3> _cubeFace(int axis, double sign) {
  vm.Vector3 point(double a, double b) {
    final values = [0.0, 0.0, 0.0];
    values[axis] = 0.5 * sign;
    values[(axis + 1) % 3] = a;
    values[(axis + 2) % 3] = b;
    return vm.Vector3(values[0], values[1], values[2]);
  }

  return [
    point(-0.5, -0.5),
    point(0.5, -0.5),
    point(0.5, 0.5),
    point(-0.5, 0.5),
  ];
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
