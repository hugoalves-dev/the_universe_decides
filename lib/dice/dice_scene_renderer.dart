import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:polyhedral_dice/polyhedral_dice.dart';

import 'dice_roll_request.dart';
import 'dice_renderer.dart';

/// The dice renderer: 3D dice from `polyhedral_dice`.
///
/// Physics runs off the UI thread (a background isolate on Android and iOS,
/// short slices between frames on the web), so large or mixed rolls do not
/// stall the UI. Each die lands on the value fetched for it.
Widget buildDiceRenderer(DiceRendererController controller) {
  return _SceneDiceRenderer(controller: controller);
}

/// How the dice enter the arena: tossed in from the left edge, as if by hand.
const diceThrow = DiceThrow.left;

class _SceneDiceRenderer extends StatefulWidget {
  const _SceneDiceRenderer({required this.controller});

  final DiceRendererController controller;

  @override
  State<_SceneDiceRenderer> createState() => _SceneDiceRendererState();
}

class _SceneDiceRendererState extends State<_SceneDiceRenderer>
    implements DiceRendererHost {
  final _dice = DiceController(launch: diceThrow);
  String? _requestId;

  @override
  void initState() {
    super.initState();
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(_SceneDiceRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _attach(widget.controller);
  }

  void _attach(DiceRendererController controller) {
    controller.attachHost(this);
    unawaited(controller.handleBridgeMessage('{"type":"ready"}'));
  }

  @override
  void dispose() {
    _dice.dispose();
    super.dispose();
  }

  @override
  Future<void> roll(DiceRollRequest request) async {
    final requestId = _requestId = request.requestId;
    final sample = request.animationSample;
    unawaited(
      _dice
          .rollPool([
            for (final sides in sample.sides) DieType.fromSides(sides),
          ], results: sample.results)
          .then(
            (result) => _report({
              'event': 'rollCompleted',
              'requestId': requestId,
              'results': result.results,
            }),
            onError: (Object _) =>
                _report({'type': 'error', 'requestId': requestId}),
          ),
    );
  }

  @override
  Future<void> finish(String requestId) async {
    if (requestId == _requestId) _dice.skipAnimation();
  }

  // The scene's ticker already stops while the app is in the background.
  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> reset() async {
    _requestId = null;
    _dice.skipAnimation();
    if (mounted) {
      await widget.controller.handleBridgeMessage('{"type":"ready"}');
    }
  }

  Future<void> _report(Map<String, Object> message) {
    if (!mounted) return Future.value();
    return widget.controller.handleBridgeMessage(jsonEncode(message));
  }

  @override
  // No visible table: like the old renderer, the dice land on the app's own
  // background and only their shadows show the floor.
  Widget build(BuildContext context) =>
      DiceView(controller: _dice, tableColor: null);
}
