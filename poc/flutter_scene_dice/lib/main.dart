import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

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

/// How the faces shown after a roll are chosen.
enum ForceMode {
  /// Whatever the physics lands on.
  natural('Natural'),

  /// A predetermined random value per die, like a RANDOM.ORG response.
  random('Random'),

  /// The same predetermined value on every die.
  fixed('Fixed');

  const ForceMode(this.label);

  final String label;
}

class DiceScenePage extends StatefulWidget {
  const DiceScenePage({super.key});
  @override
  State<DiceScenePage> createState() => _DiceScenePageState();
}

class _DiceScenePageState extends State<DiceScenePage> {
  static const _maxDice = 200;
  static const _settleSteps = 24;
  static const _maxPresimSteps = 1200;

  final _random = Random.secure();
  final _scene = Scene();
  final _dice = <_Die>[];
  final _diceAtlases = <DieKind, Texture2D>{};
  final _rollWatch = Stopwatch();
  Scene? _presimScene;
  Timer? _rollDeadline;
  PhysicsWorld? _world;
  DieKind _kind = DieKind.d6;
  int _count = 6;
  ForceMode _forceMode = ForceMode.natural;
  int _fixedValue = 6;
  bool _ready = false;
  bool _rolling = false;
  int _settledFrames = 0;
  int _fpsFrames = 0;
  double _fps = 0;
  Duration _lastFpsElapsed = Duration.zero;
  List<int> _results = const [];
  List<int> _targets = const [];
  double? _presimMs;
  int _presimSteps = 0;
  double? _rollMs;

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
    for (final kind in DieKind.values) {
      _diceAtlases[kind] = await _createDiceAtlas(kind);
    }
    if (!mounted) return;
    setState(() => _ready = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(_resetDice);
  }

  List<_Face> get _faces =>
      _kind == DieKind.d6 ? _cubeFaces() : _icosahedronFaces();

  double get _radius => _kind == DieKind.d6 ? 0.5 : 0.62;

  /// Lays the dice out in stacked layers so large counts stay on the table.
  List<_Launch> _launches({required bool throwDice}) {
    final columns = min(_count, 7);
    final rows = min((_count / columns).ceil(), 5);
    final perLayer = columns * rows;
    double centered(double scale) => (_random.nextDouble() - 0.5) * scale;
    return [
      for (var i = 0; i < _count; i++)
        _Launch(
          vm.Vector3(
            (i % perLayer % columns - (columns - 1) / 2) * 1.55,
            _radius + 0.08 + rows * 0.04 + i ~/ perLayer * 1.4,
            (i % perLayer ~/ columns - (rows - 1) / 2) * 1.5,
          ),
          throwDice
              ? vm.Vector3(
                  centered(2.4),
                  0.7 + _random.nextDouble() * 0.8,
                  centered(2.4),
                )
              : vm.Vector3.zero(),
          throwDice
              ? vm.Vector3(centered(12), centered(12), centered(12))
              : vm.Vector3.zero(),
        ),
    ];
  }

  void _resetDice() {
    _results = const [];
    _targets = const [];
    _rolling = false;
    _presimMs = null;
    _rollMs = null;
    if (!_ready) return;
    final faces = _faces;
    _showWorld(
      _buildWorld(
        _scene,
        _world,
        _launches(throwDice: false),
        faces,
        mesh: _dieMesh(faces, _kind, _diceAtlases[_kind]!),
      ),
    );
  }

  /// Replaces the physics world under [scene] with a fresh one.
  ///
  /// The live roll and the headless pre-simulation both go through here, in
  /// the same order, so Rapier sees an identical history and lands the same
  /// faces. [alignments] rotate only the rendered mesh of each die.
  void _showWorld(({PhysicsWorld world, List<_Die> dice}) built) {
    _world = built.world;
    _dice
      ..clear()
      ..addAll(built.dice);
  }

  ({PhysicsWorld world, List<_Die> dice}) _buildWorld(
    Scene scene,
    PhysicsWorld? previous,
    List<_Launch> launches,
    List<_Face> faces, {
    Mesh? mesh,
    List<vm.Quaternion>? alignments,
  }) {
    _disposeWorld(scene, previous);
    final dice = <_Die>[];
    final world = PhysicsWorld(RapierWorld(gravity: vm.Vector3(0, -9.81, 0)));
    scene.root.addComponent(world);
    _addTable(scene, visible: mesh != null);
    final hull = _kind == DieKind.d6
        ? null
        : ConvexHullShape(points: _pack(_icoVertices()));
    for (var i = 0; i < launches.length; i++) {
      final launch = launches[i];
      final alignment = alignments?[i] ?? vm.Quaternion.identity();
      final body = RigidBody(
        type: BodyType.dynamic_,
        mass: 1,
        linearVelocity: launch.linearVelocity,
        angularVelocity: launch.angularVelocity,
        linearDamping: 0.16,
        angularDamping: 0.2,
        ccdEnabled: true,
      );
      final node =
          Node(
              name: '${_kind.name}-$i',
              localTransform: vm.Matrix4.translation(launch.position),
            )
            ..addComponent(body)
            ..addComponent(
              Collider(
                shape: hull ?? BoxShape(halfExtents: vm.Vector3.all(_radius)),
                material: const PhysicsMaterial(
                  friction: 0.55,
                  restitution: 0.08,
                  density: 1,
                ),
              ),
            );
      if (mesh != null) {
        node.add(
          Node(
            mesh: mesh,
            localTransform: vm.Matrix4.compose(
              vm.Vector3.zero(),
              alignment,
              vm.Vector3.all(1),
            ),
          ),
        );
      }
      scene.add(node);
      dice.add(_Die(node, body, faces, alignment));
    }
    return (world: world, dice: dice);
  }

  void _disposeWorld(Scene scene, PhysicsWorld? world) {
    scene.removeAll();
    if (world != null) scene.root.removeComponent(world);
  }

  void _addTable(Scene scene, {required bool visible}) {
    final table =
        Node(
            name: 'table',
            localTransform: vm.Matrix4.translation(vm.Vector3(0, -0.12, 0)),
            mesh: visible
                ? Mesh(
                    CuboidGeometry(vm.Vector3(12, 0.2, 9)),
                    UnlitMaterial()
                      ..baseColorFactor = vm.Vector4(0.1, 0.07, 0.16, 1)
                      ..vertexColorWeight = 0,
                  )
                : null,
          )
          ..addComponent(RigidBody(type: BodyType.fixed))
          ..addComponent(
            Collider(
              shape: BoxShape(halfExtents: vm.Vector3(6, 0.1, 4.5)),
              material: const PhysicsMaterial(friction: 0.55, restitution: 0.2),
            ),
          );
    scene.add(table);
    // Invisible walls keep large piles of dice on the table.
    for (final (center, half) in [
      (vm.Vector3(6.1, 2, 0), vm.Vector3(0.1, 2.2, 4.6)),
      (vm.Vector3(-6.1, 2, 0), vm.Vector3(0.1, 2.2, 4.6)),
      (vm.Vector3(0, 2, 4.6), vm.Vector3(6.2, 2.2, 0.1)),
      (vm.Vector3(0, 2, -4.6), vm.Vector3(6.2, 2.2, 0.1)),
    ]) {
      scene.add(
        Node(name: 'wall', localTransform: vm.Matrix4.translation(center))
          ..addComponent(RigidBody(type: BodyType.fixed))
          ..addComponent(Collider(shape: BoxShape(halfExtents: half))),
      );
    }
  }

  List<int> _forcedValues() => switch (_forceMode) {
    ForceMode.natural => const [],
    ForceMode.random => [
      for (var i = 0; i < _count; i++) 1 + _random.nextInt(_kind.sides),
    ],
    ForceMode.fixed => List.filled(_count, min(_fixedValue, _kind.sides)),
  };

  /// Runs the roll headlessly to completion and returns the face index each
  /// die lands on, the way the WebView's `emulate_throw` does with cannon.js.
  List<int> _presimulate(List<_Launch> launches, List<_Face> faces) {
    final scene = _presimScene ??= Scene();
    final (:world, :dice) = _buildWorld(scene, null, launches, faces);
    final bodies = [for (final die in dice) die.body];
    var settled = 0;
    _presimSteps = 0;
    while (_presimSteps < _maxPresimSteps && settled < _settleSteps) {
      world.simulation.step(world.fixedTimestep);
      _presimSteps++;
      settled = bodies.every(_isSettled) ? settled + 1 : 0;
    }
    final normals = [for (final face in faces) face.normal];
    final landed = [
      for (final body in bodies)
        diceTopFaceIndex(normals, body.readSimulationPose().$2),
    ];
    _disposeWorld(scene, world);
    return landed;
  }

  static bool _isSettled(RigidBody body) =>
      body.isSleeping ||
      (body.linearVelocity.length2 < 0.04 &&
          body.angularVelocity.length2 < 0.3);

  void _roll() {
    if (!_ready) return;
    _rollDeadline?.cancel();
    final faces = _faces;
    final launches = _launches(throwDice: true);
    final targets = _forcedValues();
    List<vm.Quaternion>? alignments;
    final watch = Stopwatch()..start();
    if (targets.isNotEmpty) {
      final landed = _presimulate(launches, faces);
      alignments = [
        for (var i = 0; i < launches.length; i++)
          () {
            final wanted = faces.indexWhere((f) => f.value == targets[i]);
            final top = faces[landed[i]];
            return diceFaceAlignment(
              faces[wanted].points,
              faces[wanted].normal,
              top.points,
              top.normal,
            );
          }(),
      ];
    }
    final presimMs = targets.isEmpty ? null : watch.elapsedMicroseconds / 1e3;
    setState(() {
      _results = const [];
      _targets = targets;
      _presimMs = presimMs;
      _rollMs = null;
      _rolling = true;
      _settledFrames = 0;
      _showWorld(
        _buildWorld(
          _scene,
          _world,
          launches,
          faces,
          mesh: _dieMesh(faces, _kind, _diceAtlases[_kind]!),
          alignments: alignments,
        ),
      );
    });
    if (targets.isNotEmpty) {
      // End on the very step the pre-simulation read, even when a big pile
      // never settled: freezing then keeps every landed face as predicted.
      _scene.add(
        Node(name: 'step-gate')
          ..addComponent(_StepGate(_presimSteps, _freezeAndFinish)),
      );
    }
    _rollWatch
      ..reset()
      ..start();
    final simulatedSeconds = targets.isEmpty ? 0 : _presimSteps / 60;
    _rollDeadline = Timer(
      Duration(milliseconds: (max(6, simulatedSeconds * 3) * 1000).round()),
      _finishRoll,
    );
  }

  void _freezeAndFinish() {
    for (final die in _dice) {
      die.body.type = BodyType.fixed;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _finishRoll());
  }

  void _onTick(Duration elapsed, double deltaSeconds) {
    _fpsFrames++;
    if (elapsed - _lastFpsElapsed >= const Duration(milliseconds: 500)) {
      final seconds = (elapsed - _lastFpsElapsed).inMicroseconds / 1e6;
      if (mounted) setState(() => _fps = _fpsFrames / seconds);
      _fpsFrames = 0;
      _lastFpsElapsed = elapsed;
    }
    if (!_rolling || _dice.isEmpty || _targets.isNotEmpty) return;
    final settled = _dice.every((die) => _isSettled(die.body));
    _settledFrames = settled ? _settledFrames + 1 : 0;
    if (_settledFrames < _settleSteps) return;
    _finishRoll();
  }

  void _finishRoll() {
    if (!_rolling || _dice.isEmpty) return;
    _rollDeadline?.cancel();
    _rollDeadline = null;
    _rollWatch.stop();
    setState(() {
      _results = _dice.map(_topFace).toList(growable: false);
      _rollMs = _rollWatch.elapsedMicroseconds / 1e3;
      _rolling = false;
    });
  }

  /// The value shown on top: the body's pose composed with the mesh's
  /// relabeling rotation.
  int _topFace(_Die die) {
    final rotation = die.body.readSimulationPose().$2 * die.alignment;
    final index = diceTopFaceIndex([
      for (final face in die.faces) face.normal,
    ], rotation);
    return die.faces[index].value;
  }

  @override
  void dispose() {
    _rollDeadline?.cancel();
    _world?.simulation.dispose();
    super.dispose();
  }

  void _updateSettings(VoidCallback change) {
    setState(() {
      change();
      _resetDice();
    });
  }

  Future<void> _openForceMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback change) {
            _updateSettings(change);
            setSheetState(() {});
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Forced results',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Forcing pre-simulates the whole roll headlessly, then '
                    'relabels each die so the landed face shows the target.',
                    style: TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<ForceMode>(
                    segments: [
                      for (final mode in ForceMode.values)
                        ButtonSegment(value: mode, label: Text(mode.label)),
                    ],
                    selected: {_forceMode},
                    onSelectionChanged: (selection) =>
                        update(() => _forceMode = selection.first),
                  ),
                  if (_forceMode == ForceMode.fixed)
                    _LabeledSlider(
                      label: 'Value',
                      value: min(_fixedValue, _kind.sides),
                      max: _kind.sides,
                      onChanged: (value) => update(() => _fixedValue = value),
                    ),
                  _LabeledSlider(
                    label: 'Dice',
                    value: _count,
                    max: _maxDice,
                    onChanged: (value) => update(() => _count = value),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final preset in const [10, 20, 50, 100, 200])
                        ActionChip(
                          label: Text('$preset'),
                          onPressed: () => update(() => _count = preset),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String get _rollSummary {
    final parts = <String>[
      if (_presimMs case final ms?)
        'pre-sim ${ms.toStringAsFixed(0)} ms / $_presimSteps steps',
      if (_rollMs case final ms?) 'roll ${(ms / 1000).toStringAsFixed(1)} s',
      if (_targets.isNotEmpty && _results.isNotEmpty)
        'forced ${_matchedCount()}/${_targets.length}',
    ];
    return parts.join('  •  ');
  }

  int _matchedCount() {
    var matched = 0;
    for (var i = 0; i < _results.length && i < _targets.length; i++) {
      if (_results[i] == _targets[i]) matched++;
    }
    return matched;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100B1D),
      appBar: AppBar(
        title: const Text('Flutter Scene + Rapier'),
        backgroundColor: const Color(0xFF181128),
        actions: [
          IconButton(
            tooltip: 'Forced results',
            onPressed: _ready ? _openForceMenu : null,
            icon: Badge(
              isLabelVisible: _forceMode != ForceMode.natural,
              smallSize: 8,
              child: const Icon(Icons.tune),
            ),
          ),
        ],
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
                    onSelectionChanged: (selection) =>
                        _updateSettings(() => _kind = selection.first),
                  ),
                  _LabeledSlider(
                    label: 'Dice',
                    value: _count,
                    max: _maxDice,
                    onChanged: (value) => _updateSettings(() => _count = value),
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
                  if (_rollSummary.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _rollSummary,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  if (_results.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Top faces: ${_results.join(' · ')}'
                        '  •  total ${_results.fold<int>(0, (a, b) => a + b)}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFD66E),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Prototype only · local secure random · not RANDOM.ORG'
                      ' · mode ${_forceMode.label}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white54,
                      ),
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

  Mesh _dieMesh(List<_Face> faces, DieKind kind, Texture2D texture) {
    final faceBuilder = GeometryBuilder(deduplicate: false);
    final columns = kind == DieKind.d6 ? 3 : 5;
    final rows = kind == DieKind.d6 ? 2 : 4;
    for (final face in faces) {
      final cell = diceAtlasCellForValue(
        face.value,
        columns: columns,
        rows: rows,
      );
      final uvs = diceFaceAtlasUvs(face.points, face.normal, cell);
      final first = _vertex(faceBuilder, face.points[0], face.normal, uvs[0]);
      for (var i = 1; i < face.points.length - 1; i++) {
        final second = _vertex(
          faceBuilder,
          face.points[i],
          face.normal,
          uvs[i],
        );
        final third = _vertex(
          faceBuilder,
          face.points[i + 1],
          face.normal,
          uvs[i + 1],
        );
        faceBuilder.addTriangle(first, second, third);
      }
    }
    return Mesh(
      faceBuilder.build(),
      PhysicallyBasedMaterial()
        ..baseColorTexture = texture
        ..baseColorFactor = vm.Vector4.all(1)
        ..vertexColorWeight = 0
        ..metallicFactor = 0.08
        ..roughnessFactor = 0.38
        ..specular = 0.72
        ..specularColor = vm.Vector4(0.62, 0.53, 0.8, 1),
    );
  }

  int _vertex(
    GeometryBuilder builder,
    vm.Vector3 point,
    vm.Vector3 normal,
    vm.Vector2 uv,
  ) {
    builder
      ..normal(normal)
      ..texCoord(uv);
    return builder.addVertex(point);
  }

  Future<Texture2D> _createDiceAtlas(DieKind kind) async {
    const cellSize = 256;
    final columns = kind == DieKind.d6 ? 3 : 5;
    final rows = kind == DieKind.d6 ? 2 : 4;
    final width = columns * cellSize;
    final height = rows * cellSize;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    for (var value = 1; value <= kind.sides; value++) {
      final cell = diceAtlasCellForValue(value, columns: columns, rows: rows);
      final rect = ui.Rect.fromLTWH(
        cell.column * cellSize.toDouble(),
        cell.row * cellSize.toDouble(),
        cellSize.toDouble(),
        cellSize.toDouble(),
      );
      final grain = Random(kind.sides * 101 + value);
      canvas
        ..drawRect(
          rect,
          ui.Paint()
            ..shader = ui.Gradient.linear(
              rect.topLeft,
              rect.bottomRight,
              const [
                ui.Color(0xFF7057A8),
                ui.Color(0xFF4B2F8C),
                ui.Color(0xFF37215F),
              ],
              const [0, 0.52, 1],
            ),
        )
        ..drawRect(
          rect,
          ui.Paint()
            ..shader = ui.Gradient.radial(
              rect.center,
              rect.width * 0.72,
              const [ui.Color(0x003D226E), ui.Color(0x55301A5B)],
            ),
        );

      for (var speck = 0; speck < 48; speck++) {
        final color = grain.nextBool()
            ? const ui.Color(0x1CF5E8FF)
            : const ui.Color(0x1C1D1037);
        canvas.drawCircle(
          ui.Offset(
            rect.left + grain.nextDouble() * rect.width,
            rect.top + grain.nextDouble() * rect.height,
          ),
          0.6 + grain.nextDouble() * 2.1,
          ui.Paint()..color = color,
        );
      }

      canvas
        ..drawRRect(
          ui.RRect.fromRectAndRadius(
            rect.deflate(8),
            const ui.Radius.circular(22),
          ),
          ui.Paint()
            ..color = const ui.Color(0x668C72C5)
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 4,
        )
        ..drawRRect(
          ui.RRect.fromRectAndRadius(
            rect.deflate(15),
            const ui.Radius.circular(18),
          ),
          ui.Paint()
            ..color = const ui.Color(0x44302055)
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 3,
        );

      final fontSize = kind == DieKind.d6 ? 112.0 : 82.0;
      final text = diceDigitsForValue(value).join();
      final label = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Arial',
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: const ui.Color(0xFFFCE38A),
            shadows: const [
              Shadow(
                color: Color(0xCC1C1135),
                blurRadius: 5,
                offset: Offset(3, 4),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: cellSize.toDouble() - 24);
      final labelOffset = ui.Offset(
        rect.left + (rect.width - label.width) / 2,
        rect.top + (rect.height - label.height) / 2,
      );
      label.paint(canvas, labelOffset);
      if (value == 6 || value == 9) {
        final centerX = rect.center.dx;
        final lineY = rect.top + cellSize * 0.73;
        final underline = ui.Paint()
          ..color = const ui.Color(0xFFFCE38A)
          ..strokeWidth = 3;
        canvas
          ..drawLine(
            ui.Offset(centerX - 16, lineY),
            ui.Offset(centerX - 3, lineY),
            underline,
          )
          ..drawLine(
            ui.Offset(centerX + 3, lineY),
            ui.Offset(centerX + 16, lineY),
            underline,
          );
      }
    }

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(width, height);
      try {
        return await Texture2D.fromImage(
          image,
          sampling: const TextureSampling(
            mipmaps: true,
            maxMipmapLevels: 4,
            maxAnisotropy: 2,
          ),
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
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
      final face = indices.map((index) => points[index]).toList();
      final outward = diceOutwardFaceNormal(face);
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
    return diceOutwardFaceNormal(points);
  }

  vm.Vector3 _unit(vm.Vector3 value) => value / value.length;
}

class _Die {
  const _Die(this.node, this.body, this.faces, this.alignment);
  final Node node;
  final RigidBody body;
  final List<_Face> faces;

  /// Mesh-only rotation that relabels the landed face; identity when natural.
  final vm.Quaternion alignment;
}

/// Calls [onLimit] right before the physics step after [limit] steps ran.
class _StepGate extends Component {
  _StepGate(this.limit, this.onLimit);

  final int limit;
  final VoidCallback onLimit;
  int _steps = 0;

  @override
  void fixedUpdate(double fixedDt) {
    if (_steps++ == limit) onLimit();
  }
}

class _Launch {
  const _Launch(this.position, this.linearVelocity, this.angularVelocity);
  final vm.Vector3 position;
  final vm.Vector3 linearVelocity;
  final vm.Vector3 angularVelocity;
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 44, child: Text(label)),
      Expanded(
        child: Slider(
          value: value.toDouble(),
          min: 1,
          max: max.toDouble(),
          divisions: max - 1,
          label: '$value',
          onChanged: (raw) {
            if (raw.round() != value) onChanged(raw.round());
          },
        ),
      ),
      SizedBox(width: 32, child: Text('$value', textAlign: TextAlign.end)),
    ],
  );
}

class _Face {
  const _Face(this.value, this.points, this.normal);
  final int value;
  final List<vm.Vector3> points;
  final vm.Vector3 normal;
}
