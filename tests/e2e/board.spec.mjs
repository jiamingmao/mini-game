import { test, expect } from '@playwright/test';

const game = new URL('../../target/Ripple.html', import.meta.url).href;
const cells = page => page.getByRole('group', { name: '棋盘' }).getByRole('button');
const sizeMenu = page => page.getByRole('combobox', { name: '棋盘大小' });
const opened = page => page.locator('#cells button[aria-disabled="true"]');

async function expectClosed(page, size) {
  await expect(sizeMenu(page)).toHaveValue(String(size));
  await expect(cells(page)).toHaveCount(size * size);
  await expect(page.getByRole('button', { name: /未揭开$/ })).toHaveCount(size * size);
  await expect(opened(page)).toHaveCount(0);
}

test.beforeEach(async ({ page }) => {
  await page.goto(game);
  await expect(cells(page)).toHaveCount(64);
});

test.afterEach(async ({ page }) => {
  expect(await page.pageErrors()).toEqual([]);
});

test('离线打开后棋盘完整可见，64 颗球都未揭开', async ({ page }) => {
  await expectClosed(page, 8);
  await expect(page.locator('canvas')).toBeInViewport({ ratio: 1 });
  await expect(cells(page).first()).toHaveAccessibleName('第1行，第1列，未揭开');
  await expect(cells(page).last()).toHaveAccessibleName('第8行，第8列，未揭开');
});

// Labels change synchronously. Sample the canvas itself to verify the player
// sees each wave, without a screenshot baseline tied to a display or font.
async function centers(page) {
  return page.locator('canvas').evaluate(canvas => {
    const ctx = canvas.getContext('2d');
    const step = canvas.width / 8;
    return Array.from({ length: 64 }, (_, i) => {
      const x = (i % 8 + 0.5) * step;
      const y = (Math.floor(i / 8) + 0.5) * step;
      return Array.from(ctx.getImageData(x, y, 1, 1).data);
    });
  });
}

async function freezeAnimation(page) {
  await expect.poll(async () => (await centers(page)).every(pixel => pixel[3] === 255)).toBe(true);
  await page.clock.install({ time: new Date('2026-01-01T00:00:00Z') });
  await page.clock.pauseAt(new Date('2026-01-01T00:01:00Z'));
  return centers(page);
}

async function expectPainted(page, initial, indices) {
  const current = await centers(page);
  // Image interpolation can shift a channel by a few levels between frames.
  const changed = current.flatMap((pixel, i) => {
    const differs = pixel.some((value, channel) => Math.abs(value - initial[i][channel]) > 12);
    return differs ? [i] : [];
  });
  expect(changed).toEqual([...indices].sort((a, b) => a - b));
}

test('点击左上角，Canvas 按四向最短距离分五波揭开，停在不同颜色处', async ({ page }) => {
  const initial = await freezeAnimation(page);
  await cells(page).first().click();
  const visible = [];
  for (const wave of [[0], [1, 8], [9], [10, 17], [18, 25]]) {
    // Inspect a frame inside each 85 ms interval, away from its boundary.
    await page.clock.runFor(visible.length ? 85 : 40);
    visible.push(...wave);
    await expectPainted(page, initial, visible);
  }
  await page.clock.runFor(500);
  await expectPainted(page, initial, visible);
  await expect(opened(page)).toHaveCount(8);
  await expect(page.getByRole('button', { name: /粉色$/ })).toHaveCount(8);
  await expect(page.locator('#message')).toHaveText('揭开了 8 颗粉色小球');
});

test('仅斜向相邻的蓝球分开揭开，重复点击已开的球不改变棋盘', async ({ page }) => {
  const balls = cells(page);
  await balls.nth(24).click();
  await expect(opened(page)).toHaveCount(1);
  await expect(balls.nth(24)).toHaveAccessibleName('第4行，第1列，蓝色');
  await expect(balls.nth(33)).toBeEnabled();
  await balls.nth(33).click();
  await expect(balls.nth(33)).toHaveAccessibleName('第5行，第2列，蓝色');
  await expect(balls.nth(34)).toHaveAccessibleName('第5行，第3列，蓝色');
  // A real pointer can still hit an aria-disabled cell.
  const { x, y, width, height } = await balls.nth(24).boundingBox();
  await page.mouse.click(x + width / 2, y + height / 2);
  await expect(opened(page)).toHaveCount(3);
  await expect(page.locator('#message')).toHaveText('揭开了 2 颗蓝色小球');
});

test('快速点击两个区域，两次动画均能播完且互不覆盖', async ({ page }) => {
  const initial = await freezeAnimation(page);
  await cells(page).first().click();
  await page.clock.runFor(40);
  await cells(page).nth(2).click();
  await page.clock.runFor(800);
  await expectPainted(page, initial, [0, 1, 2, 3, 8, 9, 10, 17, 18, 25]);
  await expect(page.getByRole('button', { name: /粉色$/ })).toHaveCount(8);
  await expect(page.getByRole('button', { name: /蓝色$/ })).toHaveCount(2);
});

test('从内部向四个方向传播，全部揭开后保留原来的颜色和位置', async ({ page }) => {
  const balls = cells(page);
  await balls.nth(12).click();
  await expect(opened(page)).toHaveCount(9);
  for (const index of [4, 11, 13, 20]) {
    await expect(balls.nth(index)).toHaveAccessibleName(/金色$/);
  }

  const hidden = page.getByRole('button', { name: /未揭开$/ });
  let remaining = await hidden.count();
  while (remaining > 0) {
    await hidden.first().click();
    const next = await hidden.count();
    expect(next).toBeLessThan(remaining);
    remaining = next;
  }
  await expect(opened(page)).toHaveCount(64);
  const colors = await balls.evaluateAll(buttons =>
    buttons.map(button => button.getAttribute('aria-label').split('，').at(-1)[0]).join(''));
  expect(colors.match(/.{8}/g)).toEqual([
    '粉粉蓝蓝金金蓝蓝', '粉粉粉金金金薄薄', '金粉粉金金金金粉', '蓝粉金薄蓝蓝粉粉',
    '金蓝蓝薄蓝蓝蓝粉', '薄金金薄薄蓝薄薄', '金薄金薄薄金粉粉', '薄薄金薄蓝蓝粉粉',
  ]);
});

test('动画中换一盘，旧棋盘的波次不会再出现', async ({ page }) => {
  const initial = await freezeAnimation(page);
  await cells(page).first().click();
  await page.clock.runFor(120);
  await expectPainted(page, initial, [0, 1, 8]);
  await page.getByRole('button', { name: '换一盘' }).click();
  await page.clock.runFor(1000);
  await expectClosed(page, 8);
  await expectPainted(page, initial, []);
  await cells(page).last().click();
  await expect(cells(page).last()).toBeDisabled();
});

test('键盘可进入棋盘、在边缘停下并用空格和回车揭开', async ({ page }) => {
  await page.getByRole('button', { name: '玩法说明' }).focus();
  for (const key of ['Tab', 'ArrowLeft', 'ArrowUp']) await page.keyboard.press(key);
  await expect(cells(page).first()).toBeFocused();
  await page.keyboard.press('Space');
  await expect(opened(page)).toHaveCount(8);
  for (const key of ['ArrowRight', 'ArrowRight', 'ArrowDown']) await page.keyboard.press(key);
  await expect(cells(page).nth(10)).toBeFocused();
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Enter');
  await expect(opened(page)).toHaveCount(10);
  await expect(cells(page).nth(2)).toHaveAccessibleName('第1行，第3列，蓝色');
});

test('帮助和音效控件不会清空已揭开的区域', async ({ page }) => {
  const sound = page.getByRole('button', { name: '音效' });
  await sound.click();
  await expect(sound).toHaveAttribute('aria-pressed', 'false');
  await cells(page).first().click();
  await page.getByRole('button', { name: '玩法说明' }).click();
  const dialog = page.getByRole('dialog', { name: '怎么玩' });
  await expect(dialog).toBeVisible();
  await dialog.getByRole('button', { name: '知道了' }).click();
  await expect(dialog).toBeHidden();
  await sound.click();
  await expect(sound).toHaveAttribute('aria-pressed', 'true');
  await expect(opened(page)).toHaveCount(8);
});

test.describe('触屏', () => {
  test.use({
    viewport: { width: 390, height: 844 },
    hasTouch: true,
    isMobile: true,
    deviceScaleFactor: 2,
    contextOptions: { reducedMotion: 'reduce' },
  });

  test('减少动态效果时首帧揭开整个区域，旋转屏幕后仍能点中右下角', async ({ page }) => {
    const initial = await freezeAnimation(page);
    await cells(page).first().tap();
    await expect(cells(page).first()).toBeDisabled();
    await page.clock.runFor(40);
    await expectPainted(page, initial, [0, 1, 8, 9, 10, 17, 18, 25]);
    await page.setViewportSize({ width: 844, height: 390 });
    await page.clock.runFor(40);
    await expect(page.locator('canvas')).toBeInViewport({ ratio: 1 });
    await cells(page).last().tap();
    await expect(cells(page).last()).toHaveAccessibleName('第8行，第8列，粉色');
    await expect(opened(page)).toHaveCount(12);
  });

  test('切换 6、10、8 三种尺寸时清空状态，边角球均可触摸', async ({ page }) => {
    for (const size of [6, 10, 8]) {
      await sizeMenu(page).selectOption(String(size));
      await expectClosed(page, size);
      await expect(cells(page).last()).toBeInViewport({ ratio: 1 });
      await cells(page).last().tap();
      await expect(cells(page).last()).toBeDisabled();
    }
  });
});
