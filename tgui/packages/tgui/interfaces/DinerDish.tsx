import { useEffect, useRef } from 'react';
import { enableDishLift } from './DinerDishLift';

export type DishEffect = 'gloss' | 'neon' | 'grill' | 'boost';
type Context = CanvasRenderingContext2D;
type Surface = ReturnType<typeof sample>;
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
  return {
    compactHeight: compactHeight ?? h,
    pixels,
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
  effect: DishEffect,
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
      wide(0.47);
      if ((!effect && !tower && !frameAt) || reduced.matches) return;
      if (tower) {
        lift = enableDishLift(
          ctx,
          shadowLayer,
          tower,
          (image) => {
            const stack = sample(image, canvas, f.h);
            const unit = Math.min(3, Math.floor(68 / f.h));
            const extra = stack.h - f.h;
            let current = f;
            return {
              extension: extra * unit,
              span: 90,
              offset: 0,
              headroom: 46,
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
