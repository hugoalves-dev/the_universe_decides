import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:theuniversedecides/controllers/dice_roll_controller.dart';
import 'package:theuniversedecides/services/sound_effects_service.dart';
import 'package:theuniversedecides/dice/dice_bridge_message.dart';
import 'package:theuniversedecides/dice/dice_roll_request.dart';
import 'package:theuniversedecides/dice/dice_web_view.dart';
import 'package:theuniversedecides/l10n/generated/app_localizations.dart';
import 'package:theuniversedecides/layout/ritual_screen_frame.dart';
import 'package:theuniversedecides/services/results_history_service.dart';
import 'package:theuniversedecides/theme/app_colors.dart';
import 'package:theuniversedecides/widgets/dice_roll_details_dialog.dart';
import 'package:theuniversedecides/widgets/ritual_button.dart';
import 'package:theuniversedecides/widgets/ritual_header.dart';

typedef DiceWebViewBuilder = Widget Function(DiceWebViewController controller);

class DiceRollScreen extends ConsumerStatefulWidget {
  const DiceRollScreen({super.key, this.diceWebViewBuilder});

  final DiceWebViewBuilder? diceWebViewBuilder;

  @override
  ConsumerState<DiceRollScreen> createState() => _DiceRollScreenState();
}

class _DiceRollScreenState extends ConsumerState<DiceRollScreen>
    with WidgetsBindingObserver {
  static const _availableSides = [4, 6, 8, 10, 12, 20, 100];
  static const _commonDiceCounts = [1, 2, 3, 4, 5];
  static const _maxDiceCount = 100;
  static const _animationTimeout = Duration(seconds: 12);
  static const _baseAnimatedDice = 10;
  static const _timeoutPerExtraDie = Duration(milliseconds: 100);

  late final DiceWebViewController _diceWebViewController;
  late final TextEditingController _customCountController;
  Timer? _animationTimer;
  Timer? _skipButtonTimer;
  Timer? _rendererRecoveryTimer;
  String? _skipRequestId;
  Size? _lockedLayoutSize;
  Size? _lockedMediaSize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _customCountController = TextEditingController();
    _diceWebViewController = DiceWebViewController(
      onRollCompleted: _completeDiceAnimation,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animationTimer?.cancel();
    _skipButtonTimer?.cancel();
    _rendererRecoveryTimer?.cancel();
    _customCountController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _diceWebViewController.resume();
    } else {
      _diceWebViewController.pause();
    }
  }

  Future<void> _startRoll() => ref.read(diceRollProvider.notifier).startRoll();

  void _completeDiceAnimation(DiceBridgeMessage message) {
    _animationTimer?.cancel();
    _skipButtonTimer?.cancel();
    _rendererRecoveryTimer?.cancel();
    if (mounted) setState(() => _skipRequestId = null);
    final wasActive =
        ref.read(diceRollProvider).activeRequestId == message.requestId;
    final controller = ref.read(diceRollProvider.notifier);
    if (message.rendererUnavailable) {
      controller.failAnimation(
        message.requestId,
        message.rendererTimedOut
            ? 'Dice renderer timed out.'
            : 'Dice renderer unavailable.',
        timedOut: message.rendererTimedOut,
      );
      unawaited(_diceWebViewController.recoverRenderer());
    } else {
      controller.completeAnimation(message.requestId);
    }
    if (wasActive) {
      HapticFeedback.mediumImpact();
      ref.read(soundEffectsProvider.notifier).playDecision();
    }
  }

  Future<void> _animateRequest(DiceRollRequest request) async {
    _animationTimer?.cancel();
    _skipButtonTimer?.cancel();
    _skipRequestId = null;
    _skipButtonTimer = Timer(const Duration(seconds: 3), () {
      if (mounted &&
          ref.read(diceRollProvider).activeRequestId == request.requestId) {
        setState(() => _skipRequestId = request.requestId);
      }
    });
    _animationTimer = Timer(_animationTimeoutFor(request), () async {
      if (!mounted ||
          ref.read(diceRollProvider).activeRequestId != request.requestId) {
        return;
      }
      _animationTimer?.cancel();
      _animationTimer = null;
      _finishRollFromFlutter(
        request.requestId,
        rendererUnavailable: true,
        rendererTimedOut: true,
      );
    });
    try {
      await _diceWebViewController.roll(request);
    } catch (_) {
      unawaited(_diceWebViewController.recoverRenderer());
      _finishRollFromFlutter(request.requestId, rendererUnavailable: true);
    }
  }

  /// Large native rolls animate every die, so they get more time: up to
  /// 20 s of playback plus the background simulation.
  static Duration _animationTimeoutFor(DiceRollRequest request) {
    final extraDice = request.animationDiceCount - _baseAnimatedDice;
    return extraDice <= 0
        ? _animationTimeout
        : _animationTimeout + _timeoutPerExtraDie * extraDice;
  }

  void _finishRollFromFlutter(
    String requestId, {
    bool rendererUnavailable = false,
    bool rendererTimedOut = false,
  }) {
    if (!mounted || ref.read(diceRollProvider).activeRequestId != requestId) {
      return;
    }
    _animationTimer?.cancel();
    _skipButtonTimer?.cancel();
    setState(() => _skipRequestId = null);
    final controller = ref.read(diceRollProvider.notifier);
    if (rendererUnavailable) {
      controller.failAnimation(
        requestId,
        rendererTimedOut
            ? 'Dice renderer timed out.'
            : 'Dice renderer unavailable.',
        timedOut: rendererTimedOut,
      );
    } else {
      controller.completeAnimation(requestId);
    }
    unawaited(
      _diceWebViewController
          .finishRoll(requestId)
          .timeout(const Duration(seconds: 1))
          .catchError((_) => _diceWebViewController.recoverRenderer()),
    );
    _rendererRecoveryTimer?.cancel();
    _rendererRecoveryTimer = Timer(const Duration(seconds: 1), () {
      if (mounted && _diceWebViewController.activeRequestId == requestId) {
        unawaited(_diceWebViewController.recoverRenderer());
      }
    });
  }

  void _showAnimationError(String error) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(error)));
  }

  /// Records a finished roll using the same notation and total shown in the
  /// result caption below the dice, e.g. "2d6: 3 + 5 = 8" or "1d20: Total: 14".
  void _recordHistory(AppLocalizations l10n, DiceRollState state) {
    final notation = _notationOf(state);
    final resultsText = state.results.length > 1
        ? '${state.results.join(' + ')} = ${state.total}'
        : l10n.diceTotal(state.total);
    unawaited(
      ref
          .read(resultsHistoryProvider.notifier)
          .addEntry(
            modality: HistoryModality.dice,
            resultLabel: '$notation: $resultsText',
          ),
    );
  }

  void _showDetails(DiceRollState state) {
    showDiceRollDetailsDialog(
      context,
      notation: _notationOf(state),
      results: state.results,
    );
  }

  static String _notationOf(DiceRollState state) =>
      state.rollRequest?.notation ??
      '${state.diceCount}d${state.selectedSides}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(diceRollProvider);
    final controller = ref.read(diceRollProvider.notifier);
    final isBusy = state.isBusy;
    final hasSettledResult = !isBusy && state.results.isNotEmpty;

    ref.listen<DiceRollState>(diceRollProvider, (previous, next) {
      final previousRequestId = previous?.rollRequest?.requestId;
      final request = next.rollRequest;
      if (next.isRolling &&
          request != null &&
          request.requestId != previousRequestId) {
        _animateRequest(request);
      }
      if (next.animationError != null &&
          next.animationError != previous?.animationError &&
          !next.animationUnavailable) {
        _showAnimationError(next.animationError!);
      }
      // The fetched results remain valid even if the renderer cannot animate.
      if ((previous?.isRolling ?? false) &&
          !next.isRolling &&
          (next.animationError == null || next.animationUnavailable) &&
          next.results.isNotEmpty) {
        _recordHistory(l10n, next);
      }
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        if (isBusy) {
          _lockedLayoutSize ??= constraints.biggest;
          _lockedMediaSize ??= MediaQuery.sizeOf(context);
        } else {
          _lockedLayoutSize = null;
          _lockedMediaSize = null;
        }
        final layoutSize = _lockedLayoutSize ?? constraints.biggest;
        final media = MediaQuery.of(context);
        final view = View.of(context);
        // Scaffold removes keyboard insets from the body's MediaQuery. Read
        // them from the view so opening the IME does not switch the stage tree.
        final keyboardInset = view.viewInsets.bottom / view.devicePixelRatio;
        final fillsHeight = layoutSize.height + keyboardInset >= 650;
        return OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: layoutSize.width,
          maxWidth: layoutSize.width,
          minHeight: layoutSize.height,
          maxHeight: layoutSize.height,
          child: MediaQuery(
            data: media.copyWith(size: _lockedMediaSize ?? media.size),
            child: RitualScreenFrame(
              stageFlexes: fillsHeight,
              stageFillsPane: true,
              stageSpacing: 22,
              stageSpacingAfter: 0,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RitualHeader(
                    eyebrow: l10n.diceEyebrow,
                    title: l10n.diceTitle,
                    titleSize: 22,
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(l10n.diceCountLabel),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const spacing = 8.0;
                      const customWidth = 76.0;
                      final presetWidth =
                          (constraints.maxWidth - customWidth - spacing * 5) /
                          _commonDiceCounts.length;
                      final customSelected = !_commonDiceCounts.contains(
                        state.diceCount,
                      );
                      return Row(
                        children: [
                          for (final n in _commonDiceCounts) ...[
                            SizedBox(
                              width: presetWidth,
                              child: _PillButton(
                                key: Key('dice-count-$n'),
                                label: '$n',
                                selected: state.diceCount == n,
                                height: 40,
                                onTap: isBusy
                                    ? null
                                    : () {
                                        _customCountController.clear();
                                        controller.setDiceCount(n);
                                      },
                              ),
                            ),
                            if (n != _commonDiceCounts.last)
                              const SizedBox(width: spacing),
                          ],
                          const SizedBox(width: spacing),
                          SizedBox(
                            width: customWidth,
                            height: 40,
                            child: TextField(
                              key: const Key('dice-count-custom'),
                              controller: _customCountController,
                              enabled: !isBusy,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                TextInputFormatter.withFunction((
                                  oldValue,
                                  newValue,
                                ) {
                                  if (newValue.text.isEmpty) return newValue;
                                  final value = int.tryParse(newValue.text);
                                  return value != null && value <= _maxDiceCount
                                      ? newValue
                                      : oldValue;
                                }),
                              ],
                              onChanged: (text) {
                                final value = int.tryParse(text);
                                if (value != null && value >= 1) {
                                  controller.setDiceCount(value);
                                }
                              },
                              decoration: InputDecoration(
                                hintText: '…',
                                hintStyle: const TextStyle(
                                  color: AppColors.whiteMuted,
                                  fontWeight: FontWeight.w800,
                                ),
                                contentPadding: EdgeInsets.zero,
                                filled: true,
                                fillColor: customSelected
                                    ? AppColors.gold1.withValues(alpha: 0.18)
                                    : const Color(0x0DFFFFFF),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: customSelected
                                        ? AppColors.gold1
                                        : const Color(0x24FFFFFF),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: AppColors.gold1,
                                  ),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0x24FFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _SectionLabel(l10n.diceSidesLabel),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sides in _availableSides)
                        SizedBox(
                          width: 64,
                          child: _PillButton(
                            key: Key('dice-side-$sides'),
                            label: 'd$sides',
                            selected: state.selectedDiceSides.contains(sides),
                            height: 40,
                            onTap: isBusy
                                ? null
                                : () => controller.toggleSelectedSides(sides),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 384),
                      child: Row(
                        children: [
                          Expanded(
                            child: RitualButton(
                              key: const Key('dice-roll-button'),
                              label: l10n.diceRollButton,
                              onPressed: isBusy ? null : _startRoll,
                            ),
                          ),
                          const SizedBox(width: 10),
                          _DetailsButton(
                            key: const Key('dice-details-button'),
                            tooltip: l10n.diceDetailsTitle,
                            onPressed: hasSettledResult
                                ? () => _showDetails(state)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              stage: Column(
                mainAxisSize: fillsHeight ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (state.rollRequest?.usesAnimationPreview == true)
                    _animationPreviewBadge(l10n, state),
                  if (fillsHeight)
                    Expanded(
                      child: _DiceAnimationRegion(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child:
                                  widget.diceWebViewBuilder?.call(
                                    _diceWebViewController,
                                  ) ??
                                  DiceWebView(
                                    controller: _diceWebViewController,
                                  ),
                            ),
                            _staticAnimationPreview(state),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: _skipAnimationButton(context, l10n, state),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 320,
                      child: _DiceAnimationRegion(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child:
                                  widget.diceWebViewBuilder?.call(
                                    _diceWebViewController,
                                  ) ??
                                  DiceWebView(
                                    controller: _diceWebViewController,
                                  ),
                            ),
                            _staticAnimationPreview(state),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: _skipAnimationButton(context, l10n, state),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 82,
                    child: Center(
                      child: state.isFetching
                          ? Semantics(
                              key: const Key('dice-fetching'),
                              label: l10n.diceFetching,
                              child: const SizedBox.square(
                                dimension: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: AppColors.gold1,
                                ),
                              ),
                            )
                          : hasSettledResult
                          ? _ResultSummary(
                              results: state.results,
                              totalLabel: l10n.diceTotal(state.total),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (state.animationUnavailable) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      key: const Key('dice-animation-unavailable'),
                      liveRegion: true,
                      label: state.animationTimedOut
                          ? l10n.diceAnimationTimeout
                          : l10n.diceAnimationUnavailable,
                      excludeSemantics: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: AppColors.whiteMuted,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              state.animationTimedOut
                                  ? l10n.diceAnimationTimeout
                                  : l10n.diceAnimationUnavailable,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.whiteMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (state.animationError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      state.animationError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFFFC9C9),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _skipAnimationButton(
    BuildContext context,
    AppLocalizations l10n,
    DiceRollState state,
  ) {
    final isVisible =
        _skipRequestId == state.activeRequestId && state.isRolling;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return IgnorePointer(
      ignoring: !isVisible,
      child: Semantics(
        button: true,
        label: l10n.diceSkipAnimation,
        excludeSemantics: !isVisible,
        child: AnimatedOpacity(
          opacity: isVisible ? 1 : 0,
          duration: duration,
          child: AnimatedSlide(
            offset: isVisible ? Offset.zero : const Offset(0, 1),
            duration: duration,
            child: FilledButton.tonalIcon(
              key: const Key('dice-skip-animation'),
              onPressed: isVisible
                  ? () => _finishRollFromFlutter(state.activeRequestId!)
                  : null,
              icon: const Icon(Icons.fast_forward),
              label: Text(l10n.diceSkipAnimation),
            ),
          ),
        ),
      ),
    );
  }

  Widget _animationPreviewBadge(AppLocalizations l10n, DiceRollState state) {
    final request = state.rollRequest;
    if (request == null || !request.usesAnimationPreview) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          key: const Key('dice-animation-preview'),
          label: l10n.dicePreviewCount(
            request.animationDiceCount,
            request.totalDiceCount,
          ),
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.whiteMuted.withValues(alpha: 0.35),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                l10n.dicePreviewCount(
                  request.animationDiceCount,
                  request.totalDiceCount,
                ),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.whiteMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _staticAnimationPreview(DiceRollState state) {
    final request = state.rollRequest;
    if (!state.animationUnavailable || request == null) {
      return const SizedBox.shrink();
    }
    final sample = request.staticPreviewSample;
    return Positioned.fill(
      child: _DiceStaticAnimationPreview(
        results: sample.results,
        sides: sample.sides,
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: AppColors.textCaption,
      ),
    );
  }
}

/// One-line summary under the arena. Large rolls keep the expression to a
/// single ellipsized line so the total is never clipped; the full breakdown
/// lives in the roll details dialog.
class _ResultSummary extends StatelessWidget {
  const _ResultSummary({required this.results, required this.totalLabel});

  final List<int> results;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (results.length > 1)
          Text(
            results.join(' + '),
            key: const Key('dice-expression'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textSoft,
            ),
          ),
        Text(
          totalLabel,
          key: const Key('dice-total'),
          maxLines: 1,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: AppColors.gold1,
          ),
        ),
      ],
    );
  }
}

/// Secondary action beside "Roll dice" that opens the roll details dialog.
class _DetailsButton extends StatelessWidget {
  const _DetailsButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onPressed,
            child: Ink(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: const Color(0x0DFFFFFF),
                border: Border.all(color: AppColors.gold1),
              ),
              child: const Icon(
                Icons.format_list_numbered,
                color: AppColors.gold1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.height = 40,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: selected
                  ? const LinearGradient(
                      colors: [AppColors.gold1, AppColors.gold2],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: selected ? null : const Color(0x0DFFFFFF),
              border: Border.all(
                color: selected ? Colors.transparent : const Color(0x24FFFFFF),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.goldText : AppColors.whiteMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The transparent dice renderer sits over the shell's cosmic background, with
/// a soft ritual glow to anchor it inside the composition.
class _DiceAnimationRegion extends StatelessWidget {
  const _DiceAnimationRegion({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      key: const Key('dice-arena'),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [AppColors.ritualGlow, Colors.transparent],
              ),
            ),
            child: SizedBox(width: 280, height: 280),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _DiceStaticAnimationPreview extends StatelessWidget {
  const _DiceStaticAnimationPreview({
    required this.results,
    required this.sides,
  });

  final List<int> results;
  final List<int> sides;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('dice-static-animation-preview'),
      color: const Color(0xCC100B1D),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < results.length; index++)
                Semantics(
                  label: 'd${sides[index]}: ${results[index]}',
                  excludeSemantics: true,
                  child: Container(
                    key: Key('dice-static-preview-value-$index'),
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4B2F8C),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.gold1.withValues(alpha: 0.8),
                      ),
                      boxShadow: const [
                        BoxShadow(color: AppColors.ritualGlow, blurRadius: 14),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'd${sides[index]}',
                          style: const TextStyle(
                            color: AppColors.whiteMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          results[index].toString(),
                          style: const TextStyle(
                            color: AppColors.gold1,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
