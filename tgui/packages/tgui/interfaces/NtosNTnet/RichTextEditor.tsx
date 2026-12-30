import { useLayoutEffect, useRef, useState } from 'react';
import { Box, Button, Icon, Input, TextArea } from 'tgui-core/components';

import type { SiteBlock } from './BlockData';
import { formatMask, selectionHasStyle, selectionRange, textStyles, toggleFormat } from './RichText';
import { RichTextView } from './RichTextView';

type Selection = { start: number; end: number; source: string };

export function useFormatting(block: SiteBlock, onChange: (changes: Partial<Omit<SiteBlock, 'type'>>) => void) {
  const [selection, setSelection] = useState<Selection | null>(null);
  const [focused, setFocused] = useState(false);
  const active = selection?.source === block.text && selection.start < selection.end ? selection : null;
  return {
    active,
    focused,
    setFocused,
    select: (offset: number, start: number, end: number) => {
      setSelection({ source: block.text, start: offset + start, end: offset + end });
    },
    clear: () => setSelection(null),
    toggle: (style: number) => {
      if (active) {
        onChange({ format: toggleFormat(block.text, block.format, active.start, active.end, style) });
      }
    },
  };
}

export function FormatToolbar(props: { block: SiteBlock; formatting: ReturnType<typeof useFormatting> }) {
  const { block, formatting } = props;
  const { active, focused, toggle } = formatting;
  const mask = formatMask(block.text, block.format);
  return (
    <Box mb={0.5}>
      {[...textStyles, { mask: 0, icon: 'eraser', label: 'Снять форматирование выделения' }].map(({ mask: style, icon, label }) => active ? (
        <Button key={style} color="transparent" icon={icon} tooltip={label}
          selected={style !== 0 && selectionHasStyle(mask, active.start, active.end, style)}
          onClick={() => toggle(style)} />
      ) : (
        <span key={style} aria-disabled="true" title={label} style={{ display: 'inline-block', padding: '0 0.45em', opacity: 0.3 }}><Icon name={icon} /></span>
      ))}
      {focused && !active && <Box inline color="label" ml={0.5}>Выделите фрагмент текста</Box>}
      {active && (
        <Box color="label" mt={0.25} style={{ overflowWrap: 'anywhere', whiteSpace: 'pre-wrap' }}>
          Выделение: <RichTextView text={Array.from(block.text).slice(active.start, active.end).join('')} format={mask.slice(active.start, active.end)} />
        </Box>
      )}
    </Box>
  );
}

// A shared height controller for actual TGUI textareas, including paste and
// export fields. ResizeObserver only tracks available width, not height.
export function useAutoTextArea(value: string, maxRem = 14, minRows = 1, enabled = true) {
  const wrapper = useRef<HTMLDivElement>(null);
  const [height, setHeight] = useState('2rem');

  useLayoutEffect(() => {
    const container = wrapper.current;
    if (!enabled || !container) {
      return;
    }
    const area = container.querySelector('textarea');
    if (!area) {
      return;
    }
    const initialOverflow = area.style.overflowY;
    area.style.overflowY = 'auto';
    const measure = () => {
      // Measure the actual themed control at its current width. No value or
      // selection is changed, and the temporary sizing is restored before paint.
      if (!area.getBoundingClientRect().width) {
        return;
      }
      const css = getComputedStyle(area);
      const borders = (Number.parseFloat(css.borderTopWidth) || 0) + (Number.parseFloat(css.borderBottomWidth) || 0);
      const padding = (Number.parseFloat(css.paddingTop) || 0) + (Number.parseFloat(css.paddingBottom) || 0);
      const line = Number.parseFloat(css.lineHeight) || (Number.parseFloat(css.fontSize) || 12) * 1.4;
      const rootSize = Number.parseFloat(getComputedStyle(document.documentElement).fontSize) || 12;
      const oldHeight = area.style.height;
      const oldMin = area.style.minHeight;
      const oldMax = area.style.maxHeight;
      const oldOverflow = area.style.overflowY;
      const oldTransition = area.style.transition;
      const scrollTop = area.scrollTop;
      area.style.transition = 'none';
      area.style.height = '0px';
      area.style.minHeight = '0px';
      area.style.maxHeight = 'none';
      area.style.overflowY = 'hidden';
      const contentHeight = area.scrollHeight;
      area.style.height = oldHeight;
      area.style.minHeight = oldMin;
      area.style.maxHeight = oldMax;
      area.style.overflowY = oldOverflow;
      // Restore layout before re-enabling transitions (some NTOS themes animate height).
      area.getBoundingClientRect();
      area.style.transition = oldTransition;
      area.scrollTop = scrollTop;
      const desired = Math.max(line * Math.max(minRows, value.split('\n').length) + padding + borders, contentHeight + borders + 1);
      setHeight(`${Math.ceil(Math.min(desired, maxRem * rootSize))}px`);
    };
    measure();
    let lastWidth = container.getBoundingClientRect().width;
    const resized = () => {
      const width = container.getBoundingClientRect().width;
      if (width !== lastWidth) {
        lastWidth = width;
        measure();
      }
    };
    // Observe width only; changing the textarea height must not trigger a loop.
    if (typeof ResizeObserver !== 'undefined') {
      const observer = new ResizeObserver(resized);
      observer.observe(container);
      return () => {
        observer.disconnect();
        area.style.overflowY = initialOverflow;
      };
    }
    window.addEventListener('resize', resized);
    return () => {
      window.removeEventListener('resize', resized);
      area.style.overflowY = initialOverflow;
    };
  }, [value, enabled, maxRem, minRows]);
  return { wrapper, height };
}

// Keep the real TGUI Input/TextArea, including their theme and focus styles.
// Listen at the wrapper so selection tracking does not depend on extra props
// or an implementation-specific ref exposed by the Input component.
export function SelectableText(props: {
  value: string;
  label: string;
  maxLength: number;
  multiline?: boolean;
  compact?: boolean;
  onChange: (text: string, caret: number) => void;
  onSelection: (start: number, end: number) => void;
  onFocusChange: (focused: boolean) => void;
}) {
  const { value, label, maxLength, multiline, compact, onChange, onSelection, onFocusChange } = props;
  const { wrapper, height } = useAutoTextArea(value, compact ? 8 : 14, 1, !!multiline);

  useLayoutEffect(() => {
    const container = wrapper.current;
    if (!container) {
      return;
    }
    const field = container.querySelector<HTMLInputElement | HTMLTextAreaElement>('input, textarea');
    if (!field) {
      return;
    }
    field.setAttribute('aria-label', label);
    const select = () => {
      const range = selectionRange(field.value, field.selectionStart || 0, field.selectionEnd || 0);
      onSelection(range.start, range.end);
    };
    const focus = () => {
      onFocusChange(true);
      select();
    };
    const blur = () => onFocusChange(false);
    field.addEventListener('select', select);
    field.addEventListener('mouseup', select);
    field.addEventListener('keyup', select);
    field.addEventListener('focus', focus);
    field.addEventListener('blur', blur);
    return () => {
      field.removeEventListener('select', select);
      field.removeEventListener('mouseup', select);
      field.removeEventListener('keyup', select);
      field.removeEventListener('focus', focus);
      field.removeEventListener('blur', blur);
    };
  }, [wrapper, label, multiline, onFocusChange, onSelection]);
  const change = (text: string) => {
    if (text === value) {
      return;
    }
    const field = wrapper.current?.querySelector<HTMLInputElement | HTMLTextAreaElement>('input, textarea');
    const caret = field?.value === text ? field.selectionStart ?? text.length : text.length;
    onChange(text, selectionRange(text, caret, caret).start);
  };
  return (
    <div ref={wrapper} style={{ minWidth: 0 }}>
      {multiline ? (
        <TextArea fluid height={height} value={value} maxLength={maxLength} placeholder={label} onChange={change} />
      ) : (
        <Input fluid value={value} maxLength={maxLength} placeholder={label} onChange={change} />
      )}
    </div>
  );
}
