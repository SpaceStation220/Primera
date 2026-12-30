import { describe, expect, test } from 'bun:test';
import { defaultExplorerPreferences, normalizeExplorerPreferences, textSizes } from './ExplorerPreferences';
import { analyzePage, detectPageFormat, exportPage, importPage } from './PageTransfer';
import { quickFixPreview } from './QuickFix';
import { formatMask } from './RichText';
import { type LocalSnapshot, revisionDecision, type RevisionSnapshot } from './StudioRevision';

const base: RevisionSnapshot = { revision: 1, title: 'Орбита', category: 'Сервис', blocks: [{ type: 'p', text: 'Старый текст' }] };
const local = (snapshot: RevisionSnapshot, invalidMarkup = false): LocalSnapshot => ({ ...snapshot, invalidMarkup });
const changed: RevisionSnapshot = { ...base, revision: 2, blocks: [{ type: 'p', text: 'Новый текст' }] };

describe('Explorer display preferences', () => {
  test('defaults and missing storage', () => {
    expect(normalizeExplorerPreferences(undefined)).toEqual(defaultExplorerPreferences);
    expect(normalizeExplorerPreferences(null)).toEqual(defaultExplorerPreferences);
    expect(normalizeExplorerPreferences({})).toEqual(defaultExplorerPreferences);
  });
  test('restores valid options and quantizes opacity', () => {
    expect(normalizeExplorerPreferences({ opacity: 73, textSize: 'large' })).toEqual({ opacity: 75, textSize: 'large' });
    expect(normalizeExplorerPreferences({ opacity: 100, textSize: 'small' })).toEqual({ opacity: 100, textSize: 'small' });
    expect(textSizes).toEqual({ small: 0.9, normal: 1, large: 1.15 });
  });
  test('rejects damaged preferences without coercion', () => {
    for (const opacity of [-1, 101, Infinity, NaN, '50', null]) expect(normalizeExplorerPreferences({ opacity, textSize: 'unknown' })).toEqual(defaultExplorerPreferences);
  });
  test('reset creates independent default values', () => {
    const value = normalizeExplorerPreferences(undefined);
    value.opacity = 50;
    expect(normalizeExplorerPreferences(undefined)).toEqual({ opacity: 0, textSize: 'normal' });
  });
});

describe('Studio revision reconciliation', () => {
  test('unchanged and equivalent acknowledgement preserve source and mode', () => {
    expect(revisionDecision(base, local(changed), changed, base)).toBe('preserve');
    expect(revisionDecision(base, local(base), { ...base, revision: 2 }, null)).toBe('preserve');
  });
  test('acknowledgement of submitted model preserves newer unsaved edits', () => {
    const submitted = { ...changed, revision: 1 };
    const newer = { ...changed, title: 'Ещё новее' };
    expect(revisionDecision(base, local(newer), changed, submitted)).toBe('preserve');
    expect(revisionDecision(base, local(newer, true), changed, submitted)).toBe('preserve');
  });
  test('server title normalization is an acknowledged submission', () => {
    const sent = { ...changed, title: ' Орбита ', revision: 1 };
    expect(revisionDecision(base, local(sent), changed, sent)).toBe('preserve');
  });
  test('adopts an external revision only for a clean editor', () => {
    expect(revisionDecision(base, local(base), changed, null)).toBe('adopt');
    expect(revisionDecision(base, local(base, true), changed, null)).toBe('conflict');
    expect(revisionDecision(base, local({ ...base, title: 'Локальное' }), changed, null)).toBe('conflict');
  });
  test('stale or different acknowledgement must not rebase dirty content', () => {
    const different = { ...base, title: 'Локальное' };
    expect(revisionDecision(base, local(different), { ...changed, revision: 3 }, { ...changed, revision: 1 })).toBe('conflict');
    expect(revisionDecision(base, local(different), changed, different)).toBe('conflict');
  });
  test('publish-only revision does not discard invalid local text', () => {
    expect(revisionDecision(base, local(base, true), { ...base, revision: 2 }, null)).toBe('preserve');
  });
});

describe('Page transfer interface improvements', () => {
  test('Markdown-specific syntax chooses Markdown despite native overlap', () => {
    const source = '### Меню\n\n[Адрес](https://example.invalid/menu)\n\n- [x] Бургеры\n  - Соусы';
    expect(detectPageFormat(source).format).toBe('markdown');
    expect(detectPageFormat('A | B\n--- | ---\nX | Y').format).toBe('markdown');
    const result = analyzePage(source, 'auto');
    expect(result.ok).toBe(true);
  });
  test('explicit wrong format warns but does not override the user', () => {
    const source = '### Меню\n\n[Адрес](https://example.invalid/menu)';
    const result = analyzePage(source, 'html');
    expect(result.ok).toBe(true);
    if (!result.ok) throw new Error(result.error);
    expect(result.format).toBe('html');
    expect(result.mismatch?.candidates).toEqual(['markdown']);
    expect(analyzePage(source, 'plain').mismatch).toBeUndefined();
    expect(analyzePage(source, 'discord').mismatch).toBeUndefined();
    expect(analyzePage(source, 'ntnet').mismatch?.candidates).toEqual(['markdown']);
  });
  test('closing-only or unrelated bracket tokens do not claim a tagged format', () => {
    expect(detectPageFormat('Пример </p> и </b>').format).toBe('plain');
    expect(detectPageFormat('Пример [b] и [/i]').format).toBe('plain');
  });
  test('shared markup stays compatible and real ambiguity remains explicit', () => {
    expect(detectPageFormat('# Орбита\n\n**Меню**').format).toBe('markdown');
    expect(detectPageFormat('__Меню__').format).toBeUndefined();
    expect(detectPageFormat('__Меню__').note.includes('Discord')).toBe(true);
    expect(detectPageFormat('<p>HTML</p>\n[b]BB[/b]').format).toBeUndefined();
  });
  test('nested lists are flattened with formatting and order intact', () => {
    const source = '- **A**\n  - *B*\n    1. C\n- D';
    const result = importPage(source, 'markdown');
    if (!result.ok) throw new Error(result.error);
    expect(result.blocks[0].text).toBe('A\nB\nC\nD');
    expect(formatMask(result.blocks[0].text, result.blocks[0].format)).toBe('1020000');
    expect(result.warnings.some((warning) => warning.includes('вложен'))).toBe(true);
    expect(exportPage(result.blocks, 'markdown').ok).toBe(true);
  });
  test('numbered tasks and nested items retain all content without duplicate markers', () => {
    const result = importPage('1. [x] A\n   - B\n2. C', 'markdown');
    if (!result.ok) throw new Error(result.error);
    expect(result.blocks[0].text).toBe('[x] A\nB\nC');
    expect(result.blocks[0].listStyle).toBe('number');
  });
});

describe('Compact repair previews', () => {
  test('one-character correction excludes surrounding lines', () => {
    const source = 'До\n::\nПосле';
    const edit = { from: 5, to: 5, replacement: ':', label: 'Добавить' };
    expect(quickFixPreview(source, edit)).toEqual({ before: '::', after: ':::' });
    expect(quickFixPreview(source, edit, true)).toEqual({ before: source, after: 'До\n:::\nПосле' });
  });
  test('multiline replacement shows the full affected range', () => {
    const source = 'A\n🚀x\ny\nZ';
    const edit = { from: 4, to: 7, replacement: 'B\nC', label: 'Заменить' };
    expect(quickFixPreview(source, edit)).toEqual({ before: '🚀x\ny', after: '🚀B\nC' });
  });
  test('a long line hides only unchanged context and retains Unicode boundaries', () => {
    const source = `${'🚀'.repeat(30)}X${'🚀'.repeat(30)}`;
    const edit = { from: 60, to: 61, replacement: 'Y', label: 'Заменить' };
    const preview = quickFixPreview(source, edit);
    expect(preview.before).toBe(`…${'🚀'.repeat(12)}X${'🚀'.repeat(12)}…`);
    expect(preview.after).toBe(`…${'🚀'.repeat(12)}Y${'🚀'.repeat(12)}…`);
    expect(quickFixPreview(source, edit, true).before).toBe(source);
  });
  test('deletion and EOF insertion are visible', () => {
    expect(quickFixPreview('abc', { from: 0, to: 3, replacement: '', label: 'Удалить' })).toEqual({ before: 'abc', after: '' });
    expect(quickFixPreview('a\n', { from: 2, to: 2, replacement: ':::', label: 'Вставить' })).toEqual({ before: '', after: ':::' });
  });
});
