// Pack all resources into a single file that also works over file://.
import { readFileSync, writeFileSync } from 'node:fs';

const text = name => readFileSync(new URL(name, import.meta.url), 'utf8');
const base64 = path => readFileSync(path).toString('base64');
const wasm = 'target/wasm32-unknown-unknown/release/ripple.wasm';
const resources = {
  css: text('style.css'),
  wasm: base64(wasm),
  engine: text('engine.mjs'),
  app: text('app.js'),
};

const html = text('index.template.html').replace(/{{([\w.]+)}}/g, (_, name) => {
  if (name.endsWith('.png')) return 'data:image/png;base64,' + base64('assets/' + name);
  if (!(name in resources)) throw new Error('Missing resource: ' + name);
  return resources[name];
});
writeFileSync('target/Ripple.html', html);
console.log('Built target/Ripple.html');
