const { chromium } = require('playwright');
const paths = process.argv.slice(2);
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 412, height: 892 }, deviceScaleFactor: Number(process.env.DSF || 1), storageState: '/tmp/shots/state.json' });
  const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
  await ctx.route('http://127.0.0.1:8000/**', async r => {
    if (r.request().method() === 'OPTIONS') return r.fulfill({ status: 204, headers: cors });
    const resp = await r.fetch();
    await r.fulfill({ response: resp, headers: { ...resp.headers(), ...cors } });
  });
  const p = await ctx.newPage();
  p.on('console', m => { if (m.type() === 'error') console.log('ERR', m.text()); });
  await p.goto('http://127.0.0.1:8080/#/home'); await p.waitForTimeout(5000);
  for (const spec of paths) {
    const [path, name, scroll] = spec.split('|');
    await p.evaluate(h => { location.hash = h; }, path); await p.waitForTimeout(3500);
    if (scroll) { await p.mouse.move(206, 500); await p.mouse.wheel(0, Number(scroll)); await p.waitForTimeout(1200); }
    await p.screenshot({ path: `/tmp/shots/${name}.png` });
  }
  await ctx.storageState({ path: '/tmp/shots/state.json' });
  await b.close();
})();
