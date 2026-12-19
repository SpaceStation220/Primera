type Context = CanvasRenderingContext2D;
type Scene = {
  extension: number;
  span: number;
  offset: number;
  headroom: number;
  render: (
    target: Context,
    shadow: Context | null,
    seconds: number,
    focus: number,
  ) => number;
};

const { round, min, max } = Math;

function ease(t: number, start: number, end: number) {
  const x = min(1, max(0, (t - start) / (end - start)));
  return x * x * (3 - 2 * x);
}

function layer(width: number, height: number) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  return canvas.getContext('2d') as Context;
}

// The original renderer keeps its own clock and draws the entire scene.
// Only the camera moves. One offscreen image holds the whole stack at its
// original pixel scale, including props outside the usual 72px window.
export function enableDishLift(
  ctx: Context,
  shadow: Context | null | undefined,
  png: string,
  prepare: (image: HTMLImageElement) => Scene,
  change: (running: boolean) => void,
) {
  const canvas = ctx.canvas;
  const { width, height } = canvas;
  const host =
    canvas.closest<HTMLElement>(
      '.Diner__dishCard, .Diner__style, .Diner__recipe .Diner__dishArt',
    ) ?? canvas;
  let stack: HTMLImageElement | undefined;
  let scene: Scene | undefined;
  let film: Context;
  let backing: Context | null;
  let pending: ReturnType<typeof setTimeout> | undefined;
  let frame = 0;
  let hovered = false;
  let focused = false;
  let startTime = 0;
  let duration = 0;
  let last = 0;
  let returnAt = 0;
  let zoom = 1;

  function resize(value: number) {
    canvas.height = value;
    if (shadow) shadow.canvas.height = value;
  }

  function stop() {
    clearTimeout(pending);
    if (stack) stack.onload = null;
    if (!frame) return;
    cancelAnimationFrame(frame);
    frame = 0;
    resize(height);
    canvas.removeAttribute('data-lift');
    scene = undefined;
    backing = null;
    film.canvas.height = 0;
    change(false);
  }

  function tick(now: number) {
    frame = requestAnimationFrame(tick);
    if (now - last < 33 || !scene) return;
    last = now;
    const t = (now - startTime) / 1000;
    const end = min(returnAt, duration + 1.15);
    if (t >= end + 0.36) {
      stop();
      // Re-entry during the return lets the camera settle before replaying.
      if (returnAt !== Infinity && (hovered || focused)) enter();
      return;
    }
    const seconds = now / 1000;
    const travel = 1 - 2 * ease(t, 0.36, 0.36 + duration);
    const focus = ease(t, 0, 0.38) * (1 - ease(t, end, end + 0.36));
    // Ease back at the summit so the original overhead props and the
    // sides of the bun are visible together, even in the recipe editor.
    const reveal = ease(t, duration - 0.06, duration + 0.51);
    const summit = min(zoom, max(1.08, canvas.height / scene.headroom));
    const lens = zoom + (summit - zoom) * reveal;
    const scale = 1 + (lens - 1) * focus;
    const range = max(0, 38 - canvas.height / (2 * lens));
    // Match the heel on the way in, the cap on the way back out.
    const extension = scene.render(film, backing, seconds, focus);
    const center = travel * (extension / 2 + range * focus);
    const x = round(width / 2 - (width / 2 + scene.offset * focus) * scale);
    const y = round(
      canvas.height / 2 - (film.canvas.height / 2 + center) * scale,
    );
    function project(target: Context, source: Context) {
      target.save();
      target.imageSmoothingEnabled = false;
      target.clearRect(0, 0, width, canvas.height);
      target.drawImage(
        source.canvas,
        x,
        y,
        round(width * scale),
        round(source.canvas.height * scale),
      );
      target.restore();
    }
    project(ctx, film);
    if (shadow && backing) project(shadow, backing);
  }

  function play() {
    if (!stack?.naturalHeight || frame || !(hovered || focused)) return;
    const art = canvas.parentElement;
    if (!art || !canvas.clientWidth) return;
    scene = prepare(stack);
    const ratio = width / canvas.clientWidth;
    zoom = max(1, min(2.15, (art.clientWidth * ratio) / scene.span));
    const fullHeight = 2 * Math.ceil(72 + scene.extension / 2);
    film = layer(width, fullHeight);
    backing = shadow ? layer(width, fullHeight) : null;
    resize(
      2 * min(128, max(18, Math.ceil((art.clientHeight * ratio) / 2) + 1)),
    );
    change(true);
    canvas.setAttribute('data-lift', '');
    duration = 1.03 + (stack.height - 47) / 33;
    startTime = performance.now();
    returnAt = Infinity;
    last = 0;
    tick(startTime);
  }
  function enter() {
    clearTimeout(pending);
    if (frame) return;
    pending = setTimeout(() => {
      if (!stack) {
        stack = new Image();
        stack.onload = play;
        stack.src = `data:image/png;base64,${png}`;
      } else if (stack.complete) play();
      else stack.onload = play;
    }, 140);
  }

  function leave() {
    if (hovered || focused) return;
    clearTimeout(pending);
    if (frame && returnAt === Infinity)
      returnAt = (performance.now() - startTime) / 1000;
  }

  function pointerIn() {
    hovered = true;
    if (!focused) enter();
  }
  function pointerOut() {
    hovered = false;
    leave();
  }
  function focusIn() {
    focused = true;
    if (!hovered) enter();
  }
  function focusOut() {
    focused = false;
    leave();
  }
  host.addEventListener('pointerenter', pointerIn);
  host.addEventListener('pointerleave', pointerOut);
  host.addEventListener('focusin', focusIn);
  host.addEventListener('focusout', focusOut);
  if (host.matches(':hover')) pointerIn();
  if (host.matches(':focus-within')) focusIn();
  return {
    stop,
    get running() {
      return !!frame;
    },
    dispose() {
      host.removeEventListener('pointerenter', pointerIn);
      host.removeEventListener('pointerleave', pointerOut);
      host.removeEventListener('focusin', focusIn);
      host.removeEventListener('focusout', focusOut);
      stop();
    },
  };
}
