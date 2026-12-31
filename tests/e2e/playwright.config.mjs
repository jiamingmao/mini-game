import { existsSync } from 'node:fs';
import { defineConfig } from '@playwright/test';

const hasChrome = existsSync('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome');

export default defineConfig({
  outputDir: '../../target/e2e',
  use: {
    channel: process.env.RIPPLE_BROWSER_CHANNEL || (hasChrome ? 'chrome' : undefined),
    offline: true,
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
  },
});
