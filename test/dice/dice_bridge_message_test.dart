import 'package:flutter_test/flutter_test.dart';
import 'package:theuniversedecides/dice/dice_bridge_message.dart';

void main() {
  test('parse returns a validated rollCompleted message', () {
    final message = DiceBridgeMessage.parse(
      '{"event":"rollCompleted","requestId":"request-42","results":[3,5]}',
    );

    expect(message, isNotNull);
    expect(message!.event, DiceBridgeEvent.rollCompleted);
    expect(message.requestId, 'request-42');
    expect(message.results, [3, 5]);
    expect(message.rendererTimedOut, isFalse);
    expect(message.rendererUnavailable, isFalse);
  });

  test('keeps a successfully rendered final frame after bridge timeout', () {
    final message = DiceBridgeMessage.parse(
      '{"event":"rollCompleted","requestId":"slow-roll","results":[4,6],"rendererTimedOut":true}',
    );

    expect(message, isNotNull);
    expect(message!.event, DiceBridgeEvent.rollCompleted);
    expect(message.rendererTimedOut, isTrue);
    expect(message.finalFrameRendered, isTrue);
    expect(message.rendererUnavailable, isFalse);
  });

  test('uses static fallback when a forced final frame could not render', () {
    final message = DiceBridgeMessage.parse(
      '{"event":"rollCompleted","requestId":"missing-frame","results":[4,6],"rendererTimedOut":true,"rendererUnavailable":true}',
    );

    expect(message, isNotNull);
    expect(message!.event, DiceBridgeEvent.rendererUnavailable);
    expect(message.rendererTimedOut, isTrue);
    expect(message.finalFrameRendered, isFalse);
    expect(message.rendererUnavailable, isTrue);
  });

  test(
    'classifies a bridge error with an active request id as unavailable',
    () {
      final message = DiceBridgeMessage.parse(
        '{"type":"error","requestId":"failed-roll","message":"Renderer error"}',
      );

      expect(message, isNotNull);
      expect(message!.event, DiceBridgeEvent.rendererUnavailable);
      expect(message.rendererTimedOut, isFalse);
      expect(message.finalFrameRendered, isFalse);
      expect(message.rendererUnavailable, isTrue);
    },
  );

  test('parse returns null for malformed JSON', () {
    expect(DiceBridgeMessage.parse('{not valid json'), isNull);
  });

  test('parse returns null for an unknown event type', () {
    expect(
      DiceBridgeMessage.parse(
        '{"event":"rollStarted","requestId":"request-42","results":[]}',
      ),
      isNull,
    );
  });

  test('parse returns null when requestId is missing', () {
    expect(
      DiceBridgeMessage.parse('{"event":"rollCompleted","results":[3,5]}'),
      isNull,
    );
  });
}
