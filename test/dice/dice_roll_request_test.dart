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

  test('accepts mixed d20 and d100 and retains all results', () {
    final request = DiceRollRequest(
      requestId: 'mixed',
      notation: '99d20+99d100',
      results: [...List.filled(99, 20), ...List.filled(99, 100)],
    );

    expect(request.results.length, 198);
    expect(request.toJson()['notation'], '1d20');
    expect(request.toJson()['results'], [20]);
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
