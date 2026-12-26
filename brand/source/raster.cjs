// Turns the SVG files of brand/ into the pictures the apps, the stores and the networks ask for.
//     node brand/source/raster.cjs        (needs Playwright with Chromium)
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const brand = path.join(__dirname, '..'), root = path.join(brand, '..'), read = f => fs.readFileSync(path.join(brand, f), 'utf8');
const T = JSON.parse(read('tokens.json')), face = fs.readFileSync(path.join(root, 'web/public/alexandria.woff2')).toString('base64');
const sets = path.join(root, 'App/Assets.xcassets'), pub = path.join(root, 'web/public');
const out = (dir, name) => { fs.mkdirSync(dir, { recursive: true }); return path.join(dir, name); };
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  const shot = async (file, w, h, body, o = {}) => {
    await p.setViewportSize({ width: w, height: h });
    await p.setContent(`<style>@font-face{font-family:A;src:url(data:font/woff2;base64,${face});font-weight:100 900}*{margin:0;box-sizing:border-box}body{width:${w}px;height:${h}px;overflow:hidden;font-family:A}svg{display:block}</style>${body}`);
    await p.evaluate(() => document.fonts.ready);
    await p.screenshot({ path: file, omitBackground: !!o.clear, ...(file.endsWith('.jpg') ? { type: 'jpeg', quality: 90 } : {}) });
  };
  const fit = (f, w, h = w) => read(f).replace(/ width="[\d.]+" height="[\d.]+"/, ` width="${w}" height="${h}"`);
  // iPhone: light, dark and tinted icons, and the launch mark.
  const icon = path.join(sets, 'AppIcon.appiconset');
  for (const [n, f] of [['icon', 'app-icon'], ['icon-dark', 'app-icon-dark'], ['icon-tinted', 'app-icon-tinted']]) await shot(out(icon, n + '.png'), 1024, 1024, fit(`icon/${f}.svg`, 1024));
  const look = v => [{ appearance: 'luminosity', value: v }], one = (filename, a) => ({ ...(a ? { appearances: look(a) } : {}), filename, idiom: 'universal', platform: 'ios', size: '1024x1024' });
  fs.writeFileSync(path.join(icon, 'Contents.json'), JSON.stringify({ images: [one('icon.png'), one('icon-dark.png', 'dark'), one('icon-tinted.png', 'tinted')], info: { author: 'xcode', version: 1 } }, null, 1) + '\n');
  const logo = path.join(sets, 'Logo.imageset'), images = [];
  for (const s of [1, 2, 3]) for (const [n, f, a] of [['logo', 'launch'], ['logo-dark', 'launch-dark', 'dark']]) { const name = `${n}@${s}x.png`; await shot(out(logo, name), 128 * s, 128 * s, fit(`icon/${f}.svg`, 128 * s), { clear: true }); images.push({ ...(a ? { appearances: look(a) } : {}), filename: name, idiom: 'universal', scale: `${s}x` }); }
  fs.writeFileSync(path.join(logo, 'Contents.json'), JSON.stringify({ images, info: { author: 'xcode', version: 1 } }, null, 1) + '\n');
  // Web.
  for (const s of [192, 512]) { await shot(path.join(pub, `icon-${s}.png`), s, s, fit('icon/app-icon-rounded.svg', s), { clear: true }); await shot(path.join(pub, `maskable-${s}.png`), s, s, fit('icon/maskable.svg', s)); }
  await shot(path.join(pub, 'apple-touch-icon.png'), 180, 180, fit('icon/app-icon.svg', 180));
  fs.copyFileSync(path.join(brand, 'icon/favicon.svg'), path.join(pub, 'favicon.svg')); fs.copyFileSync(path.join(brand, 'logo/symbol-moving.svg'), path.join(pub, 'logo.svg'));
  // Ready-made pictures, for programs that do not open SVG.
  const size = f => read(f).match(/viewBox="0 0 ([\d.]+) ([\d.]+)"/).slice(1).map(Number);
  for (const f of fs.readdirSync(path.join(brand, 'logo')).filter(f => f.endsWith('.svg') && !/moving|loading/.test(f))) { const [w, h] = size('logo/' + f), k = 1600 / Math.max(w, h); await shot(out(path.join(brand, 'logo/png'), f.replace('.svg', '.png')), Math.round(w * k), Math.round(h * k), fit('logo/' + f, Math.round(w * k), Math.round(h * k)), { clear: true }); }
  for (const f of ['app-icon', 'app-icon-dark', 'app-icon-tinted', 'app-icon-rounded']) await shot(out(path.join(brand, 'icon/png'), f + '.png'), 1024, 1024, fit(`icon/${f}.svg`, 1024), { clear: f.endsWith('rounded') });
  // Social pictures.
  const [g0, g1] = T.gradients.forest, bg = `background:linear-gradient(${g0},${g1})`, soc = path.join(brand, 'social');
  const mark = (s, st) => `<svg viewBox="0 0 800 800" width="${s}" height="${s}" style="${st}">${read('logo/symbol-on-dark.svg').replace(/<\/?svg[^>]*>|<title>.*?<\/title>/g, '')}</svg>`;
  const lock = (n, h, st = '') => { const [w, H] = size(`logo/${n}.svg`); return `<div style="${st}">${fit(`logo/${n}.svg`, w * h / H, h)}</div>`; };
  await shot(out(soc, 'avatar.png'), 1080, 1080, `<div style="${bg};width:100%;height:100%;display:grid;place-items:center">${mark(760, '')}</div>`);
  const wide = (w, h, k) => `<div style="${bg};width:100%;height:100%;position:relative;overflow:hidden;color:#fff;direction:rtl"><div style="position:absolute;left:${-h * (w / h < 2.5 ? .26 : .2)}px;top:${-h * (w / h < 2.5 ? .05 : .1)}px">${mark(h * (w / h < 2.5 ? 1.16 : 1.25), '')}</div><div style="position:absolute;right:${w * .065}px;top:50%;transform:translateY(-50%);width:${w * .46}px">${lock('wordmark-ar-on-dark', 200 * k, `margin-right:${-14 * k}px`)}<p style="font-size:${40 * k}px;font-weight:600;line-height:1.5;margin-top:${22 * k}px">يوميات أكلك، لقمة لقمة</p><p style="font-size:${25 * k}px;font-weight:400;line-height:1.6;color:#CFE3DA;margin-top:${8 * k}px" dir="ltr" align="right">Your food diary, bite by bite</p></div></div>`;
  await shot(path.join(pub, 'og.jpg'), 1200, 630, wide(1200, 630, 1)); fs.copyFileSync(path.join(pub, 'og.jpg'), path.join(soc, 'link-preview.jpg'));
  await shot(path.join(soc, 'banner.png'), 1500, 500, wide(1500, 500, .95)); await shot(path.join(soc, 'github.png'), 1280, 640, wide(1280, 640, 1.05));
  await b.close();
})();
