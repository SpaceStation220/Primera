import { describe, expect, test } from 'bun:test';

import {
  createLineNumberScheduler,
  equalLineNumberLayouts,
  type LineNumberLayout,
  lineStarts,
  visibleLineRange,
} from './LineNumbersData';

describe('NTnet logical line numbers', () => {
  test('empty document, blank lines, trailing LF and Unicode offsets', () => {
    expect(lineStarts('')).toEqual([0]);
    expect(lineStarts('\n\n')).toEqual([0, 1, 2]);
    expect(lineStarts('🙂\n\nA\n')).toEqual([0, 3, 4, 6]);
  });
  test('wraps affect positions, not the number of logical lines', () => {
    const tops = [10, 30, 110, 130, 170];
    const top = (index: number) => tops[index];
    expect(visibleLineRange(tops.length, top, 0, 100)).toEqual([0, 2]);
    expect(visibleLineRange(tops.length, top, 60, 60)).toEqual([1, 3]);
    expect(visibleLineRange(tops.length, top, 110, 20)).toEqual([1, 3]);
    expect(visibleLineRange(tops.length, top, 190, 40)).toEqual([4, 5]);
  });
  test('large documents use binary search rather than scanning all lines', () => {
    let measured = 0;
    const result = visibleLineRange(100000, (index) => { measured++; return index * 20; }, 500000, 100);
    expect(result).toEqual([24999, 25005]);
    expect(measured < 40).toBe(true);
  });
});

function frameClock() {
  let nextId = 0;
  const pending = new Map<number, FrameRequestCallback>();
  return {
    pending,
    request(callback: FrameRequestCallback) {
      const id = nextId++;
      pending.set(id, callback);
      return id;
    },
    cancel(id: number) {
      pending.delete(id);
    },
    tick() {
      const callbacks = Array.from(pending.values());
      pending.clear();
      for (const callback of callbacks) callback(0);
    },
  };
}

describe('NTnet deferred line-number updates', () => {
  test('observer bursts defer work and upgrade scroll updates to full sync', () => {
    const clock = frameClock();
    const updates: boolean[] = [];
    const scheduler = createLineNumberScheduler(clock.request, clock.cancel, (sync) => updates.push(sync));
    scheduler.schedule();
    for (let i = 0; i < 100; i++) scheduler.schedule(true);
    scheduler.schedule();
    expect(updates).toEqual([]);
    expect(clock.pending.size).toBe(1);
    clock.tick();
    expect(updates).toEqual([true]);
    expect(clock.pending.size).toBe(0);
    scheduler.schedule();
    clock.tick();
    expect(updates).toEqual([true, false]);
  });

  test('invalidation during measurement runs in the next frame', () => {
    const clock = frameClock();
    const updates: boolean[] = [];
    const scheduler = createLineNumberScheduler(clock.request, clock.cancel, (sync) => {
      updates.push(sync);
      if (updates.length === 1) scheduler.schedule(true);
    });
    scheduler.schedule();
    clock.tick();
    expect(updates).toEqual([false]);
    expect(clock.pending.size).toBe(1);
    clock.tick();
    expect(updates).toEqual([false, true]);
    expect(clock.pending.size).toBe(0);
  });

  test('disposing cancels queued frames and ignores late callbacks', () => {
    const clock = frameClock();
    let updates = 0;
    const scheduler = createLineNumberScheduler(clock.request, clock.cancel, () => { updates++; });
    scheduler.schedule(true);
    const late = clock.pending.get(0);
    scheduler.dispose();
    expect(clock.pending.size).toBe(0);
    late?.(0);
    scheduler.schedule(true);
    clock.tick();
    expect(updates).toBe(0);
    expect(clock.pending.size).toBe(0);
  });

  test('identical geometry does not require a React update; real changes do', () => {
    const layout: LineNumberLayout = {
      top: 1, height: 100, left: 60, width: 240, rowHeight: 18,
      lines: [{ number: 2, top: 10, height: 18 }],
      error: { number: 2, top: 10, height: 36 },
    };
    expect(equalLineNumberLayouts(layout, { ...layout, lines: layout.lines.map((line) => ({ ...line })), error: { number: 2, top: 10, height: 36 } })).toBe(true);
    for (const key of ['top', 'height', 'left', 'width', 'rowHeight'] as const) {
      expect(equalLineNumberLayouts(layout, { ...layout, [key]: layout[key] + 1 })).toBe(false);
    }
    expect(equalLineNumberLayouts(layout, { ...layout, lines: [] })).toBe(false);
    expect(equalLineNumberLayouts(layout, { ...layout, lines: [{ number: 3, top: 10, height: 18 }] })).toBe(false);
    expect(equalLineNumberLayouts(layout, { ...layout, lines: [{ number: 2, top: 11, height: 18 }] })).toBe(false);
    expect(equalLineNumberLayouts(layout, { ...layout, lines: [{ number: 2, top: 10, height: 19 }] })).toBe(false);
    expect(equalLineNumberLayouts(layout, { ...layout, error: undefined })).toBe(false);
    expect(equalLineNumberLayouts(layout, { ...layout, error: { number: 2, top: 10, height: 37 } })).toBe(false);
  });
});
