// textarea offsets are UTF-16. A trailing LF creates another logical line.
export function lineStarts(value: string): number[] {
  const starts = [0];
  for (let i = 0; i < value.length; i++) {
    if (value[i] === '\n') starts.push(i + 1);
  }
  return starts;
}

// Return the visible logical line starts, not visual wraps. lineTop is
// monotonic and may be expensive (a DOM Range layout measurement).
export function visibleLineRange(count: number, lineTop: (index: number) => number, scroll: number, height: number): [number, number] {
  const lowerBound = (target: number) => {
    let low = 0;
    let high = count;
    while (low < high) {
      const middle = Math.floor((low + high) / 2);
      if (lineTop(middle) < target) low = middle + 1;
      else high = middle;
    }
    return low;
  };
  return [Math.max(0, lowerBound(scroll) - 1), lowerBound(scroll + height)];
}

export type PositionedLine = { number: number; top: number; height: number };
export type LineNumberLayout = {
  top: number;
  height: number;
  left: number;
  width: number;
  rowHeight: number;
  lines: PositionedLine[];
  error?: PositionedLine;
};

function equalLine(a: PositionedLine | undefined, b: PositionedLine | undefined): boolean {
  return a === b || (!!a && !!b && a.number === b.number && a.top === b.top && a.height === b.height);
}

export function equalLineNumberLayouts(a: LineNumberLayout, b: LineNumberLayout): boolean {
  return a.top === b.top && a.height === b.height && a.left === b.left && a.width === b.width &&
    a.rowHeight === b.rowHeight && equalLine(a.error, b.error) && a.lines.length === b.lines.length &&
    a.lines.every((line, index) => equalLine(line, b.lines[index]));
}

// Observer callbacks only invalidate. DOM measurement and React updates run
// outside ResizeObserver's delivery cycle, at most once per animation frame.
export function createLineNumberScheduler(
  requestFrame: (callback: FrameRequestCallback) => number,
  cancelFrame: (id: number) => void,
  update: (sync: boolean) => void,
) {
  let frame: number | undefined;
  let needsSync = false;
  let disposed = false;
  return {
    schedule(sync = false) {
      if (disposed) return;
      needsSync ||= sync;
      if (frame !== undefined) return;
      frame = requestFrame(() => {
        frame = undefined;
        if (disposed) return;
        const full = needsSync;
        needsSync = false;
        update(full);
      });
    },
    dispose() {
      disposed = true;
      if (frame !== undefined) cancelFrame(frame);
      frame = undefined;
    },
  };
}
