import type { DishSurface } from './DinerDish';

type Context = CanvasRenderingContext2D;
const { round, PI, cos, sin, min, max } = Math;

function rise(t: number, start: number, end: number) {
  const x = min(1, max(0, (t - start) / (end - start)));
  return x * x * (3 - 2 * x);
}

function pulse(t: number, a: number, b: number, c: number, d: number) {
  return rise(t, a, b) * (1 - rise(t, c, d));
}

// Props share a two-screen-pixel grid. The food retains its own source
// pixels, including transparent holes, and only scales down to fit the shot.
export function dishSceneScale(f: DishSurface, maxHeight: number) {
  return min(1.5, maxHeight / f.compactHeight);
}

function stage(
  ctx: Context,
  f: DishSurface,
  maxHeight: number,
  anchor: 'top' | 'middle' | 'bottom',
) {
  const scale = dishSceneScale(f, maxHeight);
  const w = f.w * scale;
  const h = f.compactHeight * scale;
  // Extend the body, keeping each original prop at its attachment point.
  const extra = (f.h - f.compactHeight) * scale;
  const above = anchor === 'top' ? 0 : anchor === 'bottom' ? extra : extra / 2;
  ctx.translate(0, above - extra / 2);
  const draw = (x: number, y: number) => {
    ctx.drawImage(
      f.original,
      f.xMin,
      f.yMin,
      f.w,
      f.h,
      round((x - w / 2) * 2) / 2,
      round((y - h / 2 - above) * 2) / 2,
      round(2 * w) / 2,
      round(2 * (h + extra)) / 2,
    );
  };
  const rect = (
    x: number,
    y: number,
    width: number,
    height: number,
    color: string,
  ) => {
    ctx.fillStyle = color;
    ctx.fillRect(round(x), round(y), width, height);
  };
  const dot = (x: number, y: number, color: string) => rect(x, y, 1, 1, color);
  const sparkle = (x: number, y: number, radius: number, color = '#fff7cc') => {
    const r = round(radius);
    if (r <= 0) return;
    rect(x - r + 1, y, 2 * r - 1, 1, color);
    rect(x, y - r, 1, 2 * r + 1, color);
    if (r >= 3) rect(x - 1, y - 1, 3, 3, '#fffce9');
  };
  const shadow = (width = w) => {
    rect(-width / 2, 32 + extra - above, round(width), 2, '#244f54');
    rect(
      -width / 2 + 3,
      31 + extra - above,
      max(1, round(width) - 6),
      1,
      '#244f54',
    );
  };
  return { w, h, draw, rect, dot, sparkle, shadow, scale };
}

// Cache the pixel art once for all visible cards. Nothing is decoded
// or allocated as an image on subsequent frames.
function prop(rows: string[], palette: Record<string, string>) {
  let image: HTMLCanvasElement | undefined;
  return (ctx: Context, x: number, y: number) => {
    if (!image) {
      image = document.createElement('canvas');
      image.width = rows[0].length;
      image.height = rows.length;
      const paint = image.getContext('2d') as Context;
      for (const [j, row] of rows.entries()) {
        for (let i = 0; i < row.length; i++) {
          if (row[i] === '.') continue;
          paint.fillStyle = palette[row[i]];
          paint.fillRect(i, j, 1, 1);
        }
      }
    }
    ctx.drawImage(image, x, y);
  };
}

const crown = prop(
  [
    '......e......',
    'e....ede....e',
    'ed..eddde..dd',
    'eddeddcdedddd',
    '.eddccrccddc.',
    '.eddeereddcc.',
    '.bcccccccccb.',
    '.eeddddddddc.',
    '.bbbbbbbbbbb.',
  ],
  { e: '#fffcad', d: '#ffdf55', c: '#ffaf31', b: '#dc623a', r: '#f62e63' },
);

const wing = prop(
  [
    '.............wwww',
    '.........wwwweew.',
    '.....wwwweeeews..',
    '...wweeeeeewst...',
    '..weeeewwsswwww..',
    '.weewwwswwweew...',
    '.weewssweeews....',
    'wewstwwwwst......',
    'weswwweeeew......',
    'wssweeeewt.......',
    'sstwssst.........',
    'ttst.............',
  ],
  { w: '#fffbe6', e: '#fffcad', s: '#87d8d1', t: '#4388a3' },
);

function king(ctx: Context, f: DishSurface, t: number, phase: number) {
  const s = stage(ctx, f, dishScenes.crown.maxHeight, 'top');
  const q = pulse(t, 0.04, 0.74, 1.98, 2.52);
  const y = 18 + q * (2 + s.h / 18) + 0.6 * sin(phase);
  const anchor = max(3, s.w / 2 - 3);
  s.shadow();
  for (const side of [-1, 1]) {
    if (q > 0.01) {
      ctx.save();
      ctx.transform(
        side * (0.3 + 0.7 * q),
        -q * (0.18 + 0.14 * sin(2 * phase)),
        0,
        0.1 + 0.9 * q,
        side * round(anchor),
        round(y + min(6, s.h / 3)),
      );
      wing(ctx, 0, -10);
      ctx.restore();
    }
    for (let i = 0; i < 3; i++) {
      const spark = pulse(
        t,
        0.48 + i * 0.07,
        0.81 + i * 0.07,
        1.15 + i * 0.08,
        1.67 + i * 0.09,
      );
      s.sparkle(
        side * (anchor + [9, 19, 15][i]),
        [8, 15, 27][i],
        spark * (3 - (i % 2)),
      );
    }
  }
  s.draw(0, y);
  if (t > 0.16 && t < 2.66) {
    const drop = rise(t, 0.16, 0.69) - rise(t, 2.14, 2.66);
    const top = round(
      -10 + (y - s.h / 2 + 1) * drop + 1.55 * pulse(t, 0.54, 0.67, 0.67, 0.87),
    );
    // Let the crown emerge inside the glass instead of clipping it at the rim.
    ctx.save();
    ctx.globalAlpha *= min(1, (top + 10) / 12);
    crown(ctx, -6, max(2, top));
    ctx.restore();
    s.sparkle(5, top + 3, 3 * sin(PI * rise(t, 0.85, 1.52)));
  }
}

const sweet = (color: string) =>
  prop(
    [
      '..ccc..',
      '.ccwwc.',
      'ccwwwck',
      'cwwwcck',
      'wwwccck',
      '.wccck.',
      '..kkk..',
    ],
    { c: color, w: '#fff5cd', k: '#773257' },
  );
const sweets = [sweet('#f74682'), sweet('#38c5cc')];

// Draw two halves of the same inclined ring, with the meal between them.
function orbit(ctx: Context, f: DishSurface, _t: number, phase: number) {
  const s = stage(ctx, f, dishScenes.orbit.maxHeight, 'middle');
  const y = 18 + sin(phase) * 1.3;
  const r = max(26, s.w / 2 + 10);
  s.shadow();
  for (let i = 0; i < 6; i++) {
    s.sparkle(
      (i % 2 ? 1 : -1) * (r - 10 + ((i * 7) % 13)),
      [8, 25, 19, 9, 28, 12][i],
      0.9 + 1.6 * cos(2 * phase + i * 1.41),
      i % 2 ? '#d5fdff' : '#ffdacc',
    );
  }
  for (const side of [-1, 1]) {
    if (side > 0) s.draw(0, y);
    for (let x = -round(r); x <= round(r); x++) {
      const u = x / round(r);
      const v = round(y - 9 * u + side * 5 * Math.sqrt(1 - u * u));
      s.dot(x, v + 1, '#a44281');
      s.dot(x, v, '#ff73a3');
      s.dot(x, v - 1, '#ffdfb4');
    }
    for (let i = 0; i < 10; i++) {
      const u = phase + (i * PI) / 5;
      if ((sin(u) >= 0 ? 1 : -1) !== side) continue;
      const v = round(y - 9 * cos(u) + 5 * sin(u));
      s.rect((r - 4) * cos(u), v, 2, 1, '#99f7f6');
      if (i % 5 === 0) sweets[i / 5](ctx, round(r * cos(u)) - 3, v - 3);
    }
  }
}

const strands = [0.53, 0.9, 0.62, 0.75, 0.53];
function cheese(ctx: Context, f: DishSurface, t: number) {
  const s = stage(ctx, f, dishScenes.cheese.maxHeight, 'bottom');
  const q =
    pulse(t, 0.18, 1.06, 1.45, 2.35) + 0.035 * pulse(t, 1.01, 1.13, 1.13, 1.35);
  const x = round(3 * q);
  const y = 30.5 - s.h / 2 - round((19.5 - s.h / 2) * q);
  const width = max(12, round(s.w / 2));
  s.shadow(width * 2 + 4);
  s.rect(-width, 30, width * 2 + 1, 3, '#c65f24');
  s.rect(1 - width, 29, width * 2 - 1, 3, '#ffb426');
  s.rect(4 - width, 29, width * 2 - 7, 1, '#ffef87');
  s.rect(-3, 31, 7, 2, '#ffba26');
  s.rect(-1, 31, 3, 1, '#fff590');
  // Anchor the threads to actual opaque columns, including a slice's sloped edge.
  for (const [i, thickness] of strands.entries()) {
    const p = f.underside[round((f.underside.length - 1) * (0.08 + i * 0.21))];
    const startX = x + s.scale * (p.x + 0.5 - f.cx);
    const startY = round(
      y + s.scale * (p.y - f.cy - (f.h - f.compactHeight) / 2),
    );
    const foot = (p.x + 0.5 - f.cx) * s.scale - (i % 2 ? 2 : 0);
    let end = 30;
    if (i % 2) {
      const stretch =
        rise(t, 0.71 + i * 0.14, 1.12 + i * 0.13) * (1 - rise(t, 1.68, 2.25));
      end -= round(stretch * (6 + i));
      const fall = (t - 0.83 - i * 0.14) / 0.44;
      if (fall > 0 && fall < 1) {
        const yy = 24 + 6 * fall * fall;
        s.rect(startX - 1, yy - 1, 2, 3, '#ffce38');
        s.dot(startX - 1, yy, '#fff896');
      }
    }
    for (let v = startY; v <= end; v++) {
      const b = (v - startY) / max(1, end - startY);
      const u = round(startX + (foot - startX) * b * b);
      const w = round(
        thickness * (1.3 - q * 1.05 + 4.4 * (1 - b) ** 4 + 1.6 * b ** 6),
      );
      s.rect(u - w, v, 2 * w + 1, 1, '#ffdf55');
      if (w) {
        s.dot(u - w, v, '#fffba5');
        s.dot(u + w, v, '#f69a20');
      }
    }
  }
  for (const side of [-1, 1]) {
    for (let i = 0; i < 3; i++) {
      const z = rise(t, 0.48 + i * 0.1, 1.23 + i * 0.12);
      if (z > 0 && z < 1) {
        s.rect(
          x + side * (width + (4 + 3 * i) * z),
          27 - (13 + 3 * i) * sin(z * PI),
          2,
          2,
          ['#ffae22', '#fff699', '#ffdb5c'][i],
        );
      }
    }
    for (let i = 0; i < 2; i++) {
      const spark = pulse(
        t,
        0.58 + i * 0.2,
        1.1 + i * 0.21,
        1.3 + i * 0.21,
        1.89 + i * 0.14,
      );
      s.sparkle(x + side * (width + 5 + i * 4), 8 + i * 9, 3 * spark);
    }
  }
  s.draw(x, y);
}

const cube = prop(
  ['.wwwww.', 'wwaaaac', 'waawacc', 'waawccb', 'waccccb', 'accacbb', '.bbbbb.'],
  { w: '#fbffec', a: '#abffec', c: '#4debf5', b: '#279bde' },
);

function fizz(ctx: Context, f: DishSurface, t: number, phase: number) {
  const s = stage(ctx, f, dishScenes.fizz.maxHeight, 'top');
  const q = pulse(t, 0.32, 0.78, 1.42, 2.38);
  const spread = max(12, s.w / 2 + 3);
  const surface = 19 - s.h / 2 + min(5, s.h / 4);
  s.shadow(max(22, s.w));
  for (const side of [-1, 1]) {
    for (let i = 0; i < 5; i++) {
      const u = (1 + phase / (PI * 2) + 0.32 * i + side * 0.11) % 1;
      const x = round(side * (spread + 12 * u + 2 * sin(12 * u + i)));
      const y = round(31 - u * 27);
      const r = round((1 + (i % 3)) * sin(PI * u) ** 0.45);
      if (!r) continue;
      for (const z of [-1, 1]) {
        s.rect(x - r + 1, y + z * r, 2 * r - 1, 1, '#4debf5');
        s.rect(x + z * r, y - r + 1, 1, 2 * r - 1, '#4debf5');
      }
      s.dot(x - r + 1, y - r, '#fbffec');
    }
    s.sparkle(side * (spread + 13), 22, 3 * q, '#abffec');
  }
  s.draw(0, 19);
  for (const side of [-1, 1]) {
    const dt = t - (side < 0 ? 0.58 : 1.03);
    if (dt >= -0.58 && dt < 0.38) {
      const u = rise(dt, -0.58, 0);
      const v = rise(dt, 0, 0.38);
      ctx.save();
      ctx.translate(
        round(side * (3 + spread * 1.75 * (1 - u))),
        round(surface + 6 * (1 - u) - 7 * sin(u * PI) + 4 * v),
      );
      ctx.rotate((side * (u * 158 + 24) * PI) / 180);
      ctx.scale(1 - v, 1 - v);
      cube(ctx, -3.5, -3.5);
      ctx.restore();
    }
    for (let i = 0; i < 7; i++) {
      const z = (dt - i * 0.021) / (0.71 + 0.04 * i);
      if (z <= 0 || z >= 1) continue;
      const x = side * (3 + (spread + 2 + i * 1.9) * z);
      const y =
        surface + 1 + (27 - surface) * z * z - (5 + (i % 3) * 3) * sin(PI * z);
      const r = round(1.7 * (1 - z) + 0.1);
      s.rect(x - r, y - r, 2 * r + 1, 2 * r + 1, '#4debf5');
      s.dot(x, y - r, '#fbffec');
    }
    for (let i = 0; i < 10; i++) {
      const v = dt * 1.6 - 0.014 * i;
      if (v > 0 && v < 1) {
        s.rect(
          side * (2 + 16 * v),
          surface + 1 + 10 * v * v - 9 * sin(PI * v),
          1,
          2,
          i < 4 ? '#abffec' : '#4debf5',
        );
      }
    }
    if (dt > 0 && dt < 0.5)
      s.sparkle(side * 7, surface - 3, 3 * sin(dt * PI * 2));
  }
  for (let i = 0; i < 3; i++) {
    s.dot(
      -3 + i * 3,
      surface + 4 - 4 * ((phase / PI + i * 0.34) % 1),
      '#fbffec',
    );
  }
}

const saucer = prop(
  [
    '........aaaaaaa........',
    '.......agggggggt.......',
    '......agtgggggggt......',
    '......agtgkgkgkgt......',
    '....mmngggggggggnmm....',
    '..ppwwwwwwwwwwwwwwwpp..',
    'pmmpppppppppppppppppmmp',
    'kpppppppppppppppppppppk',
    '..kkkkkkkkkkkkkkkkkkk..',
    '......ttgggggggtt......',
  ],
  {
    k: '#262046',
    p: '#824da3',
    m: '#e78adf',
    w: '#ffefb9',
    g: '#b8ff65',
    t: '#2ec67c',
    n: '#1a7568',
    a: '#e7ffd8',
  },
);

function contact(ctx: Context, f: DishSurface, t: number, phase: number) {
  const s = stage(ctx, f, dishScenes.contact.maxHeight, 'top');
  const x = round(79 * (-1 + rise(t, 0, 0.67) + rise(t, 2.16, 2.8)));
  const y = round(1 + sin(phase) ** 2);
  const beam = pulse(t, 0.53, 0.73, 1.88, 2.19);
  const lift = pulse(t, 0.59, 1.23, 1.55, 2.14);
  s.shadow(max(32, s.w + 6));
  if (beam) {
    for (let i = 0; i < 20; i++) {
      const w = round((6 + i * 0.83) * beam);
      ctx.globalAlpha = (beam * (174 - 5 * i)) / 255;
      s.rect(x - w, 10 + i, 2 * w + 1, 1, '#50f492');
      ctx.globalAlpha = 1;
      s.dot(x - w, 10 + i, '#acff84');
      s.dot(x + w, 10 + i, '#acff84');
    }
    for (let i = 0; i < 6; i++) {
      const u = (phase / PI + i * 0.25) % 1;
      s.sparkle(
        x + (-1) ** i * (19 - u * 6 + 3 * (i % 3)),
        30 - 20 * u,
        sin(PI * u) * beam * 2,
        '#deff9b',
      );
    }
  }
  saucer(ctx, x - 11, y);
  for (let i = 0; i < 5; i++) {
    s.rect(
      x - 8 + i * 4,
      7 + y,
      2,
      1,
      (i + round(t * 8)) % 3 ? '#ffefb9' : '#b8ff65',
    );
  }
  s.draw(0, 32 - s.h / 2 - lift * (5.5 - s.h / 8));
}

export const dishScenes = {
  crown: { maxHeight: 23, span: 106, render: king, still: 1.12 },
  orbit: { maxHeight: 29, span: 124, render: orbit, still: 1.12 },
  cheese: { maxHeight: 19, span: 104, render: cheese, still: 1.12 },
  fizz: { maxHeight: 30, span: 124, render: fizz, still: 1.12 },
  contact: { maxHeight: 18, span: 100, render: contact, still: 1.18 },
};
