// Reveal each board in row-major order. For every click, compare the cells,
// colors and BFS distances as decoded by the actual two UI adapters.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { Engine } from '../apps/web/engine.mjs';

const { instance } = await WebAssembly.instantiate(
  readFileSync('target/wasm32-unknown-unknown/release/ripple.wasm')
);
const web = new Engine(instance.exports);
const seeds = [...Array.from({ length: 99 }, (_, i) => i), 0xffffffff];
const cases = [6, 8, 10].flatMap(size => seeds.map(seed => [size, seed]));
const traces = JSON.parse(execFileSync('target/NativeTrace', { input: JSON.stringify(cases) }));
for (const [test, [size, seed]] of cases.entries()) {
  web.reset(size, seed);
  for (let i = 0; i < size * size; i++) {
    const batch = web.reveal(i)
      .sort((a, b) => a.index - b.index)
      .map(e => [e.index, e.color, e.wave]);
    assert.deepEqual(batch, traces[test][i], `size ${size}, seed ${seed}, index ${i}`);
  }
}
web.dispose();
console.log(`Identical reveal events on ${cases.length} boards (WebAssembly and Swift).`);
