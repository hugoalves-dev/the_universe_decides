import 'dart:convert';

import 'package:flutter/material.dart';

import 'dice_bridge_message.dart';
import 'dice_renderer_native.dart'
    if (dart.library.js_interop) 'dice_renderer_web.dart';
import 'dice_roll_request.dart';

typedef DiceRollCompleted = void Function(DiceBridgeMessage message);

/// A dice renderer [DiceWebViewController] can drive.
///
/// A host announces itself with a `{"type":"ready"}` bridge message and
/// reports each finished roll through
/// [DiceWebViewController.handleBridgeMessage], whatever draws the dice.
abstract interface class DiceRendererHost {
  Future<void> roll(DiceRollRequest request);

  /// Jumps the roll [requestId] to its final frame.
  Future<void> finish(String requestId);

  Future<void> pause();

  Future<void> resume();

  /// Restarts a renderer that stopped answering.
  Future<void> reset();
}

/// Drives the dice renderer: the native 3D scene on Android and iOS, and the
/// bundled HTML renderer in the browser.
class DiceWebViewController {
  DiceWebViewController({this.onRollCompleted});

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

  /// Attaches the HTML renderer, which speaks `window.DiceBridge`.
  void attachJavaScriptRunner(
    Future<void> Function(String script) runner, {
    Future<void> Function()? resetRenderer,
  }) {
    attachHost(_JavaScriptDiceHost(runner, resetRenderer));
  }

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

class _JavaScriptDiceHost implements DiceRendererHost {
  _JavaScriptDiceHost(this._run, this._reset);

  final Future<void> Function(String script) _run;
  final Future<void> Function()? _reset;

  @override
  Future<void> roll(DiceRollRequest request) =>
      _run('window.DiceBridge.roll(${jsonEncode(request.toJson())});');

  @override
  Future<void> finish(String requestId) =>
      _run('window.DiceBridge.finish(${jsonEncode(requestId)});');

  @override
  Future<void> pause() => _run('window.DiceBridge.pause();');

  @override
  Future<void> resume() => _run('window.DiceBridge.resume();');

  @override
  Future<void> reset() async => _reset?.call();
}

/// Hosts the dice renderer and wires it to [DiceWebViewController].
///
/// Android and iOS draw the dice natively with `polyhedral_dice`; the browser
/// renders `assets/dice/index.html` inside a same-origin iframe. Both report
/// through the same bridge messages, so the roll rules stay in Dart.
class DiceWebView extends StatelessWidget {
  const DiceWebView({super.key, required this.controller});

  final DiceWebViewController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(child: buildDiceRenderer(controller));
  }
}
