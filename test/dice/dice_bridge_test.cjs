const fs = require('fs');
const vm = require('vm');
const assert = require('assert');

function createBridge() {
  const messages = [];
  const timers = [];
  const box = {
    setDice(notation) { this.notation = notation; },
    start_throw(before, after) { this.after = after; },
    finish_roll() { this.finished = true; },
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
assert.equal(messages.at(-1).results.length, 198);

const stuck = createBridge();
stuck.bridge.roll({ requestId: 'timeout', notation: '1d100', results: [100] });
stuck.timers[0]();
assert.equal(stuck.box.finished, true);
assert.equal(stuck.messages.at(-1).event, 'rollCompleted');
assert.equal(stuck.messages.at(-1).requestId, 'timeout');
console.log('dice bridge tests passed');
