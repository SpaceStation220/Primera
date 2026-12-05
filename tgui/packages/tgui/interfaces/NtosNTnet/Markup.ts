import { blockLabels, blockLength, canAlign, textLength, type SiteBlock, validTable } from './BlockData';
import { styledRuns, validFormat } from './RichText';
import { jsonSyntaxEdits, parameterRepair } from './MarkupRepairs';

// Even the worst-case 12,000 code points with a style transition at every
// character, escaping and block metadata fit within this UTF-16 budget.
export const MARKUP_LIMIT = 256_000;
type Inline = { text: string; format?: string };
export type InlineRegion = Inline & { from: number; to: number; gridCell?: boolean };
type ReadInline = (source: string, from: number, gridCell?: boolean) => Inline;
export type SourceRange = { from: number; to: number };
export type DiagnosticEdit = SourceRange & { replacement: string; label: string };
export type DiagnosticCode = 'invalid-block' | 'unknown-block' | 'invalid-text' | 'limit' |
  'invalid-mask' | 'unclosed-format' | 'grid-content' | 'grid-structure' | 'invalid-json' |
  'invalid-parameter' | 'invalid-opener' | 'invalid-closer' | 'unclosed-block' | 'unknown';
export type MarkupDiagnostic = SourceRange & {
  code: DiagnosticCode;
  scope: SourceRange;
  edits: DiagnosticEdit[];
  parameter?: string;
  detail?: string;
};
export type MarkupFailure = { ok: false; error: string; line: number; diagnostic: MarkupDiagnostic };
export type MarkupResult = { ok: true; blocks: SiteBlock[] } | MarkupFailure;
const markers = [['***', 3], ['**', 1], ['*', 2], ['++', 4], ['~~', 8]] as const;
// Body text permits tab and LF; titles and authors reject all C0 controls and DEL.
function hasControlCharacters(value: string, allowLayout = false): boolean {
  for (let i = 0; i < value.length; i++) {
    const code = value.charCodeAt(i);
    if (allowLayout && (code === 0x09 || code === 0x0a)) continue;
    if (code <= 0x1f || code === 0x7f) return true;
  }
  return false;
}
const own = (o: object, key: string) => Object.hasOwn(o, key);

class MarkupIssue extends Error {
  constructor(message: string, readonly code: DiagnosticCode, readonly range?: SourceRange,
    readonly edits: DiagnosticEdit[] = [], readonly parameter?: string, readonly detail?: string) {
    super(message);
  }
}
function fail(message: string, code: DiagnosticCode = 'invalid-block', range?: SourceRange,
  edits: DiagnosticEdit[] = [], parameter?: string, detail?: string): never {
  throw new MarkupIssue(message, code, range, edits, parameter, detail);
}

// This is an inert text grammar, not a Markdown/HTML renderer. Explicit style
// transitions handle overlapping masks and adjacent differently styled spans.
export function parseInline(source: string, onCharacter?: (from: number, to: number) => void, suggest = true): Inline {
  let mask = 0;
  let overlay = 0;
  let openAt = 0;
  let text = '';
  let format = '';
  const add = (char: string, from: number, to: number) => {
    onCharacter?.(from, to);
    text += char;
    format += (mask ^ overlay).toString(16).repeat(textLength(char));
  };
  for (let i = 0; i < source.length;) {
    if (source[i] === '\\') {
      const token = source.slice(i, i + 5);
      if (/^\\[ms]\{[0-9a-f]\}$/.test(token)) {
        const bits = Number.parseInt(token[3], 16);
        if (!mask && !overlay) openAt = i;
        if (token[1] === 'm') mask = bits;
        else overlay ^= bits;
        i += 5;
        continue;
      }
      if (source.startsWith('\\m{', i) || source.startsWith('\\s{', i)) {
        fail('Некорректная маска форматирования', 'invalid-mask', { from: i, to: Math.min(source.length, i + 5) });
      }
      const next = source[i + 1];
      if (next === 'n' || next === 't') {
        add(next === 'n' ? '\n' : '\t', i, i + 2);
        i += 2;
      } else if (next && /[\\*+~|#>\-.:{}"_]/.test(next)) {
        add(next, i, i + 2);
        i += 2;
      } else {
        // Ordinary paths/backslashes remain ordinary text.
        add('\\', i, i + 1);
        i++;
      }
      continue;
    }
    const marker = markers.find(([value]) => source.startsWith(value, i));
    if (marker) {
      if (!mask && !overlay) openAt = i;
      mask ^= marker[1];
      i += marker[0].length;
      continue;
    }
    const char = String.fromCodePoint(source.codePointAt(i)!);
    add(char, i, i + char.length);
    i += char.length;
  }
  if (mask || overlay) {
    // Close the actual independent mask states, not a guessed Markdown pair.
    const ordinary = markers.find(([, bits]) => bits === mask)?.[0];
    const suffix = (mask ? ordinary ?? '\\m{0}' : '') + (overlay ? `\\s{${overlay.toString(16)}}` : '');
    const edits: DiagnosticEdit[] = [];
    if (suggest) {
      const explicit = (mask ? '\\m{0}' : '') + (overlay ? `\\s{${overlay.toString(16)}}` : '');
      const expected = { text, ...(/[1-9a-f]/.test(format) ? { format } : {}) };
      for (const replacement of new Set([suffix, explicit])) {
        try {
          if (sameInline(parseInline(source + replacement, undefined, false), expected)) {
            edits.push({ from: source.length, to: source.length, replacement, label: replacement === suffix ? 'Закрыть форматирование' : 'Закрыть служебной маской' });
            // Prefer a readable verified repair; an equivalent mask is not
            // a separate user choice.
            break;
          }
        } catch { /* concatenation may change token boundaries */ }
      }
    }
    fail('Незакрытое форматирование', 'unclosed-format', { from: openAt, to: source.length }, edits, undefined,
      edits.length ? `Остались открытые стили. Проверенный завершающий маркер: ${edits[0].replacement}` : 'Остались открытые стили, но безопасный завершающий маркер не определён.');
  }
  return { text, ...(/[1-9a-f]/.test(format) ? { format } : {}) };
}

function sameInline(a: Inline, b: Inline) {
  return a.text === b.text && a.format === b.format;
}

function escapeInline(text: string, singleLine = false) {
  const escaped = text.replace(/[\\*+~|]/g, '\\$&')
    .replace(/(^|\n)(?=(?:#{1,2} |[-+] |>|:::|---))/g, '$1\\')
    .replace(/(^|\n)(\d+)\. /g, '$1$2\\. ');
  return singleLine ? escaped.replace(/\n/g, '\\n').replace(/\t/g, '\\t') : escaped;
}

export function serializeInline(text: string, format?: string, singleLine = false, preferMarkers = false): string {
  const runs = styledRuns(text, format);
  const expected = { text, format: format && /[1-9a-f]/.test(format) ? format : undefined };
  if (preferMarkers) {
    // Use ordinary XOR delimiters for style transitions, even for combined
    // masks. Verify the result: adjacent delimiters can be ambiguous.
    let previous = 0;
    let candidate = '';
    const transition = (bits: number) => {
      const stars = bits & 3;
      return (stars === 3 ? '***' : stars === 1 ? '**' : stars === 2 ? '*' : '') +
        (bits & 4 ? '++' : '') + (bits & 8 ? '~~' : '');
    };
    for (const run of runs) {
      candidate += transition(previous ^ run.mask) + escapeInline(run.text, singleLine);
      previous = run.mask;
    }
    candidate += transition(previous);
    try {
      if (sameInline(parseInline(candidate), expected)) return candidate;
    } catch { /* use the existing serializer for ambiguous transitions */ }
  }
  const readable = runs.map((run) => {
    const content = escapeInline(run.text, singleLine);
    if (!run.mask) return content;
    const marker = markers.find(([, mask]) => mask === run.mask)?.[0];
    return marker ? `${marker}${content}${marker}` : `\\m{${run.mask.toString(16)}}${content}\\m{0}`;
  }).join('');
  try {
    if (sameInline(parseInline(readable), expected)) return readable;
  } catch { /* use unambiguous transitions instead */ }
  let mask = 0;
  let output = '';
  for (const run of runs) {
    if (run.mask !== mask) {
      mask = run.mask;
      output += `\\m{${mask.toString(16)}}`;
    }
    output += escapeInline(run.text, singleLine);
  }
  return output + (mask ? '\\m{0}' : '');
}

function joinInline(parts: Inline[], separator: string): Inline {
  const text = parts.map((p) => p.text).join(separator);
  const format = parts.map((p) => p.format ?? '0'.repeat(textLength(p.text))).join('0'.repeat(textLength(separator)));
  return { text, ...(/[1-9a-f]/.test(format) ? { format } : {}) };
}

function splitPipe(line: string, onCell?: (source: string, offset: number) => void): string[] {
  // Escaped pipes are content; an even number of preceding slashes means a delimiter.
  const cells: { text: string; offset: number }[] = [];
  let start = 0;
  for (let i = 0; i < line.length; i++) {
    if (line[i] === '\\' && i + 1 < line.length) {
      i++;
    } else if (line[i] === '|') {
      cells.push({ text: line.slice(start, i), offset: start });
      start = i + 1;
    }
  }
  cells.push({ text: line.slice(start), offset: start });
  if (cells.length > 1 && cells[0].text.trim() === '' && line.trimStart().startsWith('|')) cells.shift();
  if (cells.length > 1 && cells[cells.length - 1].text.trim() === '' && line.trimEnd().endsWith('|')) cells.pop();
  return cells.map(({ text, offset }) => {
    const trimmed = text.trim();
    onCell?.(trimmed, offset + text.length - text.trimStart().length);
    return trimmed;
  });
}

function grid(lines: string[], read: ReadInline, offsets: number[], kind: 'table' | 'price' = 'table'): Inline {
  const maxRows = kind === 'price' ? 20 : 21;
  const message = kind === 'price' ? 'Некорректный прайс-лист: до 20 строк, название до 100 и цена до 40 символов'
    : 'Некорректная таблица: 2–4 столбца, до 20 строк данных, до 100 символов в ячейке';
  if (lines.length > maxRows) fail(message, 'limit', { from: offsets[maxRows], to: offsets[maxRows] + lines[maxRows].length }, [], undefined, `Строк: ${lines.length}; допустимо не более ${maxRows}${kind === 'table' ? ' вместе с заголовком' : ''}.`);
  return joinInline(lines.map((line, index) => {
    const cells: Inline[] = [];
    splitPipe(line, (source, offset) => {
      const from = offsets[index] + offset;
      const cell = read(source, from, true);
      if (/[\t\n]/.test(cell.text)) fail('Ячейка не может содержать перенос строки или табуляцию', 'grid-content', { from, to: from + source.length });
      const max = kind === 'price' && cells.length === 1 ? 40 : 100;
      if (textLength(cell.text) > max) fail(message, 'limit', { from, to: from + source.length }, [], undefined, `В ячейке ${textLength(cell.text)} символов; допустимо не более ${max}.`);
      cells.push(cell);
    });
    return joinInline(cells, '\t');
  }), '\n');
}
const tableSeparator = (line: string) => {
  const cells = splitPipe(line);
  return cells.length >= 2 && cells.every((cell) => /^:?-{3,}:?$/.test(cell));
};

// Mirrors the existing server's allowed scalar fields and limits. Server
// validation remains authoritative; this rejects before local state is changed.
export function validateMarkupBlock(block: SiteBlock) {
  if (!block || typeof block !== 'object' || Array.isArray(block) || !own(blockLabels, block.type) || typeof block.text !== 'string') fail('Неизвестный тип блока', 'unknown-block');
  if (hasControlCharacters(block.text, true) || blockLength(block) > 1500) fail('Недопустимый текст или превышен лимит 1500 символов блока', hasControlCharacters(block.text, true) ? 'invalid-text' : 'limit');
  for (const [key, value] of Object.entries(block)) {
    if (key === 'type' || key === 'text') continue;
    if (typeof value !== 'string') fail(`Некорректный параметр: ${key}`, 'invalid-parameter', undefined, [], key);
    const valid = key === 'align' ? canAlign(block.type) && ['left', 'center', 'right'].includes(value)
      : key === 'listStyle' ? block.type === 'list' && ['bullet', 'number'].includes(value)
      : key === 'header' ? block.type === 'table' && ['show', 'hide'].includes(value)
      : key === 'variant' ? block.type === 'info' && ['info', 'success', 'warning', 'important'].includes(value)
      : key === 'spacing' ? block.type === 'spacer' && ['small', 'medium', 'large'].includes(value)
      : key === 'author' || key === 'infoTitle' ? block.type === (key === 'author' ? 'quote' : 'info') && textLength(value) <= 100 && !hasControlCharacters(value)
      : key === 'format' ? block.type !== 'hr' && block.type !== 'spacer' && validFormat(block.text, value)
      : false;
    if (!valid) fail(`Некорректный параметр: ${key}`, 'invalid-parameter', undefined, [], key);
  }
  if ((block.type === 'hr' || block.type === 'spacer') && block.text) fail('Этот блок не содержит текста');
  if (block.type === 'table' && !validTable(block.text)) fail('Некорректная таблица: 2–4 столбца, до 20 строк данных, до 100 символов в ячейке', 'grid-content');
  if (block.type === 'price' && block.text) {
    const rows = block.text.split('\n');
    if (rows.length > 20 || rows.some((row) => {
      const cells = row.split('\t');
      return cells.length !== 2 || textLength(cells[0]) > 100 || textLength(cells[1]) > 40;
    })) fail('Некорректный прайс-лист: до 20 строк, название до 100 и цена до 40 символов', 'grid-content');
  }
}

function normalize(block: SiteBlock): SiteBlock {
  // Stable property order and no undefined keys, just like serializeBlocks.
  const result: SiteBlock = { type: block.type, text: block.text };
  for (const key of ['align', 'listStyle', 'header', 'variant', 'author', 'spacing', 'infoTitle', 'format'] as const) {
    if (block[key] !== undefined) Object.assign(result, { [key]: block[key] });
  }
  return result;
}
export const equalMarkupBlocks = (a: SiteBlock[], b: SiteBlock[]) => JSON.stringify(a.map(normalize)) === JSON.stringify(b.map(normalize));

const listLine = (line: string) => /^(- |\d+\. )/.exec(line);
const quoteLine = (line: string) => /^> ?/.exec(line);
const headingLine = (line: string) => /^(#{1,2}) /.exec(line);

function parseSpecial(name: string, argument: string, lines: string[], read: ReadInline, offsets: number[], bodyFrom: number): SiteBlock {
  if (!own(blockLabels, name)) fail(`Неизвестный блок: ${name}`, 'unknown-block');
  let attrs: Record<string, unknown> = {};
  if (argument) {
    try { attrs = JSON.parse(argument); } catch { fail('Параметры блока должны быть объектом JSON', 'invalid-json'); }
    if (!attrs || typeof attrs !== 'object' || Array.isArray(attrs) || own(attrs, 'type') || own(attrs, 'text')) fail('Некорректные параметры блока', 'invalid-parameter');
  }
  const type = name as SiteBlock['type'];
  // Special blocks use normal inline text (including blank lines). Grids use
  // pipe rows, or an explicit escaped-text representation when needed.
  const encoded = attrs.encoding === 'text';
  if (own(attrs, 'encoding') && !encoded) fail('Неизвестное кодирование блока', 'invalid-parameter', undefined, [], 'encoding');
  delete attrs.encoding;
  const body = (type === 'price' || type === 'table') && !encoded && lines.join('\n') !== '' ? grid(lines, read, offsets, type) : read(lines.join('\n'), bodyFrom);
  // The legacy model allows an empty price list, including a single row
  // that decodes to an empty string. Preserve that accepted representation.
  if (!encoded && (type === 'table' || (type === 'price' && body.text))) checkGridStructure(type, lines, offsets);
  if (own(attrs, 'format') && body.format !== undefined) fail('Нельзя одновременно задавать маску и форматирование текста', 'invalid-parameter', undefined, [], 'format');
  const block = { type, ...body, ...attrs } as SiteBlock;
  validateMarkupBlock(block);
  return normalize(block);
}

// A missing last cell is offered only for a visibly delimited row. No
// contents are removed, and the proposed change is validated again later.
function missingCell(row: string, width: number, from: number): DiagnosticEdit[] {
  if (width < 2 || width > 4 || splitPipe(row).length !== width - 1 || !row.trimStart().startsWith('|') || !row.trimEnd().endsWith('|')) return [];
  const end = row.trimEnd().length;
  return [{ from: from + end, to: from + end, replacement: ' |', label: 'Добавить пустую ячейку справа' }];
}

function checkGridStructure(name: string, rows: string[], offsets: number[]) {
  if (rows.join('\n') === '') return;
  const width = name === 'price' ? 2 : splitPipe(rows[0]).length;
  const message = name === 'price' ? 'Некорректный прайс-лист: до 20 строк, название до 100 и цена до 40 символов'
    : 'Некорректная таблица: 2–4 столбца, до 20 строк данных, до 100 символов в ячейке';
  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    if (width < 2 || width > 4 || splitPipe(row).length !== width) {
      fail(message, 'grid-structure', { from: offsets[i], to: offsets[i] + row.length }, missingCell(row, width, offsets[i]), undefined,
        width < 2 || width > 4 ? `В заголовке ${width} столбцов; допустимо от 2 до 4.` : `В строке ${splitPipe(row).length} ячеек; требуется ${width}.`);
    }
  }
}

function isGridBody(name: string, argument: string): boolean {
  if (name !== 'price' && name !== 'table') return false;
  try { return !argument || JSON.parse(argument)?.encoding !== 'text'; } catch { return false; }
}

export function parseMarkup(input: string, onRegion?: (region: InlineRegion) => void): MarkupResult {
  if (input.length > MARKUP_LIMIT) return { ok: false, line: 1, error: 'Слишком большой исходный текст', diagnostic: { code: 'limit', from: 0, to: input.length, scope: { from: 0, to: input.length }, edits: [] } };
  let line = 1;
  let scope: SourceRange = { from: 0, to: input.length };
  let focus: SourceRange | undefined;
  // Parser internals use LF; diagnostics refer to the original UTF-16 input.
  const crlf: number[] = [];
  let removed = 0;
  for (const match of input.matchAll(/\r\n/g)) crlf.push(match.index! - removed++);
  const rawOffset = (position: number) => {
    let low = 0;
    let high = crlf.length;
    while (low < high) {
      const middle = Math.floor((low + high) / 2);
      if (crlf[middle] < position) low = middle + 1;
      else high = middle;
    }
    return Math.min(input.length, position + low);
  };
  const rawRange = (range: SourceRange) => ({ from: rawOffset(range.from), to: rawOffset(range.to) });
  const lines = input.replace(/\r\n?/g, '\n').split('\n');
  const offsets: number[] = [];
  let offset = 0;
  for (const source of lines) {
    offsets.push(offset);
    offset += source.length + 1;
  }
  const endOf = (i: number) => offsets[i] + lines[i].length;
  const lineOf = (position: number) => {
    let low = 0;
    let high = offsets.length;
    while (low < high) {
      const middle = Math.floor((low + high) / 2);
      if (offsets[middle] <= position) low = middle + 1;
      else high = middle;
    }
    return Math.max(1, low);
  };
  try {
    const read: ReadInline = (source, from, gridCell) => {
      try {
        const result = parseInline(source);
        onRegion?.({ ...result, from, to: from + source.length, gridCell });
        return result;
      } catch (error) {
        line = lineOf(from);
        if (error instanceof MarkupIssue) {
          const range = error.range ?? { from: 0, to: source.length };
          throw new MarkupIssue(error.message, error.code,
            { from: from + range.from, to: from + range.to },
            error.edits.map((edit) => ({ ...edit, from: from + edit.from, to: from + edit.to })), error.parameter, error.detail);
        }
        throw error;
      }
    };
    const blocks: SiteBlock[] = [];
    let total = 0;
    const add = (block: SiteBlock) => {
      validateMarkupBlock(block);
      total += blockLength(block);
      if (blocks.length >= 40) fail('Превышен лимит 40 блоков', 'limit');
      if (total > 12000) fail('Превышен лимит 12000 символов страницы', 'limit');
      blocks.push(normalize(block));
    };
    const isTable = (i: number) => i + 1 < lines.length && splitPipe(lines[i]).length >= 2 && tableSeparator(lines[i + 1]);
    const structural = (i: number) => /^:::/.test(lines[i]) || headingLine(lines[i]) || listLine(lines[i]) || quoteLine(lines[i]) || lines[i] === '---' || isTable(i);
    for (let i = 0; i < lines.length;) {
      line = i + 1;
      const current = lines[i];
      scope = { from: offsets[i], to: endOf(i) };
      focus = undefined;
      if (!current.trim()) { i++; continue; }
      if (current.startsWith(':::')) {
        const opener = /^:::([a-z][a-z0-9]*)(?: (.+))?$/.exec(current);
        if (!opener) fail('Некорректное начало специального блока', 'invalid-opener', scope);
        const end = lines.indexOf(':::', i + 1);
        const argument = opener[2] || '';
        // A colon-only row cannot be valid in a pipe grid. Do not treat
        // colons in normal prose or escaped/encoded grid text as fences.
        if (isGridBody(opener[1], argument)) {
          const stop = end < 0 ? lines.length : end;
          for (let row = i + 1; row < stop; row++) {
            if (!/^:{2,}$/.test(lines[row])) continue;
            const range = { from: offsets[row], to: endOf(row) };
            scope = { from: offsets[i], to: range.to };
            let next = row + 1;
            while (next < lines.length && !lines[next].trim()) next++;
            const separated = end < 0 && next > row + 1 && next < lines.length &&
              !lines[next].trimStart().startsWith('|') && splitPipe(lines[next]).length < 2;
            const boundary = next === lines.length || /^:::[a-z]/.test(lines[next]) || separated;
            const edits: DiagnosticEdit[] = [];
            if (boundary && lines[row].length === 2) edits.push({ from: range.to, to: range.to, replacement: ':', label: 'Добавить недостающее двоеточие' });
            if (boundary && lines[row].length === 4) edits.push({ from: range.to - 1, to: range.to, replacement: '', label: 'Удалить лишнее двоеточие' });
            fail('Вероятно, неверный закрывающий маркер: требуется :::', 'invalid-closer', range, edits, undefined, `Найдено ${lines[row].length} двоеточий вместо 3.`);
          }
        }
        if (end < 0) {
          scope = { from: offsets[i], to: endOf(lines.length - 1) };
          const at = scope.to;
          const ambiguous = lines.slice(i + 1).some((next) => /^:::[a-z]/.test(next));
          const append: DiagnosticEdit = { from: at, to: at, replacement: lines[lines.length - 1] === '' ? ':::' : '\n:::', label: 'Добавить закрывающую строку :::' };
          let last = lines.length - 1;
          while (last > i && !lines[last].trim()) last--;
          if (!ambiguous && last > i && !isGridBody(opener[1], argument) && (lines[last] === '::' || lines[last] === '::::')) {
            // In a text block, literal colons are allowed. Offer both meanings
            // only when the exact closer is absent and this is the last line.
            const range = { from: offsets[last], to: endOf(last) };
            const markerEdit = lines[last].length === 2
              ? { from: range.to, to: range.to, replacement: ':', label: 'Считать строку закрывающим маркером: добавить двоеточие' }
              : { from: range.to - 1, to: range.to, replacement: '', label: 'Считать строку закрывающим маркером: удалить двоеточие' };
            fail('Вероятно, неверный закрывающий маркер: требуется :::', 'invalid-closer', range,
              [markerEdit, { ...append, label: 'Сохранить двоеточия как текст и закрыть блок отдельно' }], undefined,
              'Точный закрывающий маркер отсутствует. Последняя непустая строка может быть опечаткой либо обычным текстом.');
          }
          fail('Специальный блок не закрыт строкой :::', 'unclosed-block', { from: offsets[i], to: endOf(i) }, ambiguous ? [] : [append]);
        }
        scope = { from: offsets[i], to: endOf(end) };
        focus = { from: offsets[i] + (argument ? current.length - argument.length : 0), to: endOf(i) };
        try {
          add(parseSpecial(opener[1], argument, lines.slice(i + 1, end), read, offsets.slice(i + 1, end), offsets[i + 1]));
        } catch (error) {
          if (error instanceof MarkupIssue && error.code === 'invalid-json') {
            const edits = jsonSyntaxEdits(argument, focus.from);
            throw new MarkupIssue(error.message, error.code, edits.length === 1 ? edits[0] : focus, edits, undefined, edits.length === 1 ? edits[0].label : undefined);
          }
          if (error instanceof MarkupIssue && error.code === 'invalid-parameter' && error.parameter && own(blockLabels, opener[1]) && argument) {
            const repair = parameterRepair(opener[1] as SiteBlock['type'], argument, focus.from, error.parameter);
            throw new MarkupIssue(error.message, error.code, repair.range ?? focus, repair.edits, error.parameter, `Проверьте параметр ${error.parameter}.`);
          }
          throw error;
        }
        i = end + 1;
        continue;
      }
      const heading = headingLine(current);
      const list = listLine(current);
      const quote = quoteLine(current);
      if (heading) {
        add({ type: heading[1] === '#' ? 'h1' : 'h2', ...read(current.slice(heading[0].length), offsets[i] + heading[0].length) });
        i++;
      } else if (current === '---') {
        add({ type: 'hr', text: '' });
        i++;
      } else if (list) {
        const numbered = list[1] !== '- ';
        const items: Inline[] = [];
        let last = i;
        while (last + 1 < lines.length && listLine(lines[last + 1]) && (listLine(lines[last + 1])![1] !== '- ') === numbered) last++;
        scope.to = endOf(last);
        while (i < lines.length) {
          const match = listLine(lines[i]);
          if (!match || (match[1] !== '- ') !== numbered) break;
          items.push(read(lines[i].slice(match[0].length), offsets[i] + match[0].length));
          i++;
        }
        add({ type: 'list', ...joinInline(items, '\n'), ...(numbered ? { listStyle: 'number' } : {}) });
      } else if (quote) {
        const items: Inline[] = [];
        let last = i;
        while (last + 1 < lines.length && quoteLine(lines[last + 1])) last++;
        scope.to = endOf(last);
        while (i < lines.length && quoteLine(lines[i])) {
          const prefix = quoteLine(lines[i])![0].length;
          items.push(read(lines[i].slice(prefix), offsets[i] + prefix));
          i++;
        }
        add({ type: 'quote', ...joinInline(items, '\n') });
      } else if (isTable(i)) {
        const header = lines[i];
        const width = splitPipe(header).length;
        let last = i + 1;
        while (last + 1 < lines.length && lines[last + 1].trim() && (lines[last + 1].trimStart().startsWith('|') || splitPipe(lines[last + 1]).length >= 2) && !lines[last + 1].startsWith(':::')) last++;
        scope.to = endOf(last);
        if (splitPipe(lines[i + 1]).length !== width) {
          const edits = missingCell(lines[i + 1], width, offsets[i + 1]).map((edit) => ({ ...edit, replacement: ' --- |', label: 'Добавить недостающий столбец разделителя' }));
          fail('Число столбцов в разделителе таблицы не совпадает', 'grid-structure', { from: offsets[i + 1], to: endOf(i + 1) }, edits, undefined, `В разделителе ${splitPipe(lines[i + 1]).length} ячеек; требуется ${width}.`);
        }
        const rows = [header];
        const rowOffsets = [offsets[i]];
        i += 2;
        while (i < lines.length && lines[i].trim() && (lines[i].trimStart().startsWith('|') || splitPipe(lines[i]).length >= 2) && !lines[i].startsWith(':::')) {
          if (splitPipe(lines[i]).length !== width) {
            line = i + 1;
            fail('Число столбцов в строке таблицы не совпадает', 'grid-structure', { from: offsets[i], to: endOf(i) }, missingCell(lines[i], width, offsets[i]), undefined, `В строке ${splitPipe(lines[i]).length} ячеек; требуется ${width}.`);
          }
          rowOffsets.push(offsets[i]);
          rows.push(lines[i++]);
        }
        scope.to = endOf(i - 1);
        add({ type: 'table', ...grid(rows, read, rowOffsets) });
      } else {
        const start = i++;
        while (i < lines.length && lines[i].trim() && !structural(i)) i++;
        scope.to = endOf(i - 1);
        add({ type: 'p', ...read(lines.slice(start, i).join('\n'), offsets[start]) });
      }
    }
    return { ok: true, blocks };
  } catch (error) {
    const issue = error instanceof MarkupIssue ? error : undefined;
    const range = issue?.range ?? (issue?.code === 'invalid-json' || issue?.code === 'invalid-parameter' ? focus : undefined) ?? scope;
    const diagnostic: MarkupDiagnostic = {
      code: issue?.code ?? 'unknown', ...rawRange(range), scope: rawRange(scope),
      edits: (issue?.edits ?? []).map((edit) => ({ ...edit, ...rawRange(edit) })),
      ...(issue?.parameter ? { parameter: issue.parameter } : {}),
      ...(issue?.detail ? { detail: issue.detail } : {}),
    };
    return { ok: false, line: issue?.range ? lineOf(issue.range.from) : line, error: error instanceof Error ? error.message : 'Ошибка преобразования', diagnostic };
  }
}

function gridText(block: SiteBlock) {
  let offset = 0;
  return block.text.split('\n').map((row) => `| ${row.split('\t').map((cell) => {
    const length = textLength(cell);
    const value = serializeInline(cell, block.format?.slice(offset, offset + length), true);
    offset += length + 1;
    return value;
  }).join(' | ')} |`).join('\n');
}

function special(block: SiteBlock, encoded = false) {
  const { type, text, format, ...attrs } = normalize(block);
  const options = { ...attrs, ...(encoded ? { encoding: 'text' } : {}), ...(format && !/[1-9a-f]/.test(format) ? { format } : {}) };
  const body = (type === 'table' || type === 'price') && !encoded ? (text ? gridText(block) : '') : serializeInline(text, format, true);
  return `:::${type}${Object.keys(options).length ? ` ${JSON.stringify(options)}` : ''}\n${body}\n:::`;
}

function readable(block: SiteBlock): string {
  const value = serializeInline(block.text, block.format);
  switch (block.type) {
    case 'h1': return `# ${value}`;
    case 'h2': return `## ${value}`;
    case 'p': return value;
    case 'hr': return '---';
    case 'list': return value.split('\n').map((item, i) => `${block.listStyle === 'number' ? `${i + 1}.` : '-'} ${item}`).join('\n');
    case 'quote': return value.split('\n').map((item) => `> ${item}`).join('\n');
    case 'table': {
      const [header, ...rows] = gridText(block).split('\n');
      return [header, `| ${block.text.split('\n')[0].split('\t').map(() => '---').join(' | ')} |`, ...rows].join('\n');
    }
    default: return special(block);
  }
}

export function serializeMarkup(blocks: SiteBlock[]): string {
  return blocks.map((block) => {
    // Try familiar syntax first. A self-check catches every ambiguous shape,
    // including optional defaults, empty blocks, whitespace and separator masks.
    for (const candidate of [readable(block), special(block), special(block, true)]) {
      const parsed = parseMarkup(candidate);
      if (parsed.ok && equalMarkupBlocks(parsed.blocks, [block])) return candidate;
    }
    // An unsaved block can violate existing limits. Preserve it in explicit
    // form so the user can repair it rather than silently losing text.
    return special(block, true);
  }).join('\n\n');
}
