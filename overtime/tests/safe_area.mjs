// Checks the page script in UIManager.gd that finds how far a phone's notch
// covers the game. Run: node tests/safe_area.mjs
import { readFileSync } from 'node:fs';
import assert from 'node:assert';

const gd = readFileSync(new URL('../Scripts/Managers/UIManager.gd', import.meta.url), 'utf8');
const js = gd.match(/const SAFE_AREA_JS := """([\s\S]*?)"""/)[1];

// w, h = the screen; env = its insets; frame = where the game is on it (left, top, right, bottom).
function insets(w, h, env, frame) {
  const [left, top, right, bottom] = frame;
  const parent = {
    innerWidth: w, innerHeight: h,
    document: { createElement: () => ({ style: {}, remove() {} }), body: { appendChild() {} } },
    getComputedStyle: () => ({ paddingLeft: env[0], paddingTop: env[1], paddingRight: env[2], paddingBottom: env[3] }),
  };
  const window = { parent, frameElement: { getBoundingClientRect: () => ({ left, top, right, bottom }) } };
  const px = new Function('window', 'return ' + js)(window).split(',').map(Number);
  return [px[0] * (right - left), px[1] * (bottom - top), px[2] * (right - left), px[3] * (bottom - top)].map(Math.round);
}

const none = [0, 0, 0, 0];
const side = [47, 0, 47, 21];
// Computer, page scrolled either way: the part off screen is not a notch.
assert.deepEqual(insets(1280, 720, none, [100, -200, 1060, 520]), none);
assert.deepEqual(insets(1280, 720, none, [100, 300, 1060, 1020]), none);
assert.deepEqual(insets(1280, 720, none, [-50, -10, 1300, 900]), none);
// Phone, game in the page, scrolled under the notch: the UI stays put.
assert.deepEqual(insets(390, 844, [0, 47, 0, 34], [20, 10, 370, 280]), none);
assert.deepEqual(insets(390, 844, [0, 47, 0, 34], [20, -60, 370, 210]), none);
// Phone on its side, game filling the screen: the real notch counts.
assert.deepEqual(insets(844, 390, side, [0, 0, 844, 390]), side);
// ...with bars at the sides: only the part that reaches over the game.
assert.deepEqual(insets(844, 390, side, [30, 0, 814, 390]), [17, 0, 17, 21]);
console.log('safe area: all passed');
