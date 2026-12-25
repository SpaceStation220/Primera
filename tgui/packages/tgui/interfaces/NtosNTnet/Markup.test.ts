import { describe, expect, test } from 'bun:test';
import type { SiteBlock } from './BlockData';
import { equalMarkupBlocks, MARKUP_LIMIT, parseMarkup, serializeMarkup } from './Markup';

const page: SiteBlock[] = [
  { type: 'h1', text: 'Орбита', align: 'center', format: '111111' },
  { type: 'h2', text: 'Меню' },
  { type: 'p', text: 'Текст\n\n# буквальная строка\n::: \n🙂', align: 'right' },
  { type: 'list', text: 'Первый\n\nПоследний', listStyle: 'number' },
  { type: 'price', text: ' Бургер\t35\nКофе | чай\t10\n\t' },
  { type: 'hr', text: '' },
  { type: 'table', text: 'A\tB\tC\n\t\t\n**literal**\t10\t ', header: 'hide' },
  { type: 'info', text: 'Открыто!', variant: 'success', infoTitle: 'Заголовок "|"', align: 'left' },
  { type: 'quote', text: 'Цитата', author: 'Автор' },
  { type: 'spacer', text: '', spacing: 'large' },
];
function roundTrip(blocks: SiteBlock[]) {
  const markup = serializeMarkup(blocks);
  const parsed = parseMarkup(markup);
  expect(parsed.ok).toBe(true);
  if (!parsed.ok) throw new Error(`${parsed.line}: ${parsed.error}\n${markup}`);
  expect(equalMarkupBlocks(parsed.blocks, blocks)).toBe(true);
  expect(serializeMarkup(parsed.blocks)).toBe(markup);
}

describe('NTnet Markup', () => {
  test('all ten types and parameters together', () => roundTrip(page));
  test('each block independently', () => { for (const block of page) roundTrip([block]); });
  test('ordinary Markdown-like text and grids', () => {
    const parsed = parseMarkup('# Меню\n\n**Бургер**\n\n- чай\n- кофе\n\n| Название | Цена |\n| --- | --- |\n| Кофе | 10 |\n\n---');
    expect(parsed).toEqual({ ok: true, blocks: [
      { type: 'h1', text: 'Меню' }, { type: 'p', text: 'Бургер', format: '111111' },
      { type: 'list', text: 'чай\nкофе' }, { type: 'table', text: 'Название\tЦена\nКофе\t10' }, { type: 'hr', text: '' },
    ] });
  });
  test('all alignments, variants, spacings and optional fields', () => {
    for (const align of ['left', 'center', 'right'] as const) {
      for (const type of ['h1', 'h2', 'p', 'quote', 'info'] as const) roundTrip([{ type, text: 'X', align }]);
    }
    for (const variant of ['info', 'success', 'warning', 'important'] as const) {
      roundTrip([{ type: 'info', text: 'X', variant }, { type: 'info', text: 'X', variant, infoTitle: '' }]);
    }
    for (const spacing of ['small', 'medium', 'large'] as const) roundTrip([{ type: 'spacer', text: '', spacing }]);
    roundTrip([{ type: 'quote', text: '', author: '' }, { type: 'list', text: 'A\nB', listStyle: 'bullet' }]);
  });
  test('empty blocks, adjacent same-type blocks and literal syntax', () => {
    roundTrip([]);
    roundTrip([{ type: 'p', text: '' }, { type: 'p', text: ' ' }, { type: 'p', text: 'A' }, { type: 'p', text: 'B' },
      { type: 'list', text: '' }, { type: 'price', text: '' }, { type: 'h1', text: '' }, { type: 'quote', text: '' }]);
    roundTrip([{ type: 'p', text: '# x\n> x\n- x\n1. x\n---\n:::p\n** ++ ~~ | \\m{f} \\n' }]);
  });
  test('all masks, overlaps, Unicode and literal delimiters', () => {
    roundTrip([{ type: 'p', text: '0123456789abcdef', format: '0123456789abcdef' },
      { type: 'p', text: '🙂я🚀\n*|\\', format: '1234567' }, { type: 'p', text: 'zero', format: '0000' }]);
  });
  test('2–4 columns, hidden headers, empty cells and styled separators', () => {
    for (const columns of [2, 3, 4]) {
      const text = `${Array.from({ length: columns }, (_, i) => `H${i}`).join('\t')}\n${Array(columns).fill('').join('\t')}`;
      for (const header of ['show', 'hide'] as const) roundTrip([{ type: 'table', text, header, format: 'f'.repeat(Array.from(text).length) }]);
    }
    roundTrip([{ type: 'price', text: 'A\tB\nC\tD', format: '1234567' }, { type: 'table', text: 'A | B\t C \\' }]);
  });
  test('malformed input is atomic and limits apply to decoded blocks', () => {
    for (const text of [
      'ok\n\n:::info\nnot closed', ':::unknown\nx\n:::', ':::p {"align":"bad"}\nx\n:::', '**not closed',
      ':::table\n| A | B |\n| X |\n:::', `:::price\n| a | ${'x'.repeat(41)} |\n:::`,
      Array(41).fill('x').join('\n\n'), 'x'.repeat(1501), Array(9).fill('x'.repeat(1400)).join('\n\n'),
      'x'.repeat(MARKUP_LIMIT + 1), ':::p {"format":"f"}\nabc\n:::', ':::p {"evil":"x"}\na\n:::',
      ':::table\n| a\\n | b |\n:::',
    ]) expect(parseMarkup(text).ok).toBe(false);
  });
  test('reports the source line of an invalid list item or table cell', () => {
    expect(parseMarkup('# Title\n\n- Good\n- **Bad')).toMatchObject({ ok: false, line: 4, error: 'Незакрытое форматирование' });
    expect(parseMarkup(':::price\n| Good | 10 |\n| **Bad | 20 |\n:::')).toMatchObject({ ok: false, line: 3, error: 'Незакрытое форматирование' });
    expect(parseMarkup('| A | B |\n| --- | --- |\n| A | B | C |')).toMatchObject({ ok: false, line: 3, error: 'Число столбцов в строке таблицы не совпадает' });
  });
  test('HTML and JavaScript are inert literal text', () => {
    const text = '<script>alert(1)</script><iframe src="https://example.test"></iframe>';
    expect(parseMarkup(text)).toEqual({ ok: true, blocks: [{ type: 'p', text }] });
  });
  test('deterministic generated documents survive repeated conversions', () => {
    let seed = 41;
    const rand = (max: number) => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed % max; };
    const alphabet = Array.from('aя🙂 *~+|\\:#>.\n\t');
    for (let iteration = 0; iteration < 200; iteration++) {
      const blocks: SiteBlock[] = Array.from({ length: 1 + rand(8) }, () => {
        const text = Array.from({ length: 1 + rand(80) }, () => alphabet[rand(alphabet.length)]).join('');
        const format = Array.from(text, () => rand(16).toString(16)).join('');
        return { type: 'p', text, format };
      });
      roundTrip(blocks);
    }
    let source = serializeMarkup(page);
    for (let i = 0; i < 100; i++) {
      const result = parseMarkup(source);
      if (!result.ok) throw new Error(result.error);
      expect(equalMarkupBlocks(result.blocks, page)).toBe(true);
      source = serializeMarkup(result.blocks);
    }
  });
  test('maximal formatted page fits source limit', () => {
    const blocks: SiteBlock[] = Array.from({ length: 8 }, () => ({ type: 'p', text: '*'.repeat(1500), format: '1f'.repeat(750) }));
    expect(serializeMarkup(blocks).length <= MARKUP_LIMIT).toBe(true);
    roundTrip(blocks);
  });
});
