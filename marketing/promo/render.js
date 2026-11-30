// Render the Aftergrid vertical promos: frames from promo.html (window.render(t)) -> H.264 + a synthesized sound bed.
//   node marketing/promo/render.js [ai|open|installer ...]      (default: all three)
// Serves the repo root (screenshots, portal fonts/art, marketing/foot footage) on :8844 while it runs.
// Output: marketing/out/promo-<name>.mp4 (1080x1920, 30 fps, 15 s) + a poster frame.
const { chromium } = require('playwright')
const http = require('http'), fs = require('fs'), path = require('path'), { execFileSync } = require('child_process')
const ROOT = path.resolve(__dirname, '../..'), OUT = path.join(ROOT, 'marketing/out'), FPS = 30, SECS = 15
const NAMES = { ai: 'no-signal-still-answers', open: 'open-source', installer: 'one-file-one-stick' }
// scene cuts, for the whoosh accents in the sound bed
const CUTS = { ai: [2.4, 9.3, 12.3, 13.8], open: [2.4, 8.1, 11.5], installer: [2.2, 5.0, 7.2, 9.3, 12.5] }
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.woff2': 'font/woff2' }

const server = http.createServer((req, res) => {
  const p = path.join(ROOT, decodeURIComponent(req.url.split('?')[0]))
  if (!p.startsWith(ROOT) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); return res.end() }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(p)] || 'application/octet-stream' }); fs.createReadStream(p).pipe(res)
})

;(async () => {
  const which = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(NAMES)
  await new Promise(r => server.listen(8844, '127.0.0.1', r))
  fs.mkdirSync(OUT, { recursive: true })
  const browser = await chromium.launch()
  for (const v of which) {
    const dir = path.join(OUT, `frames-${v}`); fs.mkdirSync(dir, { recursive: true })
    const page = await browser.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 })
    page.on('pageerror', e => console.error(v, 'page error:', e.message))
    await page.goto(`http://127.0.0.1:8844/marketing/promo/promo.html?v=${v}`)
    await page.evaluate(() => window.ready)
    const n = FPS * SECS
    for (let f = 0; f < n; f++) {
      await page.evaluate(async t => { await window.render(t) }, f / FPS)
      await page.screenshot({ path: path.join(dir, String(f).padStart(4, '0') + '.jpg'), type: 'jpeg', quality: 92 })
      if (f % 90 === 0) process.stdout.write(`${v} ${f}/${n}\r`)
    }
    await page.close()
    const wav = path.join(OUT, `promo-${v}.wav`), mp4 = path.join(OUT, `promo-${NAMES[v]}.mp4`)
    execFileSync('python3', [path.join(__dirname, 'sound.py'), wav, String(SECS), CUTS[v].join(',')])
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', path.join(dir, '%04d.jpg'), '-i', wav,
      '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-pix_fmt', 'yuv420p', '-profile:v', 'high', '-movflags', '+faststart',
      '-c:a', 'aac', '-b:a', '160k', '-shortest', mp4])
    fs.copyFileSync(path.join(dir, String(FPS * 1).padStart(4, '0') + '.jpg'), path.join(OUT, `promo-${NAMES[v]}-poster.jpg`))
    console.log(`\n✓ ${path.relative(ROOT, mp4)}`)
  }
  await browser.close(); server.close()
})()
