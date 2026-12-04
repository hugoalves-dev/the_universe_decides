(function () {
  'use strict';

  function emit(event) {
    if (window.DiceBridgeChannel && window.DiceBridgeChannel.postMessage) {
      window.DiceBridgeChannel.postMessage(JSON.stringify(event));
    }
  }

  function validRoll(roll) {
    if (!roll || typeof roll.requestId !== 'string' || !roll.requestId ||
        typeof roll.notation !== 'string' || !Array.isArray(roll.results)) {
      return false;
    }
    var termPattern = /([1-9]\d{0,4})d(100|20|12|10|8|6|4)/g;
    var terms = [];
    var match;
    while ((match = termPattern.exec(roll.notation)) !== null) {
      terms.push({ count: Number(match[1]), sides: Number(match[2]) });
    }
    if (!terms.length || terms.map(function (term) {
      return term.count + 'd' + term.sides;
    }).join('+') !== roll.notation) return false;
    var resultIndex = 0;
    return terms.every(function (term) {
      if (term.count > 10000 || resultIndex + term.count > roll.results.length) return false;
      for (var i = 0; i < term.count; i++, resultIndex++) {
        var result = roll.results[resultIndex];
        if (!Number.isInteger(result) || result < 1 || result > term.sides) return false;
      }
      return true;
    }) && resultIndex === roll.results.length;
  }

  var diceBox = new DICE.dice_box(document.body);
  var activeRequestId = null;
  var activeResults = null;
  var completionTimer = null;
  var maximumRollDurationMs = 10000;

  function hasRenderableSurface() {
    try {
      var renderer = diceBox.renderer;
      var canvas = renderer && renderer.domElement;
      var context = renderer && renderer.getContext && renderer.getContext();
      return !!(canvas && canvas.width > 0 && canvas.height > 0 &&
        !(context && context.isContextLost && context.isContextLost()));
    } catch (_) {
      return false;
    }
  }

  function completeActiveRoll(options) {
    options = options || {};
    if (activeRequestId === null) return;
    var requestId = activeRequestId;
    var results = activeResults;
    activeRequestId = null;
    activeResults = null;
    if (completionTimer !== null) {
      clearTimeout(completionTimer);
      completionTimer = null;
    }
    emit({
      event: 'rollCompleted',
      requestId: requestId,
      results: results,
      rendererTimedOut: options.rendererTimedOut === true,
      rendererUnavailable: options.rendererUnavailable === true,
    });
  }

  window.addEventListener('resize', function () {
    diceBox.reinit(document.body);
  });

  window.DiceBridge = {
    roll: function (roll) {
      if (!validRoll(roll)) {
        emit({ type: 'error', requestId: roll && roll.requestId, message: 'Invalid roll' });
        return;
      }
      if (activeRequestId !== null) {
        emit({ type: 'error', requestId: roll.requestId, message: 'A roll is already active' });
        return;
      }
      activeRequestId = roll.requestId;
      activeResults = roll.results;
      emit({ type: 'rollStarted', requestId: roll.requestId });
      diceBox.setDice(roll.notation);
      diceBox.start_throw(function () {
        return roll.results;
      }, function () {
        completeActiveRoll({ rendererUnavailable: !hasRenderableSurface() });
      });
      completionTimer = setTimeout(function () {
        if (activeRequestId !== roll.requestId) return;
        var frameRendered = false;
        try {
          frameRendered = diceBox.finish_roll() !== false && hasRenderableSurface();
        } catch (_) {}
        completeActiveRoll({
          rendererTimedOut: true,
          rendererUnavailable: !frameRendered,
        });
      }, maximumRollDurationMs);
    },
    finish: function (requestId) {
      if (requestId !== activeRequestId) return;
      var frameRendered = false;
      try {
        frameRendered = diceBox.finish_roll() !== false && hasRenderableSurface();
      } catch (_) {}
      completeActiveRoll({ rendererUnavailable: !frameRendered });
    },
    pause: function () { diceBox.pause(); },
    resume: function () { diceBox.resume(); }
  };

  document.addEventListener('contextmenu', function (event) { event.preventDefault(); });
  emit({ type: 'ready' });
}());
