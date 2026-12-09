import 'package:flutter_test/flutter_test.dart';
import 'package:theuniversedecides/dice/dice_roll_request.dart';

void main() {
  test('accepts d10 and d100 result boundaries', () {
    final request = DiceRollRequest(
      requestId: 'boundaries',
      notation: '1d10+1d100',
      results: [10, 100],
    );

    expect(request.results, [10, 100]);
  });

  test('accepts the issue 108 d10 and d20 example', () {
    final request = DiceRollRequest(
      requestId: 'issue-108',
      notation: '100d10+100d20',
      results: [...List.filled(100, 10), ...List.filled(100, 20)],
    );

    expect(request.results.length, 200);
  });

  test('samples a web preview of mixed d20 and d100 dice', () {
    final request = DiceRollRequest(
      requestId: 'mixed',
      notation: '99d20+99d100',
      animationLimit: DiceRollRequest.webAnimationLimit,
      results: [
        ...List.generate(99, (index) => index % 20 + 1),
        ...List.generate(99, (index) => index + 1),
      ],
    );

    expect(request.results.length, 198);
    expect(request.toJson()['notation'], '5d20+5d100');
    expect(request.toJson()['results'], [
      10, 10, 10, 10, 10, // evenly spaced d20 samples
      10, 30, 50, 70, 90, // evenly spaced d100 samples
    ]);
    expect(request.animationSample.sides, [
      20,
      20,
      20,
      20,
      20,
      100,
      100,
      100,
      100,
      100,
    ]);
    expect(request.animationDiceCount, 10);
    expect(request.usesAnimationPreview, isTrue);
    expect(request.results, hasLength(198));
  });

  test('animates all dice when the roll is within the preview limit', () {
    final request = DiceRollRequest(
      requestId: 'small-roll',
      notation: '2d6+1d20',
      animationLimit: DiceRollRequest.webAnimationLimit,
      results: [2, 5, 14],
    );

    expect(request.toJson()['notation'], request.notation);
    expect(request.toJson()['results'], request.results);
    expect(request.animationDiceCount, 3);
    expect(request.usesAnimationPreview, isFalse);
  });

  test('keeps the full animation at the ten-die limit', () {
    final request = DiceRollRequest(
      requestId: 'ten-dice',
      notation: '10d6',
      animationLimit: DiceRollRequest.webAnimationLimit,
      results: List.filled(10, 4),
    );

    expect(request.toJson()['notation'], '10d6');
    expect(request.toJson()['results'], request.results);
    expect(request.animationDiceCount, 10);
    expect(request.usesAnimationPreview, isFalse);
  });

  test('animates every die when the renderer has no limit', () {
    final request = DiceRollRequest(
      requestId: 'native',
      notation: '100d10+100d20',
      results: [...List.filled(100, 10), ...List.filled(100, 20)],
      animationLimit: null,
    );

    expect(request.usesAnimationPreview, isFalse);
    expect(request.animationDiceCount, 200);
    expect(request.animationSample.results, request.results);
    expect(request.animationSample.sides, [
      ...List.filled(100, 10),
      ...List.filled(100, 20),
    ]);
  });

  test('the static fallback stays a small sample of large rolls', () {
    final request = DiceRollRequest(
      requestId: 'fallback',
      notation: '100d10+100d20',
      results: [...List.filled(100, 10), ...List.filled(100, 20)],
      animationLimit: null,
    );

    expect(request.staticPreviewSample.results, hasLength(10));
    expect(request.staticPreviewSample.sides.toSet(), {10, 20});
  });

  test('only the browser renderer limits the animation by default', () {
    final request = DiceRollRequest(
      requestId: 'default',
      notation: '30d6',
      results: List.filled(30, 3),
    );

    // Tests run on the VM, like the native Android and iOS renderer.
    expect(request.animationLimit, isNull);
    expect(request.animationDiceCount, 30);
  });

  test('toJson serializes the dice roll request contract', () {
    final request = DiceRollRequest(
      requestId: 'request-42',
      notation: '2d6',
      results: [3, 5],
    );

    expect(request.toJson(), {
      'requestId': 'request-42',
      'notation': '2d6',
      'results': [3, 5],
    });
  });

  test('rejects a zero-count dice notation', () {
    expect(
      () => DiceRollRequest(
        requestId: 'request-42',
        notation: '0d6',
        results: const [],
      ),
      throwsArgumentError,
    );
  });

  test('rejects invalid sides and residual notation', () {
    for (final notation in ['1d7', '1d1000', '1d20x']) {
      expect(
        () => DiceRollRequest(
          requestId: 'invalid',
          notation: notation,
          results: [1],
        ),
        throwsArgumentError,
      );
    }
  });

  test('rejects values outside each dice range', () {
    expect(
      () => DiceRollRequest(
        requestId: 'invalid',
        notation: '1d10+1d100',
        results: [11, 100],
      ),
      throwsArgumentError,
    );
  });
}
