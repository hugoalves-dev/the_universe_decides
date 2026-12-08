import 'dart:math' as math;

import 'package:vector_math/vector_math.dart' as vm;

/// The 20 triangular faces of an icosahedron over its 12 canonical vertices.
const d20FaceIndices = <List<int>>[
  [0, 11, 5],
  [0, 5, 1],
  [0, 1, 7],
  [0, 7, 10],
  [0, 10, 11],
  [1, 5, 9],
  [5, 11, 4],
  [11, 10, 2],
  [10, 7, 6],
  [7, 1, 8],
  [3, 9, 4],
  [3, 4, 2],
  [3, 2, 6],
  [3, 6, 8],
  [3, 8, 9],
  [4, 9, 5],
  [2, 4, 11],
  [6, 2, 10],
  [8, 6, 7],
  [9, 8, 1],
];

/// A padded, normalized rectangle assigned to one 1-based die value.
class DiceAtlasCell {
  const DiceAtlasCell({
    required this.column,
    required this.row,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final int column;
  final int row;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

/// Returns a unique atlas tile for the 1-based [value].
DiceAtlasCell diceAtlasCellForValue(
  int value, {
  required int columns,
  required int rows,
  double insetFraction = 0.06,
}) {
  if (columns < 1 || rows < 1) {
    throw ArgumentError('Atlas dimensions must be positive.');
  }
  if (insetFraction < 0 || insetFraction >= 0.5) {
    throw ArgumentError.value(insetFraction, 'insetFraction');
  }
  final capacity = columns * rows;
  if (value < 1 || value > capacity) {
    throw RangeError.range(value, 1, capacity, 'value');
  }
  final column = (value - 1) % columns;
  final row = (value - 1) ~/ columns;
  return DiceAtlasCell(
    column: column,
    row: row,
    left: (column + insetFraction) / columns,
    top: (row + insetFraction) / rows,
    right: (column + 1 - insetFraction) / columns,
    bottom: (row + 1 - insetFraction) / rows,
  );
}

/// Maps a polygon's vertices into its texture cell with the glyph upright.
List<vm.Vector2> diceFaceAtlasUvs(
  List<vm.Vector3> points,
  vm.Vector3 normal,
  DiceAtlasCell cell,
) {
  var up = vm.Vector3(0, 1, 0);
  up -= normal * up.dot(normal);
  if (up.length2 < 1e-6) {
    up = vm.Vector3(0, 0, -1);
    up -= normal * up.dot(normal);
  }
  if (up.length2 < 1e-6) {
    up = (points[1] - points[0]) - normal * (points[1] - points[0]).dot(normal);
  }
  up.normalize();
  // flutter_scene views are left-handed (screen right = up x forward). A
  // viewer facing this face looks along -normal, so its right is normal x up.
  final right = normal.cross(up)..normalize();
  final center = vm.Vector3.zero();
  for (final point in points) {
    center.add(point);
  }
  center.scale(1 / points.length);

  final projected = [
    for (final point in points)
      vm.Vector2((point - center).dot(right), (point - center).dot(up)),
  ];
  final minX = projected.map((point) => point.x).reduce(math.min);
  final maxX = projected.map((point) => point.x).reduce(math.max);
  final minY = projected.map((point) => point.y).reduce(math.min);
  final maxY = projected.map((point) => point.y).reduce(math.max);
  if (maxX - minX <= 1e-9 || maxY - minY <= 1e-9) {
    throw ArgumentError('Face points must span both dimensions of the face.');
  }

  return [
    for (final point in projected)
      vm.Vector2(
        cell.left + (point.x - minX) / (maxX - minX) * (cell.right - cell.left),
        cell.top + (maxY - point.y) / (maxY - minY) * (cell.bottom - cell.top),
      ),
  ];
}

/// Returns the index of the local face [normals] pointing most upward (+y)
/// after [rotation], matching how flutter_scene renders the body pose.
///
/// Uses the rotation matrix rather than `Quaternion.rotate`, which applies
/// the inverse rotation and mutates its argument in place.
int diceTopFaceIndex(List<vm.Vector3> normals, vm.Quaternion rotation) {
  if (normals.isEmpty) {
    throw ArgumentError.value(normals, 'normals', 'Must not be empty.');
  }
  final matrix = rotation.asRotationMatrix();
  var bestIndex = 0;
  var bestY = -double.infinity;
  for (var i = 0; i < normals.length; i++) {
    final n = normals[i];
    final y =
        matrix.entry(1, 0) * n.x +
        matrix.entry(1, 1) * n.y +
        matrix.entry(1, 2) * n.z;
    if (y > bestY) {
      bestY = y;
      bestIndex = i;
    }
  }
  return bestIndex;
}

/// Computes a unit normal for a polygon face, oriented away from the origin.
vm.Vector3 diceOutwardFaceNormal(List<vm.Vector3> points) {
  if (points.length < 3) {
    throw ArgumentError.value(points.length, 'points.length', 'Must be >= 3.');
  }
  final normal = (points[1] - points[0]).cross(points[2] - points[0]);
  if (normal.length2 == 0) {
    throw ArgumentError('Face points must not be collinear.');
  }
  normal.normalize();

  final center = vm.Vector3.zero();
  for (final point in points) {
    center.add(point);
  }
  center.scale(1 / points.length);
  if (normal.dot(center) < 0) normal.negate();
  return normal;
}

/// Maps a supported 1-based die value to its printed decimal digits.
List<int> diceDigitsForValue(int value) {
  if (value < 1 || value > 20) {
    throw RangeError.range(value, 1, 20, 'value');
  }
  return value
      .toString()
      .codeUnits
      .map((digit) => digit - 0x30)
      .toList(growable: false);
}

/// Rotation that carries face [from] onto face [to], vertex 0 onto vertex 0.
///
/// Regular dice are flag-transitive, so this is a symmetry of the solid:
/// rotating only the rendered mesh by it keeps the collision shape and the
/// simulated trajectory intact while the label of [from] takes the place
/// where [to] lands. That is how a pre-simulated roll shows a forced value.
vm.Quaternion diceFaceAlignment(
  List<vm.Vector3> from,
  vm.Vector3 fromNormal,
  List<vm.Vector3> to,
  vm.Vector3 toNormal,
) {
  final source = _faceFrame(from, fromNormal);
  final target = _faceFrame(to, toNormal);
  return vm.Quaternion.fromRotation(target * source.transposed());
}

vm.Matrix3 _faceFrame(List<vm.Vector3> points, vm.Vector3 normal) {
  final n = normal.normalized();
  final center = vm.Vector3.zero();
  for (final point in points) {
    center.add(point);
  }
  center.scale(1 / points.length);
  final u = points.first - center;
  u
    ..sub(n * u.dot(n))
    ..normalize();
  return vm.Matrix3.columns(n, u, n.cross(u));
}
