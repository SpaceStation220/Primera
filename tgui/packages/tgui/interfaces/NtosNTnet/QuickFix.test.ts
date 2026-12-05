import { describe, expect, test } from 'bun:test';

import { parseMarkup, type MarkupFailure } from './Markup';
import { getMarkupHint } from './MarkupHints';
import { applyQuickFix, getQuickFixes, mapQuickFixPosition, quickFixPreview } from './QuickFix';

function failure(source: string): MarkupFailure {
  const parsed = parseMarkup(source);
  if (parsed.ok) throw new Error('Expected invalid markup');
  return parsed;
}
function repair(source: string, index = 0): string {
  const fixes = getQuickFixes(source, failure(source));
  expect(fixes.length > index).toBe(true);
  const result = applyQuickFix(source, fixes[index]);
  if (result === null) throw new Error('Expected verified repair');
  return result;
}

describe('NTnet structured diagnostics and Quick Fix', () => {
  test('short and long closing markers in price and table blocks', () => {
    for (const kind of ['price', 'table']) {
      for (const marker of ['::', '::::']) {
        const source = `:::${kind}\n| Бургер | 35 |\n| Кофе | 10 |\n${marker}`;
        const result = failure(source);
        expect(result.diagnostic.code).toBe('invalid-closer');
        expect(result.line).toBe(4);
        expect(source.slice(result.diagnostic.from, result.diagnostic.to)).toBe(marker);
        expect(getMarkupHint(result.error).explanation.includes('двоеточий')).toBe(true);
        expect(repair(source)).toBe(`${source.slice(0, -marker.length)}:::`);
        expect(parseMarkup(repair(source)).ok).toBe(true);
      }
    }
  });

  test('sequential malformed grids and later independent formatting error', () => {
    const source = ':::price\n| A | 1 |\n::\n\n:::table\n| B | C |\n::\n\n**Later';
    const first = repair(source);
    expect(first).toBe(source.replace('\n::\n', '\n:::\n'));
    expect(failure(first).line).toBe(7);
    const second = repair(first);
    expect(failure(second).diagnostic.code).toBe('unclosed-format');
    expect(parseMarkup(repair(second)).ok).toBe(true);
  });

  test('valid literal colons and encoded grid contents remain valid', () => {
    for (const source of ['::', 'Обычный текст ::', ':::p\n::\n:::', ':::info\n::\n:::', ':::table\n| :: | :::: |\n:::', ':::price {"encoding":"text"}\n::\\t10\n:::', ':::price\n\t\n:::', ':::price\n  \n:::']) {
      expect(parseMarkup(source).ok).toBe(true);
    }
    const ambiguous = ':::price\n| A | 1 |\n::\n| B | 2 |\n:::';
    expect(getQuickFixes(ambiguous, failure(ambiguous))).toEqual([]);
  });

  test('text-block closing typo offers a choice without discarding literal colons', () => {
    const source = ':::info\nТекст\n::';
    const result = failure(source);
    expect(result.diagnostic.code).toBe('invalid-closer');
    expect(result.line).toBe(3);
    expect(getQuickFixes(source, result).length).toBe(2);
    expect(repair(source)).toBe(`${source}:`);
    const literal = repair(source, 1);
    expect(literal).toBe(`${source}\n:::`);
    const parsed = parseMarkup(literal);
    if (!parsed.ok) throw new Error(parsed.error);
    expect(parsed.blocks[0].text).toBe('Текст\n::');
  });

  test('missing closing block at EOF; refuse ambiguous opener in body', () => {
    const source = ':::info\nТекст';
    expect(failure(source).diagnostic.code).toBe('unclosed-block');
    expect(repair(source)).toBe(`${source}\n:::`);
    const ambiguous = ':::info\nТекст\n:::p\nДругой текст';
    expect(getQuickFixes(ambiguous, failure(ambiguous))).toEqual([]);
  });

  test('ranges are UTF-16 offsets including CRLF and non-BMP text', () => {
    const source = '# 🙂\r\n\r\n:::price\r\n| Кофе | 10 |\r\n::';
    const result = failure(source);
    expect(result.line).toBe(5);
    expect(result.diagnostic.from).toBe(source.length - 2);
    expect(result.diagnostic.to).toBe(source.length);
    expect(repair(source)).toBe(`${source}:`);
  });

  test('inline closing respects masks, overlays and literal terminal characters', () => {
    const cases = ['**Текст', '***Текст', '++Текст+', '\\s{1}Текст', '\\m{f}Текст'];
    for (const source of cases) {
      const result = failure(source);
      expect(result.diagnostic.code).toBe('unclosed-format');
      const corrected = parseMarkup(repair(source));
      if (!corrected.ok) throw new Error(corrected.error);
      expect(corrected.blocks[0].text).toBe(source === '++Текст+' ? 'Текст+' : 'Текст');
    }
    const ambiguous = '**Текст\\';
    // Closing after a literal backslash would change the existing content.
    expect(getQuickFixes(ambiguous, failure(ambiguous))).toEqual([]);
  });

  test('independent errors inside a list or different table cells can be fixed in order', () => {
    for (const source of ['- **A\n- *B', ':::price\n| **A | *B |\n:::']) {
      const first = repair(source);
      expect(failure(first).diagnostic.code).toBe('unclosed-format');
      expect(parseMarkup(repair(first)).ok).toBe(true);
    }
  });

  test('JSON repairs are local and verified, including syntax inside strings', () => {
    for (const [bad, good] of [
      ['{"variant":"success",}', '{"variant":"success"}'],
      ['{variant:"success"}', '{"variant":"success"}'],
      ['{"variant":success}', '{"variant":"success"}'],
      ['{"variant":"success"', '{"variant":"success"}'],
      ['{"infoTitle":"literal ,} {variant: x",}', '{"infoTitle":"literal ,} {variant: x"}'],
    ]) {
      const source = `:::info ${bad}\nТекст\n:::`;
      expect(failure(source).diagnostic.code).toBe('invalid-json');
      expect(repair(source)).toBe(`:::info ${good}\nТекст\n:::`);
    }
    const ambiguous = ':::info {"variant":"success\nТекст\n:::';
    expect(getQuickFixes(ambiguous, failure(ambiguous))).toEqual([]);
  });

  test('parameter values are explicit choices; precise key/value range', () => {
    const source = ':::info {"infoTitle":"variant: error","variant":"error"}\nТекст\n:::';
    const result = failure(source);
    expect(result.diagnostic.code).toBe('invalid-parameter');
    expect(result.diagnostic.parameter).toBe('variant');
    expect(source.slice(result.diagnostic.from, result.diagnostic.to)).toBe('"error"');
    const fixes = getQuickFixes(source, result);
    expect(fixes.length).toBe(4);
    for (const fix of fixes) {
      expect(parseMarkup(applyQuickFix(source, fix)!).ok).toBe(true);
      expect(applyQuickFix(source, fix)?.includes('"infoTitle":"variant: error"')).toBe(true);
    }
    const typo = ':::info {"varaint":"success"}\nТекст\n:::';
    expect(repair(typo)).toBe(typo.replace('varaint', 'variant'));
    const unknown = ':::info {"other":"important user text"}\nТекст\n:::';
    expect(getQuickFixes(unknown, failure(unknown))).toEqual([]);
  });

  test('table structure, missing cells and separator vs actual content', () => {
    const price = ':::price\n| Кофе |\n:::';
    expect(failure(price).diagnostic.code).toBe('grid-structure');
    expect(repair(price)).toBe(':::price\n| Кофе | |\n:::');
    const table = '| A | B | C |\n| --- | --- |\n| X | Y | Z |';
    expect(failure(table).line).toBe(2);
    expect(parseMarkup(repair(table)).ok).toBe(true);
    const content = ':::price\n| A\\nB | 10 |\n:::';
    expect(failure(content).diagnostic.code).toBe('grid-content');
    expect(failure(content).line).toBe(2);
    expect(getQuickFixes(content, failure(content))).toEqual([]);
  });

  test('a broken fence can expose independent body errors; limits still block unsafe fixes', () => {
    const bad = ':::price\n| A |\n::';
    const closed = repair(bad);
    expect(failure(closed).diagnostic.code).toBe('grid-structure');
    expect(parseMarkup(repair(closed)).ok).toBe(true);
    const cellLimit = `:::price\n| A | ${'x'.repeat(41)} |\n:::`;
    expect(failure(cellLimit).diagnostic.code).toBe('limit');
    expect(failure(cellLimit).line).toBe(2);
    const limit = 'x'.repeat(1501);
    expect(failure(limit).diagnostic.code).toBe('limit');
    expect(getQuickFixes(limit, failure(limit))).toEqual([]);
    const body = `${Array.from({ length: 40 }, () => '# A').join('\n')}\n\n:::p\nX`;
    expect(getQuickFixes(body, failure(body))).toEqual([]);
  });

  test('repair JSON syntax before an independent body error', () => {
    const source = ':::price {"align":"center",}\n| **A | 10 |\n:::';
    // JSON correction reveals the inline error; no body text changes.
    const corrected = repair(source);
    expect(corrected).toBe(source.replace(',}', '}'));
    expect(failure(corrected).diagnostic.code).toBe('unclosed-format');
    // Align is not a valid price parameter, so a later repair must not
    // silently remove it to make the document pass.
    const fixedInline = repair(corrected);
    expect(failure(fixedInline).diagnostic.parameter).toBe('align');
    expect(getQuickFixes(fixedInline, failure(fixedInline))).toEqual([]);
    const validHeader = ':::info {"variant":"success",}\n**A\n:::';
    expect(parseMarkup(repair(repair(validHeader))).ok).toBe(true);
  });

  test('stale or tampered edit is refused; preview and unchanged suffix/prefix', () => {
    const source = '# A\n\n:::price\n| A | 1 |\n::\n\n| B | 2 |';
    // A following grid row makes the intended block boundary ambiguous.
    expect(getQuickFixes(source, failure(source))).toEqual([]);
    const safe = '# A\n\n:::price\n| A | 1 |\n::\n\n:::p\nB\n:::';
    const fix = getQuickFixes(safe, failure(safe))[0];
    expect(applyQuickFix(`${safe}\n`, fix)).toBeNull();
    expect(applyQuickFix(safe, { ...fix, from: -1 })).toBeNull();
    expect(applyQuickFix(safe, { ...fix, replacement: 'x' })).toBeNull();
    const next = applyQuickFix(safe, fix)!;
    expect(next.slice(0, fix.from)).toBe(safe.slice(0, fix.from));
    expect(next.slice(fix.from + fix.replacement.length)).toBe(safe.slice(fix.to));
    expect(quickFixPreview(safe, fix).after.includes(':::')).toBe(true);
    expect(mapQuickFixPosition(safe.length, fix)).toBe(next.length);
  });
});
