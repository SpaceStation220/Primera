import { describe, expect, test } from 'bun:test';

import type { SiteBlock } from './BlockData';
import { createEditorState, editBlock, serializeBlocks } from './EditorState';
import { availableFormats, detectFormats, exportGrid, type GridFormat, parseGrid, planGridImport } from './GridTransfer';
import { formattedGrid, validFormat } from './RichText';

const table: SiteBlock = { type: 'table', text: 'Товар\tЦена\nЧай\t5' };
const price: SiteBlock = { type: 'price', text: 'Кофе\t5', format: '888801' };
const read = (block: SiteBlock) => formattedGrid(block).map((row) => row.map((cell) => cell.text));
const formats: [GridFormat, string][] = [
  ['markdown', '| Блюдо | Цена |\n| --- | --- |\n| Бургер | 25 |\n| Стейк | 40 |'],
  ['pipe', 'Бургер | 25\nСтейк | 40'],
  ['csv', 'Бургер,25\nСтейк,40'],
  ['semicolon', 'Бургер;25\nСтейк;40'],
  ['tsv', 'Бургер\t25\nСтейк\t40'],
  ['colon', 'Бургер: 25\nСтейк: 40'],
];

describe('NTnet grid import/export', () => {
  for (const [format, source] of formats) {
    test(`detects and parses ${format}`, () => {
      expect(detectFormats(source, 'price')).toEqual([format]);
      const parsed = parseGrid(source, format, 'price');
      expect(parsed.hasHeader).toBe(format === 'markdown');
      expect(parsed.rows.slice(parsed.hasHeader ? 1 : 0)).toEqual([['Бургер', '25'], ['Стейк', '40']]);
    });
  }

  test('ambiguity requires manual selection; data rows are not guessed as headers', () => {
    const source = 'A,B;C\nD,E;F';
    expect(detectFormats(source, 'table')).toEqual(['csv', 'semicolon']);
    expect(parseGrid(source, 'csv', 'table')).toEqual({ rows: [['A', 'B;C'], ['D', 'E;F']], hasHeader: false });
    expect(parseGrid(source, 'semicolon', 'table').rows).toEqual([['A,B', 'C'], ['D,E', 'F']]);
    expect(detectFormats('A,B\n---|---', 'table').includes('markdown')).toBe(false);
  });

  test('Markdown alignment rule is not data; real headers are optional on import', () => {
    const parsed = parseGrid('A | B\n:--- | ---:\nC | D', 'markdown', 'table');
    expect(parsed.rows).toEqual([['A', 'B'], ['C', 'D']]);
    const hidden = planGridImport(table, parsed, false, 'replace', 0);
    expect(hidden.changes.header).toBe('hide');
    expect(hidden.rows).toEqual([['Столбец 1', 'Столбец 2'], ['A', 'B'], ['C', 'D']]);
    expect(planGridImport(table, parsed, true, 'replace', 0).changes.header).toBe('show');
    expect(() => parseGrid('| A | B |\n| --- |', 'markdown', 'table')).toThrow();
  });

  test('preserves empty cells, including completely empty delimited rows', () => {
    expect(parseGrid('A,,C\n,,\nX,Y,', 'csv', 'table').rows).toEqual([['A', '', 'C'], ['', '', ''], ['X', 'Y', '']]);
    expect(detectFormats('\t', 'table')).toEqual(['tsv']);
    expect(parseGrid('\t', 'tsv', 'table').rows).toEqual([['', '']]);
    expect(parseGrid('| A | B |\n| --- | --- |\n| | |', 'markdown', 'table').rows).toEqual([['A', 'B'], ['', '']]);
  });

  test('quoted delimiters, doubled quotes and escaped separators are literal', () => {
    expect(parseGrid('"Кофе, большой","5 ""кр"""\nБургер\\,XL,25', 'csv', 'price').rows).toEqual([['Кофе, большой', '5 "кр"'], ['Бургер,XL', '25']]);
    expect(parseGrid('A, "5,00"', 'csv', 'price').rows).toEqual([['A', '5,00']]);
    expect(parseGrid('A\\|B | C', 'pipe', 'table').rows).toEqual([['A|B', 'C']]);
    expect(parseGrid('| A | B |\n| --- | --- |\n| X\\|Y | "Z" |', 'markdown', 'table').rows).toEqual([['A', 'B'], ['X|Y', 'Z']]);
    expect(parseGrid('"C:\\folder\\file",5', 'csv', 'price').rows[0][0]).toBe('C:\\folder\\file');
  });

  test('colon splits at the last unescaped delimiter, keeping other colons in names', () => {
    expect(parseGrid('Кофе: сорт: 5\n"A:B": "5:00"\nA\\:B: 10', 'colon', 'price').rows).toEqual([['Кофе: сорт', '5'], ['A:B', '5:00'], ['A:B', '10']]);
    expect(() => parseGrid('A:5', 'colon', 'table')).toThrow();
  });

  test('LF, CRLF, Cyrillic, emoji and markup-looking text are preserved', () => {
    const lf = 'Название,Цена\n"<b>Кофе🙂</b>",5\n[текст],';
    const crlf = lf.replace(/\n/g, '\r\n');
    expect(parseGrid(lf, 'csv', 'table')).toEqual(parseGrid(crlf, 'csv', 'table'));
    expect(parseGrid(lf, 'csv', 'table').rows[1][0]).toBe('<b>Кофе🙂</b>');
  });

  test('rejects broken quoting, nonrectangular rows and invalid widths', () => {
    expect(() => parseGrid('"A,B', 'csv', 'table')).toThrow();
    expect(() => parseGrid('"A"X,B', 'csv', 'table')).toThrow();
    for (const source of ['A,B\nC', 'A', 'A,B,C,D,E']) {
      expect(() => planGridImport(table, parseGrid(source, 'csv', 'table'), false, 'replace', 0)).toThrow();
    }
    expect(() => planGridImport(price, parseGrid('A,B,C', 'csv', 'price'), false, 'replace', 0)).toThrow();
  });

  test('rejects tabs, line breaks and control characters inside cells instead of changing them', () => {
    for (const source of ['"A\nB",C', '"A\tB",C', '"A\u0001B",C']) {
      expect(() => planGridImport(table, parseGrid(source, 'csv', 'table'), false, 'replace', 0)).toThrow();
    }
    expect(() => planGridImport(table, parseGrid('"A\tB"\tC', 'tsv', 'table'), false, 'replace', 0)).toThrow();
    expect(() => planGridImport(table, parseGrid('A\t | B', 'pipe', 'table'), false, 'replace', 0)).toThrow();
  });

  test('checks Unicode cell, price and row limits without truncation', () => {
    expect(() => planGridImport(table, parseGrid(`${'🙂'.repeat(100)},A`, 'csv', 'table'), false, 'replace', 0)).not.toThrow();
    expect(() => planGridImport(table, parseGrid(`${'🙂'.repeat(101)},A`, 'csv', 'table'), false, 'replace', 0)).toThrow();
    expect(() => planGridImport(price, parseGrid(`A,${'5'.repeat(41)}`, 'csv', 'price'), false, 'replace', 0)).toThrow();
    expect(() => planGridImport(price, parseGrid(Array.from({ length: 20 }, () => 'A,1').join('\n'), 'csv', 'price'), false, 'append', 0)).toThrow();
    expect(() => planGridImport(table, parseGrid(Array.from({ length: 21 }, () => 'A,1').join('\n'), 'csv', 'table'), false, 'replace', 0)).toThrow();
    expect(() => parseGrid('A'.repeat(64001), 'csv', 'table')).toThrow();
  });

  test('validates block and page lengths, including existing content and separators', () => {
    const tooBig = Array.from({ length: 9 }, () => `${'a'.repeat(100)},${'b'.repeat(100)}`).join('\n');
    expect(() => planGridImport(table, parseGrid(tooBig, 'csv', 'table'), false, 'replace', 0)).toThrow('1500');
    expect(() => planGridImport(price, parseGrid('Чай,5', 'csv', 'price'), false, 'append', 11999)).toThrow('12000');
  });

  test('append preserves each existing mask and uses plain text for imported cells', () => {
    const parsed = parseGrid('Чай,10\n🙂,20', 'csv', 'price');
    const plan = planGridImport(price, parsed, false, 'append', 0);
    const next = { ...price, ...plan.changes };
    expect(next.text).toBe('Кофе\t5\nЧай\t10\n🙂\t20');
    expect(formattedGrid(next)[0]).toEqual(formattedGrid(price)[0]);
    expect(formattedGrid(next)[1].every((cell) => cell.format === undefined)).toBe(true);
    expect(validFormat(next.text, next.format)).toBe(true);
  });

  test('table append retains hidden headers, masks and width', () => {
    const source: SiteBlock = { type: 'table', text: 'A\tB\nC\tD', format: '1000402', header: 'hide' };
    const parsed = parseGrid('X,Y\nE,F', 'csv', 'table');
    const next = { ...source, ...planGridImport(source, parsed, true, 'append', 0).changes };
    expect(next.header).toBe('hide');
    expect(next.text).toBe('A\tB\nC\tD\nE\tF');
    expect(next.format).toBe('10004020000');
    expect(() => planGridImport(source, parseGrid('X,Y,Z', 'csv', 'table'), false, 'append', 0)).toThrow();
    expect(() => planGridImport({ ...source, format: '1' }, parsed, true, 'append', 0)).toThrow();
  });

  test('replace removes old mask and explicitly clears it in editor state', () => {
    const state = createEditorState([price]);
    const plan = planGridImport(price, parseGrid('Кофе,10', 'csv', 'price'), false, 'replace', 0);
    const next = serializeBlocks(editBlock(state, 0, plan.changes))[0];
    expect(next).toEqual({ type: 'price', text: 'Кофе\t10' });
    expect(serializeBlocks(state)[0]).toEqual(price);
  });

  test('failed import and cancellation leave the block and editor untouched', () => {
    const state = createEditorState([price]);
    const before = JSON.stringify(state);
    expect(() => planGridImport(state.blocks[0], parseGrid('A,B,C', 'csv', 'price'), false, 'replace', 0)).toThrow();
    planGridImport(state.blocks[0], parseGrid('A,B', 'csv', 'price'), false, 'replace', 0);
    expect(JSON.stringify(state)).toBe(before);
  });

  test('empty price placeholder is not counted as an existing data row', () => {
    const blank: SiteBlock = { type: 'price', text: '' };
    expect(planGridImport(blank, parseGrid('A,1', 'csv', 'price'), false, 'append', 0).rows).toEqual([['A', '1']]);
  });

  for (const kind of ['price', 'table'] as const) {
    for (const format of availableFormats(kind)) {
      test(`round-trips ${kind} in ${format}, including whitespace, quotes, delimiters and blank cells`, () => {
        const block: SiteBlock = kind === 'price'
          ? { type: kind, text: '  Кофе🙂,;|: "A"\\B  \t5:00\n"Цитата"\t\n\t' }
          : { type: kind, text: '  A\tB|C\tD\n🙂,;|:\\"x"\t"Начало"\t\n\t\t  ', header: 'hide' };
        const output = exportGrid(block, format);
        const parsed = parseGrid(output, format, kind);
        const firstHeader = kind === 'table' || format === 'markdown';
        const next = { ...block, ...planGridImport(block, parsed, firstHeader, 'replace', 0).changes };
        expect(read(next)).toEqual(read(block));
        expect(next.format).toBeUndefined();
      });
    }
  }
});
