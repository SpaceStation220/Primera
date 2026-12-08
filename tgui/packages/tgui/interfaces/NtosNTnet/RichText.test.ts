import { describe, expect, test } from 'bun:test';

import { blockLength, type SiteBlock } from './BlockData';
import { collapseAll, createEditorState, duplicateBlock, editBlock, moveBlock, serializeBlocks } from './EditorState';
import {
  editFormattedCell,
  emptyCell,
  encodeFormattedGrid,
  formattedGrid,
  formattedLines,
  rebaseFormat,
  selectionHasStyle,
  selectionRange,
  styledRuns,
  toggleFormat,
  validFormat,
} from './RichText';

describe('NTnet rich text', () => {
  test('styles combine and toggle independently and clear only the selection', () => {
    const text = 'Меню';
    const bold = toggleFormat(text, undefined, 0, 3, 1);
    expect(bold).toBe('1110');
    const italic = toggleFormat(text, bold, 1, 4, 2);
    expect(italic).toBe('1332');
    const underlined = toggleFormat(text, italic, 1, 2, 4);
    expect(underlined).toBe('1732');
    const struck = toggleFormat(text, underlined, 1, 2, 8);
    expect(struck).toBe('1f32');
    expect(selectionHasStyle(struck || '', 1, 2, 8)).toBe(true);
    expect(toggleFormat(text, struck, 1, 2, 8)).toBe('1732');
    expect(toggleFormat(text, struck, 1, 3, 0)).toBe('1002');
    expect(toggleFormat(text, struck, 0, 4, 0)).toBeUndefined();
  });

  test('UTF-16 selections map to Unicode code points and keep emoji intact', () => {
    const text = 'Я🙂чай';
    expect(selectionRange(text, 1, 3)).toEqual({ start: 1, end: 2 });
    expect(toggleFormat(text, undefined, 1, 2, 8)).toBe('08000');
    expect(styledRuns(text, '08000')).toEqual([
      { text: 'Я', mask: 0 }, { text: '🙂', mask: 8 }, { text: 'чай', mask: 0 },
    ]);
  });

  test('malformed format is rejected and literal markup stays plain text', () => {
    expect(validFormat('Я🙂', '1f')).toBe(true);
    expect(validFormat('Я🙂', '111')).toBe(false);
    expect(validFormat('ab', 'g1')).toBe(false);
    expect(validFormat('ab', '1\n')).toBe(false);
    expect(validFormat('', '')).toBe(false);
    expect(validFormat('a', undefined)).toBe(true);
    expect(styledRuns('<b>x</b>', 'zzzzzzzz')).toEqual([{ text: '<b>x</b>', mask: 0 }]);
    expect(styledRuns('<b>x</b>', '11111111')).toEqual([{ text: '<b>x</b>', mask: 1 }]);
  });

  test('editing preserves unaffected styles and inherits style inside a formatted run', () => {
    expect(rebaseFormat('abc', 'aXbc', '111', 2)).toBe('1111');
    expect(rebaseFormat('abc', 'aXbc', '100', 2)).toBe('1000');
    expect(rebaseFormat('abcde', 'aXde', '13302', 2)).toBe('1302');
    expect(rebaseFormat('Я🙂чай', 'Ячай', '08000', 1)).toBeUndefined();
    expect(rebaseFormat('abc', 'abc!', undefined, 4)).toBeUndefined();
  });

  test('caret disambiguates edits in repeated text', () => {
    expect(rebaseFormat('aaa', 'aaaa', '180', 1)).toBe('0180');
    expect(rebaseFormat('aaa', 'aa', '180', 1)).toBe('10');
    expect(rebaseFormat('aaa', 'aa', '180', 0)).toBe('80');
    expect(rebaseFormat('aaa', 'aa', '180', 2)).toBe('18');
  });

  test('list line offsets include skipped empty lines and preserve formatting', () => {
    const block: SiteBlock = { type: 'list', text: 'A\n\nБ🙂', format: '1008f' };
    expect(formattedLines(block)).toEqual([
      { text: 'A', format: '1' }, { text: '', format: undefined }, { text: 'Б🙂', format: '8f' },
    ]);
  });

  test('table cell offsets and mask encoding retain all cell styles', () => {
    const block: SiteBlock = { type: 'table', text: 'A\tБ\n🙂\tD', format: '102080f' };
    const rows = formattedGrid(block);
    expect(rows[1][0]).toEqual({ text: '🙂', format: '8', start: 4 });
    expect(rows[1][1]).toEqual({ text: 'D', format: 'f', start: 6 });
    expect(encodeFormattedGrid(rows)).toEqual({ text: block.text, format: block.format });
  });

  test('adding and removing columns and rows do not shift cell formatting to another cell', () => {
    const rows = formattedGrid({ type: 'table', text: 'A\tB\nC\tD', format: '102080f' });
    const added = rows.map((row) => [emptyCell('X'), ...row]);
    expect(encodeFormattedGrid(added)).toEqual({ text: 'X\tA\tB\nX\tC\tD', format: '0010200080f' });
    const removed = added.map((row) => row.filter((_, column) => column !== 1));
    expect(encodeFormattedGrid(removed)).toEqual({ text: 'X\tB\nX\tD', format: '002000f' });
    expect(encodeFormattedGrid(removed.slice(0, 1))).toEqual({ text: 'X\tB', format: '002' });
    expect(encodeFormattedGrid([...removed, [emptyCell(), emptyCell()]]).format).toBe('002000f00');
  });

  test('price cell edits cannot inject delimiters or alter another cell', () => {
    const rows = formattedGrid({ type: 'price', text: 'abc\t20', format: '888011' });
    const edited = editFormattedCell(rows, 0, 0, 'aXbc', 2);
    expect(encodeFormattedGrid(edited)).toEqual({ text: 'aXbc\t20', format: '8888011' });
    const sanitized = editFormattedCell(edited, 0, 0, 'a\tb\nc', 5);
    expect(encodeFormattedGrid(sanitized).text).toBe('a b c\t20');
    expect(sanitized[0][1].format).toBe('11');
    const empty = formattedGrid({ type: 'price', text: '' });
    expect(empty[0].length).toBe(2);
    expect(encodeFormattedGrid(empty)).toEqual({ text: '\t', format: undefined });
  });

  test('formatting and custom info title survive editor operations and copies stay independent', () => {
    const block: SiteBlock = { type: 'info', text: 'Кофе', infoTitle: 'Меню', variant: 'warning', align: 'center', format: '8888' };
    const state = createEditorState([block, { type: 'hr', text: '' }]);
    const duplicated = duplicateBlock(collapseAll(state, true), 0);
    const copy = duplicated.blocks[1];
    expect(serializeBlocks(duplicated)[1]).toEqual(block);
    const changed = editBlock(duplicated, copy.editorId, { text: 'Кофе!', infoTitle: '' });
    expect(serializeBlocks(changed)[0]).toEqual(block);
    expect(serializeBlocks(changed)[1].format).toBe('88880');
    expect(serializeBlocks(moveBlock(changed, copy.editorId, 1))[2].infoTitle).toBe('');
    expect(blockLength(block)).toBe(8);
  });
});
