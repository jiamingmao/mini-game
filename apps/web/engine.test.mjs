import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { Engine } from './engine.mjs';

const wasm = await readFile('target/wasm32-unknown-unknown/release/ripple.wasm');
const { instance } = await WebAssembly.instantiate(wasm);

test('the first click produces five waves and never repeats', () => {
  const engine = new Engine(instance.exports);
  engine.reset(8, 4);
  const events = engine.reveal(0);
  assert.deepEqual(engine.reveal(8), []);
  assert.deepEqual(events, [
    { index: 0, color: 1, wave: 0 },
    { index: 8, color: 1, wave: 1 },
    { index: 1, color: 1, wave: 1 },
    { index: 9, color: 1, wave: 2 },
    { index: 17, color: 1, wave: 3 },
    { index: 10, color: 1, wave: 3 },
    { index: 25, color: 1, wave: 4 },
    { index: 18, color: 1, wave: 4 },
  ]);
  assert.throws(() => engine.reset(0, 1), RangeError);
  assert.deepEqual(engine.reveal(0), []);
  engine.reset(8, 4);
  assert.deepEqual(engine.reveal(0), events);
  engine.dispose();
});

test('each cell can be revealed exactly once at every UI size', () => {
  const engine = new Engine(instance.exports);
  for (const size of [6, 8, 10]) {
    engine.reset(size, 0xffffffff);
    const indices = Array.from({ length: size * size }, (_, i) => i);
    const events = indices.flatMap(i => engine.reveal(i));
    assert.deepEqual(events.map(e => e.index).sort((a, b) => a - b), indices);
    assert.ok(events.every(e => e.color >= 1 && e.color <= 4));
  }
  engine.dispose();
});
