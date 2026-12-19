import { blockLength, canAlign, type Alignment, type SiteBlock } from './BlockData';
import { MARKUP_LIMIT, validateMarkupBlock } from './Markup';
import { encodeFormattedGrid, formatMask } from './RichText';

export const pageFormats = {
  ntnet: 'NTnet Markup',
  markdown: 'Markdown',
  discord: 'Discord Markdown',
  bbcode: 'BBCode',
  html: 'HTML',
  plain: 'Обычный текст',
} as const;
export type PageFormat = keyof typeof pageFormats;
export type ImportMode = 'replace' | 'append';
export type Rich = { text: string; format?: string };
export type Warning = (message: string) => void;
export const SOURCE_LIMIT = MARKUP_LIMIT;
export const EXTERNAL_LIMIT = 128_000;
export const MAX_DEPTH = 32;
export function failTransfer(message: string): never { throw new Error(message); }
export function checkSource(source: string) {
  if (source.length > SOURCE_LIMIT) failTransfer(`Исходный текст превышает ${SOURCE_LIMIT} кодовых единиц UTF-16.`);
  // Reject isolated UTF-16 surrogates, which cannot be represented faithfully on DM.
  for (const char of source) {
    const code = char.codePointAt(0)!;
    if (code >= 0xd800 && code <= 0xdfff) failTransfer('Некорректная последовательность Unicode.');
  }
}
export function validatePage(blocks: SiteBlock[]) {
  if (blocks.length > 40) failTransfer('Превышен лимит: 40 блоков на страницу.');
  let length = 0;
  for (const [index, block] of blocks.entries()) {
    try {
      checkSource(block.text);
      if (block.author !== undefined) checkSource(block.author);
      if (block.infoTitle !== undefined) checkSource(block.infoTitle);
      validateMarkupBlock(block);
      if (Object.keys(block).filter((key) => block[key as keyof SiteBlock] !== undefined).length > 6) failTransfer('Недопустимое количество параметров блока.');
    } catch (error) {
      failTransfer(`Блок ${index + 1}: ${error instanceof Error ? error.message : 'Некорректные данные.'}`);
    }
    length += blockLength(block);
  }
  if (length > 12000) failTransfer('Превышен лимит: 12000 символов на страницу.');
  return length;
}
export function rich(text: string, mask = 0): Rich {
  return mask && text ? { text, format: mask.toString(16).repeat(Array.from(text).length) } : { text };
}
export function joinRich(parts: Rich[], separator = ''): Rich {
  const text = parts.map((part) => part.text).join(separator);
  const format = parts.map((part) => formatMask(part.text, part.format)).join('0'.repeat(Array.from(separator).length));
  return /[1-9a-f]/.test(format) ? { text, format } : { text };
}
export function styleRich(value: Rich, mask: number): Rich {
  if (!mask) return value;
  const format = Array.from(formatMask(value.text, value.format), (bit) => (Number.parseInt(bit, 16) | mask).toString(16)).join('');
  return format ? { text: value.text, format } : value;
}
export function textBlock(type: SiteBlock['type'], value: Rich, align?: Alignment): SiteBlock {
  return { type, ...value, ...(align && canAlign(type) ? { align } : {}) };
}
export function gridBlock(rows: Rich[][], header: boolean): SiteBlock {
  const width = rows[0]?.length || 0;
  if (width < 2 || width > 4 || rows.some((row) => row.length !== width)) failTransfer('Таблица должна иметь 2–4 столбца и одинаковую ширину всех строк.');
  if (rows.some((row) => row.some((cell) => /[\t\r\n]/.test(cell.text)))) failTransfer('Внутренние переносы и табуляция в ячейках таблицы не поддерживаются.');
  const data = header ? rows : [Array.from({ length: width }, () => rich('')), ...rows];
  const encoded = encodeFormattedGrid(data.map((row) => row.map((cell) => ({ ...cell, start: 0 }))));
  return { type: 'table', text: encoded.text, ...(encoded.format ? { format: encoded.format } : {}), ...(header ? {} : { header: 'hide' }) };
}
export function checkExternalSource(source: string) {
  if (source.length > EXTERNAL_LIMIT) failTransfer(`Для внешних форматов действует лимит ${EXTERNAL_LIMIT} кодовых единиц UTF-16.`);
}
export function normalizeLines(source: string) { return source.replace(/\r\n?/g, '\n'); }
export function importPlain(source: string): SiteBlock[] {
  // A whitespace-only line separates paragraphs; other whitespace is literal.
  return normalizeLines(source).split(/\n(?:[ \t]*\n)+/).filter((part) => part !== '').map((text) => ({ type: 'p', text }));
}
export function decodeEntities(text: string, warn: Warning): string {
  const names: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: '\u00a0', copy: '©', reg: '®', mdash: '—', ndash: '–', hellip: '…', laquo: '«', raquo: '»' };
  return text.replace(/&(#(?:x[0-9a-f]+|[0-9]+)|[a-z][a-z0-9]*);/gi, (whole, entity: string) => {
    if (entity.startsWith('#')) {
      const hex = entity[1]?.toLowerCase() === 'x';
      const code = Number.parseInt(entity.slice(hex ? 2 : 1), hex ? 16 : 10);
      if (!Number.isInteger(code) || code <= 0 || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) failTransfer('Некорректная числовая HTML-сущность.');
      return String.fromCodePoint(code);
    }
    if (Object.hasOwn(names, entity)) return names[entity];
    warn('Неизвестная HTML-сущность сохранена буквально.');
    return whole;
  });
}
