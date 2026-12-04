const fs = require('fs');
const vm = require('vm');
const assert = require('assert');

function createBridge(options = {}) {
  const messages = [];
  const timers = [];
  const box = {
    renderer: {
      domElement: {
        width: options.width === undefined ? 100 : options.width,
        height: options.height === undefined ? 100 : options.height,
      },
      getContext() { return { isContextLost() { return false; } }; },
    },
    setDice(notation) { this.notation = notation; },
    start_throw(before, after) { this.after = after; },
    finish_roll() { this.finished = true; return options.finishRollResult !== false; },
    pause() {},
    resume() {},
  };
  const context = {
    DICE: { dice_box: function () { return box; } },
    window: {
      addEventListener() {},
      DiceBridgeChannel: { postMessage(value) { messages.push(JSON.parse(value)); } },
    },
    document: { addEventListener() {}, body: {} },
    setTimeout(callback) { timers.push(callback); return timers.length; },
    clearTimeout() {},
  };
  vm.runInNewContext(fs.readFileSync('assets/dice/bridge.js', 'utf8'), context);
  return { bridge: context.window.DiceBridge, messages, timers, box };
}

const { bridge, messages, timers, box } = createBridge();
bridge.roll({ requestId: 'mixed', notation: '99d20+99d100', results: [...Array(99).fill(20), ...Array(99).fill(100)] });
assert.equal(messages.at(-1).type, 'rollStarted');
box.after();
assert.equal(messages.at(-1).event, 'rollCompleted');
assert.equal(messages.at(-1).rendererTimedOut, false);
assert.equal(messages.at(-1).rendererUnavailable, false);
assert.equal(messages.at(-1).results.length, 198);

const stuck = createBridge();
stuck.bridge.roll({ requestId: 'timeout', notation: '1d100', results: [100] });
stuck.timers[0]();
assert.equal(stuck.box.finished, true);
assert.equal(stuck.messages.at(-1).event, 'rollCompleted');
assert.equal(stuck.messages.at(-1).requestId, 'timeout');
assert.equal(stuck.messages.at(-1).rendererTimedOut, true);
assert.equal(stuck.messages.at(-1).rendererUnavailable, false);

const missingFrame = createBridge({ finishRollResult: false });
missingFrame.bridge.roll({ requestId: 'missing-frame', notation: '1d100', results: [100] });
missingFrame.timers[0]();
assert.equal(missingFrame.messages.at(-1).rendererTimedOut, true);
assert.equal(missingFrame.messages.at(-1).rendererUnavailable, true);
console.log('dice bridge tests passed');
