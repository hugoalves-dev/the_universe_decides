import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:theuniversedecides/dice/dice_roll_request.dart';
import 'package:theuniversedecides/services/random_org_service.dart';

const maxDiceCount = 10000;

final diceRollProvider = NotifierProvider<DiceRollController, DiceRollState>(
  DiceRollController.new,
);

const _unset = Object();

class DiceRollState {
  const DiceRollState({
    this.diceCount = 1,
    this.selectedSides = 20,
    this.selectedDiceSides = const {20},
    this.isFetching = false,
    this.isRolling = false,
    this.activeRequestId,
    this.animationError,
    this.animationUnavailable = false,
    this.animationTimedOut = false,
    this.results = const [],
    this.rollRequest,
  });

  final int diceCount;
  final int selectedSides;
  final Set<int> selectedDiceSides;
  final bool isFetching;
  final bool isRolling;
  final String? activeRequestId;
  final String? animationError;
  final bool animationUnavailable;
  final bool animationTimedOut;
  final List<int> results;
  final DiceRollRequest? rollRequest;

  /// Kept for callers that only need a single loading indicator.
  bool get isLoading => isFetching;
  bool get isBusy => isFetching || isRolling;
  int get total => results.fold(0, (sum, result) => sum + result);

  DiceRollState copyWith({
    int? diceCount,
    int? selectedSides,
    Set<int>? selectedDiceSides,
    bool? isFetching,
    bool? isRolling,
    Object? activeRequestId = _unset,
    Object? animationError = _unset,
    bool? animationUnavailable,
    bool? animationTimedOut,
    List<int>? results,
    Object? rollRequest = _unset,
  }) {
    return DiceRollState(
      diceCount: diceCount ?? this.diceCount,
      selectedSides: selectedSides ?? this.selectedSides,
      selectedDiceSides: selectedDiceSides ?? this.selectedDiceSides,
      isFetching: isFetching ?? this.isFetching,
      isRolling: isRolling ?? this.isRolling,
      activeRequestId: identical(activeRequestId, _unset)
          ? this.activeRequestId
          : activeRequestId as String?,
      animationError: identical(animationError, _unset)
          ? this.animationError
          : animationError as String?,
      animationUnavailable: animationUnavailable ?? this.animationUnavailable,
      animationTimedOut: animationTimedOut ?? this.animationTimedOut,
      results: results ?? this.results,
      rollRequest: identical(rollRequest, _unset)
          ? this.rollRequest
          : rollRequest as DiceRollRequest?,
    );
  }
}

class DiceRollController extends Notifier<DiceRollState> {
  late final RandomOrgService _randomOrgService;
  var _requestSequence = 0;

  @override
  DiceRollState build() {
    _randomOrgService = ref.read(randomOrgServiceProvider);
    return const DiceRollState();
  }

  void setDiceCount(int value) {
    if (value < 1 || value > maxDiceCount) return;
    state = state.copyWith(diceCount: value);
  }

  void setSelectedSides(int value) {
    state = state.copyWith(selectedSides: value, selectedDiceSides: {value});
  }

  void toggleSelectedSides(int value) {
    final selected = {...state.selectedDiceSides};
    if (!selected.add(value)) {
      if (selected.length == 1) return;
      selected.remove(value);
    }
    state = state.copyWith(
      selectedSides: selected.contains(value) ? value : selected.first,
      selectedDiceSides: selected,
    );
  }

  /// Fetches values once and creates the request the dice renderer must animate.
  Future<void> startRoll() async {
    if (state.isBusy) {
      return;
    }

    final diceCount = state.diceCount;
    final selectedSides = state.selectedDiceSides.toList()..sort();
    state = state.copyWith(
      isFetching: true,
      animationError: null,
      animationUnavailable: false,
      animationTimedOut: false,
      results: const [],
      rollRequest: null,
    );

    try {
      final resultsBySides = await Future.wait(
        selectedSides.map(
          (sides) => _randomOrgService.fetchIntegers(
            count: diceCount,
            min: 1,
            max: sides,
          ),
        ),
      );
      final results = resultsBySides.expand((values) => values).toList();
      final notation = selectedSides
          .map((sides) => '${diceCount}d$sides')
          .join('+');
      final requestId = _nextRequestId();
      final request = DiceRollRequest(
        requestId: requestId,
        notation: notation,
        results: results,
      );
      state = state.copyWith(
        isFetching: false,
        isRolling: true,
        activeRequestId: requestId,
        animationUnavailable: false,
        animationTimedOut: false,
        results: results,
        rollRequest: request,
      );
    } catch (_) {
      state = state.copyWith(
        isFetching: false,
        animationError: 'Unable to fetch dice values.',
        animationUnavailable: false,
        animationTimedOut: false,
      );
    }
  }

  /// Legacy entry point while callers migrate to [startRoll].
  Future<void> roll() => startRoll();

  void completeAnimation(String requestId) {
    if (!_isActiveRequest(requestId)) {
      return;
    }
    state = state.copyWith(
      isRolling: false,
      activeRequestId: null,
      animationError: null,
      animationUnavailable: false,
      animationTimedOut: false,
    );
  }

  void failAnimation(String requestId, String error, {bool timedOut = false}) {
    if (!_isActiveRequest(requestId)) {
      return;
    }
    state = state.copyWith(
      isRolling: false,
      activeRequestId: null,
      animationError: error,
      animationUnavailable: true,
      animationTimedOut: timedOut,
    );
  }

  void timeoutAnimation(String requestId) {
    failAnimation(requestId, 'Dice animation timed out.', timedOut: true);
  }

  bool _isActiveRequest(String requestId) {
    return state.isRolling && state.activeRequestId == requestId;
  }

  String _nextRequestId() {
    _requestSequence++;
    return '${DateTime.now().microsecondsSinceEpoch}-$_requestSequence';
  }
}
