import { describe, expect, test } from 'bun:test';

import {
  collapseAll,
  createEditorState,
  duplicateBlock,
  editBlock,
  insertBlock,
  moveBlock,
  removeBlock,
  reconcileEditorBlocks,
  serializeBlocks,
} from './EditorState';
import type { SiteBlock } from './BlockData';

const initial: SiteBlock[] = [
  { type: 'h1', text: 'Меню' },
  { type: 'p', text: 'Первая строка\nВторая строка' },
  { type: 'price', text: 'Бургер\t20\nКофе\t5' },
  { type: 'list', text: 'Открыто\nСкидки' },
  { type: 'hr', text: '' },
  { type: 'h2', text: 'Адрес' },
];

describe('NTnet Studio block state', () => {
  test('collapse and expand do not modify the server payload', () => {
    const state = createEditorState(initial);
    const collapsed = collapseAll(state, true);
    expect(collapsed.blocks.every((block) => block.collapsed)).toBe(true);
    expect(serializeBlocks(collapsed)).toEqual(initial);
    const expanded = collapseAll(collapsed, false);
    expect(expanded.blocks.some((block) => block.collapsed)).toBe(false);
    expect(serializeBlocks(expanded)).toEqual(initial);
    expect(serializeBlocks(editBlock(expanded, 2, { collapsed: true }))).toEqual(initial);
  });

  test('movement preserves content and collapse state by identity', () => {
    const state = editBlock(createEditorState(initial), 2, { collapsed: true });
    const moved = moveBlock(state, 2, -1);
    expect(moved.blocks[1].editorId).toBe(2);
    expect(moved.blocks[1].collapsed).toBe(true);
    expect(serializeBlocks(moved)).toEqual([
      initial[0], initial[2], initial[1], ...initial.slice(3),
    ]);
    expect(moveBlock(moved, 0, -1)).toBe(moved);
    expect(moveBlock(moved, 5, 1)).toBe(moved);
    expect(moveBlock(moved, 999, 1)).toBe(moved);
    expect(serializeBlocks(state)).toEqual(initial);
  });

  test('duplicate copies content but has independent identity and edits', () => {
    const state = createEditorState(initial);
    const duplicated = duplicateBlock(state, 2);
    const copy = duplicated.blocks[3];
    expect(copy.editorId).not.toBe(2);
    expect(copy.text).toBe(initial[2].text);
    const changed = editBlock(duplicated, copy.editorId, { text: 'Чай\t7' });
    expect(changed.blocks[2].text).toBe(initial[2].text);
    expect(changed.blocks[3].text).toBe('Чай\t7');
    expect(serializeBlocks(removeBlock(duplicated, copy.editorId))).toEqual(initial);
    expect(serializeBlocks(state)).toEqual(initial);
  });

  test('insertion at the start, between blocks and at the end preserves existing data', () => {
    const state = createEditorState(initial);
    const start = insertBlock(state, { type: 'p', text: 'Начало' }, null);
    const middle = insertBlock(start, { type: 'hr', text: '' }, 1);
    const end = insertBlock(middle, { type: 'p', text: 'Конец' }, 5);
    expect(serializeBlocks(end)).toEqual([
      { type: 'p', text: 'Начало' }, initial[0], initial[1],
      { type: 'hr', text: '' }, ...initial.slice(2),
      { type: 'p', text: 'Конец' },
    ]);
    expect(new Set(end.blocks.map((block) => block.editorId)).size).toBe(end.blocks.length);
    expect(insertBlock(end, { type: 'p', text: '' }, 999)).toBe(end);
  });

  test('removal does not recycle identities', () => {
    const state = removeBlock(createEditorState(initial), 1);
    const inserted = insertBlock(state, { type: 'p', text: 'Новый' }, 0);
    expect(inserted.blocks[1].editorId).toBe(initial.length);
    expect(serializeBlocks(inserted).slice(2)).toEqual(initial.slice(2));
  });

  test('block count is limited to 40 for insertion and duplication', () => {
    const state = createEditorState(Array.from({ length: 39 }, () => ({ type: 'p', text: 'Текст' })));
    const full = duplicateBlock(state, 0);
    expect(full.blocks.length).toBe(40);
    expect(duplicateBlock(full, 0)).toBe(full);
    expect(insertBlock(full, { type: 'p', text: '' }, null)).toBe(full);
  });

  test('legacy blocks retain only type and text for DM validation', () => {
    const state = collapseAll(duplicateBlock(createEditorState(initial), 2), true);
    const payload = JSON.parse(JSON.stringify(serializeBlocks(state)));
    expect(payload.every((block: SiteBlock) => Object.keys(block).sort().join(',') === 'text,type')).toBe(true);
    expect(payload[2]).toEqual(initial[2]);
    expect(payload[3]).toEqual(initial[2]);
  });
});

describe('NTnet extended block state', () => {
  const extended: SiteBlock[] = [
    { type: 'h1', text: 'Меню', align: 'center' },
    { type: 'p', text: 'Абзац', align: 'right' },
    { type: 'list', text: 'Первый\nВторой', listStyle: 'number' },
    { type: 'table', text: 'A\tB\n1\t2', header: 'hide' },
    { type: 'info', text: 'Внимание', variant: 'warning', align: 'center' },
    { type: 'quote', text: 'Цитата', author: 'Автор', align: 'right' },
    { type: 'spacer', text: '', spacing: 'large' },
  ];

  test('extended options survive collapse, expansion and serialization', () => {
    const state = createEditorState(extended);
    expect(serializeBlocks(collapseAll(collapseAll(state, true), false))).toEqual(extended);
    const encoded = JSON.parse(JSON.stringify(serializeBlocks(state)));
    expect(encoded).toEqual(extended);
  });

  test('all extended block types duplicate independently and retain their options', () => {
    for (const [id, block] of extended.entries()) {
      const state = duplicateBlock(createEditorState(extended), id);
      const copy = state.blocks[id + 1];
      expect(serializeBlocks(state)[id + 1]).toEqual(block);
      const changed = editBlock(state, copy.editorId, { text: 'Изменено' });
      expect(serializeBlocks(changed)[id]).toEqual(block);
      expect(serializeBlocks(changed)[id + 1].text).toBe('Изменено');
    }
  });

  test('movement and insertion preserve extended fields and legacy blocks', () => {
    const state = createEditorState(extended);
    const moved = moveBlock(state, 6, -1);
    expect(serializeBlocks(moved)[5]).toEqual(extended[6]);
    const inserted = insertBlock(moved, { type: 'price', text: 'Кофе\t10' }, 6);
    expect(serializeBlocks(inserted)[6]).toEqual({ type: 'price', text: 'Кофе\t10' });
    expect(serializeBlocks(inserted)[7]).toEqual(extended[5]);
  });

  test('updating an option does not discard other fields', () => {
    const state = createEditorState(extended);
    const changed = editBlock(state, 5, { align: 'left', author: 'Новый автор' });
    expect(serializeBlocks(changed)[5]).toEqual({ ...extended[5], align: 'left', author: 'Новый автор' });
    expect(serializeBlocks(state)[5]).toEqual(extended[5]);
  });
});


describe('NTnet free editor reconciliation', () => {
  test('unchanged blocks keep their identity after insertion and reordering', () => {
    const state = editBlock(createEditorState(initial), 2, { collapsed: true });
    const result = reconcileEditorBlocks(state, [{ type: 'p', text: 'New' }, initial[2], initial[0], ...initial.slice(3)]);
    expect(result.blocks[1].editorId).toBe(2);
    expect(result.blocks[1].collapsed).toBe(true);
    expect(result.blocks[2].editorId).toBe(0);
    expect(new Set(result.blocks.map((block) => block.editorId)).size).toBe(result.blocks.length);
  });
  test('edited same-position block preserves identity and payload', () => {
    const state = editBlock(createEditorState(initial), 1, { collapsed: true });
    const blocks = initial.map((block, i) => i === 1 ? { ...block, text: 'Updated', format: '1111111' } : block);
    const result = reconcileEditorBlocks(state, blocks);
    expect(serializeBlocks(result)).toEqual(blocks);
    expect(result.blocks[1].editorId).toBe(1);
    expect(result.blocks[1].collapsed).toBe(true);
  });
});
