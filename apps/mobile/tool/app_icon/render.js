const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1024, height: 1024 } });
  for (const n of process.argv.slice(2)) {
    await p.goto('file:///tmp/icon/' + n + '.svg'); await p.waitForTimeout(300);
    await p.screenshot({ path: process.env.ICON_DIR + '/' + n + '.png', omitBackground: true });
  }
  await b.close();
})();
