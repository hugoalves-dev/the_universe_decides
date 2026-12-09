import 'package:flutter_test/flutter_test.dart';
import 'package:theuniversedecides/dice/dice_roll_request.dart';
import 'package:theuniversedecides/dice/dice_renderer.dart';

void main() {
  test('roll reports failure before the local bridge is ready', () async {
    final controller = DiceRendererController();

    await expectLater(
      controller.roll(
        DiceRollRequest(
          requestId: 'request-42',
          notation: '2d6',
          results: [3, 5],
        ),
      ),
      throwsStateError,
    );

    expect(controller.activeRequestId, isNull);
  });

  test('ignores malformed and stale bridge messages', () async {
    final completedRequestIds = <String>[];
    final controller = DiceRendererController(
      onRollCompleted: (message) => completedRequestIds.add(message.requestId),
    );

    await controller.handleBridgeMessage('{not valid json');
    await controller.handleBridgeMessage(
      '{"event":"rollCompleted","requestId":"stale","results":[3,5]}',
    );

    expect(completedRequestIds, isEmpty);
    expect(controller.activeRequestId, isNull);
  });

  test('keeps the active request when a stale completion arrives', () async {
    final completedRequestIds = <String>[];
    final controller = DiceRendererController(
      onRollCompleted: (message) => completedRequestIds.add(message.requestId),
    )..attachHost(_RecordingHost());

    await controller.handleBridgeMessage('{"type":"ready"}');
    await controller.roll(
      DiceRollRequest(
        requestId: 'request-42',
        notation: '2d6',
        results: [3, 5],
      ),
    );
    await controller.handleBridgeMessage(
      '{"event":"rollCompleted","requestId":"stale","results":[3,5]}',
    );

    expect(completedRequestIds, isEmpty);
    expect(controller.activeRequestId, 'request-42');
  });

  test('asks the renderer to finish only the active request', () async {
    final host = _RecordingHost();
    final controller = DiceRendererController()..attachHost(host);

    await controller.handleBridgeMessage('{"type":"ready"}');
    await controller.roll(
      DiceRollRequest(
        requestId: 'request-42',
        notation: '2d6',
        results: [3, 5],
      ),
    );
    await controller.finishRoll('stale-request');
    await controller.finishRoll('request-42');

    expect(host.calls, ['roll request-42', 'finish request-42']);
  });

  test('recovers a silent renderer and accepts the next request', () async {
    final host = _RecordingHost();
    final controller = DiceRendererController()..attachHost(host);

    await controller.handleBridgeMessage('{"type":"ready"}');
    await controller.roll(
      DiceRollRequest(requestId: 'stuck', notation: '1d20', results: [7]),
    );
    await controller.recoverRenderer();
    expect(controller.activeRequestId, isNull);
    expect(host.calls.last, 'reset');

    await controller.handleBridgeMessage('{"type":"ready"}');
    await controller.roll(
      DiceRollRequest(requestId: 'next', notation: '1d100', results: [100]),
    );
    expect(controller.activeRequestId, 'next');
    expect(host.calls.last, 'roll next');
  });

  test('drives any attached renderer host through the same contract', () async {
    final host = _RecordingHost();
    final controller = DiceRendererController()..attachHost(host);

    await controller.handleBridgeMessage('{"type":"ready"}');
    final request = DiceRollRequest(
      requestId: 'request-7',
      notation: '1d6+1d20',
      results: [4, 19],
    );
    await controller.roll(request);
    await controller.finishRoll('stale');
    await controller.finishRoll('request-7');
    await controller.pause();
    await controller.resume();
    await controller.recoverRenderer();

    expect(host.calls, [
      'roll request-7',
      'finish request-7',
      'pause',
      'resume',
      'reset',
    ]);
    expect(host.rolled.single, same(request));
  });
}

class _RecordingHost implements DiceRendererHost {
  final calls = <String>[];
  final rolled = <DiceRollRequest>[];

  @override
  Future<void> roll(DiceRollRequest request) async {
    rolled.add(request);
    calls.add('roll ${request.requestId}');
  }

  @override
  Future<void> finish(String requestId) async => calls.add('finish $requestId');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> reset() async => calls.add('reset');
}
