import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:theuniversedecides/dice/dice_bridge_message.dart';
import 'package:theuniversedecides/dice/dice_roll_request.dart';
import 'package:theuniversedecides/dice/dice_renderer.dart';
import 'package:theuniversedecides/dice/dice_scene_renderer.dart';

void main() {
  test('dice are thrown in from the side', () {
    expect(diceThrow.originX.abs(), 1);
    expect(diceThrow.originZ, 0);
  });

  testWidgets(
    'the native scene reports an unavailable renderer instead of hanging',
    (tester) async {
      final messages = <DiceBridgeMessage>[];
      final controller = DiceRendererController(onRollCompleted: messages.add);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(home: DiceRendererView(controller: controller)),
        );
        expect(controller.isReady, isTrue);

        await controller.roll(
          DiceRollRequest(
            requestId: 'request-1',
            notation: '2d6',
            results: [2, 5],
          ),
        );
        // Tests have no Flutter GPU, so the scene cannot initialize.
        for (var i = 0; i < 200 && messages.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });

      expect(messages, hasLength(1));
      expect(messages.single.requestId, 'request-1');
      expect(messages.single.rendererUnavailable, isTrue);
      expect(controller.activeRequestId, isNull);
    },
  );
}
