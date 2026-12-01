// Render the X Article images: node marketing/promo/article.js -> marketing/out/x-article/*.png
const { chromium } = require('playwright'); const http = require('http'), fs = require('fs'), path = require('path')
const ROOT = path.resolve(__dirname, '../..'), OUT = path.join(ROOT, 'marketing/out/x-article')
const T = { '.html': 'text/html', '.png': 'image/png', '.jpg': 'image/jpeg', '.woff2': 'font/woff2' }
const SCENES = ['cover', 'home', 'ask', 'sources', 'firstaid', 'maps', 'maker', 'build']
const srv = http.createServer((q, r) => { const p = path.join(ROOT, decodeURIComponent(q.url.split('?')[0])); if (!p.startsWith(ROOT) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { r.writeHead(404); return r.end() } r.writeHead(200, { 'Content-Type': T[path.extname(p)] || 'application/octet-stream' }); fs.createReadStream(p).pipe(r) })
;(async () => {
  await new Promise(r => srv.listen(8846, '127.0.0.1', r)); fs.mkdirSync(OUT, { recursive: true })
  const b = await chromium.launch()
  for (const [i, s] of SCENES.entries()) {
    const p = await b.newPage({ viewport: { width: 1600, height: 900 } })
    await p.goto(`http://127.0.0.1:8846/marketing/promo/article.html?s=${s}`); await p.evaluate(() => window.ready)
    const [w, h] = await p.evaluate(() => window.SIZE); await p.setViewportSize({ width: w, height: h }); await p.waitForTimeout(150)
    await p.screenshot({ path: path.join(OUT, `${String(i).padStart(2, '0')}-${s}.png`) }); await p.close()
  }
  await b.close(); srv.close(); console.log(fs.readdirSync(OUT).join(' '))
})()
