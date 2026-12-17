import type { SodaScene } from './DinerSodaScene';

type Mix = Record<number, number>;
type Shot = {
  id: number;
  n: number;
  start: number;
  duration: number;
  end: number;
};
const sum = (mix: Mix) => Object.values(mix).reduce((a, b) => a + b, 0);

// Indexed by the dispenser's artwork numbers, independent of shelf order.
export const sodaColors =
  ' 96e6ff 56e7ef c1c6ff aa5c23 e99033 ffe53b a63a17 e53c3b ade642 61d99d ad70fb ff3849 5ade58 f9ab50 37d6e0 f7762c 902e12 0 0 0 0 7f4b39 fff7ce f22636 97ea4b 5bf8d7 ff9916 ffce3c fffbda bb3120 c91850 8b1531 a4cbee'
    .split(' ')
    .map((v) => `#${v}`);

// Draw on a fixed two-pixel grid. Only the guest window magnifies this layer.
export function createFountain(
  ctx: CanvasRenderingContext2D,
  onActive?: (art?: number) => void,
) {
  const pig = new Image();
  let contents: Mix = {},
    glass = false,
    capacity = 50;
  let lastEvent: number | undefined;
  const scale = 2,
    W = 116,
    H = 87,
    C = 58,
    RIM = 25,
    FLOOR = 74,
    NOZZLE = 13;
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const { sin, cos, min, max, sqrt, round, floor, abs, PI, exp } = Math;
  const clamp = (x: number) => max(0, min(1, x));
  const ease = (t: number) => clamp(t) ** 2 * (3 - 2 * clamp(t));
  const rand = (i: number) => {
    const x = sin(i * 781.38 + 31.75) * 9726.32;
    return x - floor(x);
  };
  const lerp = (a: number, b: number, f: number) => a + (b - a) * f;
  const rgb = (s: string) =>
    [1, 3, 5].map((i) => parseInt(s.slice(i, i + 2), 16));
  const tone = (a: number[], b: number[], f: number) =>
    a.map((v, i) => lerp(v, b[i], f));
  const tint = (a: number[], b: number[], f: number) =>
    `rgb(${tone(a, b, clamp(f)).map(round).join(',')})`;
  const white = [255, 251, 225],
    shade = [24, 11, 45];
  const dye: Record<number, number[]> = Object.fromEntries(
    sodaColors.map((s, i) => [i, s.length === 7 ? rgb(s) : [190, 205, 225]]),
  );
  dye[7] = [192, 63, 12];
  dye[8] = [225, 27, 65];
  dye[15] = [30, 213, 225];
  dye[24] = [255, 14, 53];
  dye[22] = [114, 53, 28];
  let c = ctx;
  const box = (
    x: number,
    y: number,
    w: number,
    h: number,
    t: string | CanvasGradient,
  ) => {
    c.fillStyle = t;
    c.fillRect(x, y, w, h);
  };
  const px = (
    x: number,
    y: number,
    w: number,
    h: number,
    t: string | CanvasGradient,
  ) => box(round(x), round(y), round(w), round(h), t);
  const line = (
    x: number,
    y: number,
    u: number,
    v: number,
    t: string,
    width = 1,
  ) => {
    c.strokeStyle = t;
    c.lineWidth = width;
    c.beginPath();
    c.moveTo(x, y);
    c.lineTo(u, v);
    c.stroke();
  };
  const oval = (x: number, y: number, a: number, b: number, t: string) => {
    c.beginPath();
    c.ellipse(x, y, a, b, 0, 0, PI * 2);
    c.fillStyle = t;
    c.fill();
  };
  const grad = (
    x: number,
    y: number,
    w: number,
    h: number,
    palette: string[],
  ) => {
    const g = c.createLinearGradient(x, y, x + w, y + h);
    palette.forEach((v, i) => {
      g.addColorStop(i / (palette.length - 1), v);
    });
    return g;
  };
  const glow = (
    x: number,
    y: number,
    rx: number,
    ry: number,
    col: string,
    intensity = 1,
    core = 0,
  ) => {
    if (intensity <= 0.01) return;
    c.save();
    c.globalAlpha = clamp(intensity);
    c.translate(x, y);
    c.scale(rx, ry);
    const g = c.createRadialGradient(0, 0, 0, 0, 0, 1);
    g.addColorStop(core, col);
    const fade = !core
      ? 'transparent'
      : col.startsWith('#')
        ? `${col}00`
        : col.replace('rgb(', 'rgba(').replace(')', ',0)');
    g.addColorStop(1, fade);
    box(-1, -1, 2, 2, g);
    c.restore();
  };
  const steel = [
    '#243c48',
    '#688889',
    '#eafae4',
    '#a7c7bb',
    '#48616a',
    '#233c49',
    '#759696',
    '#365661',
    '#172d38',
  ];
  const trim = [
    '#596e70',
    '#dbe9d8',
    '#627c7a',
    '#34545b',
    '#182f40',
    '#5c8180',
    '#203947',
  ];
  const machine = document.createElement('canvas');
  machine.width = W * scale;
  machine.height = H * scale;
  function build() {
    c = machine.getContext('2d', { willReadFrequently: true })!;
    c.scale(scale, scale);
    box(
      0,
      0,
      W,
      H,
      grad(0, 0, 0, H, ['#071622', '#193440', '#254b54', '#0a1f2c']),
    );
    for (let i = 0; i < 13; i++)
      box(
        19 + i * 6,
        7,
        6,
        67,
        grad(19 + i * 6, 0, 6, 0, ['#0f2630', '#244651', '#1c3542', '#172c37']),
      );
    for (const d of [-1, 1]) {
      c.save();
      c.translate(C, 0);
      c.scale(d, 1);
      box(
        40,
        5,
        18,
        70,
        grad(40, 0, 18, 0, [
          '#101d2a',
          '#537579',
          '#a6bcb1',
          '#375b62',
          '#172c39',
          '#23333d',
        ]),
      );
      box(40, 9, 11, 57, '#0b1c29');
      box(41, 10, 9, 55, grad(41, 0, 9, 0, steel));
      box(42, 12, 6, 51, '#0a1a21');
      box(43, 13, 4, 49, '#185560');
      for (let i = 0; i < 10; i++)
        box(
          43,
          14 + i * 4.75,
          4,
          4,
          grad(43, 0, 4, 0, ['#2d7d87', '#aff3dc', '#50a4a8']),
        );
      for (const y of [10, 62]) box(41, y, 9, 3, grad(41, 0, 9, 0, trim));
      for (let i = 0; i < 4; i++) {
        box(52, 21 + i * 10, 3, 5, '#132b38');
        box(52, 26 + i * 10, 3, 0.6, '#50777a');
      }
      for (const y of [11, 63]) {
        oval(53.3, y, 1.9, 1.9, '#0a1a22');
        oval(53.3, y, 1.4, 1.4, '#819795');
        line(52.5, y + 0.8, 54.1, y - 0.8, '#192e33', 0.7);
      }
      c.restore();
    }
    box(
      0,
      0,
      W,
      10,
      grad(0, 0, 0, 10, [
        '#68888a',
        '#335463',
        '#162d3c',
        '#173747',
        '#071620',
      ]),
    );
    box(0, 1, W, 2, grad(0, 1, 0, 2, ['#a0babc', '#25434b']));
    for (const d of [-1, 1]) {
      c.save();
      c.translate(C, 0);
      c.scale(d, 1);
      for (let i = 0; i < 2; i++)
        for (let j = 0; j < 10; j++)
          box(
            21 + j * 3,
            3 + i * 2.5,
            3,
            2.5,
            (i + j) % 2 ? '#25333e' : '#ffe6b9',
          );
      box(20, 8, 32, 1, '#c74437');
      box(20, 9, 32, 0.5, '#ffb672');
      c.restore();
    }
    box(
      0,
      70,
      W,
      17,
      grad(0, 70, 0, 17, [
        '#112431',
        '#667f82',
        '#849c97',
        '#b0cabe',
        '#293f4c',
        '#5c747b',
        '#0e252e',
      ]),
    );
    box(0, 70, W, 1, '#18303b');
    for (let i = -11; i < 12; i++) {
      const x = C + i * 4.7;
      line(x + 1.6, 72, x + 1.6 + i * 0.37, 80, '#c5dcd0', 1.25);
      line(x, 72, x + i * 0.37, 80, '#172a35', 2.9);
      line(x, 72, x + i * 0.24, 77, '#0b1821', 2);
    }
    box(0, 80, W, 6, grad(0, 80, 0, 6, trim));
    box(0, 86, W, 1, '#112732');
    c = ctx;
  }
  build();
  function spout(down: number, running: Shot | undefined, col: string) {
    c.save();
    c.translate(C, down);
    for (const [w, y, h] of [
      [15, -2, 7],
      [12, 4, 4],
      [8, 8, 4],
      [6, 11, 2],
    ]) {
      box(-w - 1, y, 2 * w + 2, h + 1, '#05141d');
      box(-w, y, 2 * w, h, grad(-w, 0, w * 2, 0, steel));
      box(-w, y + h - 1, 2 * w, 1, '#09182388');
    }
    box(
      -13,
      4,
      26,
      3,
      grad(-13, 0, 26, 0, [
        '#6d2731',
        '#ef6651',
        '#ff9664',
        '#e24435',
        '#9f2933',
        '#591727',
      ]),
    );
    box(-10, 5, 6, 0.5, '#fff6b8');
    box(-5, 12, 10, 1, running ? col : '#9db6ad');
    box(-4, 13, 8, 1, '#041522');
    c.restore();
    box(39, 0, 38, 3, grad(0, 0, 0, 3, trim));
  }
  // A dose is fixed at input. The image follows its travel, even when a second flavour arrives.
  let activeId: number | undefined;
  let settled: Mix = {},
    shots: Shot[] = [],
    raf = 0,
    clock = 0,
    previous = 0,
    draining: { from: Mix; t: number; pull: number } | null = null,
    next = 0,
    idle = 0;
  const height = (n: number) => FLOOR - 44 * clamp(n / capacity);
  const drainDuration = 0.34;
  const drained = (t: number) =>
    draining ? clamp((t - draining.t) / drainDuration) : 0;
  const drainLevel = (progress: number) => ease(progress ** 1.18);
  // A refill can arrive before the previous garnish finishes fading.
  function leaving(id: number, mix: Mix, t: number) {
    if (!draining?.from[id] || settled[id]) return 0;
    const p = drained(t);
    const arrived = mix[id] - draining.from[id] * (1 - drainLevel(p));
    return ease(p) * (1 - ease(arrived / 1.3));
  }
  const flight = (y: number) =>
    (sqrt(144 ** 2 + 2 * 1640 * max(0, y - NOZZLE)) - 144) / 1640;
  function material(t: number) {
    const mix = { ...settled };
    if (draining) {
      const f = drainLevel(drained(t));
      for (const id of Object.keys({ ...settled, ...draining.from }).map(
        Number,
      ))
        mix[id] = lerp(draining.from[id] || 0, settled[id] || 0, f);
    }
    for (const shot of shots) {
      const { id, n, start, duration } = shot;
      let f = clamp((t - start) / duration);
      const prev = sum(mix);
      for (let i = 0; i < 3; i++)
        f = clamp((t - start - flight(height(prev + n * f))) / duration);
      if (f > 0) mix[id] = (mix[id] || 0) + n * f;
    }
    return mix;
  }
  function enqueue(items: [number, number][]) {
    if (!shots.length && previous)
      clock += max(0, (performance.now() - previous) * 0.001);
    previous = performance.now();
    const pieces = items.length;
    let start = max(clock + 0.03, shots.at(-1)?.end || 0);
    for (const [id, n] of items) {
      const duration =
        pieces === 1 ? 0.37 + n * 0.018 : 0.16 + min(0.19, n * 0.012);
      const s = { id, n, start, duration, end: start + duration };
      shots.push(s);
      start = s.end;
    }
    next = start;
  }
  function reset() {
    for (const [id, slice] of slices) {
      if (!contents[id]) slices.delete(id);
      // Reduced motion renders at t = 0, even for slices added later.
      else if (motion.matches) slice.born = -1;
    }
    shots = [];
    draining = null;
    settled = { ...contents };
    next = clock;
  }
  function drain() {
    const from = material(clock);
    previous = performance.now();
    // The actual drain is immediate. Its visual surface continues to its
    // target even if a fresh pour starts before that motion has completed.
    settled = { ...contents };
    shots = [];
    const pull = sqrt(clamp((sum(from) - sum(settled)) / capacity));
    draining = { from, t: clock, pull };
    next = clock;
  }
  function request() {
    if (!raf && !motion.matches && !document.hidden)
      raf = requestAnimationFrame(tick);
  }
  function tick(ts: number) {
    raf = 0;
    const speed = max(1, (next - clock) / 0.94);
    const dt = previous ? max(0, (ts - previous) * 0.001) : 0;
    previous = ts;
    clock += dt * speed;
    const poured = shots.length && clock - next > 1.3;
    const emptied = drained(clock) === 1;
    if (poured) {
      settled = { ...contents };
      shots = [];
    }
    if (emptied) draining = null;
    const busy = shots.length || draining;
    if (poured || emptied || busy || ts - idle > 76) {
      paint();
      idle = ts;
    }
    if (glass && (busy || sum(contents) > 0)) request();
  }

  function flavor(mix: Mix) {
    let base = [0, 0, 0],
      n = 0,
      soda = 0,
      sat = 0,
      light = 0;
    for (const [key, vol] of Object.entries(mix)) {
      const id = Number(key);
      if (id === 3 || !vol) continue;
      const mass =
        vol *
        (id === 24
          ? 2.45
          : id === 1 || id === 2
            ? 0.4
            : id === 29
              ? 0.05
              : id === 23
                ? 0.65
                : 1);
      base = tone(base, dye[id], mass / (n + mass));
      const peak = max(...dye[id]);
      sat = lerp(sat, peak - min(...dye[id]), mass / (n + mass));
      light = lerp(light, peak, mass / (n + mass));
      n += mass;
      if (fizz[id]) soda += vol;
    }
    // Preserve the value and chroma of the dispenser dyes as the flavours blend.
    const peak = max(...base),
      span = peak - min(...base);
    if (n && span < sat * 0.9) {
      const chroma = max(span, min(sat * 0.79, span * 3.4));
      const strength = lerp(peak, light, 0.8);
      base = base.map((x) =>
        max(0, strength - ((peak - x) * chroma) / max(1, span)),
      );
    }
    return { base: n ? base : dye[3], gassy: soda > 0.05, has: n > 0.001 };
  }
  const width = (y: number) => 21 - floor(max(0, y - RIM) / 10);
  function glassEdge() {
    for (let y = RIM + 1; y <= FLOOR; y++) {
      const w = width(y);
      px(C - w, y, w * 2, 1, '#b1e6e72b');
      for (const d of [-1, 1]) {
        const x = C + (d === -1 ? -w - 1 : w);
        px(x, y, 1, 1, '#ecfff7');
        px(x - d, y, 1, 1, d === 1 ? '#73bbc3' : '#b0e8e5');
        px(x + d, y, 1, 1, '#0e2939');
      }
    }
    for (const [w, y, h, col] of [
      [17, 73, 3, '#163446'],
      [16, 74, 3, '#b3d6d5'],
      [13, 75, 1, '#467a8b'],
      [14, 74, 1, '#679491'],
      [10, 76, 1, '#f3ffff'],
    ] as const)
      px(C - w, y, 2 * w, h, col);
    for (const [w, y, h, col] of [
      [22, 24, 3, '#4e8a9b'],
      [20, 23, 2, '#acddda'],
      [16, 22, 1, '#c7f5e8'],
      [12, 21, 1, '#94d4d7'],
      [19, 24, 2, '#142d37'],
      [14, 23, 2, '#264e5a'],
    ] as const)
      px(C - w, y, 2 * w, h, col);
  }
  function glint(x: number, y: number, k: number, col = '#fff7c0') {
    const r = round(k);
    if (r < 1) return;
    px(x - r, y, r * 2 + 1, 1, col);
    px(x, y - r, 1, 2 * r + 1, col);
    if (r >= 3) px(x - 1, y - 1, 3, 3, col);
    px(x, y, 1, 1, '#fff');
  }
  function finishGlass(t: number) {
    for (const [w, y, clr] of [
      [22, 26, '#d7f6f1'],
      [19, 27, '#88bdc2'],
      [13, 28, '#98d9d9'],
    ] as const)
      px(C - w, y, w * 2, 1, clr);
    px(C - 22, 24, 2, 2, '#f9fffa');
    px(C + 20, 24, 2, 2, '#f9fffa');
    px(C - 17, 26, 9, 1, '#fff');
    px(C + 12, 26, 5, 1, '#fff');
    for (let y = 29; y <= 72; y++) {
      const w = width(y);
      px(C - w + 1, y, 2, 1, '#d7ffff30');
      px(C + w - 3, y, 2, 1, '#07192849');
      if (y < 45 || (y > 58 && y < 67)) px(C - w + 3, y, 1, 1, '#fffdeaaa');
      if (y < 37 || (y > 51 && y < 68)) px(C + w - 4, y, 1, 1, '#fffad469');
    }
    for (const [x, y] of [
      [-13, 41],
      [12, 39],
      [-14, 49],
      [11, 66],
      [-10, 63],
      [15, 45],
    ]) {
      px(C + x, y, 2, 2, '#0d38517a');
      px(C + x, y, 1, 1, '#eafff8cc');
    }
    if (pig.naturalWidth) {
      c.save();
      c.globalAlpha = 0.72;
      c.drawImage(pig, C - 11, 44, 22, 11);
      c.restore();
    }
    glint(C - 17, 26, max(0, sin(t * 3 - 1) - 0.68) * 10);
  }
  const cube = [
    '   ooooo  ',
    ' oowwwwwwo',
    'owwwwwccco',
    'owccclllvo',
    'oywwllllvo',
    'oycllcllv ',
    'ovcllclvo ',
    ' ovlllvo  ',
    '  ovvoo   ',
  ];
  const facets = {
    o: '#5f69b0',
    w: '#fffffa',
    y: '#a9eaff',
    v: '#8680d7',
    c: '#cfdfff',
    l: '#a9b7fa',
  };
  function ice(x: number, y: number, angle: number, k = 1) {
    const co = cos(angle),
      si = sin(angle);
    for (let j = -7; j <= 7; j++)
      for (let i = -7; i <= 7; i++) {
        const a = round((i * co + j * si) / k + 4.5),
          b = round((-i * si + j * co) / k + 4);
        const col = facets[cube[b]?.[a]];
        if (col) px(x + i, y + j, 1, 1, col);
      }
  }

  // Each ingredient can contribute to the liquid, the surface and the air independently.
  // Keep a finite budget for solids and gas, so mixed drinks retain clear silhouettes.
  const spark = '#faffee',
    milk = '#fff6d8';
  const prism = [
    [225, 26, 85],
    [243, 37, 156],
    [166, 68, 252],
    [65, 148, 255],
    [43, 234, 232],
    [177, 81, 240],
    [255, 53, 128],
  ];
  function rainbow(phase: number) {
    const n = (((phase % 1) + 1) % 1) * prism.length,
      i = floor(n);
    return tone(prism[i], prism[(i + 1) % prism.length], n - i);
  }
  // Only cache finished mixes. material() still changes the mix between shots.
  let measuredMix: Mix | undefined;
  let measuredVolume = 0;
  function volumeOf(mix: Mix) {
    if (measuredMix !== mix) {
      measuredMix = mix;
      measuredVolume = sum(mix);
    }
    return measuredVolume;
  }
  const intensity = (mix: Mix, id: number) =>
    clamp((mix[id] || 0) / 2) *
    (0.6 + 0.4 * clamp(((mix[id] || 0) * 4) / max(1, volumeOf(mix))));
  function puff(x: number, y: number, r: number, col: string) {
    r = round(r);
    for (let j = -r; j <= r; j++) {
      const h = round(sqrt(r * r - j * j) * 0.83);
      px(x - h, y + j, 2 * h + 1, 1, col);
    }
  }
  function mist(
    x: number,
    y: number,
    w: number,
    h: number,
    ink: string,
    a: number,
  ) {
    if (a < 0.012) return;
    x = round(x);
    y = round(y);
    w = round(w);
    h = max(1, round(h));
    c.globalAlpha = a * 0.23;
    px(x - w - 1, y - h + 1, 2 * w + 3, 2 * h - 1, ink);
    px(x - w * 0.65, y - h, 1 + w * 1.3, h * 2 + 1, ink);
    c.globalAlpha = a * 0.41;
    px(x - w * 0.8, y - h * 0.6, 1 + w * 1.6, 1 + h * 1.2, ink);
    c.globalAlpha = a * 0.54;
    px(x - w * 0.5, y - h * 0.55, w + 1, h, '#fffff4');
  }
  function above(t: number, mix: Mix, surf: number) {
    const tea = intensity(mix, 4),
      coffee = intensity(mix, 22),
      cold = intensity(mix, 26);
    const ice = clamp((mix[3] || 0) / 12);
    const heat = max(coffee, tea) * (1 - 0.29 * ice - 0.25 * cold);
    // Match the eight-frame air layer on the machine.
    const cycle = t / 1.6;
    const turn = 2 * PI * cycle;
    if (heat) {
      const amber = tint([255, 202, 124], [255, 232, 209], coffee);
      const full = ease((46 - surf) / 16);
      const lift = min(surf - 7, 42);
      for (let lane = 0; lane < 3; lane++) {
        const d = lane === 0 ? -1 : 1;
        const main = lane === 0 ? 1 : lane === 1 ? 0.45 + coffee * 0.5 : 0.47;
        const length = lift * (1 - 0.12 * lane);
        const base = lane === 2 ? 0 : d * (6 + full * 5);
        for (let i = 0; i < 16; i++) {
          const v = i / 16;
          const curl = v * 8.6 - turn + lane * 2.45;
          const roll = sin(curl) + 0.44 * sin(curl * 2 + lane);
          const x = C + base + d * (v * (1 + 3 * full) + (1 + v * 5.4) * roll);
          const y = surf - 2 - length * v + 2.6 * v * cos(curl);
          const width = 1.8 + 4.1 * v + 0.72 * cos(curl);
          const fade =
            (1 - ease((v - 0.32) / 0.68)) * (0.66 + 0.27 * cos(curl + 0.3));
          mist(x, y, width, length / 15 + v, amber, heat * main * fade * 0.68);
        }
      }
      c.globalAlpha = 1;
    }
    if (!cold) return;
    const frost = cold * (0.78 + 0.22 * ice);
    const high = ease((44 - surf) / 12);
    const reach = width(surf) - 7;
    for (let i = 0; i < 15; i++) {
      const f = i / 14;
      const crest = sin(9 * f - turn) + 0.5 * cos(15 * f + turn);
      const x = C + (2 * f - 1) * reach;
      const y = surf - 4.5 + crest;
      mist(
        x,
        y,
        4,
        2.7 + 0.65 * crest,
        '#61eaff',
        frost * (0.21 + 0.06 * crest),
      );
    }
    if (high) {
      for (const d of [-1, 1]) {
        const phase = turn + d * 1.4;
        const swell = 0.55 + 0.39 * cos(phase);
        const length = (d < 0 ? 13 : 10) + 5 * swell;
        for (let i = 0; i < 13; i++) {
          const f = i / 12;
          const curl = f * 6 - phase;
          const x = C + d * (9 + f * length + 2.5 * f * sin(curl));
          const y =
            lerp(surf - 4, RIM - 2, ease(f * 2)) - 4 * f + 2.7 * f * cos(curl);
          const fade = (1 - ease((f - 0.45) / 0.55)) * swell;
          mist(x, y, 3 + 2 * f, 2 + f, '#59dfff', frost * high * fade * 0.43);
        }
      }
    }
    c.globalAlpha = 1;
  }
  const liquid = (id: number) => id !== 3 && id !== 29;
  // Exclude cream when choosing the hue, then apply its volume to the lightness.
  function creamPalette(mix: Mix) {
    const total = volumeOf(mix);
    const milkiness = mix[23] / total;
    const rich = clamp((3 * (total - mix[23] - (mix[3] || 0))) / total);
    const { base } = flavor({ ...mix, 23: 0 });
    const peak = max(...base);
    const span = max(115, peak - min(...base));
    const color = ease((peak - max(...dye[22])) / 58);
    const syrup = base.map((v) => 255 * (1 - (peak - v) / span));
    const deep = tone(syrup, shade, 0.47);
    const light = [255, 255, 249];
    function stop(warm: number[], level: number, vanilla = warm, alpha = 1) {
      const target =
        level < 0 ? tone(syrup, deep, -level) : tone(syrup, light, level);
      const ink = tone(vanilla, tone(warm, target, color), rich);
      return `rgba(${ink.map(round).join(',')},${alpha})`;
    }
    return { mix, milkiness, rich, stop };
  }
  let cream: ReturnType<typeof creamPalette> | undefined;
  function creamFor(mix: Mix) {
    if (cream?.mix !== mix) cream = creamPalette(mix);
    return cream;
  }
  function dose(id: number, at: number) {
    // Keep the phase of a previous pour until its eddies settle.
    let start = 0,
      end = -1,
      amount = 0,
      paused = 0,
      fade = 0;
    for (const shot of shots) {
      if (shot.start > at) break;
      if (shot.id !== id) continue;
      const gap = shot.start - end;
      if (gap >= 0.97) {
        start = shot.start;
        amount = shot.n;
        paused = fade = 0;
      } else {
        const join = ease((at - shot.start) / 0.16);
        amount += shot.n * join;
        paused += gap;
        fade = gap * (1 - join);
      }
      end = shot.end;
    }
    const age = at - start;
    const tail = max(0, at - end);
    const settle = amount ? ease((tail + fade) / 0.97) : 1;
    return { age, amount, settle, time: age - (tail + paused) * 0.52 };
  }
  function creamBody(mix: Mix, surf: number, at: number) {
    const { milkiness, rich, stop } = creamFor(mix);
    const h = FLOOR - surf;
    const { age, amount, settle, time } = dose(23, at);
    const blend = clamp(sqrt(milkiness) * 1.38);
    const gold = tone([245, 151, 66], white, milkiness ** 1.65);
    const brown = tone([152, 53, 18], [255, 206, 137], milkiness ** 1.4);
    c.globalAlpha = blend * (0.34 + 0.55 * rich) * (0.57 + 0.43 * settle);
    px(
      C - 21,
      surf,
      42,
      h,
      grad(0, surf, 0, h, [
        stop([255, 222, 176], 0.76),
        stop(gold, 0.26 + 0.52 * sqrt(milkiness)),
        stop(brown, 0.75 * milkiness),
        stop(
          tone([195, 79, 22], [255, 239, 188], milkiness),
          0.24 + 0.65 * milkiness,
        ),
      ]),
    );
    c.globalAlpha = blend * 0.42;
    px(
      C - 21,
      surf,
      42,
      h,
      grad(C - 18, 0, 36, 0, [
        stop([100, 48, 20], -0.95),
        stop([255, 226, 152], 0.86),
        '#fff0ad00',
        stop([128, 52, 24], -0.8, undefined, 74 / 255),
        stop([255, 188, 101], 0.64, undefined, 98 / 255),
        stop([117, 49, 24], -0.9),
      ]),
    );
    c.globalAlpha = 1;
    if (settle >= 1 || h < 3) return;
    const portion = sqrt(clamp(amount / 20));
    // Trace pixels back through both eddies to sample the cream.
    const roll = ease(age / 0.46);
    const reach = min(h * (0.27 + 0.79 * portion), age * 77);
    const colors = [
      stop([98, 32, 14], -1, [249, 190, 127]),
      stop([159, 64, 27], -0.62, [255, 211, 148]),
      stop([206, 101, 36], -0.21, [255, 227, 163]),
      stop([239, 139, 54], 0.12, [255, 235, 175]),
      stop([255, 178, 83], 0.4, [255, 241, 194]),
      stop([255, 212, 131], 0.64, [255, 247, 209]),
      stop([255, 237, 185], 0.84, [255, 250, 221]),
      stop([255, 249, 222], 0.98, [255, 254, 243]),
    ];
    const power = ease(age / 0.1) * (1 - settle);
    const radius = 8 + portion * 4.4;
    const eddies = [-1, 1].map((d) => ({
      x: d * (8 + 2 * sin(4 * time + d)),
      y: reach * (0.53 + d * 0.225),
      spin: d * roll * (4.05 + 0.9 * cos(time * 5 + d)),
    }));
    for (let j = 1; j < h; j++) {
      const r = width(surf + j) - 1;
      for (let x = -r; x < r; x++) {
        let u = x,
          v = j;
        for (const eddy of eddies) {
          const dx = u - eddy.x;
          const dy = v - eddy.y;
          const turn =
            eddy.spin * exp(-(dx * dx + dy * dy) / (radius * radius));
          const co = cos(turn) - 1,
            si = sin(turn);
          u += dx * co - dy * si;
          v += dx * si + dy * co;
        }
        const wave = sin(u * 0.22 + time * 5) + 0.62 * cos(v * 0.29 - time * 6);
        const edge = reach * (1 - 0.44 * (u / r) ** 2) + wave * 2 - v;
        const alpha = power * ease((edge + 4) / 6);
        if (alpha < 0.02) continue;
        const cream =
          sin(v * 0.29 + wave * 1.2 - time * 7) +
          0.73 * cos(u * 0.28 + v * 0.21 + time * 3);
        const value = clamp(
          0.48 + cream * 0.35 + 0.24 * portion - (0.26 * j) / h,
        );
        c.globalAlpha = alpha * (0.54 + 0.4 * portion);
        px(C + x, surf + j, 1, 1, colors[round(value * 7)]);
      }
    }
    c.globalAlpha = 1;
  }
  function bloom(id: number, surf: number, age: number, tail: number) {
    if (!liquid(id) || id === 23 || tail > 0.61) return;
    const power = ease(age / 0.09) * ease(1 - tail / 0.61);
    const fresh = tint(dye[id], white, 0.07);
    const depth = FLOOR - surf;
    const front = min(depth, age * (viscous(id) ? 66 : 104));
    const spread = ease((front / depth - 0.64) / 0.36);
    glow(C, surf + 1, 26, 10, fresh, power * ease(1 - tail / 0.28), 0.38);
    for (let i = 0; i < 3; i++) {
      const drift = sin(age * 9 + id + i * 1.6);
      const x = C + (i - 1) * (2.5 + spread * 4) + drift * 3;
      const y = surf + front * (0.53 + 0.18 * drift) + tail * 16;
      glow(
        x,
        y,
        9 + tail * 7,
        6 + front * 0.26,
        fresh,
        power * (0.8 - 0.18 * spread),
        0.19,
      );
    }
    glow(
      C + sin(age * 7 + id) * 4,
      surf + front,
      9 + 8 * spread,
      5 + 4 * spread,
      fresh,
      power * 0.52,
      0.18,
    );
    glow(
      C,
      surf + front * 0.24,
      6,
      6 + front * 0.4,
      tint(dye[id], white, 0.38),
      power * ease(1 - tail / 0.25),
      0.15,
    );
  }
  function aerate(
    surf: number,
    age: number,
    tail: number,
    id: number,
    gassy: boolean,
  ) {
    if (tail > 0.71 || id === 29) return;
    const count = viscous(id) ? 6 : gassy ? 26 : 14;
    const depth = FLOOR - surf;
    for (let i = 0; i < count; i++) {
      const time = age - 0.38 * rand(i + 9);
      if (time < 0) continue;
      const f = (time % 0.71) / 0.71;
      if (f * 0.71 < tail) continue;
      const d = i % 2 ? 1 : -1;
      const x =
        C +
        d * (1 + rand(i + 22) * 4 + ease(f * 1.6) * (7 + 4 * rand(i + 7))) +
        sin(7 * f + i) * 1.3;
      const y =
        surf +
        1 +
        min(depth - 2, 11 + 18 * rand(i)) *
          (1 - (1 - f) ** 4) *
          sin((1 - f) * PI * 0.73);
      c.globalAlpha = 0.85 * ease(f * 7) * ease((1 - f) * 6);
      if (i % 5 === 0) {
        px(x - 1, y, 3, 2, '#efffff59');
        px(x, y - 1, 1, 1, spark);
        px(x - 1, y, 1, 1, milk);
      } else px(x, y, 1, 1, spark);
    }
    c.globalAlpha = 1;
  }
  function depthEffects(
    t: number,
    mix: Mix,
    surf: number,
    k: number,
    hit: Shot | undefined,
    age: number,
  ) {
    // The paths stay behind the outer glass, bevels, floating ice and the foam.
    const h = 73 - surf;
    if (h < 1) return;
    c.save();
    c.beginPath();
    for (let y = round(surf) + 1; y < 74; y++) {
      const r = width(y) - 1;
      c.rect(C - r, y, 2 * r, 1);
    }
    c.clip();
    const at = hit ? hit.start + age : -1;
    if (mix[23]) creamBody(mix, surf, at);
    if (hit && surf < 69) {
      for (const shot of shots) {
        if (shot.start > at) break;
        bloom(shot.id, surf, at - shot.start, max(0, at - shot.end));
      }
      c.globalAlpha = 1;
    }
    const phase = (2 * PI * t) / 1.2;
    for (const id of [31, 32]) {
      if (!mix[id]) continue;
      const prism = id === 31;
      const strength = intensity(mix, id) * (mix[31] && mix[32] ? 0.74 : 1);
      const { amount, age, settle } = dose(id, at);
      const fresh = 1 - settle;
      const reach = amount && !settled[id] ? age * 84 : h + 8;
      const layers = prism ? 3 : 2;
      for (let i = 0; i < layers; i++) {
        const d = i % 2 ? -1 : 1;
        const axis = (i + 0.5) / layers;
        const bend = phase + 2.4 * i;
        for (let x = -19; x < 19; x++) {
          const u = (d * x) / 19;
          const crest = cos(3.9 * u - bend);
          const pulse = ((1 + crest) * 0.5) ** 4;
          const curl =
            sin(3 * u + bend) +
            (prism ? 0.47 * cos(5.2 * u - bend) : 1.2 * pulse - 0.34);
          const y =
            h *
            (axis + (0.11 + fresh * 0.05) * curl + u * (prism ? 0.096 : 0.07));
          const energy = strength * ease((reach + 4 - y) / 8);
          if (energy < 0.02) continue;
          const sheen = prism
            ? rainbow(0.23 + u * 0.51 + 0.39 * i + 0.26 * cos(bend + u))
            : tone([212, 7, 60], [255, 87, 30], pulse);
          const ink = tint(sheen, white, 0);
          const light = tint(sheen, white, 0.38 + 0.52 * pulse);
          const span = round(2 + h * 0.13 * (1.1 + 0.62 * cos(4 * u + bend)));
          const top = surf + y;
          c.globalAlpha = energy * 0.31;
          px(C + x, top - span, 1, span + 4, ink);
          c.globalAlpha = energy * 0.79;
          px(C + x, top - 0.55 * span, 1, 0.55 * span + 1, ink);
          px(C + x, top, 1, 1 + pulse, light);
          if (pulse > 0.87) px(C + x, top - 2, 1, 1, spark);
        }
      }
      c.globalAlpha = 1;
    }
    if (mix[24]) syrup(mix, surf, at, phase);
    particles(mix, surf, at, phase, k);
    c.restore();
  }
  function syrup(mix: Mix, surf: number, at: number, phase: number) {
    const { age, amount, settle, time } = dose(24, at);
    const depth = FLOOR - surf;
    const strength = intensity(mix, 24);
    const travel = amount ? (age * 68) / depth : 2;
    const pool =
      strength *
      max(clamp((settled[24] || 0) / mix[24]), ease((travel - 0.6) / 0.56));
    const height = min(12, depth * 0.36) * (0.65 + 0.35 * clamp(mix[24] / 12));
    for (let x = -17; x < 17; x++) {
      const crest = 0.9 * sin(x * 0.24 - phase) + 0.5 * cos(x * 0.46 + phase);
      const h = max(1, round(height + crest));
      c.globalAlpha = pool * 0.42;
      px(C + x, FLOOR - h, 1, h, '#a8073a');
      px(C + x, FLOOR - h * 0.62, 1, h, '#790632');
      px(C + x, FLOOR - h - 1, 1, 2, '#fa1046');
      c.globalAlpha = pool * max(0, crest - 0.5);
      px(C + x, FLOOR - h, 1, 1, '#ff8082');
    }
    const power = strength * (1 - settle) * (0.6 + 0.4 * clamp(amount / 15));
    if (power < 0.02) return;
    const front = min(1.45, travel);
    const ruby = [
      '#800a35',
      '#9a0936',
      '#b8073a',
      '#d60740',
      '#eb0b44',
      '#f71449',
      '#ff2b52',
      '#ff4862',
      '#ff7180',
    ];
    for (let j = 0; j < depth; j++) {
      const v = j / depth;
      const bend = sin(6 * v - time * 6) + 0.55 * cos(10 * v - time * 4);
      const radius = 6 + 6 * front + 6 * ease(v) - 2 * bend;
      for (let x = -17; x < 17; x++) {
        const u = (x - 4 * bend * v) / radius;
        const roll =
          sin(6 * u + 2 * bend + time * 2) + 0.5 * cos(10 * u - 5 * v);
        const edge = front - v - 0.38 * u * u + 0.14 * roll;
        const alpha = power * ease((edge + 0.06) * 6) * ease((1 - abs(u)) * 3);
        if (alpha < 0.02) continue;
        c.globalAlpha = alpha * 0.86;
        px(C + x, surf + j, 1, 1, ruby[round(((roll + 1.5) * 8) / 3)]);
      }
    }
  }
  function particles(
    mix: Mix,
    surf: number,
    at: number,
    phase: number,
    k: number,
  ) {
    const h = FLOOR - surf;
    const total = volumeOf(mix);
    for (const id of [6, 25, 27, 28, 30, 29]) {
      if (!mix[id]) continue;
      const sugar = id === 29;
      const { age, settle } = dose(id, at);
      const dry = sugar ? ease((mix[id] / total - 0.5) * 2) : 0;
      const strength =
        intensity(mix, id) * (sugar ? 1 - settle * (1 - dry) : 1);
      if (strength < 0.02) continue;
      const spread =
        settled[id] || settle === 1 ? 1 : ease(age / (sugar ? 0.55 : 0.77));
      const n = round(
        (sugar ? 42 : 10 + (12 * mix[id]) / total) * clamp(h / 19),
      );
      const ink = sugar ? spark : tint(dye[id], white, 0.4);
      const shadow = sugar ? '#aaddff' : tint(dye[id], shade, 0.4);
      for (let i = 0; i < n; i++) {
        const seed = i + id * 31;
        const side = i % 2 ? 1 : -1;
        const turn = phase + 2 * PI * rand(seed + 47);
        const u = rand(seed);
        const f = sugar && age > 0 ? lerp((age / 0.84 + u) % 1, u, dry) : u;
        const rise = spread * (0.07 + 0.86 * f);
        const swing = sin(turn + 3 * rise) * (1.4 + k * 3);
        const x =
          C +
          side * (1 + 13 * rand(seed + 100) * (sugar ? ease(f * 2) : spread)) +
          swing;
        const y = surf + h * rise + (sugar ? 0 : (2 + 3 * k) * cos(turn));
        c.globalAlpha =
          strength * (sugar ? sin(PI * f) : 0.74 + 0.25 * sin(turn));
        if (sugar) {
          px(x, y, 1, 1, ink);
          if (i % 5 === 0) glint(x, y, 1.6 * max(0, cos(turn)), shadow);
        } else {
          const length = i % 3 ? 1 : 2;
          const tilt = round(sin(turn));
          px(x, y + 1, length, 1, shadow);
          px(x + tilt, y, length, 1, ink);
          if (i % 4 === 1) px(x + tilt, y - 1, 1, 1, milk);
        }
      }
    }
  }
  // Gas lanes use the spacing and colours of the original drink sprites.
  // lanes, speed, highlights, lateral wobble, bubble count
  const fizz: Record<number, [number[], number, string[], number, number]> = {
    2: [[-8, 8], 0.58, ['#e7fffc', '#baffff'], 0.5, 23],
    7: [[-13, 13, -5, 2], 0.44, ['#ffbe6e', '#fff4c2'], 0.8, 37],
    8: [[-7], 0.52, ['#fff3dc', '#ff8da5'], 1, 15],
    9: [[-8, 10], 0.51, ['#fffffe', '#f8ffae'], 1.6, 22],
    10: [[-9, 0, 9], 0.39, ['#beffe0', '#f8ffff'], 2, 27],
    11: [[-12, 9], 0.63, ['#feb2ff', '#ffffff'], 1.4, 22],
    12: [[-13, 0, 10], 0.68, ['#ffabba', '#fff8eb'], 1.2, 28],
    13: [[-12, -5, 5, 11], 0.73, ['#e9fff0', '#beffba'], 2, 29],
    14: [[-12, -2, 8], 0.46, ['#ffec92', '#ffffeb'], 1.4, 26],
    15: [[-14, 0, 11], 0.67, ['#93fffc', '#ffffff'], 1.7, 30],
    16: [[-14, 13], 0.76, ['#ffdd9b', '#ffffda'], 1, 23],
    17: [[-8, 8], 0.25, ['#ffb257', '#ffdbac'], 1.4, 12],
    33: [[-13, -5, 5, 13], 0.39, ['#d4f4ff', '#f4ffff'], 0.75, 28],
  };
  const fizzIds = Object.keys(fizz).map(Number);
  function bubbles(
    t: number,
    mix: Mix,
    surf: number,
    tip: (x: number) => number,
    k: number,
    hit: Shot | undefined,
  ) {
    const ids = fizzIds.filter((id) => mix[id] > 0.03);
    const total = ids.reduce((n, id) => n + mix[id], 0);
    const depth = FLOOR - surf;
    if (!total || depth < 2) return;
    const cream = clamp((4 * (mix[23] || 0)) / volumeOf(mix));
    const gas = ease(total / 3) * (1 - 0.46 * cream);
    // Use whole cycles per 1.2 s so the cabinet animation loops seamlessly.
    const cycle = t / 1.2;
    for (const id of ids) {
      const [lanes, speed, inks, drift, n] = fizz[id];
      const count = (n * mix[id]) / total;
      const active = min(lanes.length, round(count / 3));
      if (!active) continue;
      const trains = round(1 / (1.2 * speed));
      const beads = min(8, max(2, round(count / (active * trains))));
      const light = inks[1];
      for (let lane = 0; lane < active; lane++) {
        const seed = id + lane * 17;
        const f = (cycle + rand(id) + lane * 0.618) % 1;
        const anchor = lanes[lane];
        const bias = sin(PI * 2 * f + seed);
        const gap = min(4.6, depth / trains / (beads + 1));
        for (let j = 0; j <= trains; j++) {
          const rise = (j + f) / trains;
          for (let i = 0; i < beads; i++) {
            const offset = gap * i * (0.65 + 0.28 * rand(seed + i));
            const v = rise - offset / depth;
            if (v <= 0 || v >= 1) continue;
            const x =
              anchor +
              drift * (0.85 * sin(seed + 9 * v) + 0.6 * bias) +
              rand(seed + i) -
              0.5;
            const top = tip(x);
            const y = lerp(FLOOR - 1, top, v ** 1.14);
            if (y < top + 1 || y >= FLOOR - 1 || abs(x) > width(y) - 3)
              continue;
            const alpha =
              gas * ease(v * 12) * (0.85 + 0.15 * cos(seed + i + 2 * PI * v));
            c.globalAlpha = alpha;
            const col = inks[i % 2];
            if (i === 0 && v > 0.26 && y < FLOOR - 2) {
              px(C + x, y - 1, 1, 1, spark);
              px(C + x - 1, y, 1, 1, light);
              px(C + x + 1, y, 1, 1, col);
              c.globalAlpha = alpha * 0.55;
              px(C + x, y + 1, 1, 1, light);
            } else {
              px(C + x, y, i === 1 && v > 0.74 ? 2 : 1, 1, col);
            }
          }
        }
        if (cream >= 1 || f > 0.71 || (mix[3] && abs(abs(anchor) - 9) < 4))
          continue;
        const x = anchor + drift * (0.85 * sin(seed + 9) + 0.6 * bias);
        const y = round(tip(x));
        if (y > 71 || abs(x) > width(y) - 3) continue;
        const energy = hit?.id === id ? k : 0;
        const size = 2.45 + 1.1 * rand(seed + 3) + energy * 0.55;
        c.globalAlpha = gas * (1 - cream);
        if (f < 0.46) {
          const r = round(size * ease((f + 0.04) / 0.34));
          if (!r) continue;
          const cap = y - r - 2;
          c.globalAlpha *= 0.56;
          puff(C + x, y - 2, r, inks[0]);
          c.globalAlpha = gas * (1 - cream);
          px(C + x - r, cap + 1, 1, r, light);
          px(C + x + r, cap + 1, 1, r, light);
          px(C + x - r + 1, cap, 2 * r - 1, 1, light);
          if (r >= 2) {
            px(C + x - r + 2, cap - 1, 2 * r - 3, 1, spark);
            px(C + x - r + 1, cap + 1, 1, 1, spark);
          }
        } else {
          const a = (f - 0.46) / 0.25;
          c.globalAlpha *= 1 - ease(a);
          for (let d = -1; d <= 1; d++) {
            const dx = x + d * (size * 0.65 + 2.7 * a);
            const dy = y - 2 - size - (d === 0 ? 6 : 3) * sin(PI * a);
            if (abs(dx) < width(dy) - 1)
              px(C + dx, dy, 1, a < 0.4 ? 2 : 1, spark);
          }
        }
      }
    }
    c.globalAlpha = 1;
  }
  function leaves(x: number, y: number, ink: string) {
    for (const d of [-1, 1]) {
      const h = d > 0 ? 7 : 5;
      for (let j = 0; j < h; j++) {
        const r = round(1.7 * sin((PI * j) / h));
        px(x + j * d - r, y - j - 1, 2 * r + 1, 3, '#165e45');
        px(x + j * d - r, y - j - 1, 2 * r + 1, 2, ink);
        px(x + j * d, y - j, 1, 1, '#dcff9e');
      }
    }
  }
  function wheel(x: number, y: number, id: number) {
    const green = id === 9 || id === 13;
    const rind = green ? '#428735' : '#d18b11',
      flesh = green ? '#a6ed4c' : '#ffdf31';
    puff(x, y, 6, rind);
    puff(x, y - 1, 5, '#fffbd1');
    puff(x, y - 1, 4, flesh);
    for (let i = -4; i <= 4; i++) {
      px(x, y + i - 1, 1, 1, '#fffcd6');
      px(x + i * 0.75, y - 1 + i * 0.5, 1, 1, '#fffad1');
      px(x - i * 0.75, y - 1 + i * 0.5, 1, 1, '#fffad1');
    }
  }

  // Cut faces in a two-pixel grid. Segment walls for citrus, seeds for tomato,
  // a slim fibrous core and scalloped rind for the pineapple wedge.
  const juiceArt: Record<
    number,
    { side: number; colors: string[]; rows: string[]; tile?: HTMLCanvasElement }
  > = {
    27: {
      side: -1,
      colors: ['#863017', '#ff6e10', '#ff9620', '#fff2ad', '#ffc247'],
      rows: [
        'www        ',
        'owhwwww    ',
        'orffwwfwwww',
        'orhfwwfwffo',
        ' orhwfhwfro',
        ' orrwhhhro ',
        '  orrrrro  ',
        '    oooo   ',
      ],
    },
    25: {
      side: 1,
      colors: ['#204722', '#48a528', '#a8f044', '#f9ffd5', '#d8ff6d'],
      rows: [
        '        www',
        '    wwwwfwo',
        'wwwwffwwfro',
        'offwhwwfhro',
        ' orfhfwhro ',
        '  orhhhro  ',
        '  orrrro   ',
        '   oooo    ',
      ],
    },
    6: {
      side: -1,
      colors: ['#9e620d', '#f4ac0e', '#ffde22', '#ffffdf', '#fff572'],
      rows: [
        '         ww',
        '      wwwho',
        '    wwhfhro',
        ' wwwfhwffro',
        'owfffwhhro ',
        ' orhhhhro  ',
        '  orrrro   ',
        '   oooo    ',
      ],
    },
    30: {
      side: 1,
      colors: ['#771833', '#b7222c', '#f8472f', '#ffe67c', '#ff9260'],
      rows: [
        'hh         ',
        'ohhhhhhh   ',
        'ofwwfhfhhhh',
        'orfwfhfwwfo',
        ' orfwhfwfro',
        ' orffhhfro ',
        '  orrrrro  ',
        '    oooo   ',
      ],
    },
    28: {
      side: -1,
      colors: ['#744419', '#b78120', '#ffb911', '#fff2ac', '#ffdf40'],
      rows: [
        '     ww    ',
        '    whhw   ',
        '   whhfhw  ',
        '  whhfffhw ',
        ' whhfhfhhfo',
        'ohffhfhhfro',
        ' orhrhrhro ',
        '  orororo  ',
      ],
    },
  };
  for (const sprite of Object.values(juiceArt)) {
    const [o, r, f, w, h] = sprite.colors,
      ink = { o, r, f, w, h };
    const tile = document.createElement('canvas');
    sprite.tile = tile;
    tile.width = 11;
    tile.height = 8;
    const p = tile.getContext('2d', { willReadFrequently: true })!;
    sprite.rows.forEach((row, j) => {
      [...row].forEach((ch, i) => {
        if (ink[ch]) {
          p.fillStyle = ink[ch];
          p.fillRect(i, j, 1, 1);
        }
      });
    });
  }
  function buoyancy(
    t: number,
    x: number,
    tip: (x: number) => number,
    k: number,
    seed: number,
  ) {
    const phase = (t * 2 * PI) / 1.2 + seed * 2.4;
    const left = tip(x - 3);
    const right = tip(x + 3);
    const slope = (right - left) / 6;
    return {
      drift: sin(phase) * 0.87 + slope * 1.4 + k * sin(phase * 2) * 1.3,
      y: (left + 2 * tip(x) + right) / 4 + cos(phase) * 0.89,
      tilt:
        slope * 0.39 +
        0.14 * sin(phase + 0.9) +
        k * sin(phase * 2 + 0.3) * 0.24,
    };
  }
  // First two slices ride either bank of the splash. Subsequent ones settle
  // further in, never displacing one already afloat. Repeated doses share a slice.
  const slices = new Map<number, { lane: number; born: number }>();
  function arrangeSlices(t: number, mix: Mix) {
    for (const id of slices.keys()) if (!(mix[id] > 0)) slices.delete(id);
    for (const key of Object.keys(juiceArt)) {
      const id = +key;
      if (!(mix[id] > 0) || slices.has(id)) continue;
      const dir = juiceArt[id].side;
      const lanes = [dir, -dir, dir * 0.5, -dir * 0.5, 0];
      const lane = lanes.find(
        (n) => ![...slices.values()].some((s) => s.lane === n),
      );
      const incoming = !motion.matches && !!(shots.length || draining);
      if (lane !== undefined)
        slices.set(id, { lane, born: incoming ? t : t - 1 });
    }
  }
  function pulp(
    t: number,
    mix: Mix,
    surf: number,
    k: number,
    tip = (_: number) => surf,
  ) {
    for (const [id, { lane, born }] of slices) {
      const f = clamp((t - born) / 0.58),
        d = lane === 0 ? juiceArt[id].side : Math.sign(lane);
      const travel = 1 - (1 - f) ** 2.4;
      const exit = leaving(id, mix, t);
      const start = ease(f / 0.43);
      const edge = width(surf) - 6;
      const float = buoyancy(t, edge * lane, tip, k, id);
      const crowded = clamp((mix[3] || 0) / 5);
      const x =
        C +
        lerp(d * 1.6, edge * lane, travel) +
        d * 1.18 * sin(PI * f) +
        (float.drift + lane * crowded) * travel;
      const inner = abs(lane) === 0.5;
      const offset = lerp(
        inner ? -2.5 : lane === 0 ? -0.3 : 0.5,
        inner ? 1.6 : 3.5,
        ease((41 - surf) / 11),
      );
      const bob = float.y - surf - crowded * 2.5;
      const arc = 3.7 * sin(min(1, f * 1.55) * PI);
      const y = min(
        71,
        surf +
          lerp(1, offset + bob, travel) -
          arc +
          1.6 * sin(f * PI * 3) * (1 - f) +
          exit * 2,
      );
      const size =
        (abs(lane) === 1 ? 9.5 : 8.5) *
        (0.37 + 0.63 * start) *
        (1 - exit * 0.62);
      const tilt = d * ((1 - travel) * 0.95 - 0.17) + float.tilt;
      c.save();
      c.globalAlpha = ease(f / 0.27) * (1 - exit);
      c.translate(round(x * 2) / 2, round(y * 2) / 2);
      c.rotate(tilt);
      c.drawImage(
        juiceArt[id].tile!,
        -size * 0.5,
        -size * 0.4,
        size,
        size * 0.8,
      );
      c.restore();
    }
  }

  const houseIce = (mix: Mix) => (mix[17] > 0.08 ? 2 : mix[5] > 0.08 ? 1 : 0);
  const accents = [26, 8, 15, 9, 13, 5];
  function edge(
    t: number,
    mix: Mix,
    surf: number,
    k: number,
    hit?: Shot,
    tip: (x: number) => number = () => surf,
  ) {
    const has = (id: number) => mix[id] > 0.08,
      hot = has(22),
      ice = has(3) || houseIce(mix);
    const w = width(surf) - 2;
    if (draining && !sum(settled) && !hit) c.globalAlpha = 1 - ease(drained(t));
    if (has(23)) {
      const { milkiness, stop } = creamFor(mix);
      const size = clamp(sqrt(milkiness) * 1.6);
      const shadow = stop([184, 84, 32], -0.56);
      const middle = stop([255, 180, 77], 0.33);
      const highlight = stop([255, 227, 144], 0.76);
      for (let x = -w; x < w; x++) {
        if (ice && abs(abs(x) - 9) < 4) continue;
        const ripple = sin(x * 0.48 + t * 2) + 0.48 * cos(x * 0.94 - t * 2.7);
        const y = round(tip(x) - 1 - ripple * 1.1);
        const h = round(2 + size * (3.4 + sin(x * 0.24 - t) * 1.3));
        px(C + x, y, 1, h + 1, shadow);
        px(C + x, y - 1, 1, h + 1, middle);
        px(C + x, y - 1, 1, h - 1, highlight);
        px(C + x, y - 1, 1, max(1, h - 2), milk);
        if (ripple > 0) px(C + x, y - 1, 1, 1, '#fff');
        if (rand(x + 91) > 0.73) px(C + x, y + h - 1, 1, 1, milk);
      }
    } else if (hot || has(10) || has(16)) {
      const m = has(10) ? 2 : 1;
      const head = has(10) ? '#ccffed' : hot ? '#e7ac6b' : '#ffe99a';
      for (let x = -w; x < w; x++) {
        const y =
          surf +
          0.7 * sin(x * 0.32 + 2 * t) +
          (m === 2 ? sin(x * 0.83 + t) : 0) +
          k * sin(t * 13 + x * 0.3);
        if ((ice && abs(abs(x) - 9) < 5) || (k > 0.3 && abs(x) < 10)) continue;
        px(C + x, y - m, 1, 2 * m, head);
        if (x % 4 === 0) px(C + x, y - m - 1, 2, 1, '#ffffe9');
      }
    }
    if (has(31)) {
      const j = sin(t * 2.7) * 11;
      for (const d of [-1, 1]) {
        px(C + j * d - 3, surf + d, 7, 1, d === 1 ? '#8afaff' : '#ff93f1');
        px(C + j * d - 1, surf + d, 3, 1, spark);
      }
    }
    if (has(1) || has(25) || has(28) || has(30)) {
      const z = (t * (has(30) ? 0.31 : 0.55)) % 1;
      const x = C + (z - 0.5) * 25,
        y = surf + 1;
      px(x, y, has(30) ? 6 : 4, 1, milk);
      px(x - 3, y + 1, 2, 1, '#e1fff6');
      if (has(1)) glint(x + 3, y, 2 * sin(PI * z), '#d7ffff');
    }
    c.globalAlpha = 1;
    if (has(29)) {
      const sugar = ease((2 * mix[29]) / volumeOf(mix) - 1),
        fresh = hit?.id === 29 ? k : 0;
      c.globalAlpha = max(sugar, fresh) * (1 - leaving(29, mix, t));
      if (sugar || fresh)
        for (let i = -14; i <= 14; i++) {
          const h = round(
            (1 - abs(i) / 15) * (sugar * 6 + fresh * 4) + rand(i) * 2,
          );
          const y = tip(i) - h;
          px(C + i, y, 1, h + 1, i % 3 ? '#dce4f1' : '#f3eedc');
          px(C + i, y, 1, 2, spark);
        }
      glint(C + 7, surf - 2 - sugar * 3, sin(3 * t) * 1.6 + 1);
      c.globalAlpha = 1;
    }
    // Non-juice toppings float separately. A splash cannot replace an established topping.
    const priority = (id: number) => (id === 26 ? 50 : 0) + mix[id];
    const picked = accents
      .filter(has)
      .sort((a, b) => priority(b) - priority(a))
      .slice(0, 2);
    const left = [...slices.values()].some((s) => s.lane === -1);
    const right = [...slices.values()].some((s) => s.lane === 1);
    let first = 0;
    for (const id of picked) {
      const d = first
        ? -first
        : left !== right
          ? left
            ? 1
            : -1
          : id === 8 || id === 13
            ? -1
            : 1;
      first ||= d;
      const shared = d < 0 ? left : right;
      const lane = d * (width(surf) - (shared ? 13 : 7));
      const float = buoyancy(t, lane, tip, k, id);
      const x = C + lane + float.drift,
        y = min(70, float.y - 1 - (ice || shared ? 2 : 0));
      c.globalAlpha = clamp(mix[id] / 1.3) * (1 - leaving(id, mix, t));
      if (id === 26) leaves(x - 2, y + 2, '#46dc9a');
      if (id === 9 || id === 13 || id === 5) {
        wheel(x, y, id);
        if (id === 9 && picked.length === 1) {
          for (let i = 0; i < 9; i++)
            px(
              C - 17 + i,
              tip(i - 17) - 3 + sin(i * 0.67 + float.tilt) * 2,
              2,
              2,
              i % 2 ? '#ffdf50' : '#fff6ab',
            );
        }
      }
      if (id === 8 || id === 15) {
        for (let i = 0; i <= 7; i++)
          px(
            x - d * (i - 2) + float.tilt * i,
            y - i * 0.64 - 4 - sin(i * 0.5) * 2,
            2,
            1,
            '#873038',
          );
        puff(x, y - 2, 4, '#891d36');
        puff(x, y - 3, 3, '#ff3142');
        px(x - 1, y - 5, 2, 1, '#fff3be');
      }
      c.globalAlpha = 1;
    }
  }

  const viscous = (id: number) => id === 23 || id === 24 || id === 30;
  function waterline(
    surf: number,
    hit: Shot | undefined,
    age: number,
    tail: number,
  ) {
    if (!hit || tail > 0.95) return () => surf;
    const slow = viscous(hit.id);
    const speed = slow ? 82 : 118;
    const widthAtRest = width(surf) - 1;
    const strength = hit.id === 29 ? 0.31 : slow ? 0.63 : 1;
    const drive = ease(age / 0.048) * exp(-tail * 13);
    const packet = (dist: number, time: number) => {
      const offset = (dist - speed * time) / 4.3;
      return exp(-offset * offset) * exp(-time * 3.1);
    };
    return (x: number) => {
      const r = abs(x);
      const far = 2 * widthAtRest - r;
      const start =
        ease(age / 0.043) * (packet(r, age) + 0.85 * packet(far, age));
      const release =
        ease(tail / 0.045) * (packet(r, tail) + packet(far, tail));
      const phase = age * speed * 0.23 - r * 0.34 + x * 0.08;
      const pressure =
        drive * (5.2 * exp((-r * r) / 18) - 1.2 + 1.6 * sin(phase));
      const slosh =
        ((sin(age * 16 + hit.id) * x) / widthAtRest) *
        ease(age / 0.14) *
        exp(-tail * 4.6);
      return min(
        73,
        surf + strength * (pressure - 7 * start - 4.1 * release + 3.1 * slosh),
      );
    };
  }
  const iceLanes = [-10, 9, 0, 11, -11, 0];
  function floatingIce(
    t: number,
    mix: Mix,
    surf: number,
    k: number,
    tip: (x: number) => number,
  ) {
    const volume = mix[3] || 0;
    const serving = houseIce(mix);
    const count = max(serving, min(12, Math.ceil(volume / 2.5)));
    const afloat = serving ? 1 : ease((volumeOf(mix) - volume) / 6);
    const source = volume ? 3 : serving === 2 ? 17 : 5;
    const opacity =
      (1 - leaving(source, mix, t)) *
      (volume ? 1 : 0.9 * clamp(mix[source] / 1.3));
    const at = t - flight(surf);
    for (let j = count - 1; j >= 0; j--) {
      const row = floor(j / 3);
      const lane = iceLanes[j % iceLanes.length];
      const side = Math.sign(lane);
      let crowd = 0;
      for (const slice of slices.values()) {
        if (slice.lane === side) crowd = ease((t - slice.born) / 0.4);
      }
      const float = buoyancy(t, lane, tip, k, j);
      // Only newly dispensed cubes dive below the surface.
      let prior = settled[3] || 0;
      let kick = 0;
      for (const shot of shots) {
        if (shot.id !== 3 || shot.start > at) continue;
        const first = Math.ceil(prior / 2.5);
        prior += shot.n;
        if (j < first || j >= Math.ceil(prior / 2.5)) continue;
        const age =
          at -
          shot.start -
          (shot.duration * (j - first)) / min(9, Math.ceil(shot.n / 2.5));
        if (age >= 0) kick = sin(17 * age) * exp(-age * 5);
      }
      const drift =
        (float.drift - side * (crowd * 1.7 + kick * 2)) * (row ? 0.54 : 1);
      const rest = 69 - (j % 3 === 2 ? 5 : 0) - row * 9;
      const depth = row
        ? row * 7.7 + 2.4 * cos(j * 2.1) + 1.4 * sin((t * PI) / 0.6 + j)
        : 0;
      const y = lerp(rest, float.y + 2 + depth + crowd + kick * 8, afloat);
      if (row && y >= 71) continue;
      const scatter = row ? 2 * sin(j * 2.6) - lane * 0.18 * row : 0;
      const x = C + lane + (drift + scatter) * afloat;
      const angle = (j % 2 ? 1 : -1) * 0.52 + float.tilt * afloat + kick * 0.9;
      c.globalAlpha = (1 - afloat * (1 - 0.59 ** row)) * opacity;
      ice(
        x,
        min(69, y),
        angle + scatter * 0.13 * afloat,
        1 - row * 0.055 * afloat,
      );
      if (!row && afloat && y < 68) {
        px(x - 3, y + 3, 5, 1, '#5ccdea85');
        px(x - 2, y + 2, 3, 1, '#deffffc0');
      }
      c.globalAlpha = 1;
    }
  }
  const tops = new Float64Array(W);
  function drink(
    t: number,
    mix: Mix,
    fl: ReturnType<typeof flavor>,
    surf: number,
    k: number,
    hit: Shot | undefined,
    age: number,
    tail: number,
    tip = waterline(surf, hit, age, tail),
  ) {
    const { base, gassy, has } = fl,
      hasIce = mix[3] || houseIce(mix);
    const w = width(surf) - 1;
    if (has) {
      const total = volumeOf(mix);
      const depth = FLOOR - surf;
      const stripe = grad(C - 20, 0, 40, 0, [
        tint(base, shade, 0.6),
        tint(base, white, 0.27),
        tint(base, shade, 0.03),
        tint(base, shade, 0.21),
        tint(base, shade, 0.35),
        tint(base, shade, 0.24),
        tint(base, shade, 0.07),
        tint(base, white, 0.12),
        tint(base, shade, 0.53),
      ]);
      const backlight = grad(0, surf, 0, depth, [
        '#ffdb9061',
        '#ffddaa00',
        '#1c041f55',
        '#17082875',
        '#14072596',
        '#ffc14238',
      ]);
      c.save();
      c.beginPath();
      for (let x = -w; x < w; x++) {
        const top = round(tip(x));
        tops[x + w] = top;
        c.rect(C + x, top, 1, FLOOR - top);
      }
      c.clip();
      for (let y = round(surf) - 10; y < FLOOR; y++) {
        const r = width(y) - 1;
        px(C - r, y, 2 * r, 1, stripe);
        px(C - r, y, 2 * r, 1, backlight);
        px(C - r + 2, y, 1, 1, '#ffecac57');
        px(C + r - 3, y, 1, 1, '#fffed538');
      }
      if (mix[23] && mix[23] * 2 > total) {
        c.globalAlpha = 0.86 * ease((2 * mix[23]) / total - 1);
        px(
          C - w,
          surf,
          2 * w,
          depth,
          grad(0, surf, 0, depth, ['#fffef3', '#fff4cd', '#ffd989', '#fff3bf']),
        );
        c.globalAlpha = 1;
      }
      if (mix[29] && mix[29] * 2 > total) {
        c.globalAlpha = ease((2 * mix[29]) / total - 1);
        px(
          C - w,
          surf,
          2 * w,
          depth,
          grad(C - w, 0, 2 * w, 0, [
            '#b6c5e1',
            '#fffcee',
            '#f4f1d8',
            '#e3e5ee',
            '#b0bfd8',
          ]),
        );
        for (let i = 0; i < depth * 2; i++) {
          px(
            C + (rand(i + 3) - 0.5) * 32,
            73 - i * 0.5,
            1,
            1,
            i % 3 ? '#afbdd97a' : spark,
          );
        }
        c.globalAlpha = 1;
      }
      if (depth > 4) {
        const light = tint(base, white, 0.34);
        c.globalAlpha = 0.14;
        px(C - 16, 71, 22, 2, light);
        c.globalAlpha = 0.22;
        px(C - 12, 71, 14, 2, light);
        px(C - 8, 71, 6, 2, light);
        c.globalAlpha = 1;
        px(C - 13, 72, 8, 1, '#fffba25e');
        px(C + 4, 72, 7, 1, '#ffd38259');
      }
      depthEffects(t, mix, surf, k, hit, age);
      if (hit && depth > 4) aerate(surf, age, tail, hit.id, gassy);
      c.restore();
      const surface = tint(base, white, gassy ? 0.6 : 0.34);
      const rim = tint(base, white, 0.84);
      for (let x = -w; x < w; x++) {
        const top = tops[x + w];
        const h = round(1 + 2 * sqrt(max(0, 1 - (x * x) / w / w)));
        px(C + x, top - h / 2, 1, h, surface);
        px(C + x, top - h / 2 - 1, 1, 1, rim);
      }
      if (gassy) bubbles(t, mix, surf, tip, k, hit);
    }
    if (hasIce) floatingIce(t, mix, surf, k, tip);
    if (has) {
      const foam = tint(base, white, gassy ? 0.87 : 0.65);
      const amber = tint(base, [255, 210, 134], 0.55);
      for (let i = 0; i < 30; i++) {
        const x = 1 - w + rand(i + 732) * (2 * w - 3);
        const y = tip(x) + 1 + sin(i + 2 * t);
        const froth = gassy ? 0.55 + 0.58 * sin((t * PI) / 0.6 + i * 7) : 0.1;
        const r = round(froth + rand(i) * k * 1.25);
        if (y > 72 || !r || (hasIce && abs(abs(x) - 9) < 4)) continue;
        px(C + x, y, 2, r + 1, amber);
        px(C + x, y - r, 2, r + 1, foam);
        if (i % 3 === 0) px(C + x, y - r - 1, 1, 1, '#fffdeb');
      }
      if (hit && gassy && hit.id !== 23 && tail < 0.7) {
        for (let i = 0; i < 16; i++) {
          const elapsed = age - rand(i + 92) * 0.39;
          if (elapsed < 0) continue;
          const dt = elapsed % 0.7;
          if (dt < tail) continue;
          const f = dt / 0.7;
          const x = (i % 2 ? 1 : -1) * (2 + (w - 6) * (1 - (1 - f) ** 2.4));
          if (hasIce && abs(abs(x) - 9) < 4) continue;
          const y = tip(x) - sin(PI * f) * (1 + rand(i) * 2.6);
          const r = round((1.4 + rand(i + 44) * 2.3) * sin(PI * f));
          if (!r || y > 71) continue;
          puff(C + x, y, r, amber);
          puff(C + x, y - 1, r - 1, foam);
          px(C + x - 1, y - r, r, 1, spark);
        }
      }
    }
  }

  // Adjacent pours share one stream. Only a free end pinches off.
  function jet(t: number, surf: number) {
    if (!shots.length) return;
    let index = shots.length - 1;
    for (let y = NOZZLE; y < surf + 1; y++) {
      const at = t - flight(y);
      while (index >= 0 && at < shots[index].start) index--;
      if (index < 0) break;
      const flow = shots[index];
      if (at >= flow.end || flow.id === 3) continue;
      const v = (at - flow.start) * 20,
        color = flow.id === 31 ? rainbow(v * 0.15) : dye[flow.id];
      if (flow.id === 29) {
        const grain = floor((at - flow.start) * 65);
        if (floor((t - flight(y + 1) - flow.start) * 65) === grain) continue;
        const fan = 2 + (y - NOZZLE) * 0.1;
        for (let i = 0; i < 3; i++) {
          const seed = (grain % 39) * 3 + i;
          const x = C + fan * (rand(seed) * 2 - 1);
          px(x, y, 1, 1, i === 1 ? '#c2ebff' : spark);
          if (seed % 8 === 0) glint(x, y, 1, '#fff3bb');
        }
        continue;
      }
      const prev = shots[index - 1],
        following = shots[index + 1];
      const head =
        prev?.end === flow.start && liquid(prev.id) ? 1 : at - flow.start;
      const end =
        following?.start === flow.end && liquid(following.id)
          ? 1
          : flow.end - at;
      const thick =
        flow.id === 23 || flow.id === 30 ? 1 : flow.id === 24 ? -0.8 : 0;
      const fall = clamp((y - NOZZLE) / 42);
      const x = C + round(fall * (sin(v * 1.4) + 0.6 * cos(v * 2.5)));
      if (end > 0.015 && end < 0.027) continue;
      const bead = sin(PI * clamp(head / 0.03));
      const thread = 4 - 1.45 * sqrt(fall) + thick + 0.38 * sin(v * 2.6);
      const w = max(
        1,
        round(
          lerp(1, thread, ease(head / 0.052) * ease((end - 0.027) / 0.034)) +
            2.3 * bead +
            1.3 * sin(PI * clamp(end / 0.015)),
        ),
      );
      if (flow.id === 23) {
        const fold = sin(v * 1.32);
        const center = x + round(fold * fall * 2);
        const r = max(1, w + round(fold * 0.9));
        px(center - r, y, 2 * r, 1, '#dd7629');
        px(center - r, y, 2 * r - 1, 1, '#ffbd50');
        if (r > 1) {
          px(center - r + 1, y, 2 * r - 3, 1, '#ffe59c');
          px(center - r + 1, y, r + round((r - 2) * fold), 1, milk);
          if (cos(v * 2.1) > 0) px(center - r + 1, y, 1, 1, '#fff');
        }
        continue;
      }
      px(x - w, y, 2 * w, 1, tint(color, shade, 0.42));
      px(x - w, y, 2 * w - 1, 1, tint(color, white, 0.12 + 0.1 * cos(v * 2.8)));
      px(x - w, y, 1, 1, tint(color, white, 0.55));
      if (w > 1 && (sin(v * 2.3) > -0.15 || bead > 0.6))
        px(x - w + 1, y, 1, 1, spark);
      if (w >= 3 && cos(v * 3.1) > 0.25)
        px(x + w - 2, y, 1, 1, tint(color, white, 0.49));
    }
    let iceVol = settled[3] || 0;
    for (const s of shots) {
      if (s.id !== 3) continue;
      const first = Math.ceil(iceVol / 2.5);
      iceVol += s.n;
      const count = min(9, Math.ceil(s.n / 2.5));
      for (let i = 0; i < count; i++) {
        const a = t - s.start - (s.duration * i) / count;
        const y = NOZZLE + 144 * a + 820 * a * a;
        if (a < 0 || y >= surf) continue;
        const f = (y - NOZZLE) / (surf - NOZZLE);
        const lane = iceLanes[(first + i) % iceLanes.length];
        ice(C + lane * ease(f), min(y, 69), a * 11 + i * 2, 0.88 + 0.12 * f);
      }
    }
  }
  function splash(
    surf: number,
    hit: Shot | undefined,
    age: number,
    tail: number,
    k: number,
    base: number[],
    tip = waterline(surf, hit, age, tail),
  ) {
    if (!hit || k < 0.01) return;
    if (hit.id === 23) {
      for (const d of [-1, 1]) {
        const phase = (age * 2.8 + (d > 0 ? 0.22 : 0)) % 1;
        const rise = sin(PI * phase) * k;
        const center = 4 + 11 * phase;
        for (let x = 0; x < 17; x++) {
          const mound = exp(-0.075 * (x - center) ** 2);
          const h = round(k * (3 - x / 6) + rise * 9 * mound);
          if (h <= 0) continue;
          const y = round(tip(d * x)) - h;
          const col = C + (d < 0 ? -x - 1 : x);
          px(col, y, 1, h + 2, '#ffad41');
          px(col, y, 1, h, '#ffde82');
          px(col, y, 1, max(1, h - 2), milk);
          if (mound > 0.45) px(col, y, 1, 1, '#fff');
        }
      }
      return;
    }
    const p = liquid(hit.id) ? dye[hit.id] : base,
      light = tint(p, white, 0.57),
      bright = tint(p, white, 0.93),
      solid = tint(p, white, 0.12),
      dark = tint(p, shade, 0.24);
    const thick = viscous(hit.id);
    const kick = hit.id === 29 ? 0.29 : thick ? 0.62 : 1;
    for (const d of [-1, 1]) {
      const period = thick ? 0.39 : 0.29;
      const delay = d < 0 ? 0 : 0.034;
      const pulse = age - delay;
      if (pulse < 0) continue;
      const cycle = floor(pulse / period);
      const dt = pulse % period;
      const seed = hit.id + d * 7 + cycle * 11;
      const power = cycle === 0 ? 1 : 0.37 + 0.38 * rand(seed);
      const spread = 6 + rand(seed + 1) * 6;
      const u = clamp(dt / (0.24 + 0.04 * rand(seed)));
      const height =
        (15 + 5 * rand(seed + 2)) *
        power *
        kick *
        sin(PI * u) ** 1.3 *
        exp(-tail * 15);
      const foot = 3 + 8 * u;
      const anchor = tip(d * foot);
      for (let j = 0; j < height; j++) {
        const f = j / height;
        const x = C + d * (foot + spread * f * f * (0.2 + u));
        const y = anchor - j;
        const w = max(1, round((4.5 - 3.5 * f) * (1 - u) + 0.7));
        px(x - w, y, 2 * w, 1, dark);
        px(x - w, y, 2 * w - 1, 1, solid);
        px(x - d * (w - 1), y, 1, 1, f > 0.5 ? bright : light);
        if (j >= height - 1 && height > 3) {
          puff(x, y, w, solid);
          px(x - 1, y - 1, 2, 1, bright);
        }
      }
      for (let i = 0; i < 6; i++) {
        const born = 0.075 * i;
        const flightTime = (pulse - born) % 0.45;
        if (pulse < born || flightTime < tail) continue;
        const key =
          hit.id * 17 + d * 23 + i + floor((pulse - born) / 0.45) * 31;
        const launch = (77 + rand(key) * 50) * kick;
        const x = 4 + (20 + rand(key + 1) * 42) * flightTime;
        const y = surf - 2 - launch * flightTime + 275 * flightTime ** 2;
        if (y > tip(x * d) || (x > width(y) - 3 && y > RIM)) continue;
        const a = C + d * x;
        if (i % 3 === 0) {
          px(a - 1, y, 3, 2, dark);
          px(a - 1, y - 1, 2, 2, solid);
        }
        px(a, y - 1, 1, 2, light);
        px(a, y - 1, 1, 1, bright);
      }
    }
  }
  function lights(t: number, k: number, ready: number, col: number[]) {
    const celebrate =
      ready >= 0 && ready < 0.95
        ? min(1, ready * 10) * ease((0.95 - ready) / 0.5)
        : 0;
    if (k > 0.01 || celebrate) {
      glow(C, 48, 48, 42, tint(col, white, 0.17), k * 0.65);
      glow(C, 49, 59, 39, '#ffd966', 0.63 * celebrate);
      const light = celebrate ? '#ffe383' : tint(col, white, 0.38);
      const core = celebrate ? '#fffbd9' : tint(col, white, 0.79);
      for (const d of [-1, 1]) {
        const x = C + (d === 1 ? 43 : -47);
        for (let i = 0; i < 10; i++) {
          const a = celebrate || k * (0.48 + 0.52 * sin(i * 0.74 - t * 12));
          const y = 14 + i * 4.75;
          c.globalAlpha = clamp(a);
          box(x, y, 4, 4, light);
          box(x + 1, y, 2, 4, core);
          c.globalAlpha = 1;
        }
        if (celebrate) {
          c.globalAlpha = celebrate;
          for (let i = 0; i < 3; i++) {
            const u = ease((ready - 0.028 * i) / 0.17);
            for (let j = 0; j < (15 - i * 3) * u; j++) {
              const x = C + d * (21 + j),
                y = 43 + i * 5 - round(j * 0.27);
              px(x, y, 1, 4, '#a34123');
              px(x, y, 1, 3, '#ffb032');
              px(x, y, 1, 1, '#fff2a1');
            }
          }
          c.globalAlpha = 1;
        }
      }
    }
  }
  function reflections(
    t: number,
    surf: number,
    tip: (x: number) => number,
    k: number,
    pull: number,
  ) {
    const depth = FLOOR - surf;
    if (depth < 3) return;
    for (const d of [-1, 1]) {
      const phase = t * 2.7 + d * 1.8;
      const u = d * (width(surf) - 5);
      const wave = tip(u);
      const top = wave + 2;
      const focus = 0.42 + 0.29 * sin(phase) + (0.11 * (wave - surf)) / 5;
      for (let y = round(top); y < FLOOR - 1; y++) {
        const f = (y - top) / depth;
        const x = C + d * (width(y) - 5 + sin(f * 5 + phase));
        const beam = exp(-75 * (f - focus) ** 2);
        c.globalAlpha = beam * (0.32 + 0.37 * k);
        px(x, y, 1, 1, '#fffacc');
        if (beam > 0.82) px(x - d, y, 1, 1, '#d3ffff');
      }
      c.globalAlpha = 1;
      if (top < 68)
        glint(
          C + u,
          top + depth * focus,
          max(0, cos(phase) - 0.85) * (8 + 5 * k),
          '#e4ffff',
        );
      if (!pull) continue;
      const spin = 15 * drained(t) + (d * PI) / 2;
      for (let i = 0; i < 24; i++) {
        const f = i / 24;
        const angle = spin - f * 5;
        const x = 15 * (1 - f) * cos(angle);
        const y = lerp(tip(x) + 1, FLOOR - 1, f * (0.67 + 0.17 * sin(angle)));
        c.globalAlpha = pull * sin(f * PI) * (0.41 + 0.24 * cos(angle));
        px(C + x, y, 2, 1, '#fff6db');
        if (i % 5 === 0) px(C + x, y + 1, 1, 1, '#dcffff');
      }
      c.globalAlpha = 1;
    }
  }
  function paint() {
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.drawImage(machine, 0, 0);
    c.scale(scale, scale);
    c.imageSmoothingEnabled = false;
    const t = motion.matches ? 0 : clock,
      mix = material(t),
      fl = flavor(mix),
      total = volumeOf(mix),
      surf = height(total),
      at = t - flight(surf);
    let hit: Shot | undefined;
    for (const shot of shots) {
      if (shot.start > at) break;
      hit =
        shot.id === 23 && hit?.id === 23 && hit.end === shot.start
          ? { ...shot, start: hit.start }
          : shot;
    }
    const flow = shots.find((s) => t >= s.start && t < s.end);
    const age = hit ? at - hit.start : 99,
      tail = hit ? max(0, at - hit.end) : 99;
    const k = ease(age / 0.055) * exp(-tail * 5),
      ready = total >= capacity - 0.01 && hit ? at - hit.end : 99;
    const color = flow ? dye[flow.id] : hit ? dye[hit.id] : fl.base;
    const selected = flow?.id ?? (tail < 0.12 ? hit?.id : undefined);
    if (selected !== activeId) {
      activeId = selected;
      onActive?.(selected);
    }
    if (glass) {
      lights(t, k, ready, color);
      oval(C, 76, 27, 3, '#06131dc4');
      glow(C, 76, 30, 4, tint(fl.base, white, 0.16), 0.23 + k * 0.37);
      glassEdge();
      if (fl.has) above(t, mix, surf);
      // Clip spray to the glass only below the rim.
      const wave = waterline(surf, hit, age, tail);
      const p = drained(t);
      const pull =
        (draining?.pull || 0) * sin(PI * p) * ease((FLOOR - surf) / 6);
      const center = 3.2 * sin(11 * p);
      const tip = pull
        ? (x: number) =>
            min(
              73,
              wave(x) +
                pull *
                  (10 * exp(-((x - center) ** 2) / 29) -
                    2.4 +
                    2.5 * sin(x * 0.21 + 13 * p)),
            )
        : wave;
      const stir = max(k, pull);
      c.save();
      c.beginPath();
      c.rect(0, 0, W, RIM);
      for (let y = RIM; y < FLOOR; y += 10) {
        const r = width(y) - 1;
        c.rect(C - r, y, 2 * r, min(10, FLOOR - y));
      }
      c.clip();
      arrangeSlices(t, mix);
      drink(t, mix, fl, surf, stir, hit, age, tail, tip);
      if (fl.has) {
        reflections(t, surf, tip, stir, pull);
        edge(t, mix, surf, stir, hit, tip);
      }
      jet(t, fl.has && hit?.id !== 3 ? tip(0) : surf);
      if (fl.has) splash(surf, hit, age, tail, k, fl.base, tip);
      pulp(t, mix, surf, stir, tip);
      c.restore();
      finishGlass(t);
    }
    const down = shots.length
      ? round(
          2 *
            ease((t - shots[0].start + 0.03) / 0.062) *
            (1 - ease((t - next) / 0.17)),
        )
      : 0;
    spout(down, flow, tint(color, white, 0.22));
  }

  // Non-dispenser reagents can be brought in or produced by a reaction. Keep
  // their own colours and volumes, but don't assign unrelated garnish to them.
  const extra = new Map<string, number>();
  function pigment(item: SodaScene['contents'][number]) {
    if (item.art > 0 && item.art < sodaColors.length) return item.art;
    const id = extra.get(item.id) ?? sodaColors.length + extra.size;
    extra.set(item.id, id);
    dye[id] = /^#[0-9a-f]{6}/i.test(item.color)
      ? rgb(item.color)
      : [190, 205, 225];
    return id;
  }
  function update(scene: SodaScene) {
    const changedGlass =
      glass !== !!scene.glass || capacity !== (scene.capacity || 50);
    const fresh = lastEvent !== scene.event_id;
    const initial = lastEvent === undefined;
    lastEvent = scene.event_id;
    glass = !!scene.glass;
    capacity = scene.capacity || 50;
    const target: Mix = {};
    // A reaction can combine multiple juices into one reagent. Keep the
    // original slices on the surface without counting the product twice.
    const flavors = scene.contents.flatMap((item) =>
      item.flavors?.length ? item.flavors : item,
    );
    for (const item of flavors) {
      const id = pigment(item);
      target[id] = (target[id] || 0) + item.volume;
    }
    const changedMix = Object.keys({ ...target, ...contents }).some(
      (key) => target[+key] !== contents[+key],
    );
    if (!initial && !fresh && !changedMix && !changedGlass) return;
    contents = target;
    if (
      initial ||
      changedGlass ||
      !glass ||
      document.hidden ||
      motion.matches ||
      (fresh && scene.event_type === 'reset')
    ) {
      if (changedGlass || (fresh && scene.event_type === 'reset')) {
        slices.clear();
      }
      reset();
    } else if (fresh && scene.event_type === 'pour' && scene.doses?.length) {
      enqueue(scene.doses.map((item) => [pigment(item), item.volume]));
    } else if (fresh && scene.event_type === 'drain') {
      drain();
    } else if (!shots.length) {
      // Chemistry can change the target without a new dose. While pouring,
      // tick() picks up the latest contents once the last drops have landed.
      if (draining) settled = { ...contents };
      else reset();
    }
    paint();
    request();
  }
  function resume() {
    cancelAnimationFrame(raf);
    raf = 0;
    previous = 0;
    reset();
    request();
    if (!document.hidden) paint();
  }
  motion.addEventListener('change', resume);
  document.addEventListener('visibilitychange', resume);
  // Only stylesheet SVG references are embedded in the client bundle.
  const mark = getComputedStyle(ctx.canvas)
    .getPropertyValue('--soda-mark')
    .trim();
  const wings = /^url\(["']?(.*?)["']?\)$/.exec(mark)?.[1];
  if (wings) {
    pig.onload = paint;
    pig.src = wings;
  }
  return {
    update,
    dispose() {
      pig.onload = null;
      cancelAnimationFrame(raf);
      motion.removeEventListener('change', resume);
      document.removeEventListener('visibilitychange', resume);
    },
  };
}
