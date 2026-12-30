// Run by render.py. Use the actual game's canvas, including its embedded pixel atlas.
// The capture hook is installed only in the build process, never in the TGUI bundle.
const { readFileSync } = require('node:fs');
const { chromium } = require('playwright');
const ts = require('../../tgui/node_modules/typescript');

// This function runs inside createFountain and uses its drawing primitives directly.
async function exportLayers() {
  await Promise.all([hardware.decode(), pig.decode()]);
  const frames = {};
  const reference = {};
  const png = () => c.canvas.toDataURL('image/png').split(',')[1];
  function begin() {
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, c.canvas.width, c.canvas.height);
    c.scale(scale, scale);
    c.globalAlpha = 1;
    c.imageSmoothingEnabled = false;
  }
  function layer(name, count, delay, draw) {
    const images = [];
    for (let frame = 0; frame < count; frame++) {
      begin();
      draw(frame * delay / 10, frame);
      images.push(png());
    }
    frames[name] = { images, delay };
  }
  // Recover the pigment mask and the fixed highlights from two passes of
  // the same shader. BYOND can then colour the base without tinting the shine.
  function pigmentLayers(name, count, draw) {
    for (const [suffix, ink] of [['', 255], ['_black', 0]]) {
      layer(name + suffix, count, 1, (t) => {
        dye[100] = [ink, ink, ink];
        draw(t, dye[100]);
      });
    }
  }
  const sample = (id) => ({ id, start: 0, n: 50, duration: 2, end: 2 });
  const mixture = (id) => ({ [id]: capacity });
  const top = height(capacity);

  layer('blank', 1, 1, () => {});
  layer('standby', 1, 1, () => {
    glass = false;
    paint();
  });
  glass = true;
  layer('cabinet', 1, 1, () => tile(0, 0));
  for (const kind of ['paper', 'glass']) {
    cupMaterial = kind;
    layer(kind, 1, 1, () => {
      oval(C, 76, 27, 3, '#06131dc4');
      glow(C, 76, 30, 4, tint(dye[3], white, 0.16), 0.23);
      cupBack();
    });
    layer(kind === 'paper' ? 'paper_crest' : 'crest', 1, 1, () => cupFront(0, top));
    if (kind === 'paper') layer('paper_low', 1, 1, () => cupFront(0, FLOOR - 4.4));
  }
  layer('spout', 1, 1, () => spout(0, undefined, '#ffffff'));
  layer('open', 1, 1, () => spout(2, sample(1), '#f9fff3'));
  // Sample the 950 ms celebration at frame centres, then finish on clear glass.
  layer('full', 20, 0.5, (t) => lights(t, 0, t + 0.025, dye[3]));
  layer('lights', 6, 1, (t) => lights(t, 1, 99, [255, 255, 255]));
  pigmentLayers('fill', 1, (t) => {
    const mix = mixture(100);
    drink(t, mix, flavor(mix), top, 0, undefined, 99, 99);
  });
  for (const key of Object.keys(fizz)) {
    const id = Number(key);
    layer('gas_' + key, 6, 2, (t) => bubbles(t, mixture(id), top, () => top, 0, undefined));
  }
  for (const id of [4, 22, 26]) {
    layer('air_' + id, 8, 2, (t) => above(t, mixture(id), top));
  }
  for (const id of [6, 23, 24, 25, 27, 28, 29, 30, 31, 32]) {
    layer('depth_' + id, 6, 2, (t) => depthEffects(t, mixture(id), top, 0, undefined, 99));
  }
  for (const id of [5, 8, 9, 10, 13, 15, 16, 22, 23, 26, 29]) {
    layer('edge_' + id, 1, 1, () => edge(0, mixture(id), top, 0));
  }
  for (const key of Object.keys(juiceArt)) {
    // All five share the same centre here. The monitor distributes them in serving order.
    layer('slice_' + key, 1, 1, () => {
      slices.clear();
      slices.set(Number(key), { lane: 0, born: -1 });
      pulp(0, mixture(Number(key)), top, 0);
    });
  }
  slices.clear();
  layer('ice_single', 6, 2, (t) => {
    floatingIce(t, mixture(5), top, 0, () => top);
  });
  layer('ice', 6, 2, (t) => {
    floatingIce(t, { 1: capacity - 5, 3: 5 }, top, 0, () => top);
  });
  for (const n of [5, 15, 30]) {
    layer('pile_' + n, 1, 1, (t) => {
      const mix = { 3: n };
      drink(t, mix, flavor(mix), height(n), 0, undefined, 99, 99);
    });
  }
  pigmentLayers('jet', 6, (t) => {
    shots = [sample(100)];
    jet(t + 0.33, FLOOR);
  });
  pigmentLayers('splash', 6, (t, ink) => splash(top, sample(100), 0.3 + t, 0, 1, ink));
  for (const id of [3, 29, 31]) {
    layer('jet_' + id, 6, 1, (t) => {
      shots = [sample(id)];
      jet(t + 0.33, FLOOR);
    });
  }
  shots = [];
  for (const [name, mix] of Object.entries({
    empty: {}, water: { 1: 50 }, cola: { 7: 50 }, coffee: { 22: 50 },
    menthol: { 26: 50 }, mint: { 31: 30, 26: 15, 3: 5 },
    paper_empty: {}, paper_cola: { 7: 10 },
  })) {
    cupMaterial = name.startsWith('paper_') ? 'paper' : 'glass';
    capacity = cupMaterial === 'paper' ? 10 : 50;
    contents = settled = mix;
    clock = 0;
    paint();
    reference[name] = { png: png(), color: flavor(mix).base.map(round) };
  }
  return { frames, reference, palette: sodaColors.map((_, i) => dye[i]) };
}

async function main() {
  const root = 'tgui/packages/tgui';
  const src = readFileSync(root + '/interfaces/DinerSodaFountain.ts', 'utf8');
  const wings = readFileSync(root + '/assets/diner-supply-wings.svg').toString('base64');
  const hardware = readFileSync(root + '/assets/diner-soda-fountain.svg').toString('base64');
  const hook = 'const styles = getComputedStyle(c.canvas)';
  if (!src.includes(hook)) throw new Error('Review the soda canvas before exporting its layers');
  const instrumented = src.replace(hook, () => 'window.capture = ' + exportLayers.toString() + ';\n' + hook);
  const compiled = ts.transpileModule(instrumented, {
    compilerOptions: { target: ts.ScriptTarget.ES2022, module: ts.ModuleKind.CommonJS },
  }).outputText;
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_PATH || undefined,
    args: ['--disable-gpu', '--disable-background-networking'],
  });
  try {
    const page = await browser.newPage({ reducedMotion: 'no-preference' });
    await page.setContent('<canvas width="232" height="174"></canvas>');
    await page.addScriptTag({ content: 'window.exports = {};\n' + compiled });
    const data = await page.evaluate(async ({ hardware, wings }) => {
      const canvas = document.querySelector('canvas');
      canvas.style.setProperty('--soda-mark', 'url(data:image/svg+xml;base64,' + wings + ')');
      canvas.style.setProperty('--soda-fountain', 'url(data:image/svg+xml;base64,' + hardware + ')');
      const fountain = window.exports.createFountain(canvas.getContext('2d'));
      const result = await window.capture();
      fountain.dispose();
      return result;
    }, { hardware, wings });
    process.stdout.write(JSON.stringify(data));
  } finally {
    await browser.close();
  }
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
