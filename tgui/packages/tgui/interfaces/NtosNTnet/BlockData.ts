export const blockLabels = {
  h1: 'Заголовок',
  h2: 'Подзаголовок',
  p: 'Абзац',
  list: 'Список',
  hr: 'Разделитель',
  price: 'Прайс-лист',
  table: 'Таблица',
  info: 'Информационный блок',
  quote: 'Цитата',
  spacer: 'Отступ',
};

export const alignmentLabels = {
  left: 'Слева',
  center: 'По центру',
  right: 'Справа',
};

export const infoLabels = {
  info: 'Информация',
  success: 'Успешное сообщение',
  warning: 'Предупреждение',
  important: 'Важное объявление',
};

export const spacingLabels = {
  small: 'Маленький',
  medium: 'Средний',
  large: 'Большой',
};

export type BlockType = keyof typeof blockLabels;
export type Alignment = keyof typeof alignmentLabels;
export type InfoVariant = keyof typeof infoLabels;
export type Spacing = keyof typeof spacingLabels;

// Keep persisted values scalar so a published snapshot is independent of its draft.
export type SiteBlock = {
  type: BlockType;
  text: string;
  align?: Alignment;
  listStyle?: 'bullet' | 'number';
  header?: 'show' | 'hide';
  variant?: InfoVariant;
  author?: string;
  spacing?: Spacing;
  infoTitle?: string;
  format?: string;
};

export const canAlign = (type: BlockType) =>
  type === 'h1' || type === 'h2' || type === 'p' || type === 'info' || type === 'quote';

export function newBlock(type: BlockType): SiteBlock {
  return {
    type,
    text: type === 'table' ? 'Столбец 1\tСтолбец 2\n\t' : '',
  };
}

export const priceRows = (text: string) =>
  text.split('\n').map((line) => {
    const [name = '', price = ''] = line.split('\t');
    return { name, price };
  });

export const tableRows = (text: string) =>
  text.split('\n').map((line) => line.split('\t'));

export const encodeTable = (rows: string[][]) =>
  rows.map((row) => row.join('\t')).join('\n');

export function editTableCell(rows: string[][], row: number, column: number, value: string) {
  return rows.map((cells, r) => cells.map((cell, c) =>
    r === row && c === column ? value.replace(/[\t\r\n]/g, ' ') : cell,
  ));
}

export function addTableColumn(rows: string[][]) {
  if (rows[0].length >= 4) {
    return rows;
  }
  return rows.map((row, i) => [...row, i === 0 ? `Столбец ${row.length + 1}` : '']);
}

export function removeTableColumn(rows: string[][], column: number) {
  if (rows[0].length <= 2 || column < 0 || column >= rows[0].length) {
    return rows;
  }
  return rows.map((row) => row.filter((_, i) => i !== column));
}

export function addTableRow(rows: string[][]) {
  return rows.length >= 21 ? rows : [...rows, Array<string>(rows[0].length).fill('')];
}

export function removeTableRow(rows: string[][], row: number) {
  return row < 1 || row >= rows.length ? rows : rows.filter((_, i) => i !== row);
}

export const textLength = (text: string) => Array.from(text).length;
export const blockLength = (block: SiteBlock) => textLength(block.text) + textLength(block.author || '') + textLength(block.infoTitle || '');

export function validTable(text: string) {
  const rows = tableRows(text);
  const width = rows[0].length;
  return width >= 2 && width <= 4 && rows.length <= 21 &&
    rows.every((row) => row.length === width && row.every((cell) => textLength(cell) <= 100));
}
