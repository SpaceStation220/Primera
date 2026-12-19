import { useEffect, useRef } from 'react';
import { enableDishLift } from './DinerDishLift';
import { dishSceneScale, dishScenes } from './DinerDishScenes';

type ClassicDishEffect = 'gloss' | 'neon' | 'grill' | 'boost';
type RasterDishEffect = keyof typeof motionEffects;
type SceneEffect = keyof typeof dishScenes;
export type DishEffect = ClassicDishEffect | RasterDishEffect | SceneEffect;
type Context = CanvasRenderingContext2D;
export type DishSurface = ReturnType<typeof sample>;
type Surface = DishSurface;
export type DishAnimation = {
  image: string;
  delays: number[];
};
const { sin, cos, PI, abs } = Math;
const clamp = (value: number) => Math.min(1, Math.max(0, value));
const period = 2.8;
const size = 32;

function layer(height = size) {
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = height;
  return canvas.getContext('2d') as Context;
}

function dishColors(root: HTMLCanvasElement) {
  const style = getComputedStyle(root);
  const tone = (name: string) =>
    style.getPropertyValue(`--diner-${name}`).trim();
  return {
    cyan: tone('cyan'),
    pink: tone('pink'),
    cream: tone('enamel'),
    amber: tone('amber'),
    shadow: tone('shadow'),
    red: tone('red'),
  };
}

// The terminal supplies a flattened icon. Read its alpha once per sample,
// so an off-centre drink, a slice and a full plate each get their own silhouette.
function sample(
  image: HTMLImageElement,
  root: HTMLCanvasElement,
  compactHeight?: number,
  fold?: { seam: number; hidden: number },
) {
  const height =
    compactHeight === undefined
      ? size
      : image.naturalHeight - (fold?.hidden ?? 0);
  const original = layer(height);
  if (fold) {
    // Reveal the filling in the middle. Both buns retain their source pixels.
    const { seam, hidden } = fold;
    original.drawImage(image, 0, 0, size, seam, 0, 0, size, seam);
    original.drawImage(
      image,
      0,
      seam + hidden,
      size,
      height - seam,
      0,
      seam,
      size,
      height - seam,
    );
  } else original.drawImage(image, 0, 0, size, height);
  return surface(original, dishColors(root), compactHeight);
}

function surface(
  original: Context,
  colors: ReturnType<typeof dishColors>,
  compactHeight?: number,
  bounds?: { xMin: number; yMin: number; xMax: number; yMax: number },
) {
  const height = original.canvas.height;
  const bytes = original.getImageData(0, 0, size, height).data;
  const solid = (x: number, y: number) =>
    x >= 0 &&
    y >= 0 &&
    x < size &&
    y < height &&
    bytes[(x + y * size) * 4 + 3] > 100;
  const pixels: DishPixel[] = [];
  const rows = new Map<number, number>();
  const ridgeByColumn = new Map<number, DishPixel>();
  const undersideByColumn = new Map<number, DishPixel>();
  let xMin = bounds?.xMin ?? size,
    yMin = bounds?.yMin ?? height,
    xMax = bounds?.xMax ?? 0,
    yMax = bounds?.yMax ?? 0;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < size; x++) {
      if (!solid(x, y)) continue;
      const offset = (x + y * size) * 4;
      const light =
        (bytes[offset] * 0.28 +
          bytes[offset + 1] * 0.59 +
          bytes[offset + 2] * 0.13) /
        255;
      const top = !solid(x, y - 1),
        bottom = !solid(x, y + 1),
        left = !solid(x - 1, y),
        right = !solid(x + 1, y);
      const point = {
        x,
        y,
        offset,
        light,
        top,
        bottom,
        left,
        right,
        edge: top || bottom || left || right,
      };
      pixels.push(point);
      if (!ridgeByColumn.has(x)) ridgeByColumn.set(x, point);
      undersideByColumn.set(x, point);
      if (!rows.has(y)) rows.set(y, x);
      xMin = Math.min(xMin, x);
      yMin = Math.min(yMin, y);
      xMax = Math.max(xMax, x);
      yMax = Math.max(yMax, y);
    }
  }
  const w = xMax - xMin + 1,
    h = yMax - yMin + 1;
  const cx = (xMax + xMin + 1) / 2,
    cy = (yMax + yMin + 1) / 2;
  const centerDistance = (point: { x: number; y: number }) =>
    (point.x + 0.5 - cx) ** 2 + (point.y + 0.5 - cy) ** 2;
  const center = pixels.reduce<{ x: number; y: number }>(
    (a, b) => (centerDistance(a) <= centerDistance(b) ? a : b),
    pixels[0] ?? { x: cx, y: cy },
  );
  const ridge = [...ridgeByColumn.values()].sort((a, b) => a.x - b.x);
  const contour = pixels
    .filter((q) => q.edge)
    .map(({ x, y }) => ({
      x,
      y,
      angle: Math.atan2((y - cy) / h, (x - cx) / w),
    }));
  const echoes = [colors.amber, colors.pink, colors.cyan].map((color) => {
    const tint = layer(height);
    tint.drawImage(original.canvas, 0, 0);
    tint.globalCompositeOperation = 'source-in';
    tint.fillStyle = color;
    tint.fillRect(0, 0, size, height);
    return tint.canvas;
  });
  const imageLayer = layer(height),
    highlights = layer(height);
  let palette: ReturnType<typeof effectPalette> | undefined;
  return {
    compactHeight: compactHeight ?? h,
    pixels,
    center,
    ridge,
    underside: [...undersideByColumn.values()].sort((a, b) => a.x - b.x),
    getEffectPalette: () => (palette ??= effectPalette(colors)),
    contour,
    rows,
    original: original.canvas,
    bytes,
    colors,
    echoes,
    imageLayer,
    highlights,
    lit: imageLayer.getImageData(0, 0, size, height),
    glow: highlights.getImageData(0, 0, size, height),
    cx,
    cy,
    w,
    h,
    xMin,
    yMin,
    xMax,
    yMax,
  };
}

type RasterColor = readonly [number, number, number];
type DishPixel = {
  x: number;
  y: number;
  offset: number;
  light: number;
  top: boolean;
  bottom: boolean;
  left: boolean;
  right: boolean;
  edge: boolean;
};

type DishPalette = {
  cyan: string;
  pink: string;
  cream: string;
  amber: string;
  shadow: string;
  red: string;
};

function effectPalette(theme: DishPalette) {
  const relative = (
    src: string,
    shift: number,
    chroma: number,
    light: number,
  ) => `hsl(from ${src} calc(h + ${shift}) ${chroma}% ${light}%)`;
  const css = {
    cream: theme.cream,
    shell: relative(theme.cyan, 12, 72, 83),
    frost: relative(theme.cyan, 15, 98, 91),
    ice: relative(theme.cyan, 19, 100, 72),
    steel: relative(theme.cyan, 14, 42, 34),
    rail: relative(theme.cyan, 8, 54, 35),
    cyan: relative(theme.cyan, 3, 95, 55),
    sky: relative(theme.cyan, 23, 100, 63),
    mint: relative(theme.cyan, -12, 100, 65),
    purple: relative(theme.pink, -72, 100, 66),
    pink: relative(theme.pink, -12, 100, 60),
    hotPink: relative(theme.pink, 3, 87, 54),
    cherry: relative(theme.red, -3, 77, 29),
    ketchup: relative(theme.red, 7, 91, 48),
    red: relative(theme.red, 16, 100, 53),
    redOrange: relative(theme.red, 23, 100, 56),
    coral: relative(theme.red, 29, 100, 66),
    copper: relative(theme.amber, 1, 53, 65),
    amber: relative(theme.amber, 7, 100, 71),
    gold: relative(theme.amber, 19, 100, 61),
    yellow: relative(theme.amber, 22, 100, 81),
  };
  const names = Object.keys(css) as (keyof typeof css)[];
  const ctx = layer();
  for (const [index, name] of names.entries()) {
    ctx.fillStyle = css[name];
    ctx.fillRect(index, 0, 1, 1);
  }
  const bytes = ctx.getImageData(0, 0, names.length, 1).data;
  const rgb = {} as Record<keyof typeof css, RasterColor>;
  for (const [index, name] of names.entries()) {
    const offset = index * 4;
    rgb[name] = [bytes[offset], bytes[offset + 1], bytes[offset + 2]];
  }
  return { css, rgb };
}

function effectStage(
  ctx: Context,
  f: Surface,
  x: number,
  y: number,
  scale: number,
) {
  const {
    w,
    h,
    cx,
    cy,
    xMin: left,
    yMin: top,
    xMax: right,
    yMax: bottom,
    bytes,
    ridge,
  } = f;
  const { css, rgb } = f.getEffectPalette();
  const rect = (
    u: number,
    v: number,
    width: number,
    height: number,
    color: string,
  ) => {
    ctx.fillStyle = color;
    ctx.fillRect(
      x + Math.round(u) * scale,
      y + Math.round(v) * scale,
      width * scale,
      height * scale,
    );
  };
  const erase = (u: number, v: number) =>
    ctx.clearRect(x + u * scale, y + v * scale, scale, scale);
  const dot = (u: number, v: number, color: string) => rect(u, v, 1, 1, color);
  const line = (
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    color: string,
  ) => {
    const length = Math.max(1, Math.abs(x2 - x1), Math.abs(y2 - y1));
    for (let i = 0; i <= length; i++) {
      dot(x1 + ((x2 - x1) * i) / length, y1 + ((y2 - y1) * i) / length, color);
    }
  };
  const ridgeAt = (fraction: number) =>
    ridge[Math.round((ridge.length - 1) * fraction)];
  const sourceColor = (point: DishPixel, boost: number) => {
    const { offset } = point;
    return `rgb(${Math.min(255, bytes[offset] + boost)} ${Math.min(255, bytes[offset + 1] + boost)} ${Math.min(255, bytes[offset + 2] + boost)})`;
  };
  const glow = (
    u: number,
    v: number,
    radius: number,
    color: string,
    intensity: number,
  ) => {
    const a = x + (u + 0.5) * scale;
    const b = y + (v + 0.5) * scale;
    const r = Math.max(0, radius) * scale;
    if (!r || intensity <= 0) return;
    const gradient = ctx.createRadialGradient(a, b, 0, a, b, r);
    gradient.addColorStop(0, color);
    gradient.addColorStop(1, 'transparent');
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    ctx.globalAlpha = clamp(intensity);
    ctx.fillStyle = gradient;
    ctx.fillRect(a - r, b - r, r * 2, r * 2);
    ctx.restore();
  };
  return {
    center: f.center,
    capCenter: top + f.compactHeight / 2,
    css,
    rgb,
    glow,
    rect,
    dot,
    erase,
    line,
    ridgeAt,
    sourceColor,
    left,
    right,
    top,
    bottom,
    cx,
    cy,
    w,
    h,
  };
}

type EffectStage = ReturnType<typeof effectStage>;

type PixelPatch = {
  color: RasterColor;
  strength: number;
  dx?: number;
  dy?: number;
};

const motionEffects = (() => {
  function mapRaster(
    stage: EffectStage,
    surface: Surface,
    update: (point: DishPixel) => PixelPatch | undefined,
  ) {
    const changed: { x: number; y: number; color: string }[] = [];
    const { bytes } = surface;
    for (const point of surface.pixels) {
      const patch = update(point);
      if (!patch) continue;
      const { dx = 0, dy = 0, color, strength } = patch;
      if (!dx && !dy && !strength) continue;
      const { offset, x, y } = point;
      const alpha = bytes[offset + 3] / 255;
      if (dx || dy || alpha < 1) stage.erase(x, y);
      const mix = (channel: 0 | 1 | 2) =>
        Math.round(
          bytes[offset + channel] +
            (color[channel] - bytes[offset + channel]) * strength,
        );
      changed.push({
        x: x + dx,
        y: y + dy,
        color: `rgb(${mix(0)} ${mix(1)} ${mix(2)} / ${alpha})`,
      });
    }
    for (const { x, y, color } of changed) stage.dot(x, y, color);
  }

  const easeOut = (value: number) => 1 - (1 - clamp(value)) ** 3;
  const segment = (time: number, start: number, duration: number) =>
    clamp((time - start) / duration);
  const salt = (seed: number) =>
    (((Math.imul(seed + 13, 1351) ^ Math.imul(seed + 29, 60983)) >>> 0) % 257) /
    257;

  // Each motion touches the sampled dish raster and draws its particles in the same pixel space.
  const scanLine = (s: EffectStage, t: number) =>
    s.top - 1 + (s.h + 1) * (segment(t, 0.08, 0.37) - segment(t, 0.45, 1));
  function transporter(s: EffectStage, t: number) {
    const active = segment(t, 0.08, 0.28) * (1 - segment(t, 1.46, 0.26));
    const head = scanLine(s, t);
    if (active > 0) {
      for (const side of [-1, 1]) {
        const rail = side < 0 ? s.left - 4 : s.right + 4;
        const span = Math.round(((s.h + 2) * active) / 2);
        const center = Math.round(s.cy);
        s.rect(rail, center - span, 1, 2 * span + 1, s.css.rail);
        s.rect(rail - 1, head - 1, 3, 3, s.css.cyan);
        s.rect(rail - 1, head, 3, 1, s.css.frost);
        s.glow(rail, head, 7, s.css.cyan, active * 0.85);
      }
      s.rect(s.left - 3, head, s.w + 6, 1, s.css.frost);
      for (let i = 0; i < 16; i++) {
        const q = segment(t, 0.28 + i * 0.055, 0.32);
        if (!q || q === 1) continue;
        const target = s.ridgeAt(0.05 + (i % 5) * 0.225);
        const startX = i % 2 ? s.left - 12 : s.right + 12;
        const x = startX + (target.x - startX) * easeOut(q);
        const y = head + 1 - sin(PI * q) * (2 + salt(i) * 5);
        s.rect(x, y, 2 - (i % 2), 1, s.sourceColor(target, 40));
        s.dot(x + (i % 2 ? -1 : 2), y + 1, q < 0.7 ? s.css.cyan : s.css.cream);
      }
    }
    const land = segment(t, 1.66, 0.59);
    if (!land || land === 1) return;
    for (const side of [-1, 1]) {
      const x = side < 0 ? s.left : s.right;
      s.glow(x, s.bottom, 9, s.css.cyan, 1 - land);
      for (let i = 0; i < 5; i++) {
        s.rect(
          x + side * (i + 2 + land * 8),
          s.bottom - sin(PI * land) * (2 + (i % 3) * 2),
          i % 2 ? 1 : 2,
          1,
          i % 2 ? s.css.cyan : s.css.frost,
        );
      }
    }
  }

  const bursts = [0.7, 1.31];
  function ketchup(s: EffectStage, t: number) {
    const front = segment(t, 0, 0.4),
      back = segment(t, 1.93, 0.62);
    if (front <= 0 || back >= 1) return;
    const x =
      s.right + 5 + Math.round(11 * (1 - easeOut(front) + easeOut(back)));
    const y = Math.max(s.top - 1, s.cy - 8);
    const squeeze = bursts.some((at) => t >= at - 0.28 && t <= at - 0.09)
      ? 1
      : 0;
    s.line(x, y + 2, x + 3, y + 1, s.css.cream);
    s.rect(x + 3, y, 2, 3, s.css.copper);
    s.rect(x + 5, y - 1 + squeeze, 7, 5 - squeeze, s.css.ketchup);
    s.rect(x + 6, y + squeeze, 5, 1, s.css.coral);
    s.rect(x + 9, y + 1, 2, 2, s.css.cream);
    s.rect(x + 6, y + 3, 6, 1, s.css.cherry);
    const target = s.center;
    for (const at of bursts) {
      const flight = (t - at + 0.3) / 0.3;
      for (let i = 15; i >= 0; i--) {
        const q = flight - i * 0.06;
        if (q < 0 || q > 1) continue;
        const a = x + (target.x - x) * q;
        const b = y + 2 + (target.y - y - 2) * q * q - 1.6 * sin(q * PI);
        s.dot(a, b + 1, s.css.cherry);
        s.dot(a, b, i < 3 ? s.css.coral : s.css.red);
      }
      const p = segment(t, at, 0.48);
      if (p > 0 && p < 1) {
        for (let j = 0; j < 7; j++) {
          const angle = (PI * (j + 1)) / 8;
          const radius = (4 + salt(j + 9) * 5) * easeOut(p);
          const a = target.x + radius * cos(angle),
            b = target.y - radius * sin(angle) + p * p * 8;
          s.dot(a, b, j % 2 ? s.css.red : s.css.coral);
          if (p < 0.56) s.dot(a, b + 1, s.css.cherry);
        }
      }
    }
  }

  function ketchupPixels(s: EffectStage, f: Surface, t: number) {
    const c = s.center;
    const dt = t - bursts[0];
    if (dt < 0 || t > 2.66) return;
    const r = easeOut(dt / 0.18),
      drip = easeOut((dt - 0.12) / 1.16);
    const fade = 1 - segment(t, 2.1, 0.54);
    const hit = Math.min(...bursts.map((a) => (t >= a ? t - a : 10)));
    mapRaster(s, f, (p) => {
      const dx = p.x - c.x,
        dy = p.y - c.y;
      const dist = Math.hypot(dx, dy * 1.35);
      const spec = dist < 2.8 && hit < 0.1;
      const run =
        dy > 0 &&
        dy < drip * (f.compactHeight * 0.43 + 1) &&
        Math.abs(dx - (dy > 2 ? 1 : 0)) < 1.2;
      if (!run && dist > r * (3.25 + salt(p.offset) * 1.45)) return;
      const shine =
        (dy === -1 && dx >= -2 && dx <= 0) || (run && dx === 0 && dy === 2);
      const color = spec
        ? s.rgb.amber
        : shine
          ? s.rgb.coral
          : (dy > 1 && dx > 0) || dist > 3.1
            ? s.rgb.cherry
            : s.rgb.red;
      return { color, strength: fade * 0.95 };
    });
    if (hit < 0.2) s.glow(c.x, c.y, 7, s.css.redOrange, 0.6 * (1 - hit / 0.2));
  }

  const impactTimes = [0.5, 1.07, 1.64];
  function meteors(s: EffectStage, t: number) {
    for (const [i, at] of impactTimes.entries()) {
      const spot = s.ridgeAt([0.26, 0.65, 0.49][i]),
        dt = t - at;
      const q = segment(dt, -0.43, 0.43),
        side = i === 1 ? 1 : -1;
      const tx = spot.x,
        ty = spot.y + 1;
      if (q > 0 && q < 1) {
        const x = tx + side * (1 - q) * 20,
          y = ty - (1 - q) * Math.min(6, ty - s.capCenter + 8);
        s.glow(x, y, Math.min(6, y - s.capCenter + 12), s.css.red, 0.95);
        for (let k = 8; k >= 0; k--) {
          s.rect(
            x + k * side,
            Math.max(s.capCenter - 10, y - k * 0.36),
            2,
            k < 3 ? 2 : 1,
            k > 5 ? s.css.hotPink : k > 2 ? s.css.redOrange : s.css.amber,
          );
          if (k === 5 || k === 7)
            s.dot(x + (k + 1) * side, y - k * 0.36 + 2, s.css.amber);
        }
        s.rect(x, y, 2, 2, s.css.cream);
      }
      const p = segment(dt, 0, 0.68);
      if (p <= 0 || p >= 1) continue;
      s.glow(tx, ty, 10, s.css.redOrange, 1 - p);
      for (let j = 0; j < 12; j++) {
        const angle = 2 * PI * (j / 12 + 0.087 * i),
          radius = (4 + 8 * salt(j + i * 31)) * easeOut(p);
        const x = tx + cos(angle) * radius,
          y = ty + sin(angle) * radius * 0.72 + p * p * 4;
        if (p < 0.3)
          s.line(x, y, x - 2 * cos(angle), y - 2 * sin(angle), s.css.coral);
        if (p < 0.58 || j % 2)
          s.dot(x, y, p < 0.36 ? s.css.cream : j % 2 ? s.css.gold : s.css.red);
      }
    }
  }
  function pepperHeat(s: EffectStage, f: Surface, t: number) {
    const targets = impactTimes.map((at, i) => ({
      point: s.ridgeAt([0.26, 0.65, 0.49][i]),
      age: t - at,
    }));
    mapRaster(s, f, (p) => {
      let heat = 0;
      for (const { point, age } of targets) {
        if (age <= 0 || age > 1.08) continue;
        const d = Math.hypot(p.x - point.x, p.y - point.y - 1);
        const front = age * 22;
        heat = Math.max(
          heat,
          (1 - age / 1.08) *
            Math.max(1.45 - Math.abs(d - front) * 0.37, 1 - d * 0.14),
        );
      }
      if (heat <= 0.025) return;
      const edge = p.edge ? 0.17 : 0;
      return {
        color: heat > 0.94 ? s.rgb.yellow : heat > 0.6 ? s.rgb.gold : s.rgb.red,
        strength: Math.min(0.94, heat * 1.15 + edge),
      };
    });
  }

  function relayPixels(s: EffectStage, f: Surface, t: number) {
    if (t <= 0.08 || t >= 1.45) return;
    const head = scanLine(s, t);
    mapRaster(s, f, (p) => {
      const d = p.y - head;
      const grain = salt(p.offset);
      if (d < -3 || (d < 0 && grain > 0.4 + d * 0.1)) {
        s.erase(p.x, p.y);
        // Keep a sparse hologram of the order above the scanner, even on
        // the frame where it reverses and starts building the dish back up.
        if (p.edge || grain < 0.14) {
          s.dot(
            p.x,
            p.y,
            p.edge ? 'rgba(86,228,248,.56)' : 'rgba(162,248,255,.32)',
          );
        }
        return;
      }
      if (d > 1.4) return;
      return {
        dx: d < 0 ? Math.round((grain - 0.3) * 14) : 0,
        dy: d < 0 ? -Math.round(salt(p.x) * 3) : 0,
        color: d < 0 ? s.rgb.cyan : s.rgb.frost,
        strength: d < 0 ? 0.72 : 0.44,
      };
    });
  }
  function freezePixels(s: EffectStage, f: Surface, t: number) {
    if (t <= 0.12 || t >= 2.15) return;
    const gain = easeOut(segment(t, 0.12, 1.03));
    const breakUp = segment(t, 1.55, 0.6);
    const crack = segment(t, 1.24, 0.28);
    mapRaster(s, f, (p) => {
      const x = (p.x + 0.5 - f.cx) / f.w;
      const y = (p.y + 0.5 - f.cy) / f.h;
      const noise = salt(p.offset);
      const depth = p.edge ? 0 : 1 - Math.max(abs(x), abs(y)) * 2;
      const frost = gain * 0.49 - depth - noise * 0.16 - breakUp * 0.58;
      const split =
        crack > 0 &&
        depth < crack * 0.67 - breakUp &&
        abs(abs(x) - 0.19 - abs(y) * 0.25 - (p.y % 3) * 0.05) < 0.58 / f.w;
      if (frost <= 0 && !split) return;
      const shine = abs(x + y * 0.4 - (t - 1.1) * 2) < 0.09;
      return {
        color:
          split || shine || p.top || frost < 0.08
            ? s.rgb.frost
            : p.edge || noise < 0.3
              ? s.rgb.sky
              : s.rgb.ice,
        strength: split || shine ? 1 : p.edge ? 0.94 : 0.64,
      };
    });
  }

  function freeze(s: EffectStage, t: number) {
    const p = easeOut(segment(t, 0.35, 0.8)) * (1 - segment(t, 1.54, 0.52));
    if (p) {
      for (let i = 0; i < 9; i++) {
        const a = s.ridgeAt(i / 8);
        const h = Math.round((2 + salt(i) * 3) * p);
        if (!h) continue;
        const tip = a.x + Math.round((i - 4) * 0.5);
        s.line(a.x, a.y, tip, a.y - h, s.css.ice);
        if (h >= 3) s.rect(a.x - 1, a.y - 1, 3, 1, s.css.sky);
        s.dot(tip, a.y - h, s.css.cream);
      }
    }
    for (const side of [-1, 1]) {
      const edge = side < 0 ? s.left : s.right;
      if (p) {
        s.glow(edge, s.cy, 8, s.css.sky, p * 0.63);
        for (let i = 0; i < 5; i++) {
          const q = (t * 0.7 + i * 0.36) % 1;
          const x = edge + side * (2 + q * 10);
          const y = s.cy + sin(7 * i + q * 3) * 7;
          s.dot(x, y, s.css.ice);
          if (q < 0.3) {
            s.rect(x - 1, y, 3, 1, s.css.ice);
            s.rect(x, y - 1, 1, 3, s.css.cream);
          }
        }
      }
      for (let i = 0; i < 12; i++) {
        const fall = segment(t, 1.51 + salt(i) * 0.27, 0.63);
        if (!fall || fall === 1) continue;
        const x = edge + side * (fall * (6 + (i % 4) * 3) - 1);
        const y =
          s.top +
          ((i % 5) * s.h) / 6 +
          fall ** 2 * (s.h + 8) -
          sin(fall * PI) * ((i % 4) + 2);
        if (i % 2) s.rect(x - 1, y, 2, 2, s.css.sky);
        s.dot(x, y, s.css.frost);
      }
    }
  }

  const track = (t: number) =>
    Math.max(0, 1 - (((t * 6) / period) % 1) * 1.6) ** 2;
  const dance = (t: number) => {
    const beat = (t * 6) / period;
    return (Math.floor(beat) % 2 ? 2 : 3) * sin(PI * clamp((beat % 1) / 0.75));
  };
  function music(s: EffectStage, t: number) {
    const pulse = track(t);
    const step = Math.floor((t * 6) / period);
    for (const side of [-1, 1]) {
      const x = side < 0 ? s.left : s.right;
      s.glow(
        x,
        s.cy,
        10,
        side < 0 ? s.css.pink : s.css.sky,
        0.19 + pulse * 0.66,
      );
      for (let i = 0; i < 5; i++) {
        const length = Math.floor(
          (3 + salt(step * 7 + i) * 9) * (1 - i * 0.11) + pulse * 3,
        );
        const a = x + side * (3 + i * 2);
        for (let k = 0; k < length; k++)
          s.dot(
            a,
            s.bottom - k,
            k === length - 1
              ? s.css.cream
              : k > 6
                ? s.css.hotPink
                : k > 3
                  ? s.css.amber
                  : s.css.mint,
          );
      }
      const p = ((t * 2) / period + (side > 0 ? 0.5 : 0)) % 1;
      const a = x + side * (7 + 5 * p),
        b = s.cy - 3 - 5 * sin(p * PI);
      if (p < 0.88) {
        s.rect(a - 1, b, 3, 2, s.css.cream);
        s.rect(a + 1, b - 3, 1, 4, s.css.cream);
        s.rect(a + 2, b - 3, 2, 1, side > 0 ? s.css.cyan : s.css.coral);
      }
    }
  }
  function underGlass(s: EffectStage, f: Surface, t: number) {
    const squeeze = segment(t, 0.3, 0.38) * (1 - segment(t, 1.7, 0.52)),
      rebound = sin(PI * segment(t, 1.72, 0.8));
    const shine = (t - 0.56) * 1.17;
    mapRaster(s, f, (p) => {
      const slash = (p.x - f.xMin + (p.y - f.cy) * 0.35) / f.w;
      const glow = Math.abs(slash - shine);
      return {
        dx: Math.round((p.x - f.cx) * (0.1 * squeeze - 0.08 * rebound)),
        dy: Math.round(
          (f.yMax - p.y) *
            (f.compactHeight / f.h) *
            (0.24 * squeeze - 0.11 * rebound) -
            2 * rebound,
        ),
        color: glow < 0.07 ? s.rgb.cream : s.rgb.ice,
        strength:
          glow < 0.07 ? 0.88 * squeeze : (p.edge ? 0.65 : 0.12) * squeeze,
      };
    });
  }
  function seal(s: EffectStage, t: number) {
    const q = segment(t, 0.06, 0.55),
      open = segment(t, 1.73, 0.46);
    if (!q || open === 1) return;
    const height = Math.round((1 - easeOut(q) + open ** 2) * (s.h + 6));
    const y = s.bottom + 1 - height;
    const top = s.top + 1 - height;
    const z = s.left - 4,
      x = s.right + 4;
    for (const side of [-1, 1]) {
      const k = side < 0 ? z : x;
      s.line(k, y, k, top + 4, s.css.ice);
      s.line(k, top + 4, k - side * 4, top, s.css.frost);
      s.rect(k - 1, y, 3, 1, s.css.cream);
      s.rect(k - side * 2, top + 4, 1, 3, s.css.ice);
      const pulse =
        sin(PI * segment(t, 0.45, 0.6)) + sin(PI * segment(t, 1.66, 0.47));
      if (pulse > 0) {
        s.glow(k, y, 10, s.css.cyan, pulse);
        s.line(k, y - 1, k + side * pulse * 9, y - 1 - pulse * 2, s.css.cyan);
        s.dot(k + side * pulse * 7, y - 5, s.css.cream);
      }
    }
    s.line(z + 4, top, x - 4, top, s.css.ice);
    s.rect(s.cx - 2, top - 2, 4, 2, s.css.ketchup);
    s.rect(s.cx - 1, top - 2, 2, 1, s.css.amber);
    s.rect(z - 1, y, x - z + 3, 1, s.css.shell);
    s.rect(z, y + 1, x - z + 1, 1, s.css.steel);
    if (q === 1 && open === 0) s.glow(s.cx, top + 1, 9, s.css.ice, 0.44);
  }

  return {
    condiment: { raster: ketchupPixels, draw: ketchup, still: 1.32 },
    pepper: { raster: pepperHeat, draw: meteors, still: 1.41 },
    jukebox: { lift: dance, draw: music, still: 1.07 },
    transporter: {
      raster: relayPixels,
      draw: transporter,
      still: 1.18,
      lift: (t: number) =>
        2 * segment(t, 0.08, 0.37) * (1 - segment(t, 1.5, 0.18) ** 2),
    },
    airlock: { raster: freezePixels, draw: freeze, still: 1.31 },
    lid: { raster: underGlass, draw: seal, still: 1.07 },
  };
})();

function isRasterEffect(effect: DishEffect): effect is RasterDishEffect {
  return Object.hasOwn(motionEffects, effect);
}

function isSceneEffect(effect: DishEffect): effect is SceneEffect {
  return Object.hasOwn(dishScenes, effect);
}

function glint(
  ctx: Context,
  x: number,
  y: number,
  s: number,
  color: string,
  ember = false,
) {
  if (s < 0.3) return;
  ctx.save();
  ctx.translate(Math.round(x), Math.round(y));
  ctx.fillStyle = ctx.shadowColor = color;
  ctx.shadowBlur = s * 0.8;
  if (ember) ctx.fillRect(-s * 0.23, -s * 0.23, s * 0.46, s * 0.46);
  else {
    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const a = (PI * i) / 4,
        r = s * (i % 2 ? 0.2 : 1);
      ctx.lineTo(cos(a) * r, sin(a) * r * 1.22);
    }
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

// Tint only opaque pixels. A second low-resolution pass carries the light
// emitted by the specular highlights, the hot edges or the two neon tubes.
function shade(
  f: Surface,
  effect: ClassicDishEffect,
  phase: number,
  shine: number,
  rush: number,
) {
  const lit = f.lit.data,
    glow = f.glow.data;
  for (const {
    x,
    y,
    light,
    top,
    bottom,
    left,
    right,
    edge,
    offset,
  } of f.pixels) {
    let contrast = 1.07,
      add = 0,
      red = 0,
      green = 0,
      blue = 0;
    if (effect === 'gloss') {
      const stripe =
        x - shine + (y - f.cy) * 0.52 + sin((y - f.yMin) * 0.65) * 1.3;
      const hit =
        clamp(1 - abs(stripe) / 2.8) * (0.35 + light * 0.78) +
        clamp(1 - abs(stripe + 4.1) / 0.8) * 0.5;
      contrast = 1.04 + light * 0.12;
      red = 16;
      green = 3;
      blue = -6;
      add = hit * 101 + (top ? 29 : 0) + (left ? 12 : 0);
      glow[offset] = 255;
      glow[offset + 1] = 215;
      glow[offset + 2] = 100;
      glow[offset + 3] =
        light > 0.66 || hit > 0.35
          ? 255 * (hit * 0.6 + light * light * 0.46)
          : 0;
    } else if (effect === 'neon') {
      if (edge) {
        const angle = Math.atan2((y - f.cy) / f.h, (x - f.cx) / f.w);
        const mix = clamp(cos(angle + 2 * PI * phase) * 1.75 + 0.5);
        red = 67 * (1 - mix);
        green = mix * 51;
        blue = 66;
        add = 5;
        glow[offset] = 255 - 212 * mix;
        glow[offset + 1] = 42 + 210 * mix;
        glow[offset + 2] = 251;
        glow[offset + 3] = 255;
      }
      contrast = 1.13;
    } else if (effect === 'grill') {
      const heat = clamp(
        (y - f.cy) / f.h + 0.5 + 0.22 * sin(x * 1.16 + phase * 4 * PI),
      );
      contrast = 1.06;
      red = 13 + heat * heat * 83;
      green = heat * heat * 9;
      blue = -12;
      add = top ? 16 : 0;
      if (bottom || left || right || light > 0.64) {
        glow[offset] = 255;
        glow[offset + 1] = 45 + 135 * light;
        glow[offset + 2] = 8;
        glow[offset + 3] = 255 * (heat * heat + 0.26);
      }
    } else {
      contrast = 1.12;
      add = (right ? 100 : 10) * (0.48 + rush);
      red = 12;
      blue = 14;
    }
    lit[offset] = (f.bytes[offset] - 108) * contrast + 108 + red + add;
    lit[offset + 1] =
      (f.bytes[offset + 1] - 108) * contrast + 108 + green + add;
    lit[offset + 2] = (f.bytes[offset + 2] - 108) * contrast + 108 + blue + add;
    lit[offset + 3] = f.bytes[offset + 3];
  }
  f.imageLayer.putImageData(f.lit, 0, 0);
  f.highlights.putImageData(f.glow, 0, 0);
}
function paint(
  ctx: Context,
  f: Surface,
  effect: DishEffect | null | undefined,
  sec: number,
  shadow?: Context | null,
) {
  const { width, height } = ctx.canvas;
  ctx.clearRect(0, 0, width, height);
  shadow?.clearRect(0, 0, width, height);
  if (!f.pixels.length) return;
  const { cx, cy, w, h, xMin: l, xMax: r, yMin: t, yMax: b, colors } = f;
  const scale = Math.min(3, Math.floor((72 - 4) / f.compactHeight));
  const elapsed = sec % period,
    p = elapsed / period,
    wave = sin(2 * PI * p);
  const key = clamp(elapsed / 0.85),
    spark = sin(PI * key);
  const rush = sin(PI * clamp((elapsed - 0.2) / 0.94));
  let dx = 0,
    dy = 0;
  if (effect === 'gloss') dy = -3 * spark;
  if (effect === 'neon') dy = -4 * wave;
  if (effect === 'grill') dy = -1.5 * wave;
  if (effect === 'boost') {
    if (elapsed < 0.2) dx = -9 * sin((elapsed / 0.2) * PI * 0.5);
    else if (elapsed < 0.5)
      dx = -9 + 30 * (1 - (1 - (elapsed - 0.2) / 0.3) ** 3);
    else dx = 21 * (1 - clamp((elapsed - 0.5) / 0.83)) ** 2;
    dy = -6 * rush;
  }
  const X = Math.round(width / 2 - cx * scale + (dx * scale) / 7),
    Y = Math.round(height / 2 - cy * scale + (dy * scale) / 7);
  ctx.imageSmoothingEnabled = false;
  if (effect && isSceneEffect(effect)) {
    ctx.save();
    ctx.translate(width / 2, (height - 72) / 2);
    ctx.scale(2, 2);
    dishScenes[effect].render(ctx, f, elapsed, 2 * PI * p);
    ctx.restore();
    return;
  }
  // Keep the shadow on the counter as the default meal lifts.
  const floor = shadow ?? ctx;
  floor.save();
  floor.globalAlpha = 0.55;
  floor.fillStyle = colors.shadow;
  floor.beginPath();
  floor.ellipse(
    width / 2 + (dx * scale) / 14,
    height / 2 + (h * scale) / 2 + 1,
    (w * 0.54 + 0.8) * scale,
    1.05 * scale,
    0,
    0,
    PI * 2,
  );
  floor.fill();
  floor.restore();
  const draw = (img: HTMLCanvasElement, x = X, y = Y) =>
    ctx.drawImage(img, x, y, size * scale, img.height * scale);
  if (!effect) {
    draw(f.original);
    return;
  }
  if (isRasterEffect(effect)) {
    const motion = motionEffects[effect];
    const lift =
      'lift' in motion
        ? Math.min(
            Math.round((72 - f.compactHeight * scale) / 2),
            Math.round(motion.lift(elapsed) * scale),
          )
        : 0;
    draw(f.original, X, Y - lift);
    const stage = effectStage(
      ctx,
      f,
      X,
      effect === 'jukebox' ? Y : Y - lift,
      scale,
    );
    if ('raster' in motion) motion.raster(stage, f, elapsed);
    motion.draw(stage, elapsed);
    return;
  }
  shade(f, effect, p, (key * 1.6 - 0.32) * w + l, rush);
  const bloom = (radius: number, amount: number) => {
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    ctx.globalAlpha = amount;
    ctx.filter = `blur(${radius * scale}px)`;
    draw(f.highlights.canvas);
    ctx.restore();
  };
  if (effect === 'boost') {
    ctx.save();
    const trail = clamp(0.17 + 1.05 * rush);
    for (let i = 3; i > 0; i--) {
      const slip = i * scale * (0.55 + 1.45 * rush);
      ctx.globalAlpha = [0, 0.98, 0.89, 0.73][i] * clamp(0.65 + rush);
      draw(f.echoes[i - 1], Math.round(X - slip), Math.round(Y + slip * 0.22));
    }
    ctx.globalAlpha = 1;
    for (const [y, x] of f.rows) {
      if ((y - t) % 3 === 1) continue;
      const q = (p * 7 + ((y * 31.21) % 1)) % 1;
      const length = scale * (1.1 + trail * (3.3 + 6.6 * q)),
        ix = X + x * scale,
        iy = Y + y * scale;
      ctx.fillStyle = ctx.shadowColor = [
        colors.pink,
        colors.amber,
        colors.cyan,
      ][y % 3];
      ctx.shadowBlur = scale;
      ctx.fillRect(ix - length, iy, length, scale * 0.51);
      ctx.fillRect(
        ix - length - scale * (1.8 + q * 2.7),
        iy,
        scale * (0.45 + q),
        scale * 0.48,
      );
    }
    ctx.restore();
  }
  if (effect === 'neon') {
    bloom(1.05, 0.86);
    bloom(2.7, 0.65);
    for (const [u, v] of [
      [-1, 0],
      [0, 1],
      [1, 0],
      [0, -1],
    ])
      draw(
        f.highlights.canvas,
        Math.round(X + u * scale * 0.75),
        Math.round(Y + v * scale * 0.75),
      );
  }
  if (effect === 'grill') {
    bloom(1.6, 0.7);
    ctx.save();
    ctx.globalCompositeOperation = 'screen';
    for (let i = 0; i < 4; i++) {
      const a = (p * 2 + i * 0.29) % 1,
        u = (i - 1.5) * w * 0.17;
      ctx.beginPath();
      for (let j = 0; j <= 16; j++) {
        const z = a * 0.55 + (j / 16) * 0.45;
        const x =
          X +
          (cx +
            u +
            sin(z * 9 + i * 3 - p * 4 * PI) * (0.42 + z * 0.87) +
            z * 1.35) *
            scale;
        ctx.lineTo(x, Y + (t + 3.1 - z * 10.2) * scale);
      }
      ctx.strokeStyle = colors.cream;
      ctx.globalAlpha = 0.55 * sin(a * PI);
      ctx.lineWidth = scale * 0.45;
      ctx.lineCap = 'round';
      ctx.filter = `blur(${scale * 0.22}px)`;
      ctx.stroke();
    }
    ctx.restore();
  }
  ctx.save();
  ctx.shadowColor = colors.shadow;
  ctx.shadowBlur = scale * 0.25;
  ctx.shadowOffsetY = effect === 'neon' ? 0 : 0.45 * scale;
  draw(f.imageLayer.canvas);
  ctx.restore();
  if (effect === 'gloss') {
    bloom(1, 0.29);
    for (const [u, v, a] of [
      [0.18, 0.21, 0.03],
      [0.82, 0.38, 0.42],
      [0.55, 0.09, 0.66],
    ]) {
      const q = (elapsed - a) / 0.68;
      glint(
        ctx,
        X + (l + u * w) * scale,
        Y + (t + v * h) * scale,
        2.4 * scale * sin(PI * clamp(q)) ** 1.6,
        colors.cream,
      );
    }
  } else if (effect === 'neon') {
    bloom(0.48, 0.19);
    for (let i = 0; i < 2; i++) {
      const a = -2 * PI * p + i * PI;
      let closest = f.contour[0],
        distance = Infinity;
      for (const edge of f.contour) {
        const d = 1 - cos(edge.angle - a);
        if (d < distance) {
          distance = d;
          closest = edge;
        }
      }
      glint(
        ctx,
        X + (closest.x + 0.5) * scale,
        Y + (closest.y + 0.5) * scale,
        (1.6 + 0.5 * wave) * scale,
        colors.cream,
      );
    }
  } else if (effect === 'grill') {
    bloom(0.8, 0.28);
    for (let i = 0; i < 16; i++) {
      const q = (i * 0.618 + 2 * p) % 1,
        side = i % 2 ? 1 : -1;
      const x =
        X +
        (cx + side * (w * 0.43 + q * 4.5 + sin(i * 17 + 2 * PI * p) * 1.6)) *
          scale;
      const y = Y + (b + 1 - q * (h + 3 + (i % 3) * 1.5)) * scale;
      glint(
        ctx,
        x,
        y,
        scale * (0.48 + (i % 4) * 0.31) * sin(PI * q),
        i % 3 === 0 ? colors.red : colors.amber,
        true,
      );
    }
  } else {
    ctx.save();
    ctx.globalCompositeOperation = 'screen';
    ctx.globalAlpha = 0.06 + 0.09 * rush;
    draw(f.echoes[2], X + Math.round(scale * (0.65 + rush)), Y);
    ctx.globalAlpha = 0.18 + 0.6 * rush;
    ctx.fillStyle = colors.cream;
    for (let i = 0; i < 5; i++) {
      const a = (p * 8 + i * 0.38) % 1;
      ctx.fillRect(
        X + (r + 1 + a * 3) * scale,
        Y + (t + (h * (i + 0.35)) / 5) * scale,
        (1 - a) * scale * 2.5,
        scale * 0.35,
      );
    }
    ctx.restore();
  }
}

// The editor shows the same glass in multiple previews. Share the sampled
// frames across them, and keep one origin even when steam or bubbles move.
const animations = new WeakMap<
  DishAnimation,
  ReturnType<typeof sampleAnimation>
>();

function sampleAnimation(
  image: HTMLImageElement,
  root: HTMLCanvasElement,
  delays: number[],
) {
  const columns = image.naturalWidth / size;
  const draw = (target: Context, index: number) => {
    const x = (index % columns) * size;
    const y = Math.floor(index / columns) * size;
    target.drawImage(image, x, y, size, size, 0, 0, size, size);
  };
  const mask = layer();
  let duration = 0;
  const ends = delays.map((delay, index) => {
    draw(mask, index);
    duration += delay;
    return duration;
  });
  const colors = dishColors(root);
  const { xMin, yMin, xMax, yMax } = surface(mask, colors);
  const frames: Surface[] = [];
  return (seconds: number) => {
    const time = (seconds * 10) % duration;
    const index = ends.findIndex((end) => time < end);
    if (!frames[index]) {
      const current = layer();
      draw(current, index);
      frames[index] = surface(current, colors, undefined, {
        xMin,
        yMin,
        xMax,
        yMax,
      });
    }
    return frames[index];
  };
}

export function DinerDish(props: {
  image: string;
  animation?: DishAnimation | null;
  tower?: string | null;
  effect?: DishEffect | null;
}) {
  const { image, animation, tower, effect } = props;
  const ref = useRef<HTMLCanvasElement>(null);
  const shadow = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const canvas = ref.current;
    const ctx = canvas?.getContext('2d');
    if (!canvas || !ctx) return;
    const source = new Image();
    let request = 0;
    let observer: IntersectionObserver | undefined;
    let lift: ReturnType<typeof enableDishLift> | undefined;
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)');
    const sheet =
      !tower && !reduced.matches && animation?.delays.length ? animation : null;
    source.onload = () => {
      let frameAt = sheet && animations.get(sheet);
      if (sheet && !frameAt) {
        frameAt = sampleAnimation(source, canvas, sheet.delays);
        animations.set(sheet, frameAt);
      }
      const f = frameAt ? frameAt(0) : sample(source, canvas);
      let lastFrame = -1;
      const shadowLayer = shadow.current?.getContext('2d');
      let visible = false;
      let previous: Surface | undefined;
      const wide = (seconds: number) => {
        const art = frameAt ? frameAt(seconds) : f;
        if (!effect && frameAt && art === previous) return;
        paint(ctx, art, effect, seconds, shadowLayer);
        previous = art;
      };
      const tick = (now: number) => {
        const frame = Math.floor(now / 40);
        if (frame !== lastFrame) {
          wide(now / 1000);
          lastFrame = frame;
        }
        request = requestAnimationFrame(tick);
      };
      const still =
        effect && isSceneEffect(effect)
          ? dishScenes[effect].still
          : effect && isRasterEffect(effect)
            ? motionEffects[effect].still
            : 0.47;
      wide(still);
      if ((!effect && !tower && !frameAt) || reduced.matches) return;
      if (tower) {
        lift = enableDishLift(
          ctx,
          shadowLayer,
          tower,
          (image) => {
            const stack = sample(image, canvas, f.h);
            const scene =
              effect && isSceneEffect(effect) ? dishScenes[effect] : null;
            const unit = scene
              ? 2 * dishSceneScale(stack, scene.maxHeight)
              : Math.min(3, Math.floor(68 / f.h));
            const extra = stack.h - f.h;
            let current = f;
            return {
              extension: extra * unit,
              // Allow room for the original wings, candy ring and sauce bottle.
              span: scene?.span ?? (effect === 'condiment' ? 120 : 90),
              offset: effect === 'condiment' ? 12 : 0,
              headroom: scene ? 62 : 46,
              render: (target, shadow, seconds, focus) => {
                const hidden = Math.round(extra * (1 - focus));
                const visible = stack.h - hidden;
                if (visible === f.h) current = f;
                else if (!hidden) current = stack;
                else if (current.h !== visible) {
                  current = sample(image, canvas, f.h, {
                    seam: stack.yMin + Math.floor(visible / 2),
                    hidden,
                  });
                }
                paint(target, current, effect, seconds, shadow);
                return (current.h - f.h) * unit;
              },
            };
          },
          (running) => {
            cancelAnimationFrame(request);
            if (running) return;
            wide(performance.now() / 1000);
            if (visible && effect) request = requestAnimationFrame(tick);
          },
        );
      }
      // Off-screen menu entries do no animation work.
      observer = new IntersectionObserver(([entry]) => {
        cancelAnimationFrame(request);
        visible = entry.isIntersecting;
        if (!visible) lift?.stop();
        else if ((effect || frameAt) && !lift?.running)
          request = requestAnimationFrame(tick);
      });
      observer.observe(canvas);
    };
    source.src = `data:image/png;base64,${sheet?.image ?? image}`;
    return () => {
      source.onload = null;
      observer?.disconnect();
      lift?.dispose();
      cancelAnimationFrame(request);
    };
  }, [image, animation, effect, tower]);
  return (
    <>
      {!effect && (
        <canvas
          ref={shadow}
          width={264}
          height={72}
          aria-hidden="true"
          className="Diner__dishShadow"
        />
      )}
      <canvas ref={ref} width={264} height={72} aria-hidden="true" />
    </>
  );
}
