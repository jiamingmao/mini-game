// The board is drawn once when idle. Invisible buttons supply the matching
// pointer targets, keyboard navigation, focus rings and screen reader labels.
const canvas = document.querySelector('canvas');
const ctx = canvas.getContext('2d');
const cells = document.querySelector('#cells');
const sprites = [...document.querySelectorAll('#sprites img')];
const sizeSelect = document.querySelector('select');
const message = document.querySelector('#message');
const sound = document.querySelector('#sound');
const dialog = document.querySelector('dialog');
const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
const colors = ['未揭开', '粉色', '蓝色', '薄荷绿', '金色'];
const glow = ['', '#ff8bb8', '#7deeff', '#87ffda', '#ffdf7a'];
const waveTime = 85;
const popTime = 350;

let engine;
let size;
let reveals = [];
let hovered = -1;
let frame = 0;
let audio;

function draw(now) {
  frame = 0;
  const step = canvas.width / size;
  let moving = false;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  for (let i = 0; i < size * size; i++) {
    const reveal = reveals[i];
    const elapsed = reveal ? now - reveal.start : -1;
    const color = elapsed >= 0 ? reveal.color : 0;
    const x = (i % size + 0.5) * step;
    const y = (Math.floor(i / size) + 0.5) * step;
    let scale = 1;
    if (reveal && elapsed < popTime) moving = true;
    if (!reveal && i === hovered) {
      scale = reducedMotion.matches ? 1 : 1.045;
      ring(x, y, step * .456, step * .028, '#aebdff', .95);
    }
    if (color && elapsed < popTime) {
      const t = elapsed / popTime;
      scale = 1 - .3 * (1 - t) ** 3 * Math.cos(10 * t);
      ring(x, y, step * (.4 + .17 * t), step * .042 * (1 - t), glow[color], 1 - t);
    }
    const width = scale * step;
    ctx.drawImage(sprites[color], x - width / 2, y - width / 2, width, width);
  }
  if (moving) requestDraw();
}

function ring(x, y, radius, width, color, opacity) {
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, Math.PI * 2);
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.globalAlpha = opacity;
  ctx.stroke();
  ctx.globalAlpha = 1;
}

function requestDraw() {
  if (!frame) frame = requestAnimationFrame(draw);
}

function resize() {
  const pixels = Math.round(canvas.getBoundingClientRect().width * devicePixelRatio);
  if (pixels !== canvas.width) {
    canvas.width = canvas.height = pixels;
    ctx.imageSmoothingQuality = 'high';
  }
  requestDraw();
}

function label(index, color) {
  const row = Math.floor(index / size) + 1;
  const column = index % size + 1;
  return `第${row}行，第${column}列，${colors[color]}`;
}

function newBoard(side, seed) {
  engine.reset(side, seed);
  size = side;
  hovered = -1;
  reveals = [];
  const dimensions = `${size} × ${size}`;
  document.querySelector('#dimensions').textContent = dimensions;
  sizeSelect.value = String(size);
  cells.style.gridTemplateColumns = cells.style.gridTemplateRows = `repeat(${size}, 1fr)`;
  const buttons = Array.from({ length: size * size }, (_, index) => {
    const button = document.createElement('button');
    button.tabIndex = index === 0 ? 0 : -1;
    button.setAttribute('aria-label', label(index, 0));
    button.addEventListener('click', () => reveal(index));
    button.addEventListener('pointerenter', event => {
      if (event.pointerType !== 'touch') {
        hovered = index;
        requestDraw();
      }
    });
    button.addEventListener('focus', () => {
      cells.querySelector('[tabindex="0"]').tabIndex = -1;
      button.tabIndex = 0;
    });
    button.addEventListener('keydown', event => {
      const move = {
        ArrowLeft: index % size > 0 ? -1 : 0,
        ArrowRight: index % size < size - 1 ? 1 : 0,
        ArrowUp: -size, ArrowDown: size,
      }[event.key];
      if (move !== undefined) {
        event.preventDefault();
        cells.children[index + move]?.focus();
      }
    });
    return button;
  });
  cells.replaceChildren(...buttons);
  message.textContent = `已生成 ${dimensions} 棋盘`;
  requestDraw();
}

function reveal(index) {
  const events = engine.reveal(index);
  if (!events.length) return;
  const now = performance.now();
  for (const { index, color, wave } of events) {
    const start = reducedMotion.matches ? now - popTime : now + wave * waveTime;
    reveals[index] = { color, start };
    cells.children[index].setAttribute('aria-label', label(index, color));
    cells.children[index].setAttribute('aria-disabled', 'true');
  }
  message.textContent = `揭开了 ${events.length} 颗${colors[events[0].color]}小球`;
  requestDraw();
  if (sound.getAttribute('aria-pressed') === 'true') playPop();
}

// A short bubble sound made on demand, with no audio downloads or timers.
function playPop() {
  if (!window.AudioContext) return;
  audio ??= new AudioContext();
  if (audio.state === 'suspended') audio.resume();
  const time = audio.currentTime;
  const tone = audio.createOscillator();
  const volume = audio.createGain();
  tone.frequency.setValueAtTime(360, time);
  tone.frequency.exponentialRampToValueAtTime(840, time + .065);
  volume.gain.setValueAtTime(0, time);
  volume.gain.linearRampToValueAtTime(.11, time + .006);
  volume.gain.exponentialRampToValueAtTime(.0001, time + .14);
  tone.connect(volume).connect(audio.destination);
  tone.start(time);
  tone.stop(time + .15);
}

async function start() {
  const [{ instance }] = await Promise.all([
    WebAssembly.instantiate(wasm),
    ...sprites.map(sprite => sprite.decode()),
  ]);
  engine = new Engine(instance.exports);
  newBoard(8, 4);
  resize();
  new ResizeObserver(resize).observe(canvas);
  window.addEventListener('resize', resize);
  window.addEventListener('pagehide', event => {
    if (!event.persisted) engine.dispose();
  });
  cells.addEventListener('pointerleave', () => {
    hovered = -1;
    requestDraw();
  });
  document.querySelector('#help').onclick = () => dialog.showModal();
  dialog.onclick = event => {
    if (event.target !== dialog) return;
    const { left, right, top, bottom } = dialog.getBoundingClientRect();
    if (event.clientX < left || event.clientX > right ||
        event.clientY < top || event.clientY > bottom) dialog.close();
  };
  document.querySelector('#shuffle').onclick = () => newBoard(size);
  sizeSelect.onchange = () => newBoard(Number(sizeSelect.value));
  sound.onclick = () => {
    const enabled = sound.getAttribute('aria-pressed') !== 'true';
    sound.setAttribute('aria-pressed', String(enabled));
    sound.title = enabled ? '关闭音效' : '开启音效';
    if (enabled) playPop();
  };
}

start().catch(error => {
  document.querySelector('#hint').textContent = '棋盘加载失败，请用支持 WebAssembly 的浏览器重新打开。';
  console.error(error);
});
