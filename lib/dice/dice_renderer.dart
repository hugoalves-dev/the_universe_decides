import 'dart:convert';

import 'package:flutter/material.dart';

import 'dice_bridge_message.dart';
import 'dice_roll_request.dart';
import 'dice_scene_renderer.dart';

typedef DiceRollCompleted = void Function(DiceBridgeMessage message);

/// A dice renderer [DiceRendererController] can drive.
///
/// A host announces itself with a `{"type":"ready"}` bridge message and
/// reports each finished roll through
/// [DiceRendererController.handleBridgeMessage], whatever draws the dice.
abstract interface class DiceRendererHost {
  Future<void> roll(DiceRollRequest request);

  /// Jumps the roll [requestId] to its final frame.
  Future<void> finish(String requestId);

  Future<void> pause();

  Future<void> resume();

  /// Restarts a renderer that stopped answering.
  Future<void> reset();
}

/// Drives the dice renderer and tracks the roll it is animating.
class DiceRendererController {
  DiceRendererController({this.onRollCompleted});

  final DiceRollCompleted? onRollCompleted;
  DiceRendererHost? _host;
  String? _activeRequestId;
  bool _isReady = false;

  String? get activeRequestId => _activeRequestId;
  bool get isReady => _isReady && _host != null;

  Future<void> roll(DiceRollRequest request) async {
    if (!isReady) {
      throw StateError('Dice renderer is not ready');
    }

    _activeRequestId = request.requestId;
    await _host!.roll(request);
  }

  Future<void> pause() async {
    if (isReady) await _host!.pause();
  }

  Future<void> resume() async {
    if (isReady) await _host!.resume();
  }

  Future<void> finishRoll(String requestId) async {
    if (requestId != _activeRequestId || !isReady) {
      return;
    }

    await _host!.finish(requestId);
  }

  Future<void> handleBridgeMessage(String source) async {
    if (_isReadyMessage(source)) {
      _isReady = true;
      return;
    }

    final message = DiceBridgeMessage.parse(source);
    if (message == null || message.requestId != _activeRequestId) {
      return;
    }

    _activeRequestId = null;
    onRollCompleted?.call(message);
  }

  void attachHost(DiceRendererHost host) => _host = host;

  Future<void> recoverRenderer() async {
    _activeRequestId = null;
    _isReady = false;
    await _host?.reset();
  }

  bool _isReadyMessage(String source) {
    try {
      final decoded = jsonDecode(source);
      return decoded is Map<String, dynamic> && decoded['type'] == 'ready';
    } on FormatException {
      return false;
    }
  }
}

/// Hosts the 3D dice and wires them to [DiceRendererController].
///
/// Every platform, the browser included, draws the dice with
/// `polyhedral_dice`: Rapier physics (WebAssembly on the web) rendered by
/// flutter_scene.
class DiceRendererView extends StatelessWidget {
  const DiceRendererView({super.key, required this.controller});

  final DiceRendererController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(child: buildDiceRenderer(controller));
  }
}
