import 'package:flutter/foundation.dart';

class DiceRollRequest {
  /// Most dice the browser's HTML renderer animates; it pre-simulates on the
  /// UI thread, so larger rolls show a preview.
  static const webAnimationLimit = 10;

  /// Dice shown by the static fallback when the renderer is unavailable.
  static const staticPreviewLimit = 10;

  /// The native renderer simulates off the UI thread and animates every die.
  static const int? defaultAnimationLimit = kIsWeb ? webAnimationLimit : null;

  static final _termPattern = RegExp(r'([1-9]\d{0,4})d(100|20|12|10|8|6|4)');

  DiceRollRequest({
    required this.requestId,
    required this.notation,
    required List<int> results,
    this.animationLimit = defaultAnimationLimit,
  }) : results = List.unmodifiable(results),
       _terms = _parseTerms(notation) {
    if (_terms.isEmpty ||
        _terms.map((term) => term.notation).join('+') != notation) {
      throw ArgumentError.value(notation, 'notation', 'Invalid dice notation');
    }

    var resultOffset = 0;
    final invalidResults = _terms.any((term) {
      if (term.count > 10000 || resultOffset + term.count > results.length) {
        return true;
      }
      final group = results.skip(resultOffset).take(term.count);
      resultOffset += term.count;
      return group.any((result) => result < 1 || result > term.sides);
    });
    if (invalidResults || resultOffset != results.length) {
      throw ArgumentError.value(results, 'results', 'Invalid dice results');
    }
  }

  final String requestId;
  final String notation;
  final List<int> results;
  final List<_DiceTerm> _terms;

  /// Most dice the renderer animates, or null to animate every die.
  final int? animationLimit;

  late final DiceAnimationSample animationSample = _sample(animationLimit);

  /// What the static fallback shows when the renderer cannot finish.
  late final DiceAnimationSample staticPreviewSample = _sample(
    staticPreviewLimit,
  );

  int get totalDiceCount => results.length;

  int get animationDiceCount => _countWithin(animationLimit);

  bool get usesAnimationPreview => animationDiceCount < totalDiceCount;

  Map<String, Object> toJson() {
    final sample = animationSample;
    return {
      'requestId': requestId,
      'notation': sample.notation,
      'results': sample.results,
    };
  }

  int _countWithin(int? limit) =>
      limit == null || totalDiceCount <= limit ? totalDiceCount : limit;

  DiceAnimationSample _sample(int? limit) {
    final count = _countWithin(limit);
    if (count == totalDiceCount) {
      return DiceAnimationSample(
        notation: notation,
        sides: [
          for (final term in _terms) ...List.filled(term.count, term.sides),
        ],
        results: results,
      );
    }
    final allocations = _sampleAllocation(count);
    final sampleNotation = <String>[];
    final sampleSides = <int>[];
    final sampleResults = <int>[];
    for (var groupIndex = 0; groupIndex < _terms.length; groupIndex++) {
      final term = _terms[groupIndex];
      final sampleCount = allocations[groupIndex];
      sampleNotation.add('${sampleCount}d${term.sides}');
      sampleSides.addAll(List.filled(sampleCount, term.sides));
      for (var sampleIndex = 0; sampleIndex < sampleCount; sampleIndex++) {
        final resultIndex = ((sampleIndex + 0.5) * term.count / sampleCount)
            .floor();
        sampleResults.add(results[term.resultOffset + resultIndex]);
      }
    }

    return DiceAnimationSample(
      notation: sampleNotation.join('+'),
      sides: sampleSides,
      results: sampleResults,
    );
  }

  List<int> _sampleAllocation(int count) {
    final allocations = [for (final term in _terms) term.count == 0 ? 0 : 1];
    var remaining = count - allocations.fold(0, (a, b) => a + b);

    while (remaining > 0) {
      var selectedIndex = -1;
      var selectedPriority = -1.0;
      for (var index = 0; index < _terms.length; index++) {
        final term = _terms[index];
        final allocated = allocations[index];
        if (allocated >= term.count) continue;
        final priority = term.count / (allocated + 1);
        if (priority > selectedPriority) {
          selectedPriority = priority;
          selectedIndex = index;
        }
      }
      if (selectedIndex < 0) break;
      allocations[selectedIndex]++;
      remaining--;
    }
    return allocations;
  }

  static List<_DiceTerm> _parseTerms(String notation) {
    final terms = <_DiceTerm>[];
    var resultOffset = 0;
    for (final match in _termPattern.allMatches(notation)) {
      final count = int.parse(match.group(1)!);
      final sides = int.parse(match.group(2)!);
      terms.add(
        _DiceTerm(count: count, sides: sides, resultOffset: resultOffset),
      );
      resultOffset += count;
    }
    return List.unmodifiable(terms);
  }
}

class DiceAnimationSample {
  DiceAnimationSample({
    required this.notation,
    required List<int> sides,
    required List<int> results,
  }) : sides = List.unmodifiable(sides),
       results = List.unmodifiable(results);

  final String notation;
  final List<int> sides;
  final List<int> results;
}

class _DiceTerm {
  const _DiceTerm({
    required this.count,
    required this.sides,
    required this.resultOffset,
  });

  final int count;
  final int sides;
  final int resultOffset;

  String get notation => '${count}d$sides';
}
