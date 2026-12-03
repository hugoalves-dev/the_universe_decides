import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' hide BoxShape;
import 'package:dice_scene_poc/dice_geometry.dart';
import 'package:flutter_scene/physics.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_scene_rapier/flutter_scene_rapier.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() => runApp(const DiceScenePocApp());

class DiceScenePocApp extends StatelessWidget {
  const DiceScenePocApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Dice Scene PoC',
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF9A6CFF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF100B1D),
      useMaterial3: true,
    ),
    home: DiceScenePage(),
  );
}

enum DieKind {
  d6(6),
  d20(20);

  const DieKind(this.sides);

  final int sides;
}

class DiceScenePage extends StatefulWidget {
  const DiceScenePage({super.key});
  @override
  State<DiceScenePage> createState() => _DiceScenePageState();
}

class _DiceScenePageState extends State<DiceScenePage> {
  final _random = Random.secure();
  final _scene = Scene();
  final _dice = <_Die>[];
  Timer? _rollDeadline;
  PhysicsWorld? _world;
  DieKind _kind = DieKind.d6;
  int _count = 6;
  bool _ready = false;
  bool _rolling = false;
  int _settledFrames = 0;
  int _fpsFrames = 0;
  double _fps = 0;
  Duration _lastFpsElapsed = Duration.zero;
  List<int> _results = const [];

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    await Future.wait([
      Scene.initializeStaticResources(),
      RapierWorld.ensureInitialized(),
    ]);
    if (!mounted) return;
    _world = PhysicsWorld(RapierWorld(gravity: vm.Vector3(0, -9.81, 0)));
    _scene.root.addComponent(_world!);
    _addTable();
    setState(() => _ready = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _spawnDice(throwDice: false);
    setState(() {});
  }

  void _addTable() {
    final table =
        Node(
            name: 'table',
            localTransform: vm.Matrix4.translation(vm.Vector3(0, -0.12, 0)),
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(12, 0.2, 9)),
              UnlitMaterial()
                ..baseColorFactor = vm.Vector4(0.1, 0.07, 0.16, 1)
                ..vertexColorWeight = 0,
            ),
          )
          ..addComponent(RigidBody(type: BodyType.fixed))
          ..addComponent(
            Collider(
              shape: BoxShape(halfExtents: vm.Vector3(6, 0.1, 4.5)),
              material: const PhysicsMaterial(friction: 0.55, restitution: 0.2),
            ),
          );
    _scene.add(table);
  }

  void _spawnDice({required bool throwDice}) {
    for (final die in _dice) {
      _scene.remove(die.node);
    }
    _dice.clear();
    final columns = min(_count, 5);
    final rows = (_count / columns).ceil();
    final faces = _kind == DieKind.d6 ? _cubeFaces() : _icosahedronFaces();
    final mesh = _dieMesh(faces);
    final radius = _kind == DieKind.d6 ? 0.5 : 0.62;
    final hullPoints = _kind == DieKind.d6
        ? null
        : ConvexHullShape(points: _pack(_icoVertices()));

    for (var i = 0; i < _count; i++) {
      final x = (i % columns - (columns - 1) / 2) * 1.55;
      final z = (i ~/ columns - (rows - 1) / 2) * 1.5;
      final body = RigidBody(
        type: BodyType.dynamic_,
        mass: 1,
        linearVelocity: throwDice
            ? vm.Vector3(
                (_random.nextDouble() - 0.5) * 2.4,
                0.7 + _random.nextDouble() * 0.8,
                (_random.nextDouble() - 0.5) * 2.4,
              )
            : vm.Vector3.zero(),
        angularVelocity: throwDice
            ? vm.Vector3(
                (_random.nextDouble() - 0.5) * 12,
                (_random.nextDouble() - 0.5) * 12,
                (_random.nextDouble() - 0.5) * 12,
              )
            : vm.Vector3.zero(),
        linearDamping: 0.16,
        angularDamping: 0.2,
        ccdEnabled: true,
      );
      final shape = _kind == DieKind.d6
          ? BoxShape(halfExtents: vm.Vector3.all(radius))
          : hullPoints!;
      final node =
          Node(
              name: '${_kind.name}-$i',
              localTransform: vm.Matrix4.translation(
                vm.Vector3(x, radius + 0.08 + rows * 0.04, z),
              ),
              mesh: mesh,
            )
            ..addComponent(body)
            ..addComponent(
              Collider(
                shape: shape,
                material: const PhysicsMaterial(
                  friction: 0.55,
                  restitution: 0.08,
                  density: 1,
                ),
              ),
            );
      _scene.add(node);
      _dice.add(_Die(node, body, faces));
    }
  }

  void _roll() {
    if (!_ready) return;
    _rollDeadline?.cancel();
    setState(() {
      _results = const [];
      _rolling = true;
      _settledFrames = 0;
      _spawnDice(throwDice: true);
    });
    _rollDeadline = Timer(const Duration(seconds: 6), _finishRoll);
  }

  void _onTick(Duration elapsed, double deltaSeconds) {
    _fpsFrames++;
    if (elapsed - _lastFpsElapsed >= const Duration(milliseconds: 500)) {
      final seconds = (elapsed - _lastFpsElapsed).inMicroseconds / 1e6;
      if (mounted) setState(() => _fps = _fpsFrames / seconds);
      _fpsFrames = 0;
      _lastFpsElapsed = elapsed;
    }
    if (!_rolling || _dice.isEmpty) return;
    final settled = _dice.every(
      (die) =>
          die.body.isSleeping ||
          (die.body.linearVelocity.length2 < 0.04 &&
              die.body.angularVelocity.length2 < 0.3),
    );
    _settledFrames = settled ? _settledFrames + 1 : 0;
    if (_settledFrames < 24) return;
    _finishRoll();
  }

  void _finishRoll() {
    if (!_rolling || _dice.isEmpty) return;
    _rollDeadline?.cancel();
    _rollDeadline = null;
    setState(() {
      _results = _dice.map(_topFace).toList(growable: false);
      _rolling = false;
    });
  }

  int _topFace(_Die die) {
    final rotation = die.body.readSimulationPose().$2;
    var selected = die.faces.first;
    var best = -double.infinity;
    for (final face in die.faces) {
      final dot = rotation.rotate(face.normal).y;
      if (dot > best) {
        best = dot;
        selected = face;
      }
    }
    return selected.value;
  }

  @override
  void dispose() {
    _rollDeadline?.cancel();
    _world?.simulation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100B1D),
      appBar: AppBar(
        title: const Text('Flutter Scene + Rapier'),
        backgroundColor: const Color(0xFF181128),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Native 3D rendering and rigid-body physics'),
                  const SizedBox(height: 12),
                  SegmentedButton<DieKind>(
                    segments: const [
                      ButtonSegment(value: DieKind.d6, label: Text('d6')),
                      ButtonSegment(value: DieKind.d20, label: Text('d20')),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _kind = selection.first;
                        _rolling = false;
                        _results = const [];
                        if (_ready) _spawnDice(throwDice: false);
                      });
                    },
                  ),
                  Row(
                    children: [
                      const Text('Dice'),
                      Expanded(
                        child: Slider(
                          value: _count.toDouble(),
                          min: 1,
                          max: 20,
                          divisions: 19,
                          label: _count.toString(),
                          onChanged: (value) {
                            setState(() {
                              _count = value.round();
                              _rolling = false;
                              _results = const [];
                              if (_ready) _spawnDice(throwDice: false);
                            });
                          },
                        ),
                      ),
                      SizedBox(width: 28, child: Text(_count.toString())),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _ready
                  ? SceneView(
                      _scene,
                      camera: PerspectiveCamera(
                        position: vm.Vector3(0, 8, 11),
                        target: vm.Vector3.zero(),
                      ),
                      onTick: _onTick,
                      warmUp: true,
                    )
                  : const Center(child: CircularProgressIndicator()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _ready ? _roll : null,
                      icon: const Icon(Icons.casino_outlined),
                      label: const Text('Roll dice'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'FPS ${_fps.toStringAsFixed(0)}'
                    '  •  bodies ${_dice.length}'
                    '  •  ${_world?.simulation.backendName ?? 'loading'}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  if (_results.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Top faces: ${_results.join(' · ')}'
                        '  •  total ${_results.fold<int>(0, (a, b) => a + b)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFD66E),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Prototype only · local secure random · not RANDOM.ORG',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Mesh _dieMesh(List<_Face> faces) {
    final faceBuilder = GeometryBuilder(deduplicate: false);
    for (var index = 0; index < faces.length; index++) {
      final face = faces[index];
      final color = _colors[index % _colors.length];
      final first = _vertex(faceBuilder, face.points[0], face.normal, color);
      for (var i = 1; i < face.points.length - 1; i++) {
        final second = _vertex(faceBuilder, face.points[i], face.normal, color);
        final third = _vertex(
          faceBuilder,
          face.points[i + 1],
          face.normal,
          color,
        );
        faceBuilder.addTriangle(first, second, third);
      }
    }
    return Mesh(
      faceBuilder.build(),
      PhysicallyBasedMaterial()..vertexColorWeight = 1,
    );
  }

  int _vertex(
    GeometryBuilder builder,
    vm.Vector3 point,
    vm.Vector3 normal,
    vm.Vector4 color,
  ) {
    builder
      ..normal(normal)
      ..color(color);
    return builder.addVertex(point);
  }

  List<_Face> _cubeFaces() {
    const n = -0.5;
    const p = 0.5;
    final points = <List<vm.Vector3>>[
      [
        vm.Vector3(n, p, n),
        vm.Vector3(n, p, p),
        vm.Vector3(p, p, p),
        vm.Vector3(p, p, n),
      ],
      [
        vm.Vector3(n, n, p),
        vm.Vector3(n, n, n),
        vm.Vector3(p, n, n),
        vm.Vector3(p, n, p),
      ],
      [
        vm.Vector3(p, n, p),
        vm.Vector3(p, n, n),
        vm.Vector3(p, p, n),
        vm.Vector3(p, p, p),
      ],
      [
        vm.Vector3(n, n, n),
        vm.Vector3(n, n, p),
        vm.Vector3(n, p, p),
        vm.Vector3(n, p, n),
      ],
      [
        vm.Vector3(n, n, p),
        vm.Vector3(p, n, p),
        vm.Vector3(p, p, p),
        vm.Vector3(n, p, p),
      ],
      [
        vm.Vector3(p, n, n),
        vm.Vector3(n, n, n),
        vm.Vector3(n, p, n),
        vm.Vector3(p, p, n),
      ],
    ];
    const values = [1, 6, 3, 4, 2, 5];
    return [
      for (var i = 0; i < points.length; i++)
        _Face(values[i], points[i], _normal(points[i])),
    ];
  }

  List<vm.Vector3> _icoVertices() {
    final phi = (1 + sqrt(5)) / 2;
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
    ].map((point) => _unit(point)..scale(0.62)).toList();
  }

  List<_Face> _icosahedronFaces() {
    final points = _icoVertices();
    final faces = <_Face>[];
    for (final indices in d20FaceIndices) {
      var face = indices.map((index) => points[index]).toList();
      var outward = _unit(_cross(face[1] - face[0], face[2] - face[0]));
      if (outward.dot(face[0]) < 0) {
        face = [face[0], face[2], face[1]];
        outward = -outward;
      }
      faces.add(_Face(faces.length + 1, face, outward));
    }
    return faces;
  }

  Float32List _pack(List<vm.Vector3> points) {
    final data = Float32List(points.length * 3);
    for (var i = 0; i < points.length; i++) {
      data[i * 3] = points[i].x;
      data[i * 3 + 1] = points[i].y;
      data[i * 3 + 2] = points[i].z;
    }
    return data;
  }

  vm.Vector3 _normal(List<vm.Vector3> points) {
    var normal = _unit(_cross(points[1] - points[0], points[2] - points[0]));
    if (normal.dot(_average(points)) < 0) normal = -normal;
    return normal;
  }

  vm.Vector3 _average(List<vm.Vector3> points) {
    final sum = vm.Vector3.zero();
    for (final point in points) {
      sum.add(point);
    }
    return sum / points.length.toDouble();
  }

  vm.Vector3 _cross(vm.Vector3 a, vm.Vector3 b) => vm.Vector3.copy(a)..cross(b);

  vm.Vector3 _unit(vm.Vector3 value) => value / value.length;
}

class _Die {
  const _Die(this.node, this.body, this.faces);
  final Node node;
  final RigidBody body;
  final List<_Face> faces;
}

class _Face {
  const _Face(this.value, this.points, this.normal);
  final int value;
  final List<vm.Vector3> points;
  final vm.Vector3 normal;
}

final _colors = [
  vm.Vector4(0.37, 0.18, 0.83, 1),
  vm.Vector4(0.50, 0.24, 0.94, 1),
  vm.Vector4(0.29, 0.12, 0.68, 1),
  vm.Vector4(0.43, 0.21, 0.86, 1),
  vm.Vector4(0.34, 0.16, 0.76, 1),
  vm.Vector4(0.55, 0.28, 0.95, 1),
];
