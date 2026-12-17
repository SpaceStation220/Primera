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
  dye[31] = [201, 24, 80];
  dye[32] = [139, 21, 49];
  dye[30] = [187, 49, 32];
  const fizzy = new Set([2, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 33]);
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
  ) => {
    if (intensity <= 0.01) return;
    c.save();
    c.globalAlpha = clamp(intensity);
    c.translate(x, y);
    c.scale(rx, ry);
    const g = c.createRadialGradient(0, 0, 0, 0, 0, 1);
    g.addColorStop(0, col);
    g.addColorStop(1, 'transparent');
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
    c = machine.getContext('2d')!;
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
    draining: { from: Mix; t: number } | null = null,
    next = 0,
    idle = 0;
  const height = (n: number) => FLOOR - 44 * clamp(n / capacity);
  const flight = (y: number) =>
    (sqrt(144 ** 2 + 2 * 1640 * max(0, y - NOZZLE)) - 144) / 1640;
  function material(t: number) {
    const mix = { ...settled };
    if (draining) {
      const f = ease((t - draining.t) / 0.34);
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
    if (motion.matches) {
      reset();
      return;
    }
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
    request();
  }
  function reset() {
    for (const id of slices.keys()) if (!contents[id]) slices.delete(id);
    shots = [];
    draining = null;
    settled = { ...contents };
    next = clock;
    request();
  }
  function drain() {
    if (motion.matches) {
      reset();
      return;
    }
    const from = material(clock);
    previous = performance.now();
    // The actual drain is immediate. Its visual surface continues to its
    // target even if a fresh pour starts before that motion has completed.
    settled = { ...contents };
    shots = [];
    draining = { from, t: clock };
    next = clock;
    request();
  }
  function request() {
    if (!raf && !motion.matches && !document.hidden)
      raf = requestAnimationFrame(tick);
  }
  function refresh() {
    paint();
    request();
  }
  function tick(ts: number) {
    raf = 0;
    const speed = max(1, (next - clock) / 0.94);
    const dt = previous ? max(0, (ts - previous) * 0.001) : 0;
    previous = ts;
    clock += dt * speed;
    const poured = shots.length && clock - next > 1.3;
    const emptied = draining && clock - draining.t > 0.34;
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
      if (+id === 3 || !vol) continue;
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
      if (fizzy.has(+id)) soda += vol;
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
  const intensity = (mix: Mix, id: number) =>
    clamp((mix[id] || 0) / 2) *
    (0.6 + 0.4 * clamp(((mix[id] || 0) * 4) / max(1, sum(mix))));
  function puff(x: number, y: number, r: number, col: string) {
    r = round(r);
    for (let j = -r; j <= r; j++) {
      const h = round(sqrt(r * r - j * j) * 0.83);
      px(x - h, y + j, 2 * h + 1, 1, col);
    }
  }
  function above(t: number, mix: Mix, surf: number) {
    const tea = intensity(mix, 4),
      coffee = intensity(mix, 22),
      cold = intensity(mix, 26);
    const hot = max(coffee, tea);
    if (hot) {
      // A narrow amber wisp for tea. Coffee adds a second curl and a broken central thread.
      const heat = hot * (1 - 0.2 * cold - 0.27 * clamp((mix[3] || 0) / 12));
      const brim = clamp((46 - surf) / 16);
      const steam = (
        anchor: number,
        phase: number,
        dir: number,
        size: number,
        ink: string,
      ) => {
        const length = min(41, surf - 9) * size;
        for (let i = 0; i < length; i++) {
          const v = i / length,
            rise = t * 3.1 - i * 0.27 + phase;
          const x =
            anchor +
            dir *
              (v * 6 +
                brim * (6 + 5 * v) +
                (1 + v * 2) * sin(rise) +
                1.2 * sin(0.48 * rise - 0.3));
          const alpha =
            clamp(0.71 + 0.36 * cos(i * 0.39 - t * 4.4 + phase)) *
            (1 - v ** (1.7 + brim));
          const w = round(1 + alpha * 2.6 * size + v * 1.3);
          if (alpha < 0.04) continue;
          const y = surf - 2 - i;
          c.globalAlpha = heat * alpha * 0.28;
          px(x - w / 2 - 1, y, w + 2, 1, ink);
          c.globalAlpha = heat * alpha * 0.79;
          px(x - w / 2, y, w, 1, ink);
          if (alpha > 0.74) px(x - w / 2, y, 1, 1, spark);
        }
      };
      if (coffee) {
        steam(C - 8, 0.4, -1, 1, '#ffecdb');
        steam(C + 8, 3.8, 1, 0.91, '#ffe5cf');
        if (!tea && brim < 0.65) steam(C, 1.7, -1, 0.58, '#ffd3af');
      }
      if (tea) steam(C, 1.2, 1, 0.94, '#ffe7a2');
      c.globalAlpha = 1;
    }
    if (!cold) return;
    // Chilled vapour collects over the surface and curls down the sides of the well.
    for (const d of [-1, 1]) {
      const edge = min(45, surf - 3);
      const top = min(surf - 2, max(25, edge - 6));
      const vapour = cold * (0.65 + 0.35 * clamp((mix[26] || 0) / 5));
      glow(C + 20 * d, top, 20, 14, '#5de8ff', 0.31 * vapour);
      for (let i = 0; i < 10; i++) {
        const f = (t * 0.57 + i * 0.1 + (d < 0 ? 0.3 : 0)) % 1;
        const x = C + d * (6 + 30 * f),
          y =
            surf -
            2 +
            (top - surf) * ease(f * 2.4) +
            14 * f ** 2 +
            1.6 * sin(i + t * 2);
        const w = 2 + 5 * f;
        c.globalAlpha = vapour * 0.35 * sin(PI * f);
        puff(x, y, w, '#7df6ff');
        c.globalAlpha = vapour * 0.56 * sin(PI * f);
        px(x - w, y - 1, w * 2 + 1, 2, '#b3fffd');
        px(x - w + 1, y - 2, w * 1.3, 1, spark);
      }
      for (let i = 0; i < 4; i++) {
        const f = (t * 0.6 + i * 0.25 + d * 0.12 + 1) % 1;
        const x = C + d * (23 + 10 * rand(i + d * 8) + sin(f * 6 + 5 * i)),
          y = top - 4 + f * 22;
        c.globalAlpha = vapour * min(1, sin(PI * f) * 1.5);
        glint(x, y, i % 3 ? 1 : 2, '#a4ffff');
        if (i % 3 === 0)
          for (const u of [-1, 1])
            for (const v of [-1, 1]) px(x + u * 2, y + v * 2, 1, 1, '#ccfffd');
      }
      c.globalAlpha = 1;
    }
  }
  function depthEffects(
    t: number,
    mix: Mix,
    surf: number,
    k: number,
    hit: Shot | undefined,
    age: number,
    tail: number,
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
    const mind = intensity(mix, 31),
      tiri = intensity(mix, 32),
      cream = intensity(mix, 23);
    if (mind) {
      const active = hit?.id === 31 ? k : 0;
      for (let i = -1; i < 5; i++) {
        const v = (((i + 1) * 0.27 + t * 0.16) % 1.35) - 0.13;
        const phase = t * 1.45 + i * 1.8;
        for (let j = -20; j < 20; j++) {
          const wave =
            sin(j * 0.21 + phase) * 2.6 + cos(j * 0.12 - phase * 1.3) * 2.3;
          const y = surf + v * h + wave;
          const color = rainbow(0.39 * t + j * 0.011 + i * 0.32);
          c.globalAlpha = mind * (0.72 + 0.18 * active);
          px(
            C + j,
            y,
            1,
            4 + 2 * sin(phase + j * 0.22),
            tint(color, shade, 0.08),
          );
          c.globalAlpha = mind * 0.8;
          px(C + j, y, 1, 1, tint(color, white, 0.43));
          if (sin(j * 0.3 + phase * 2.8) > 0.93) px(C + j, y, 1, 1, spark);
        }
      }
      c.globalAlpha = 1;
    }
    if (tiri) {
      for (let i = 0; i < 2; i++) {
        const f = (t * 0.37 + 0.5 * i) % 1;
        c.globalAlpha = tiri * 0.84;
        for (let x = -20; x < 20; x++) {
          const y =
            surf +
            f * h +
            2 * cos(x * 0.33 + t * 3) +
            1.5 * sin(x * 0.14 - t * 2);
          px(C + x, y - 3, 1, 4, '#7a143b');
          px(C + x, y, 1, 2, '#f83551');
          px(C + x, y + 1, 1, 1, '#ff9964');
        }
      }
      c.globalAlpha = 1;
    }
    if (mix[24]) {
      // Denser pomegranate syrup sinks in ropes under the fresh pour.
      const r = intensity(mix, 24),
        fresh = hit?.id === 24 ? k : 0;
      for (let i = 0; i < 4; i++) {
        const f = (t * 0.29 + i * 0.27) % 1;
        const x = C + [-11, 4, 11, -4][i] + 2 * sin(t * 2 + i);
        const y = surf + f * h;
        c.globalAlpha = r * min(1, sin(PI * f) * 1.6) * (0.58 + 0.42 * fresh);
        px(x, y - 9, 1, 9, '#ff3657');
        puff(x, y, 2, '#990f39');
        px(x - 1, y - 2, 2, 2, '#ff6c66');
      }
      c.globalAlpha = r * 0.52;
      px(C - 18, 69, 37, 5, '#8e1436');
      c.globalAlpha = 1;
    }
    if (cream) {
      // Three plumes descend with the pour, then fold back around the coffee.
      const fresh = hit?.id === 23 ? clamp((age + 0.06) * 2.4) : 1;
      const boost = hit?.id === 23 ? exp(-tail * 2) : 0;
      const creamBase = mix[22] ? '#e7aa65' : '#f1cb9f';
      for (let i = 0; i < 3; i++) {
        const d = i === 0 ? -1 : 1,
          phase = i * 2.13 + t * (1.15 + i * 0.16);
        const drop = h * fresh * (0.64 + 0.18 * sin(phase) + 0.17 * boost);
        const center = i === 2 ? 0 : d * 9;
        for (let j = 0; j <= drop; j++) {
          const f = j / max(1, drop),
            w = 1 + 3 * (1 - f) + 2 * sin(phase + f * 6.28) ** 2;
          const x = C + center * (0.5 + 0.54 * f) + sin(f * 4.8 - phase) * 3;
          c.globalAlpha = cream * (0.7 - 0.39 * f + 0.24 * boost);
          px(x - w, surf + j, 2 * w, 1, milk);
          px(x - w, surf + j, 1, 1, creamBase);
        }
        const bx = C + center + sin(4.8 - phase) * 3;
        for (const dir of [-1, 1]) {
          const size = 2.8 + 1.6 * sin(phase * 0.89 + dir * 1.35);
          const origin = surf + drop - 3 + dir * 2.3 * sin(phase);
          c.globalAlpha = cream * (0.27 + 0.25 * boost);
          puff(bx + dir * 1.5, origin - 1, 4, creamBase);
          for (let j = 0; j < 14; j++) {
            const a = j * 0.34 + 0.32 * cos(phase),
              r = size * (1 - j * 0.049);
            const x = bx + dir * (size - r * cos(a)),
              y = origin + r * sin(a);
            c.globalAlpha = cream * (0.32 - j * 0.014 + 0.18 * boost);
            puff(x, y, j < 8 ? 3 : 2, creamBase);
            c.globalAlpha = cream * (0.64 - j * 0.024 + 0.12 * boost);
            px(x, y, 2, 1, milk);
          }
        }
      }
      c.globalAlpha = 1;
    }
    for (const id of [6, 25, 27, 28, 30, 29]) {
      if (!mix[id]) continue;
      const sugar = id === 29,
        orange = id === 27,
        tomato = id === 30;
      const ink = sugar
        ? spark
        : orange
          ? '#ffdd71'
          : tomato
            ? '#a4332c'
            : id === 25
              ? '#d9f879'
              : '#fff4a8';
      const n = round(
        (sugar ? 22 : orange ? 16 : 9) * clamp(h / 19) * intensity(mix, id),
      );
      c.globalAlpha = 0.87;
      for (let i = 0; i < n; i++) {
        const f =
          (rand(i + id * 15) + t * (sugar ? 0.44 : tomato ? 0.055 : 0.115)) % 1;
        const x = C - 15 + 30 * rand(i + id) + sin(f * 6 + i) * 1.75,
          y = surf + h * f;
        px(x, y, orange || tomato ? 2 : 1, orange && i % 3 === 0 ? 2 : 1, ink);
        if (sugar && i % 5 === 0) glint(x, y, max(0, sin(t * 4 + i)) * 1.6);
        if (orange || tomato)
          px(x, y + 1, 1, 1, tomato ? '#ffc061' : '#f17109');
      }
      c.globalAlpha = 1;
    }
    c.restore();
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
  function bubbles(
    t: number,
    mix: Mix,
    surf: number,
    tip: (x: number) => number,
    k: number,
    hit: Shot | undefined,
  ) {
    const ids = Object.keys(fizz)
      .map(Number)
      .filter((id) => mix[id] > 0.03);
    const total = ids.reduce((n, id) => n + mix[id], 0);
    for (const id of ids) {
      const [lanes, speed, inks, drift, n] = fizz[id],
        ratio = mix[id] / total;
      const count = round(n * ratio + (hit?.id === id ? k * 7 : 0));
      if (!count) continue;
      c.globalAlpha = clamp(0.65 + ratio * 0.35);
      for (let i = 0; i < count; i++) {
        const lane = i % lanes.length,
          f =
            (t * speed * (0.89 + 0.19 * rand(lane + id)) +
              rand(id + lane * 11) +
              i / count) %
            1;
        const x = lanes[lane] + sin(t * 3 + i + f * 6) * drift;
        const y = 72 - f * max(0, 71 - surf);
        if (y < tip(x) + 3) continue;
        const col = inks[(i + lane * 2) % 2];
        if (i % 5 === 1 && y < 71) {
          px(C + x, y - 1, 1, 1, col);
          px(C + x - 1, y, 1, 1, col);
          px(C + x + 1, y, 1, 1, col);
          px(C + x, y + 1, 1, 1, '#ffffff70');
        } else px(C + x, y, id === 33 && y < surf + 6 ? 2 : 1, 1, col);
      }
      c.globalAlpha = 1;
    }
    if (k > 0.05)
      for (let i = 0; i < 13 * k; i++) {
        const x = (rand(i + 100) - 0.5) * 22 + 1.5 * sin(t * 3 + i),
          y = surf + 3 + ((t * 0.91 + rand(i + 60)) % 1) * 14;
        if (y < 72) px(C + x, y, 1, 1, '#fffadaaf');
      }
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
    const p = tile.getContext('2d')!;
    sprite.rows.forEach((row, j) => {
      [...row].forEach((ch, i) => {
        if (ink[ch]) {
          p.fillStyle = ink[ch];
          p.fillRect(i, j, 1, 1);
        }
      });
    });
  }
  // First two slices ride either bank of the splash. Subsequent ones settle
  // further in, never displacing one already afloat. Repeated doses share a slice.
  const slices = new Map<number, { lane: number; born: number }>();
  function pulp(t: number, mix: Mix, surf: number, k: number) {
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
    for (const [id, { lane, born }] of slices) {
      const f = clamp((t - born) / 0.58),
        d = lane === 0 ? juiceArt[id].side : Math.sign(lane);
      const travel = 1 - (1 - f) ** 2.4;
      const exit =
        draining && !contents[id] ? ease((t - draining.t) / 0.34) : 0;
      const start = ease(f / 0.43);
      const edge = 12.6 + 2.9 * clamp((70 - surf) / 40);
      const x =
        C +
        lerp(d * 1.6, edge * lane, travel) +
        d * 1.18 * sin(PI * f) +
        0.55 * sin(t * 2.7 + id) * travel;
      const inner = abs(lane) === 0.5;
      const offset = lerp(
        inner ? -2.5 : lane === 0 ? -0.3 : 0.5,
        inner ? 1.6 : 3.5,
        ease((41 - surf) / 11),
      );
      const bob =
        0.62 * sin(t * 3.1 + id) + k * 0.82 * sin(t * 12 + lane * 2.1);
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
      const tilt =
        d * ((1 - travel) * 0.95 - 0.17) +
        0.13 * sin(t * 2.8 + id) +
        k * 0.12 * sin(t * 11 + lane);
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

  function edge(t: number, mix: Mix, surf: number, k: number, hit?: Shot) {
    const has = (id: number) => mix[id] > 0.08,
      hot = has(22),
      ice = has(3);
    const w = width(surf) - 2;
    if (hot || has(23) || has(10) || has(16)) {
      const m = has(23) || has(10) ? 2 : 1;
      const head = has(23)
        ? '#fff8d8'
        : has(10)
          ? '#ccffed'
          : hot
            ? '#e7ac6b'
            : '#ffe99a';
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
    if (has(29)) {
      const sugar = mix[29] / sum(mix),
        fresh = hit?.id === 29 ? k : 0;
      if (sugar > 0.5 || fresh > 0.2)
        for (let i = -14; i <= 14; i++) {
          const h = round(
            (1 - abs(i) / 15) * (sugar * 6 + fresh * 4) + rand(i) * 2,
          );
          px(C + i, surf - h, 1, h + 1, i % 3 ? '#dce4f1' : '#f3eedc');
          px(C + i, surf - h, 1, 2, spark);
        }
      glint(C + 7, surf - 2 - sugar * 3, sin(3 * t) * 1.6 + 1);
    }
    // Non-juice toppings float separately. A splash cannot replace an established topping.
    const accents = [26, 8, 15, 9, 13, 5, 17, 14, 33, 12, 11, 16];
    const priority = (id: number) => (id === 26 ? 50 : 0) + mix[id];
    const picked = accents
      .filter(has)
      .sort((a, b) => priority(b) - priority(a))
      .slice(0, 2);
    let first = 0;
    for (const id of picked) {
      const d = first ? -first : [8, 13, 14, 33].includes(id) ? -1 : 1;
      first ||= d;
      let x = C + d * (width(surf) - 6),
        y = min(
          70,
          surf - 1 + sin(t * 2 + id) * 0.8 + 1.5 * k * sin(t * 9 + id),
        );
      c.globalAlpha = clamp(mix[id] / 1.3);
      if (id === 26) leaves(x - 2, y + 2, '#46dc9a');
      if (
        id === 6 ||
        id === 9 ||
        id === 13 ||
        id === 25 ||
        id === 27 ||
        id === 5
      ) {
        wheel(x, y, id);
        if (id === 9 && picked.length === 1) {
          for (let i = 0; i < 9; i++)
            px(
              C - 17 + i,
              y - 2 + sin(i * 0.67) * 2,
              2,
              2,
              i % 2 ? '#ffdf50' : '#fff6ab',
            );
        }
      }
      if (id === 8 || id === 15) {
        for (let i = 0; i <= 7; i++)
          px(
            x - d * (i - 2),
            y - i * 0.64 - 4 - sin(i * 0.5) * 2,
            2,
            1,
            '#873038',
          );
        puff(x, y - 2, 4, '#891d36');
        puff(x, y - 3, 3, '#ff3142');
        px(x - 1, y - 5, 2, 1, '#fff3be');
      }
      if (id === 14 || id === 33) {
        for (let i = 0; i < 15; i++) {
          const v = i * 0.57,
            a = x + cos(v) * 4,
            b = y - 8 + i * 0.58 + sin(v) * 1.4;
          px(a, b, 2, 2, id === 33 ? '#f9d741' : '#cc701a');
          px(a, b, 2, 1, '#fff4aa');
        }
      }
      if (id === 17 || id === 5) {
        const j = id === 5 ? C - 8 : x;
        for (let i = 0; i < (id === 5 ? 1 : 2); i++) {
          const b = i ? C - 11 : j;
          px(b - 4, y - 2, 8, 6, '#ba6e3b');
          px(b - 3, y - 3, 7, 5, '#efb869');
          px(b - 3, y - 3, 6, 2, '#fff6d8');
          px(b - 3, y, 2, 2, '#ffde9c');
        }
      }
      if (id === 12) {
        for (let i = 0; i < 15; i++) {
          const a = x - 3 * cos(i * 0.33 + t * 0.55),
            b = y - i * 0.64;
          px(a, b, 3, 2, '#681638');
          px(a, b, 1, 1, '#ff91ae');
        }
      }
      if (id === 11 || id === 16) {
        x = C - 4;
        y = surf + 4;
        if (y > 49) y = surf - 7;
        const decal =
          id === 11
            ? [
                '   ##   ',
                '   ##   ',
                '########',
                '########',
                '   ##   ',
                '   ##   ',
              ]
            : [' #  ### ', '##    # ', ' #  ### ', ' #    # ', '### ### '];
        decal.forEach((row, j) => {
          [...row].forEach((ch, i) => {
            if (ch === '#') {
              px(x + i, y + j, 2, 2, id === 11 ? '#513874' : '#99512c');
              px(x + i, y + j, 1, 1, id === 11 ? '#f6d5ff' : '#fff396');
            }
          });
        });
      }
      c.globalAlpha = 1;
    }
  }

  function drink(
    t: number,
    mix: Mix,
    fl: ReturnType<typeof flavor>,
    surf: number,
    k: number,
    hit: Shot | undefined,
    age: number,
    tail: number,
  ) {
    const { base, gassy, has } = fl,
      iceVol = mix[3] || 0;
    const w = width(surf) - 1,
      tip = (x: number) =>
        surf +
        min(3, 74 - surf) *
          k *
          (0.6 * cos(0.27 * x + 1.6 * sin(t * 16)) +
            0.5 * sin(x * 0.13 - t * 13) +
            0.6 * max(0, 1 - abs(x) / 6));
    const pigment = hit ? dye[hit.id] : base;
    if (has) {
      const depth = FLOOR - surf;
      const stripe = grad(C - 21, 0, 42, 0, [
        tint(base, shade, 0.48),
        tint(base, white, 0.16),
        tint(base, shade, 0.08),
        tint(base, shade, 0.26),
        tint(base, shade, 0.04),
        tint(base, shade, 0.44),
      ]);
      for (let y = round(surf) + 1; y < FLOOR; y++) {
        const r = width(y) - 1;
        px(C - r, y, 2 * r, 1, stripe);
        px(
          C - r,
          y,
          2 * r,
          1,
          `rgba(24,7,44,${0.03 + 0.5 * clamp((y - surf) / depth)})`,
        );
        px(C - r + 2, y, 1, 1, '#fff6b841');
        px(C + r - 3, y, 1, 1, '#ffe7a72b');
      }
      for (let x = -w; x < w; x++) {
        const top = round(tip(x)),
          h = round(1 + 2 * sqrt(max(0, 1 - (x * x) / w / w)));
        const spread = 6 + 3 * sin(x * 0.27 - t * 6);
        if (top < surf + 2) px(C + x, top, 1, surf + 2 - top, stripe);
        if (k > 0 && hit?.id !== 3) {
          const reach = min(
            73 - top,
            max(
              0,
              k *
                (spread +
                  (14 + 3 * sin(x * 0.74 - t * 10)) * exp((-x * x) / 52)),
            ),
          );
          px(C + x, top, 1, reach, tint(base, pigment, 0.84 * k));
          if (abs(x) < 6)
            px(
              C + x,
              top,
              1,
              min(max(0, reach), 13 - abs(x) * 1.7),
              tint(pigment, white, 0.28),
            );
        }
        px(C + x, top - h / 2, 1, h, tint(base, white, 0.5));
        px(C + x, top - h / 2 - 1, 1, 1, tint(base, white, 0.79));
      }
      depthEffects(t, mix, surf, k, hit, age, tail);
      bubbles(t, mix, surf, tip, k, hit);
    }
    if (iceVol > 0) {
      const count = min(12, Math.ceil(iceVol / 2.5));
      for (let j = count - 1; j >= 0; j--) {
        const x = [-10, 9, 0, 11, -11, 0][j % 6],
          y = has
            ? min(
                69,
                surf +
                  2 +
                  floor(j / 3) * 8 +
                  2 * sin(t * 2 + j) +
                  k * sin(t * 13 + j) * 3,
              )
            : 69 - (j % 3 === 2 ? 5 : 0) - floor(j / 3) * 9;
        if (j >= 3 && y >= 69) continue;
        ice(
          C + x + k * 2 * sin(j + t * 8),
          y,
          (j % 2 ? 1 : -1) * 0.52 +
            0.22 * sin(t * 2 + j) +
            k * 0.38 * sin(t * 9 + j),
        );
      }
    }
    if (has) {
      const foam = tint(base, white, gassy ? 0.87 : 0.65);
      for (let i = 0; i < 33; i++) {
        const x = -w + rand(i + 732) * (2 * w - 1),
          y = tip(x) + 1 + sin(i + 2 * t);
        const r = round((gassy ? 1 : 0.2) + rand(i) * k * 1.7);
        if (y > 72 || !r || (iceVol && abs(abs(x) - 9) < 4)) continue;
        px(C + x, y - r, 2, r + 1, foam);
        if (i % 3 === 0) px(C + x, y - r - 1, 1, 1, '#fffdeb');
      }
    }
  }

  function jet(t: number, surf: number) {
    if (!shots.length) return;
    for (let y = NOZZLE; y < surf + 2; y++) {
      const at = t - flight(y);
      const flow = shots.find((q) => q.start <= at && at < q.end);
      if (!flow || flow.id === 3) continue;
      const v = (at - flow.start) * 20,
        color = flow.id === 31 ? rainbow(v * 0.15) : dye[flow.id];
      const x = C + round(0.6 * sin(v * 0.8) + 0.5 * sin(y * 0.13 + t * 7));
      const w =
        (y < 20 ? 4 : y > 40 ? 2 : 3) +
        (flow.id === 23 || flow.id === 30 ? 1 : flow.id === 24 ? -1 : 0);
      if (flow.id === 29) {
        for (let i = 0; i < 4; i++)
          px(C + sin(v + i * 13) * 4, y, 1, 1, '#fffae9');
        continue;
      }
      px(x - w, y, w * 2, 1, tint(color, shade, 0.31));
      px(x - w, y, 2 * w - 1, 1, tint(color, white, 0.05));
      px(x - w, y, 1, 1, tint(color, white, 0.52));
      px(
        x - w + 1,
        y,
        1,
        1,
        tint(color, white, sin(v * 2) > 0.15 ? 0.93 : 0.4),
      );
      if (cos(v * 3.1) > 0.55) px(x + w - 2, y, 1, 1, tint(color, white, 0.51));
      if (sin(v * 2.7) > 0.88) px(x + w + 1, y, 1, 1, tint(color, white, 0.74));
    }
    for (const s of shots)
      if (s.id === 3) {
        const count = min(9, Math.ceil(s.n / 2.5));
        for (let i = 0; i < count; i++) {
          const a = t - s.start - (s.duration * i) / count;
          const y = NOZZLE + 144 * a + 820 * a * a;
          if (a >= 0 && y < surf)
            ice(C + sin(i * 4 + 1) * 7 * a * 5, y, a * 11 + i * 2, 0.88);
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
  ) {
    if (!hit || k < 0.01) return;
    const p = hit.id === 3 ? base : dye[hit.id],
      light = tint(p, white, 0.69),
      bright = tint(p, white, 0.95),
      solid = tint(p, white, 0.19);
    for (const d of [-1, 1]) {
      const h = k * (11 + 3 * sin(24 * age + d)),
        extent = 10 + 2 * sin(17 * age - d);
      for (let i = 0; i < extent; i++) {
        const f = i / extent,
          x = C + i * d,
          y = surf - k * 3 - h * (1 - (1 - f) ** 0.54) * (0.6 + f * 0.4);
        px(x, y, 1, max(2, (surf - y + 1) * (1 - f) ** 0.56), solid);
        px(x, y, 1, 1, bright);
        px(x, y + 1, 1, 1, light);
        if (i === floor(extent) - 1) {
          px(x - 1, y - 2, 3, 3, light);
          px(x - 1, y - 2, 2, 1, bright);
        }
      }
      for (let i = 0; i < 10; i++) {
        const seed = i + d * 24;
        let born = 0.047 * i + (d === -1 ? 0.018 : 0),
          dt = age - born;
        if (dt < 0) continue;
        dt %= 0.47;
        if (dt < tail) continue;
        const spread = 18 + rand(seed) * 65;
        const launch = 72 + rand(3 * seed) * 60;
        const r = rand(seed + 4) < 0.4 ? 1 : 2;
        const x = 5 + spread * dt,
          y = surf - 2 - launch * dt + 252 * dt ** 2;
        if (y > surf || (x > width(y) - 3 && y > RIM)) continue;
        px(C + d * x, y, r, r + 1, solid);
        px(C + d * x, y, 1, r, bright);
      }
    }
    for (let i = 0; i < 12; i++) {
      const x = 11 * sin(i * 8 + age * 7),
        y = surf - abs(cos(i + age * 10)) * k * 5;
      px(C + x, y, 2, 2, i % 3 ? bright : light);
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
      for (const d of [-1, 1]) {
        for (let i = 0; i < 10; i++) {
          const a = celebrate || k * (0.48 + 0.52 * sin(i * 0.74 - t * 12));
          const x = C + (d === 1 ? 43 : -47),
            y = 14 + i * 4.75;
          c.globalAlpha = clamp(a);
          box(x, y, 4, 4, celebrate ? '#ffe383' : tint(col, white, 0.38));
          box(x + 1, y, 2, 4, celebrate ? '#fffbd9' : tint(col, white, 0.79));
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
        for (let i = 0; i < 3; i++) {
          const x = C + d * (27 + rand(6 * d + i) * 10),
            y = 25 + i * 18 + 5 * sin(i + d);
          const f = (t * 2.3 + rand(d * 5 + i)) % 1;
          glint(
            x,
            y + 3 - f * 7,
            max(0, sin(PI * f) - 0.62) * 6 * k + (2 + (i % 2)) * celebrate,
          );
        }
      }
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
      total = sum(mix),
      surf = height(total),
      at = t - flight(surf);
    const hit = shots.filter((s) => at >= s.start).at(-1),
      flow = shots.find((s) => t >= s.start && t < s.end);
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
      drink(t, mix, fl, surf, k, hit, age, tail);
      if (fl.has) edge(t, mix, surf, k, hit);
      jet(t, surf);
      if (fl.has) splash(surf, hit, age, tail, k, fl.base);
      pulp(t, mix, surf, k);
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
    refresh();
  }
  function resume() {
    cancelAnimationFrame(raf);
    raf = 0;
    previous = 0;
    reset();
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
