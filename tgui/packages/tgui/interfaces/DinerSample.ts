import { type SyntheticEvent, useMemo } from 'react';

// Listen on the frame so both DmIcon and flattened PNGs use the same path.
export function useSampleCenter() {
  const ctx = useMemo(
    () =>
      document
        .createElement('canvas')
        .getContext('2d', { willReadFrequently: true }),
    [],
  );
  return (event: SyntheticEvent<HTMLElement>) => {
    const image = event.target;
    if (!ctx || !(image instanceof HTMLImageElement)) return;
    centerSample(image, ctx);
  };
}

// Measure only when the PNG loads. All rows share one scratch canvas.
function centerSample(image: HTMLImageElement, ctx: CanvasRenderingContext2D) {
  const { naturalWidth: width, naturalHeight: height } = image;
  if (ctx.canvas.width !== width) ctx.canvas.width = width;
  if (ctx.canvas.height !== height) ctx.canvas.height = height;
  ctx.clearRect(0, 0, width, height);
  image.style.objectFit = 'contain';
  let pixels: Uint8ClampedArray;
  try {
    ctx.drawImage(image, 0, 0);
    pixels = ctx.getImageData(0, 0, width, height).data;
  } catch (error) {
    if (!(error instanceof DOMException && error.name === 'SecurityError')) {
      throw error;
    }
    // A cross-origin DmIcon can still display. Reset the canvas before
    // reading the next row, even if both sprites have the same dimensions.
    ctx.canvas.width = width;
    image.style.removeProperty('scale');
    image.style.removeProperty('translate');
    return;
  }
  let left = width;
  let right = 0;
  let top = height;
  let bottom = 0;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (!pixels[(y * width + x) * 4 + 3]) continue;
      left = Math.min(left, x);
      right = Math.max(right, x + 1);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y + 1);
    }
  }
  // A loaded plate can extend past its tile. Discard transparent margins
  // before shrinking the whole composition below the normal 32px scale.
  const span = Math.max(32, right - left, bottom - top);
  const half = 50 / span;
  image.style.scale = String(Math.max(width, height) / span);
  image.style.translate = `${(width - left - right) * half}% ${(height - top - bottom) * half}%`;
}
