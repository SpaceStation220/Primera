import { describe, expect, test } from 'bun:test';

import {
  addTableColumn,
  addTableRow,
  blockLength,
  editTableCell,
  encodeTable,
  newBlock,
  removeTableColumn,
  removeTableRow,
  tableRows,
  validTable,
} from './BlockData';

describe('NTnet extended block data', () => {
  test('table defaults are valid and preserve empty cells', () => {
    const block = newBlock('table');
    expect(validTable(block.text)).toBe(true);
    expect(tableRows(block.text)).toEqual([['Столбец 1', 'Столбец 2'], ['', '']]);
    expect(encodeTable(tableRows(block.text))).toBe(block.text);
  });

  test('column editing keeps cells associated with their original rows', () => {
    const initial = [['Name', 'Price'], ['Tea', '10'], ['Coffee', '20']];
    const added = addTableColumn(initial);
    expect(added).toEqual([['Name', 'Price', 'Столбец 3'], ['Tea', '10', ''], ['Coffee', '20', '']]);
    const edited = editTableCell(added, 1, 2, 'В наличии');
    expect(removeTableColumn(edited, 1)).toEqual([['Name', 'Столбец 3'], ['Tea', 'В наличии'], ['Coffee', '']]);
    expect(initial).toEqual([['Name', 'Price'], ['Tea', '10'], ['Coffee', '20']]);
    expect(removeTableColumn(initial, 0)).toBe(initial);
    const max = addTableColumn(added);
    expect(addTableColumn(max)).toBe(max);
  });

  test('rows can be added and removed without deleting headers or other rows', () => {
    const initial = [['A', 'B'], ['one', 'two'], ['three', 'four']];
    const added = addTableRow(initial);
    expect(added[3]).toEqual(['', '']);
    expect(removeTableRow(added, 1)).toEqual([initial[0], initial[2], ['', '']]);
    expect(removeTableRow(added, 0)).toBe(added);
    const max = Array.from({ length: 21 }, () => ['', '']);
    expect(addTableRow(max)).toBe(max);
  });

  test('cell input cannot introduce extra columns or rows', () => {
    const edited = editTableCell([['A', 'B'], ['', '']], 1, 0, 'a\tb\nc\r');
    expect(edited[1]).toEqual(['a b c ', '']);
    expect(validTable(encodeTable(edited))).toBe(true);
  });

  test('table validation rejects malformed dimensions and long cells', () => {
    expect(validTable('A\tB\nonly one')).toBe(false);
    expect(validTable('A')).toBe(false);
    expect(validTable('A\tB\tC\tD\tE')).toBe(false);
    expect(validTable(`A\tB${'\na\tb'.repeat(21)}`)).toBe(false);
    expect(validTable(`${'я'.repeat(101)}\tB`)).toBe(false);
    expect(validTable(`${'я'.repeat(100)}\tB`)).toBe(true);
  });

  test('author text counts toward the block and page character limits', () => {
    expect(blockLength({ type: 'quote', text: '🙂', author: 'Автор' })).toBe(6);
    expect(blockLength({ type: 'p', text: 'Текст' })).toBe(5);
  });
});
