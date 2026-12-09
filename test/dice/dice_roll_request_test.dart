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

  test('animates every die of a large mixed roll', () {
    final request = DiceRollRequest(
      requestId: 'mixed',
      notation: '100d10+100d20',
      results: [...List.filled(100, 10), ...List.filled(100, 20)],
    );

    expect(request.totalDiceCount, 200);
    expect(request.animationSample.results, request.results);
    expect(request.animationSample.sides, [
      ...List.filled(100, 10),
      ...List.filled(100, 20),
    ]);
  });

  test('the static fallback samples large rolls evenly', () {
    final request = DiceRollRequest(
      requestId: 'fallback',
      notation: '99d20+99d100',
      results: [
        ...List.generate(99, (index) => index % 20 + 1),
        ...List.generate(99, (index) => index + 1),
      ],
    );

    expect(request.staticPreviewSample.notation, '5d20+5d100');
    expect(request.staticPreviewSample.results, [
      10, 10, 10, 10, 10, // evenly spaced d20 samples
      10, 30, 50, 70, 90, // evenly spaced d100 samples
    ]);
    expect(request.results, hasLength(198));
  });

  test('the static fallback shows small rolls whole', () {
    final request = DiceRollRequest(
      requestId: 'small-roll',
      notation: '2d6+1d20',
      results: [2, 5, 14],
    );

    expect(request.staticPreviewSample.notation, request.notation);
    expect(request.staticPreviewSample.results, request.results);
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
