import { describe, expect, test } from 'bun:test';
import { blockLength } from './BlockData';
import { parseMarkup } from './Markup';
import { nextSiteUploadAction, type SiteUpload, type SiteWritePayload, splitSiteDocument } from './SiteUpload';
import { revisionDecision } from './StudioRevision';

// Exact content of demo-long-editor.txt (generated here to keep the fixture small).
function longDemo() {
  const sections = ['# Проверка высоты свободного редактора', 'Документ для проверки визуального переноса, прокрутки, выделения и нумерации строк.'];
  for (let section = 1; section <= 12; section++) {
    sections.push(`## Раздел ${section}`);
    sections.push(Array.from({ length: 5 }, (_, i) => `Строка ${section}.${i + 1}. Длинная строка для проверки переноса слов в узком окне NTOS. **Выделение** текста не должно менять номера логических строк.`).join('\n'));
  }
  return `${sections.join('\n\n')}\n`;
}

const identity = { address: 'orbita', id: 1, revision: 1, title: 'Орбита', category: 'Заведения' };
function makePayload(): SiteWritePayload {
  const result = parseMarkup(longDemo());
  if (!result.ok) throw new Error(result.error);
  return { ...identity, blocks: result.blocks };
}

function checkTransfer(payload: SiteWritePayload) {
  const parts = splitSiteDocument(payload);
  expect(JSON.parse(parts.join(''))).toEqual({ title: payload.title, category: payload.category, blocks: payload.blocks });
  for (const [index, part] of parts.entries()) {
    const action = { upload_id: '1234567890123-12345-abcdefgh', index, part };
    // Full JSON including double escaping, metadata and worst-case extra URL overhead.
    expect(encodeURIComponent(JSON.stringify(action)).length).toBeLessThan(10000);
  }
  return parts;
}

describe('NTnet acknowledged document transfer', () => {
  test('original long demonstration is transmitted losslessly under the TGUI limit', () => {
    const payload = makePayload();
    expect(payload.blocks.length).toBe(26);
    expect(payload.blocks.reduce((sum, block) => sum + blockLength(block), 0)).toBe(8141);
    expect(encodeURIComponent(JSON.stringify(payload)).length).toBeGreaterThan(32 * 1024);
    expect(checkTransfer(payload).length).toBeGreaterThan(1);
  });
  test('maximum-size page with arbitrary masks and supplementary Unicode is lossless', () => {
    const text = '😀я"\\\n'.repeat(300);
    const format = 'f1230'.repeat(300);
    const blocks = Array.from({ length: 8 }, () => ({ type: 'p' as const, text, format }));
    expect(blocks.reduce((sum, block) => sum + blockLength(block), 0)).toBe(12000);
    checkTransfer({ ...identity, blocks });
  });
  test('small page, empty page, and JSON escapes survive', () => {
    checkTransfer({ ...identity, blocks: [] });
    checkTransfer({ ...identity, blocks: [{ type: 'p', text: 'Кофе "чай" \\ 🙂\nТекст', format: '1'.repeat(Array.from('Кофе "чай" \\ 🙂\nТекст').length) }] });
  });
  test('excessive documents are rejected, not truncated', () => {
    expect(() => splitSiteDocument({ ...identity, blocks: [{ type: 'p', text: 'я'.repeat(70000) }] })).toThrow();
  });
  for (const action of ['site_save', 'site_publish'] as const) {
    test(`${action} waits for matching acknowledgements before committing`, () => {
      const payload = makePayload();
      const parts = splitSiteDocument(payload);
      const transfer: SiteUpload = { id: 'upload-1', action, payload, parts };
      expect(nextSiteUploadAction(transfer)?.action).toBe('site_upload_begin');
      expect(nextSiteUploadAction(transfer, { id: 'old', next: parts.length, state: 'complete' })?.action).toBe('site_upload_begin');
      for (let next = 0; next < parts.length; next++) {
        expect(nextSiteUploadAction(transfer, { id: transfer.id, next, state: 'receiving' })).toEqual({ key: `part:${next}`, action: 'site_upload_part', payload: { upload_id: transfer.id, index: next, part: parts[next] } });
      }
      expect(nextSiteUploadAction(transfer, { id: transfer.id, next: parts.length, state: 'receiving' })?.action).toBe('site_upload_commit');
      expect(nextSiteUploadAction(transfer, { id: transfer.id, next: parts.length, state: 'complete' })).toBeNull();
      expect(nextSiteUploadAction(transfer, { id: transfer.id, next: 1, state: 'error' })).toBeNull();
      expect(nextSiteUploadAction(transfer, { id: transfer.id, next: -1, state: 'receiving' })).toBeNull();
      expect(nextSiteUploadAction(transfer, { id: transfer.id, next: parts.length + 1, state: 'receiving' })).toBeNull();
    });
  }
  test('acknowledging a long document preserves newer local edits and the revision baseline', () => {
    const payload = makePayload();
    const base = { ...payload, blocks: [] };
    const incoming = { ...payload, revision: 2 };
    expect(revisionDecision(base, { ...payload, title: 'Новые изменения', invalidMarkup: false }, incoming, payload)).toBe('preserve');
    expect(revisionDecision(base, { ...payload, title: 'Новые изменения', invalidMarkup: false }, { ...incoming, title: 'Другой черновик' }, payload)).toBe('conflict');
  });
});
