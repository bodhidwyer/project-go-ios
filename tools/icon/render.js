// Renders the SVGs from make_icon.py to 1024 px PNGs with headless Chromium.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  for (const name of ['light', 'dark', 'tinted', 'watch']) {
    const svg = fs.readFileSync(path.join(__dirname, `${name}.svg`), 'utf8');
    await page.setContent(`<html><body style="margin:0;background:#000">${svg}</body></html>`);
    await page.screenshot({ path: path.join(__dirname, `${name}.png`), clip: { x: 0, y: 0, width: 1024, height: 1024 } });
  }
  await browser.close();
})();
