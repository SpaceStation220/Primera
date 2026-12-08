import type { SiteBlock } from './BlockData';

// One hexadecimal bit mask per Unicode code point. No executable markup.
export const textStyles = [
  { mask: 1, icon: 'bold', label: 'Жирный' },
  { mask: 2, icon: 'italic', label: 'Курсив' },
  { mask: 4, icon: 'underline', label: 'Подчёркнутый' },
  { mask: 8, icon: 'strikethrough', label: 'Зачёркнутый' },
] as const;

export const codePointLength = (text: string) => Array.from(text).length;

export function validFormat(text: string, format: string | undefined) {
  return format === undefined || (format.length === codePointLength(text) && format.length > 0 && !/[^0-9a-f]/.test(format));
}

export function formatMask(text: string, format?: string) {
  return format && validFormat(text, format) ? format : '0'.repeat(codePointLength(text));
}

function compactMask(mask: string) {
  return /[1-9a-f]/.test(mask) ? mask : undefined;
}

export function selectionRange(text: string, start: number, end: number) {
  return {
    start: codePointLength(text.slice(0, start)),
    end: codePointLength(text.slice(0, end)),
  };
}

export function selectionHasStyle(mask: string, start: number, end: number, style: number) {
  return start < end && end <= mask.length && start >= 0 &&
    Array.from(mask.slice(start, end)).every((value) => (Number.parseInt(value, 16) & style) === style);
}

export function toggleFormat(text: string, format: string | undefined, start: number, end: number, style: number) {
  const mask = formatMask(text, format);
  if (start < 0 || end > mask.length || start >= end) {
    return compactMask(mask);
  }
  const remove = selectionHasStyle(mask, start, end, style);
  const changed = Array.from(mask.slice(start, end), (value) => {
    const bits = Number.parseInt(value, 16);
    return (style === 0 ? 0 : remove ? bits & ~style : bits | style).toString(16);
  }).join('');
  return compactMask(mask.slice(0, start) + changed + mask.slice(end));
}

// Preserve formatting on both sides of an edit. The actual caret disambiguates
// insertions/deletions inside repeated text; new characters inherit shared style.
export function rebaseFormat(before: string, after: string, format?: string, caret?: number) {
  if (before === after) {
    return compactMask(formatMask(before, format));
  }
  if (!format) {
    return undefined;
  }
  const old = Array.from(before);
  const next = Array.from(after);
  const mask = formatMask(before, format);
  let prefix = 0;
  let suffix = 0;
  if (caret === undefined) {
    // Without a trustworthy caret prefer the longest unchanged prefix.
    while (prefix < old.length && prefix < next.length && old[prefix] === next[prefix]) {
      prefix++;
    }
  }
  const maxSuffix = caret === undefined ? next.length - prefix : next.length - Math.max(0, Math.min(caret, next.length));
  while (suffix < old.length - prefix && suffix < maxSuffix && old[old.length - 1 - suffix] === next[next.length - 1 - suffix]) {
    suffix++;
  }
  while (prefix < old.length - suffix && prefix < next.length - suffix && old[prefix] === next[prefix]) {
    prefix++;
  }
  const removed = mask.slice(prefix, old.length - suffix);
  const left = prefix > 0 ? Number.parseInt(mask[prefix - 1], 16) : 0;
  const right = suffix > 0 ? Number.parseInt(mask[old.length - suffix], 16) : 0;
  const inherited = removed.length ? Array.from(removed).reduce((bits, value) => bits & Number.parseInt(value, 16), 15) : left & right;
  const inserted = inherited.toString(16).repeat(next.length - prefix - suffix);
  return compactMask(mask.slice(0, prefix) + inserted + mask.slice(old.length - suffix));
}

export function styledRuns(text: string, format?: string) {
  const mask = formatMask(text, format);
  const runs: { text: string; mask: number }[] = [];
  for (const [index, char] of Array.from(text).entries()) {
    const bits = Number.parseInt(mask[index], 16);
    const last = runs[runs.length - 1];
    if (last && last.mask === bits) {
      last.text += char;
    } else {
      runs.push({ text: char, mask: bits });
    }
  }
  return runs;
}

export type FormattedCell = { text: string; format?: string; start: number };

export const emptyCell = (text = ''): FormattedCell => ({ text, start: 0 });

export function formattedGrid(block: SiteBlock) {
  const mask = formatMask(block.text, block.format);
  let offset = 0;
  return block.text.split('\n').map((line) => {
    const cells = line.split('\t').map((text) => {
      const length = codePointLength(text);
      const cell = { text, format: compactMask(mask.slice(offset, offset + length)), start: offset };
      offset += length + 1;
      return cell;
    });
    if (block.type === 'price' && cells.length === 1) {
      cells.push({ ...emptyCell(), format: undefined, start: offset - 1 });
    }
    return cells;
  });
}

export function encodeFormattedGrid(rows: FormattedCell[][]) {
  return {
    text: rows.map((row) => row.map((cell) => cell.text).join('\t')).join('\n'),
    format: compactMask(rows.map((row) => row.map((cell) => formatMask(cell.text, cell.format)).join('0')).join('0')),
  };
}

export function editFormattedCell(rows: FormattedCell[][], row: number, column: number, value: string, caret: number) {
  const text = value.replace(/[\t\r\n]/g, ' ');
  return rows.map((cells, r) => cells.map((cell, c) => r === row && c === column
    ? { ...cell, text, format: rebaseFormat(cell.text, text, cell.format, caret) }
    : cell));
}

export function formattedLines(block: SiteBlock) {
  const mask = formatMask(block.text, block.format);
  let offset = 0;
  return block.text.split('\n').map((text) => {
    const length = codePointLength(text);
    const line = { text, format: compactMask(mask.slice(offset, offset + length)) };
    offset += length + 1;
    return line;
  });
}
