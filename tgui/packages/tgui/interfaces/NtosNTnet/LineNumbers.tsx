import { useLayoutEffect, useRef, useState } from 'react';

import {
  createLineNumberScheduler,
  equalLineNumberLayouts,
  type LineNumberLayout,
  lineStarts,
  type PositionedLine,
  visibleLineRange,
} from './LineNumbersData';

const initialLayout: LineNumberLayout = { top: 0, height: 0, left: 0, width: 0, rowHeight: 0, lines: [] };

// A single hidden text node mirrors textarea wrapping. Range measurement is
// logarithmic in the number of logical lines, plus the visible line count.
// This also avoids mounting thousands of line-number elements for pasted text.
export function useLineNumbers(area: HTMLTextAreaElement | null, mirror: HTMLDivElement | null, value: string, errorLine?: number, jumpRequest = 0) {
  const [layout, setLayout] = useState(initialLayout);
  const lastJump = useRef(jumpRequest);
  const lastLayout = useRef(initialLayout);
  useLayoutEffect(() => {
    if (!area || !mirror) return;
    const starts = lineStarts(value);
    const node = document.createTextNode(`${value}\u200b`);
    const range = document.createRange();
    let padding = 0;
    let rowHeight = 0;
    let firstTop = 0;
    let measured = false;
    const measure = (index: number) => {
      const start = starts[index];
      range.setStart(node, start);
      range.setEnd(node, start + ((node.data.codePointAt(start) ?? 0) > 0xffff ? 2 : 1));
      return range.getBoundingClientRect().top;
    };
    const lineTop = (index: number) => padding + measure(index) - firstTop;
    const lineHeight = (index: number) => index + 1 < starts.length
      ? Math.max(rowHeight, lineTop(index + 1) - lineTop(index))
      : Math.max(rowHeight, mirror.scrollHeight - Number.parseFloat(getComputedStyle(mirror).paddingBottom) - lineTop(index));
    const draw = () => {
      if (!area.clientWidth || !area.clientHeight) return;
      const scroll = area.scrollTop;
      const height = area.clientHeight;
      const [first, end] = visibleLineRange(starts.length, lineTop, scroll, height);
      const lines: PositionedLine[] = [];
      // A long wrapped line can start above the viewport; its number is shown
      // only at the first visual row, never at subsequent soft wraps.
      for (let i = first; i < end; i++) {
        lines.push({ number: i + 1, top: lineTop(i) - scroll, height: rowHeight });
      }
      let error: PositionedLine | undefined;
      if (errorLine && errorLine <= starts.length) {
        const top = lineTop(errorLine - 1) - scroll;
        const bottom = top + lineHeight(errorLine - 1);
        if (bottom > 0 && top < height) {
          error = { number: errorLine, top: Math.max(0, top), height: Math.min(height, bottom) - Math.max(0, top) };
        }
      }
      const next = { top: area.clientTop, height, left: area.offsetLeft + area.clientLeft, width: area.clientWidth, rowHeight, lines, error };
      // Do not schedule React work if the actual visible geometry is unchanged.
      if (!equalLineNumberLayouts(lastLayout.current, next)) {
        lastLayout.current = next;
        setLayout(next);
      }
    };
    const sync = () => {
      if (!area.clientWidth || !area.clientHeight) {
        measured = false;
        return;
      }
      if (node.parentNode !== mirror) mirror.replaceChildren(node);
      const css = getComputedStyle(area);
      // Match the native textarea's content width (excluding its scrollbar)
      // and the actual typography, including theme-dependent font metrics.
      const properties = ['font-family', 'font-size', 'font-weight', 'font-style', 'font-variant', 'font-stretch', 'line-height', 'letter-spacing', 'word-spacing', 'tab-size', 'text-indent', 'text-transform', 'direction', 'white-space', 'overflow-wrap', 'word-break', 'padding-top', 'padding-right', 'padding-bottom', 'padding-left'];
      for (const property of properties) {
        const next = css.getPropertyValue(property);
        if (mirror.style.getPropertyValue(property) !== next) {
          mirror.style.setProperty(property, next);
        }
      }
      // Keep subpixel widths as well, so wrapping at the right edge agrees
      // with the textarea even when NTOS uses fractional zoom/widths.
      const viewportWidth = area.getBoundingClientRect().width - (area.offsetWidth - area.clientWidth);
      const width = `${viewportWidth}px`;
      if (mirror.style.width !== width) mirror.style.width = width;
      padding = Number.parseFloat(css.paddingTop) || 0;
      rowHeight = Number.parseFloat(css.lineHeight) || Number.parseFloat(css.fontSize) * 1.5;
      firstTop = measure(0);
      measured = true;
    };
    const scheduler = createLineNumberScheduler(
      (callback) => window.requestAnimationFrame(callback),
      (id) => window.cancelAnimationFrame(id),
      (full) => {
        if (!area.isConnected || !mirror.isConnected) return;
        if (!area.clientWidth || !area.clientHeight) {
          measured = false;
          return;
        }
        if (full || !measured) sync();
        if (!measured) return;
        if (jumpRequest !== lastJump.current) {
          lastJump.current = jumpRequest;
          if (errorLine && errorLine <= starts.length) {
            area.focus();
            const start = starts[errorLine - 1];
            area.setSelectionRange(start, start);
            area.scrollTop = Math.max(0, lineTop(errorLine - 1) - area.clientHeight / 3);
            area.scrollIntoView({ block: 'nearest' });
          }
        }
        draw();
      },
    );
    const scheduleSync = () => scheduler.schedule(true);
    const scheduleDraw = () => scheduler.schedule();
    const observer = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(scheduleSync);
    observer?.observe(area);
    // Theme/zoom classes may change typography without changing the box size.
    const themeObserver = typeof MutationObserver === 'undefined' ? null : new MutationObserver(scheduleSync);
    for (let element: HTMLElement | null = area; element; element = element.parentElement) {
      themeObserver?.observe(element, { attributes: true, attributeFilter: ['class', 'style'] });
    }
    window.addEventListener('resize', scheduleSync);
    area.addEventListener('scroll', scheduleDraw);
    scheduleSync();
    return () => {
      observer?.disconnect();
      themeObserver?.disconnect();
      window.removeEventListener('resize', scheduleSync);
      area.removeEventListener('scroll', scheduleDraw);
      scheduler.dispose();
    };
  }, [area, mirror, value, errorLine, jumpRequest]);
  return layout;
}

export function LineNumbers(props: { layout: LineNumberLayout; errorLine?: number }) {
  const { layout, errorLine } = props;
  // Absolute, clipped paint-only layer: neither the gutter nor the error
  // highlight may contribute to the scrollable size of the editor's parent.
  return (
    <div aria-hidden="true" style={{ position: 'absolute', inset: 0, overflow: 'hidden', contain: 'strict', pointerEvents: 'none', userSelect: 'none' }}>
      <div aria-hidden="true" style={{ position: 'absolute', top: layout.top, left: 0, width: '4.5em', height: layout.height, overflow: 'hidden', pointerEvents: 'none', userSelect: 'none', fontFamily: 'monospace', fontSize: '1em', color: 'var(--color-text, inherit)' }}>
        {layout.error && <div style={{ position: 'absolute', left: 0, right: 0, top: layout.error.top, height: layout.error.height, backgroundColor: 'rgba(220, 65, 65, 0.18)' }} />}
        {layout.lines.map((line) => (
          <div key={line.number} style={{ position: 'absolute', right: '0.5em', top: line.top, height: line.height, lineHeight: `${layout.rowHeight}px`, opacity: line.number === errorLine ? 1 : 0.6, fontWeight: line.number === errorLine ? 'bold' : 'normal', color: line.number === errorLine ? 'var(--color-bad, #ed7777)' : 'inherit' }}>{line.number}</div>
        ))}
      </div>
      {layout.error && (
        <div aria-hidden="true" style={{ position: 'absolute', pointerEvents: 'none', top: layout.top + layout.error.top, left: layout.left, width: layout.width, height: layout.error.height, backgroundColor: 'rgba(220, 65, 65, 0.09)', borderLeft: '2px solid rgba(220, 65, 65, 0.75)', boxSizing: 'border-box' }} />
      )}
    </div>
  );
}
