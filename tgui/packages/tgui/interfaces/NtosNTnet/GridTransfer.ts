import { blockLength, type SiteBlock, textLength } from './BlockData';
import { emptyCell, encodeFormattedGrid, formattedGrid, validFormat } from './RichText';

export const gridFormats = {
  markdown: 'Markdown',
  pipe: 'Текст (|)',
  csv: 'CSV (,)',
  semicolon: 'CSV (;)',
  tsv: 'TSV (табуляция)',
  colon: 'Текст (:)',
} as const;
export type GridFormat = keyof typeof gridFormats;
export type GridKind = 'table' | 'price';
export type ImportMode = 'replace' | 'append';
export type ParsedGrid = { rows: string[][]; hasHeader: boolean };
const separators = { pipe: '|', csv: ',', semicolon: ';', tsv: '\t', colon: ':' };
export const maxImportLength = 64000;

export function availableFormats(kind: GridKind): GridFormat[] {
  return kind === 'price' ? ['markdown', 'pipe', 'csv', 'semicolon', 'tsv', 'colon'] : ['markdown', 'pipe', 'csv', 'semicolon', 'tsv'];
}

type Cell = { text: string; quoted: boolean };

// Delimited records support doubled quotes and backslash-escaped delimiters.
// A physical line break in a quoted cell is parsed, then rejected by the grid
// validator: the existing wire format reserves tabs and line breaks for cells.
function parseSeparated(source: string, separator: string, markdown = false): Cell[][] {
  const rows: Cell[][] = [];
  let row: Cell[] = [];
  let value = '';
  let quoted = false;
  let inQuote = false;
  let closed = false;
  const finishCell = () => {
    row.push({ text: value, quoted });
    value = '';
    quoted = false;
    closed = false;
  };
  const finishRow = () => {
    finishCell();
    if (row.length > 1 || row[0].quoted || row[0].text.trim()) {
      rows.push(row);
    }
    row = [];
  };
  for (let i = 0; i < source.length; i++) {
    const char = source[i];
    const next = source[i + 1];
    if (inQuote) {
      if (char === '"') {
        if (next === '"') {
          value += '"';
          i++;
        } else {
          inQuote = false;
          closed = true;
        }
      } else if (markdown && char === '\\' && (next === separator || next === '\\')) {
        value += next;
        i++;
      } else {
        value += char;
      }
      continue;
    }
    if (char === separator) {
      finishCell();
    } else if (char === '\n') {
      finishRow();
    } else if (closed) {
      if (char !== ' ') {
        throw new Error('После закрывающей кавычки ожидается разделитель или конец строки.');
      }
    } else if (char === '"' && /^ *$/.test(value)) {
      value = '';
      quoted = true;
      inQuote = true;
    } else if (char === '\\' && (next === separator || next === '\\' || next === '"')) {
      value += next;
      i++;
    } else {
      value += char;
    }
  }
  if (inQuote) {
    throw new Error('Не закрыта кавычка в ячейке.');
  }
  finishRow();
  return rows;
}

const trimPadding = (text: string) => text.replace(/^ +| +$/g, '');
const paddedValue = (cell: Cell) => cell.quoted ? cell.text : trimPadding(cell.text);

function markdownLine(line: string): Cell[] {
  let inner = trimPadding(line);
  if (inner.startsWith('|')) {
    inner = inner.slice(1);
  }
  if (inner.endsWith('|')) {
    let escapes = 0;
    for (let i = inner.length - 2; i >= 0 && inner[i] === '\\'; i--) {
      escapes++;
    }
    if (escapes % 2 === 0) {
      inner = inner.slice(0, -1);
    }
  }
  return parseSeparated(inner, '|', true)[0] || [];
}

function markdownRows(source: string): Cell[][] {
  return source.split('\n').filter((line) => line.trim()).map(markdownLine);
}

const isMarkdownRule = (row: Cell[] | undefined) => !!row && row.length >= 2 &&
  row.every((cell) => !cell.quoted && /^:?-{3,}:?$/.test(cell.text.trim()));
const normalize = (source: string) => source.replace(/\r\n?/g, '\n');

export function parseGrid(source: string, format: GridFormat, kind: GridKind): ParsedGrid {
  if (source.length > maxImportLength) {
    throw new Error('Вставленный текст слишком большой (максимум 64000 единиц UTF-16).');
  }
  if (!availableFormats(kind).includes(format)) {
    throw new Error('Этот формат недоступен для выбранного блока.');
  }
  const text = normalize(source);
  if (format === 'markdown') {
    const rows = markdownRows(text);
    if (!isMarkdownRule(rows[1]) || rows[0].length !== rows[1].length) {
      throw new Error('Markdown: нужна строка заголовков и строка разделителей (---).');
    }
    return { rows: [rows[0], ...rows.slice(2)].map((row) => row.map(paddedValue)), hasHeader: true };
  }
  const padding = format === 'pipe' || format === 'colon';
  const rows = parseSeparated(text, separators[format]);
  if (format === 'colon') {
    return {
      rows: rows.map((row) => {
        if (row.length < 2) {
          return row.map(paddedValue);
        }
        const name = row.slice(0, -1);
        return [name.length === 1 ? paddedValue(name[0]) : trimPadding(name.map((cell) => cell.text).join(':')), paddedValue(row[row.length - 1])];
      }),
      hasHeader: false,
    };
  }
  return { rows: rows.map((row) => row.map((cell) => padding ? paddedValue(cell) : cell.text)), hasHeader: false };
}

// A real Markdown separator is stronger evidence than individual punctuation.
// Otherwise require a rectangular grid; return all plausible choices rather
// than guessing when e.g. commas and semicolons both fit the input.
export function detectFormats(source: string, kind: GridKind): GridFormat[] {
  if (!source || source.length > maxImportLength) {
    return [];
  }
  try {
    const lines = normalize(source).split('\n').filter((line) => line.trim());
    const header = markdownLine(lines[0] || '');
    const rule = markdownLine(lines[1] || '');
    if (header.length === rule.length && isMarkdownRule(rule)) {
      return ['markdown'];
    }
  } catch {
    // Quoted CSV can contain arbitrary pipes; try other delimiters.
  }
  const candidates: GridFormat[] = [];
  const fallback: GridFormat[] = [];
  for (const format of availableFormats(kind)) {
    if (format === 'markdown') {
      continue;
    }
    try {
      const { rows } = parseGrid(source, format, kind);
      if (!rows.some((row) => row.length >= 2)) {
        continue;
      }
      fallback.push(format);
      const width = rows[0].length;
      if (width >= 2 && width <= (kind === 'price' ? 2 : 4) && rows.every((row) => row.length === width)) {
        candidates.push(format);
      }
    } catch {
      // A malformed candidate is not suitable for automatic selection.
    }
  }
  return candidates.length ? candidates : fallback;
}

function validateRows(rows: string[][], kind: GridKind) {
  if (!rows.length) {
    throw new Error('Нет строк для импорта.');
  }
  const width = rows[0].length;
  if (width < 2 || width > (kind === 'price' ? 2 : 4)) {
    throw new Error(kind === 'price' ? 'Прайс-лист должен содержать 2 столбца.' : 'Таблица должна содержать от 2 до 4 столбцов.');
  }
  for (const [r, row] of rows.entries()) {
    if (row.length !== width) {
      throw new Error(`Строка ${r + 1}: ожидалось ${width} столбцов, получено ${row.length}.`);
    }
    for (const [c, cell] of row.entries()) {
      if (/[\t\r\n]/.test(cell)) {
        throw new Error(`Строка ${r + 1}, столбец ${c + 1}: табуляция и переносы внутри ячейки не поддерживаются.`);
      }
      if (Array.from(cell).some((char) => { const code = char.charCodeAt(0); return code < 32 || code === 127; })) {
        throw new Error(`Строка ${r + 1}, столбец ${c + 1}: недопустимый управляющий символ.`);
      }
      const limit = kind === 'price' && c === 1 ? 40 : 100;
      if (textLength(cell) > limit) {
        throw new Error(`Строка ${r + 1}, столбец ${c + 1}: максимум ${limit} символов.`);
      }
    }
  }
}

export type ImportPlan = { changes: Partial<Omit<SiteBlock, 'type'>>; rows: string[][]; added: number };

// Pure transaction: build and validate the entire result before exposing any
// changes. Existing formatted cells are copied, not re-encoded as plain text.
export function planGridImport(block: SiteBlock, parsed: ParsedGrid, firstHeader: boolean, mode: ImportMode, otherPageLength: number): ImportPlan {
  if (block.type !== 'table' && block.type !== 'price') {
    throw new Error('Импорт доступен только для таблиц и прайс-листов.');
  }
  const kind = block.type;
  validateRows(parsed.rows, kind);
  const width = parsed.rows[0].length;
  const data = firstHeader ? parsed.rows.slice(1) : parsed.rows;
  const incoming = data.map((row) => row.map(emptyCell));
  if (mode === 'append' && !incoming.length) {
    throw new Error('Нет строк данных для добавления.');
  }
  let header = block.header;
  let rows = incoming;
  if (mode === 'append') {
    if (!validFormat(block.text, block.format)) {
      throw new Error('Сначала исправьте несогласованное форматирование существующих ячеек.');
    }
    const existing = kind === 'price' && !block.text ? [] : formattedGrid(block);
    if (existing.length && existing[0].length !== width) {
      throw new Error(`Число столбцов должно совпадать с существующим (${existing[0].length}).`);
    }
    rows = [...existing, ...incoming];
  } else if (kind === 'table') {
    header = firstHeader ? 'show' : 'hide';
    const titles = firstHeader ? parsed.rows[0] : Array.from({ length: width }, (_, index) => `Столбец ${index + 1}`);
    rows = [titles.map(emptyCell), ...incoming];
  }
  const count = rows.length - (kind === 'table' ? 1 : 0);
  if (count > 20) {
    throw new Error(`Максимум 20 ${kind === 'table' ? 'строк данных' : 'позиций'}; после импорта будет ${count}.`);
  }
  const resultRows = rows.map((row) => row.map((cell) => cell.text));
  if (resultRows.length) {
    validateRows(resultRows, kind);
  }
  const encoded = encodeFormattedGrid(rows);
  const changes = { ...encoded, ...(kind === 'table' ? { header } : {}) };
  const length = blockLength({ ...block, ...changes });
  if (length > 1500) {
    throw new Error(`Лимит блока: 1500 символов; после импорта будет ${length}.`);
  }
  if (otherPageLength + length > 12000) {
    throw new Error(`Лимит страницы: 12000 символов; после импорта будет ${otherPageLength + length}.`);
  }
  if (!validFormat(encoded.text, encoded.format)) {
    throw new Error('Форматирование ячеек не соответствует тексту.');
  }
  return { changes, rows: resultRows, added: incoming.length };
}

function escapeCell(text: string, separator: string) {
  // Standard CSV-style quoting preserves literal backslashes in quoted cells.
  return text.includes(separator) || /["\\\r\n]|^\s|\s$/.test(text)
    ? `"${text.replace(/"/g, '""')}"`
    : text;
}

function escapeMarkdownCell(text: string) {
  const escaped = text.replace(/\\/g, '\\\\').replace(/\|/g, '\\|');
  // Markdown normally trims cell padding. Explicit quotes preserve significant
  // leading/trailing whitespace when re-importing the exported text.
  return /^\s|\s$/.test(text)
    ? `"${escaped.replace(/"/g, '""')}"`
    : escaped.startsWith('"') ? `\\${escaped}` : escaped;
}

export function exportGrid(block: SiteBlock, format: GridFormat): string {
  if (block.type !== 'table' && block.type !== 'price') {
    throw new Error('Экспорт доступен только для таблиц и прайс-листов.');
  }
  if (!availableFormats(block.type).includes(format)) {
    throw new Error('Этот формат недоступен для выбранного блока.');
  }
  const rows = block.type === 'price' && !block.text ? [] : formattedGrid(block).map((row) => row.map((cell) => cell.text));
  if (format === 'markdown') {
    const grid = block.type === 'price' ? [['Позиция', 'Цена'], ...rows] : rows;
    const line = (row: string[]) => `| ${row.map(escapeMarkdownCell).join(' | ')} |`;
    return [line(grid[0]), line(grid[0].map(() => '---')), ...grid.slice(1).map(line)].join('\n');
  }
  const separator = separators[format];
  const joiner = format === 'pipe' ? ' | ' : format === 'colon' ? ': ' : separator;
  return rows.map((row) => row.map((cell) => escapeCell(cell, separator)).join(joiner)).join('\n');
}
