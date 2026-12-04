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

/// Returns the seven-segment strokes used to draw [digit].
///
/// Segment indices are top, upper-right, lower-right, bottom, lower-left,
/// upper-left, and middle.
Set<int> diceSegmentsForDigit(int digit) {
  const masks = <int>[
    0x3F, // 0
    0x06, // 1
    0x5B, // 2
    0x4F, // 3
    0x66, // 4
    0x6D, // 5
    0x7D, // 6
    0x07, // 7
    0x7F, // 8
    0x6F, // 9
  ];
  if (digit < 0 || digit >= masks.length) {
    throw RangeError.range(digit, 0, masks.length - 1, 'digit');
  }
  final mask = masks[digit];
  return {
    for (var segment = 0; segment < 7; segment++)
      if (mask & (1 << segment) != 0) segment,
  };
}
