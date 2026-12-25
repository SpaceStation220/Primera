import { type InlineRegion, parseInline, parseMarkup, serializeInline, serializeMarkup } from './Markup';
import { canAlign } from './BlockData';

export const markupTools = [
  { id: 'bold', label: 'Жирный', icon: 'bold', extra: false },
  { id: 'italic', label: 'Курсив', icon: 'italic', extra: false },
  { id: 'underline', label: 'Подчёркивание', icon: 'underline', extra: false },
  { id: 'strike', label: 'Зачёркивание', icon: 'strikethrough', extra: false },
  { id: 'heading', label: 'Заголовок', icon: 'heading', extra: false },
  { id: 'subheading', label: 'Подзаголовок', icon: 'font', extra: false },
  { id: 'bullet', label: 'Маркированный список', icon: 'list-ul', extra: false },
  { id: 'number', label: 'Нумерованный список', icon: 'list-ol', extra: false },
  { id: 'paragraph', label: 'Абзац', icon: 'paragraph', extra: true },
  { id: 'quote', label: 'Цитата', icon: 'quote-left', extra: true },
  { id: 'hr', label: 'Разделитель', icon: 'minus', extra: true },
  { id: 'price', label: 'Прайс-лист', icon: 'table', extra: true },
  { id: 'table', label: 'Таблица', icon: 'th', extra: true },
  { id: 'info', label: 'Информационный блок', icon: 'info-circle', extra: true },
  { id: 'spacer', label: 'Отступ', icon: 'arrows-alt-v', extra: true },
  { id: 'left', label: 'По левому краю', icon: 'align-left', extra: true },
  { id: 'center', label: 'По центру', icon: 'align-center', extra: true },
  { id: 'right', label: 'По правому краю', icon: 'align-right', extra: true },
] as const;

type Tool = (typeof markupTools)[number]['id'];
type Edit = { from: number; to: number; replacement: string; selectFrom: number; selectTo: number; value: string };
const inline = { bold: ['**', 1], italic: ['*', 2], underline: ['++', 4], strike: ['~~', 8] } as const;

// Find explicit fenced blocks without interpreting the body. The cursor may
// sit inside the body, but block insertion must always happen outside a fence.
function fenceAt(value: string, position: number) {
  const lines = value.split('\n');
  let offset = 0;
  let opener: { from: number; body: number } | null = null;
  for (const line of lines) {
    if (!opener && /^:::[a-z]/.test(line)) opener = { from: offset, body: offset + line.length + 1 };
    else if (opener && line === ':::') {
      const end = offset + line.length;
      if (position >= opener.from && position <= end) return { ...opener, bodyEnd: offset - 1, end };
      opener = null;
    }
    offset += line.length + 1;
  }
  return opener && position >= opener.from ? { ...opener, bodyEnd: value.length, end: value.length } : null;
}

// The parser owns the inline boundaries (paragraphs, list items, cells and
// fenced bodies). Source offsets below are UTF-16, just like textarea ranges.
function characterRanges(source: string) {
  const ranges: { from: number; to: number }[] = [];
  parseInline(source, (from, to) => ranges.push({ from, to }));
  return ranges;
}

// Blank lines outside fences separate independent parser regions. If a
// different block is unfinished, allow safe formatting in the selected chunk
// without repairing or otherwise modifying that unrelated error.
function independentChunk(value: string, start: number, end: number) {
  let from = 0;
  let to = value.length;
  let offset = 0;
  let fenced = false;
  for (const line of value.split('\n')) {
    if (!fenced && /^:::[a-z]/.test(line)) fenced = true;
    else if (fenced && line === ':::') fenced = false;
    else if (!fenced && !line.trim()) {
      if (offset + line.length + 1 <= start) from = offset + line.length + 1;
      if (offset >= end) {
        to = offset > 0 ? offset - 1 : offset;
        break;
      }
    }
    offset += line.length + 1;
  }
  return { from, to: Math.max(end, to) };
}

function formatSelection(value: string, start: number, end: number, mask: number): Edit | null {
  if (value.includes('\r')) return null;
  const regions: InlineRegion[] = [];
  const before = parseMarkup(value, (region) => regions.push(region));
  if (!before.ok) {
    const { from, to } = independentChunk(value, start, end);
    if ((from === 0 && to === value.length) || from > start || to < end) return null;
    const local = formatSelection(value.slice(from, to), start - from, end - from, mask);
    if (!local) return null;
    return { ...local, from: local.from + from, to: local.to + from,
      selectFrom: local.selectFrom + from, selectTo: local.selectTo + from,
      value: value.slice(0, from) + local.value + value.slice(to) };
  }
  // A single cell is editable; its structural delimiters are not. Plain
  // literal pipes in paragraphs or list items do not impose this restriction.
  const selectedCells = regions.filter((region) => region.gridCell && start < region.to && end > region.from);
  if (selectedCells.length > 1 || (selectedCells.length === 1 &&
    (start < selectedCells[0].from || end > selectedCells[0].to))) return null;
  const expected = regions.map(({ text, format }) => ({ text, format }));
  const changes: Edit[] = [];
  for (const [index, region] of regions.entries()) {
    if (start >= region.to || end <= region.from) continue;
    const source = value.slice(region.from, region.to);
    const ranges = characterRanges(source);
    const bits = Array.from(region.format ?? '0'.repeat(ranges.length));
    let first = -1;
    let last = -1;
    for (const [i, range] of ranges.entries()) {
      if (region.from + range.from >= end || region.from + range.to <= start) continue;
      // Do not style physical line separators; the original toolbar applies
      // styles independently to each selected line, not to the newline.
      if (source.slice(range.from, range.to) === '\n') continue;
      bits[i] = (Number.parseInt(bits[i], 16) ^ mask).toString(16);
      if (first < 0) first = i;
      last = i;
    }
    if (first < 0) continue;
    const joined = bits.join('');
    const format = /[1-9a-f]/.test(joined) ? joined : undefined;
    expected[index] = { text: region.text, format };
    let replacement = serializeInline(region.text, format, !source.includes('\n'), true);
    // A grid trims its raw cells, and a whitespace-only paragraph is ignored.
    // An inert boundary token preserves otherwise ambiguous literal spaces.
    if ((region.gridCell && replacement !== replacement.trimStart()) || !replacement.trim()) replacement = `\\m{0}${replacement}`;
    if (region.gridCell && replacement !== replacement.trimEnd()) replacement += '\\m{0}';
    const nextRanges = characterRanges(replacement);
    if (nextRanges.length !== ranges.length) return null;
    changes.push({
      from: region.from, to: region.to, replacement,
      selectFrom: nextRanges[first].from, selectTo: nextRanges[last].to,
      value: '',
    });
  }
  if (!changes.length) return null;
  const first = changes[0];
  const last = changes[changes.length - 1];
  let replacement = '';
  let cursor = first.from;
  let selectFrom = 0;
  let selectTo = 0;
  for (const change of changes) {
    replacement += value.slice(cursor, change.from);
    if (change === first) selectFrom = first.from + replacement.length + change.selectFrom;
    if (change === last) selectTo = first.from + replacement.length + change.selectTo;
    replacement += change.replacement;
    cursor = change.to;
  }
  const next = value.slice(0, first.from) + replacement + value.slice(last.to);
  const actual: typeof expected = [];
  const after = parseMarkup(next, ({ text, format }) => actual.push({ text, format }));
  // Fail closed on ambiguous structure or explicit block-level format masks.
  // This is a validation pass, not whole-document normalization.
  if (!after.ok || JSON.stringify(expected) !== JSON.stringify(actual) ||
    JSON.stringify(before.blocks.map(({ format, ...block }) => block)) !==
    JSON.stringify(after.blocks.map(({ format, ...block }) => block))) return null;
  let from = first.from;
  let to = last.to;
  // Trim identical edges of the edit, not of the document. Native undo still
  // sees a single insertion and the visible selection retains its offsets.
  let prefix = 0;
  let suffix = 0;
  while (prefix < replacement.length && from + prefix < to && value[from + prefix] === replacement[prefix]) prefix++;
  while (suffix < replacement.length - prefix && to - suffix > from + prefix &&
    value[to - suffix - 1] === replacement[replacement.length - suffix - 1]) suffix++;
  // Do not split a surrogate pair at a replacement boundary.
  const high = value.charCodeAt(from + prefix - 1);
  const low = value.charCodeAt(to - suffix);
  if (prefix && high >= 0xd800 && high <= 0xdbff) prefix--;
  if (suffix && low >= 0xdc00 && low <= 0xdfff) suffix--;
  from += prefix;
  to -= suffix;
  replacement = replacement.slice(prefix, replacement.length - suffix);
  return { from, to, replacement, selectFrom, selectTo, value: next };
}

// Empty typing pairs can also nest when several buttons are clicked before
// the player types. Fold the symmetric pairs around the caret into one XOR
// mask; the existing parser verifies both the unchanged document and the
// style a newly typed character would receive.
function caretPair(value: string, caret: number, style: number): Edit | null {
  const regions: InlineRegion[] = [];
  const before = parseMarkup(value, (region) => regions.push(region));
  if (!before.ok) return null;
  const region = regions.find((item) => item.from <= caret && caret <= item.to);
  const source = region ? value.slice(region.from, region.to) : '';
  const origin = region?.from ?? caret;
  const localCaret = caret - origin;
  const probe = '中';
  const probeAt = (text: string, position: number) => {
    let index = -1;
    let count = 0;
    const parsed = parseInline(text.slice(0, position) + probe + text.slice(position), (from, to) => {
      if (from === position && to === position + probe.length) index = count;
      count++;
    });
    const chars = Array.from(parsed.text);
    if (index < 0 || chars[index] !== probe) return null;
    const bits = parsed.format ?? '0'.repeat(chars.length);
    const mask = Number.parseInt(bits[index], 16);
    chars.splice(index, 1);
    return { text: chars.join(''), format: bits.slice(0, index) + bits.slice(index + 1), index, mask };
  };
  try {
    const previous = probeAt(source, localCaret);
    if (!previous || previous.text !== (region?.text ?? '') ||
      previous.format !== (region?.format ?? '0'.repeat(Array.from(previous.text).length))) return null;
    const tokens = [['***', 3], ['**', 1], ['*', 2], ['++', 4], ['~~', 8]] as const;
    let left = localCaret;
    let right = localCaret;
    let mask = style;
    while (left > 0 && right < source.length) {
      const service = /^\\s\{[0-9a-f]\}/.exec(source.slice(right, right + 5))?.[0];
      const token = service && source.slice(left - service.length, left) === service
        ? [service, Number.parseInt(service[3], 16)] as const
        : tokens.find(([marker]) => source.slice(left - marker.length, left) === marker && source.startsWith(marker, right));
      if (!token || left < token[0].length) break;
      left -= token[0].length;
      right += token[0].length;
      mask ^= token[1];
    }
    const normal = (bits: number) => {
      const stars = bits & 3;
      const parts = [stars === 3 ? '***' : stars === 1 ? '**' : stars === 2 ? '*' : '',
        bits & 4 ? '++' : '', bits & 8 ? '~~' : ''];
      return [parts.join(''), parts.reverse().join('')] as const;
    };
    // First try to collapse the complete empty gap. If adjacent delimiters
    // belonged to surrounding content, retain them and insert a safe pair.
    for (const [from, to, bits] of [[left, right, mask], [localCaret, localCaret, style]]) {
      const explicit = bits ? `\\s{${bits.toString(16)}}` : '';
      for (const [open, close] of [normal(bits), [explicit, explicit] as const]) {
        const replacement = open + close;
        const position = from + open.length;
        const changed = source.slice(0, from) + replacement + source.slice(to);
        try {
          const parsed = parseInline(changed);
          const current = probeAt(changed, position);
          if (!current || current.index !== previous.index || current.text !== previous.text ||
            current.format !== previous.format || current.mask !== (previous.mask ^ style) ||
            parsed.text !== previous.text || (parsed.format ?? '0'.repeat(Array.from(parsed.text).length)) !== previous.format) continue;
          const next = value.slice(0, origin + from) + replacement + value.slice(origin + to);
          const after = parseMarkup(next);
          // A marker-only blank line is a temporary empty typing paragraph.
          const blankPair = !previous.text && (region ? region.from === value.lastIndexOf('\n', region.from - 1) + 1 &&
            (region.to === value.length || value[region.to] === '\n') : !value.slice(value.lastIndexOf('\n', caret - 1) + 1, value.indexOf('\n', caret) < 0 ? value.length : value.indexOf('\n', caret)).trim());
          if (!after.ok || (!blankPair && JSON.stringify(before.blocks) !== JSON.stringify(after.blocks))) continue;
          return { from: origin + from, to: origin + to, replacement, selectFrom: origin + position, selectTo: origin + position, value: next };
        } catch { /* try the unambiguous explicit pair */ }
      }
    }
  } catch { /* the caret was inside markup, not at a text boundary */ }
  return null;
}

export function applyMarkupTool(value: string, start: number, end: number, tool: Tool): Edit | null {
  const selected = value.slice(start, end);
  const firstFence = fenceAt(value, start);
  const lastFence = fenceAt(value, end);
  const sameFence = firstFence && lastFence && firstFence.from === lastFence.from;
  const touchesFence = !!firstFence || !!lastFence || /(?:^|\n):::[a-z]/.test(selected);
  const edit = (from: number, to: number, replacement: string, selectFrom: number, selectTo: number): Edit => ({
    from, to, replacement, selectFrom, selectTo,
    value: value.slice(0, from) + replacement + value.slice(to),
  });
  if (tool in inline) {
    if (touchesFence && (!sameFence || start < firstFence.body || end > firstFence.bodyEnd)) return null;
    const [normal, mask] = inline[tool as keyof typeof inline];
    if (start !== end) return formatSelection(value, start, end, mask);
    const paired = caretPair(value, start, mask);
    if (paired) return paired;
    // An unfinished separate block should not prevent editing a valid chunk.
    if (!parseMarkup(value).ok) {
      const chunk = independentChunk(value, start, end);
      if (chunk.from > 0 || chunk.to < value.length) {
        const local = caretPair(value.slice(chunk.from, chunk.to), start - chunk.from, mask);
        if (local) return { ...local, from: local.from + chunk.from, to: local.to + chunk.from,
          selectFrom: local.selectFrom + chunk.from, selectTo: local.selectTo + chunk.from,
          value: value.slice(0, chunk.from) + local.value + value.slice(chunk.to) };
      }
      // Preserve the ability to type formatting in an unfinished document.
      // Stars can lexically merge, so use a balanced explicit pair here.
      const marker = mask === 4 || mask === 8 ? normal : `\\s{${mask.toString(16)}}`;
      return edit(start, end, marker + marker, start + marker.length, start + marker.length);
    }
    return null;
  }
  const from = value.slice(0, start).lastIndexOf('\n') + 1;
  const last = end > start && value[end - 1] === '\n' ? end - 1 : end;
  const next = value.indexOf('\n', last);
  const to = next < 0 ? value.length : next;
  const current = value.slice(from, to);
  if (['heading', 'subheading', 'paragraph', 'bullet', 'number', 'quote'].includes(tool)) {
    if (touchesFence || /(?:^|\n)\s*\|/.test(current)) return null;
    const prefix = tool === 'heading' ? '# ' : tool === 'subheading' ? '## ' : tool === 'bullet' ? '- ' : tool === 'number' ? '1. ' : tool === 'quote' ? '> ' : '';
    const replacement = current.split('\n').map((line, i) => {
      const body = line.replace(/^(?:#{1,2} |- |\d+\. |> ?)/, '');
      return (tool === 'number' ? `${i + 1}. ` : prefix) + body;
    }).join('\n');
    const caret = start === end ? from + Math.min(replacement.length, Math.max(prefix.length, start - from + replacement.length - current.length)) : from;
    return edit(from, to, replacement, caret, start === end ? caret : from + replacement.length);
  }
  if (tool === 'left' || tool === 'center' || tool === 'right') {
    if (touchesFence && !sameFence) return null;
    // Alignment belongs to whole blocks, not one physical text line. Expand
    // to the current paragraph/fence and retain every existing parameter.
    let blockFrom = sameFence ? firstFence.from : from;
    let blockTo = sameFence ? firstFence.end : to;
    if (!sameFence && !/^(?:#{1,2} |---$)/.test(current)) {
      while (blockFrom > 0) {
        const previousStart = value.lastIndexOf('\n', blockFrom - 2) + 1;
        const previous = value.slice(previousStart, blockFrom - 1);
        if (!previous.trim() || /^(?:#{1,2} |---$|:::)/.test(previous)) break;
        blockFrom = previousStart;
      }
      while (blockTo < value.length) {
        const nextEnd = value.indexOf('\n', blockTo + 1);
        const endLine = nextEnd < 0 ? value.length : nextEnd;
        const nextLine = value.slice(blockTo + 1, endLine);
        if (!nextLine.trim() || /^(?:#{1,2} |---$|:::)/.test(nextLine)) break;
        blockTo = endLine;
      }
    }
    const parsed = parseMarkup(value.slice(blockFrom, blockTo));
    if (!parsed.ok || !parsed.blocks.length || parsed.blocks.some((block) => !canAlign(block.type))) return null;
    const replacement = serializeMarkup(parsed.blocks.map((block) => ({ ...block, align: tool })));
    return edit(blockFrom, blockTo, replacement, blockFrom, blockFrom + replacement.length);
  }
  // Insert standalone elements at a line boundary. Never overwrite selected
  // content when adding a structural block.
  const template = tool === 'hr' ? '---'
    : tool === 'price' ? ':::price\n| Название | Цена |\n:::'
    : tool === 'table' ? '| Столбец 1 | Столбец 2 |\n| --- | --- |\n|  |  |'
    : tool === 'info' ? ':::info {"variant":"info"}\nТекст\n:::'
    : ':::spacer {"spacing":"medium"}\n:::';
  let at = lastFence ? lastFence.end : to;
  if (!lastFence && /^(?:\s*\||- |\d+\. |> ?)/.test(current)) {
    while (at < value.length) {
      const nextEnd = value.indexOf('\n', at + 1);
      const endLine = nextEnd < 0 ? value.length : nextEnd;
      const line = value.slice(at + 1, endLine);
      if (!/^(?:\s*\||- |\d+\. |> ?)/.test(line)) break;
      at = endLine;
    }
  }
  const before = at > 0 ? '\n\n' : '';
  const after = at < value.length ? '\n' : '';
  const replacement = before + template + after;
  return edit(at, at, replacement, at + before.length, at + before.length + template.length);
}
