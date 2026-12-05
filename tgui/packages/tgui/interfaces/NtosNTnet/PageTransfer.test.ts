import { describe, expect, test } from 'bun:test';
import type { SiteBlock } from './BlockData';
import { applyImportedPage, createEditorState, editBlock, serializeBlocks } from './EditorState';
import { equalMarkupBlocks, serializeMarkup } from './Markup';
import { analyzePage, detectPageFormat, exportPage, importPage, type PageFormat, planPageImport } from './PageTransfer';
import { applyQuickFix, getQuickFixes } from './QuickFix';
import { formatMask } from './RichText';

const native: SiteBlock[] = [
  { type: 'h1', text: 'Орбита', align: 'center', format: '111111' },
  { type: 'h2', text: 'Меню' },
  { type: 'p', text: 'A ** B [C] <D> 🚀', align: 'right', format: '0123456789abcdef0' },
  { type: 'list', text: 'А\n\nБ', listStyle: 'number' },
  { type: 'hr', text: '' },
  { type: 'price', text: 'Кофе\t10\n\t' },
  { type: 'table', text: 'A\tB\nC\t', header: 'hide', format: '123450' },
  { type: 'info', text: 'Открыто', variant: 'success', infoTitle: 'Смена', align: 'left' },
  { type: 'quote', text: 'Хорошо', author: 'Повар' },
  { type: 'spacer', text: '', spacing: 'large' },
  { type: 'p', text: '' },
];
// Compute the arbitrary-mask fixture from code points, not UTF-16 length.
native[2].format = Array.from(native[2].text, (_, i) => (i % 16).toString(16)).join('');
function imported(source: string, format: PageFormat) {
  const result = importPage(source, format);
  if (!result.ok) throw new Error(result.error);
  return result;
}
function exported(blocks: SiteBlock[], format: PageFormat) {
  const result = exportPage(blocks, format);
  if (!result.ok) throw new Error(result.error);
  return result;
}
const bad = (source: string, format: PageFormat) => expect(importPage(source, format).ok).toBe(false);

describe('Page transfer: detection and native', () => {
  test('plain symbols do not imply markup; empty is plain', () => {
    for (const text of ['', '2 < 3 [abc] * -', 'C++ and a_b', 'Привет 🚀']) expect(detectPageFormat(text).format).toBe('plain');
  });
  test('recognizes native special blocks and underline', () => {
    for (const text of [':::price\n| A | B |\n:::', '++Привет++', '\\m{f}A\\m{0}']) expect(detectPageFormat(text).format).toBe('ntnet');
  });
  test('recognizes HTML and BBCode', () => {
    expect(detectPageFormat('<h1>Привет</h1>').format).toBe('html');
    expect(detectPageFormat('[b]Привет[/b]').format).toBe('bbcode');
    expect(detectPageFormat('[p]Привет[/p]').format).toBe('bbcode');
    expect(detectPageFormat('<pre>Привет</pre>').format).toBe('html');
  });
  test('shared Markdown/native syntax reports compatibility', () => {
    const result = detectPageFormat('# Орбита\n\n**Меню**');
    expect(result.candidates).toEqual(['markdown', 'ntnet']);
    expect(result.format).toBe('markdown');
  });
  test('ambiguous underscores and mixed documents require choice', () => {
    expect(analyzePage('__Привет__', 'auto').ok).toBe(false);
    expect(analyzePage('<p>HTML</p>\n[b]BB[/b]', 'auto').ok).toBe(false);
    expect(analyzePage('__Привет__', 'discord').ok).toBe(true);
  });
  test('all native types, optional fields, empty blocks and masks round trip', () => {
    const output = exported(native, 'ntnet');
    expect(output.warnings).toEqual([]);
    expect(equalMarkupBlocks(imported(output.text, 'ntnet').blocks, native)).toBe(true);
  });
  test('native diagnostics and existing Quick Fix remain usable', () => {
    const source = ':::price\n| A | B |\n::';
    const result = importPage(source, 'ntnet');
    if (result.ok || !result.failure) throw new Error('Expected structured failure');
    expect(result.failure.line).toBe(3);
    const fixes = getQuickFixes(source, result.failure);
    expect(fixes.length > 0).toBe(true);
    expect(importPage(applyQuickFix(source, fixes[0])!, 'ntnet').ok).toBe(true);
  });
  test('native Unicode and CRLF', () => expect(imported('# 🚀\r\n\r\n**я**', 'ntnet').blocks).toEqual([{ type: 'h1', text: '🚀' }, { type: 'p', text: 'я', format: '1' }]));
});

describe('Page transfer: Markdown and Discord', () => {
  test('headings, four inline constructs, escapes and Cyrillic', () => {
    const result = imported('# Орбита\n\n### Меню\n\n**А** __Б__ _В_ ~~Г~~ ***Д*** \\* 🚀', 'markdown');
    expect(result.blocks[1]).toEqual({ type: 'h2', text: 'Меню' });
    expect(result.blocks[2].text).toBe('А Б В Г Д * 🚀');
    expect(formatMask(result.blocks[2].text, result.blocks[2].format)).toBe('1010208030000');
    expect(result.warnings.length > 0).toBe(true);
  });
  test('Discord underscores mean underline, not bold', () => {
    expect(imported('__X__', 'markdown').blocks[0].format).toBe('1');
    expect(imported('__X__', 'discord').blocks[0].format).toBe('4');
    expect(imported('___X___', 'discord').blocks[0].format).toBe('6');
  });
  test('lists, quote, rule and table cell formatting', () => {
    const blocks = imported('- А\n- **Б**\n\n1. X\n2. Y\n\n> Цитата\n\n---\n\n| A | B |\n| --- | --- |\n| **C** | |', 'markdown').blocks;
    expect(blocks.map((block) => block.type)).toEqual(['list', 'list', 'quote', 'hr', 'table']);
    expect(blocks[1].listStyle).toBe('number');
    expect(blocks[4]).toEqual({ type: 'table', text: 'A\tB\nC\t', format: '000010' });
  });
  test('malformed row width is not silently padded or truncated', () => {
    bad('| A | B |\n| --- | --- |\n| x | y | z |', 'markdown');
    bad('| A | B |\n| --- | --- |\n| x |', 'markdown');
  });
  test('links/images and code preserved inertly', () => {
    const result = imported('[ссылка](https://example.test) ![кот](https://example.test/a.png) `&amp; <b>`\n\n```js\nalert(1)\n```', 'markdown');
    expect(result.blocks[0].text.includes('https://example.test/a.png')).toBe(true);
    expect(result.blocks[0].text.includes('&amp; <b>')).toBe(true);
    expect(result.blocks[1].text).toBe('alert(1)');
    expect(result.warnings.length >= 3).toBe(true);
  });
  test('nested lists and tasks preserve content with warnings', () => {
    const result = imported('- [x] A\n  - B\n- C', 'markdown');
    expect(result.blocks[0].text.includes('[x] A')).toBe(true);
    expect(result.blocks[0].text.includes('B')).toBe(true);
    expect(result.warnings.length > 0).toBe(true);
  });
  test('embedded HTML is inert literal text', () => {
    const result = imported('Обычный <img src="https://example.test/x"> текст', 'markdown');
    expect(result.blocks[0].text.includes('<img')).toBe(true);
    expect(result.warnings.length > 0).toBe(true);
  });
  test('reference definitions rejected instead of losing their text', () => bad('[x]: https://example.test\n\n[x]', 'markdown'));
  test('pathological Markdown is rejected', () => bad('*'.repeat(5000), 'markdown'));
});

describe('Page transfer: BBCode and HTML', () => {
  test('BBCode nested case-insensitive styles and paragraph boundaries', () => {
    const blocks = imported('[B][i]X[/i][/B]\n\n[u]Y[/u] [s]Z[/s]', 'bbcode').blocks;
    expect(blocks).toEqual([{ type: 'p', text: 'X', format: '3' }, { type: 'p', text: 'Y Z', format: '408' }]);
  });
  test('BBCode quote, headings, alignment, lists, and grid', () => {
    const blocks = imported('[center][h1]Орбита[/h1][/center]\n[quote=Автор]Привет[/quote]\n[list=1]\n[*]А\n[*]Б\n[/list]\n[table][tr][th]A[/th][th]B[/th][/tr][tr][td][b]X[/b][/td][td][/td][/tr][/table]\n[hr]', 'bbcode').blocks;
    expect(blocks[0]).toEqual({ type: 'h1', text: 'Орбита', align: 'center' });
    expect(blocks[1]).toEqual({ type: 'quote', text: 'Привет', author: 'Автор' });
    expect(blocks[2]).toEqual({ type: 'list', text: 'А\nБ', listStyle: 'number' });
    expect(blocks[3]).toEqual({ type: 'table', text: 'A\tB\nX\t', format: '000010' });
    expect(blocks[4].type).toBe('hr');
  });
  test('BBCode unknown tags and code remain text, invalid nesting rejected', () => {
    const result = imported('[unknown]X[/unknown] [code][b]Y[/b][/code] [color=red]Z[/color]', 'bbcode');
    expect(result.blocks[0].text).toBe('[unknown]X[/unknown] [b]Y[/b] Z');
    expect(result.warnings.length >= 3).toBe(true);
    bad('[b][i]X[/b][/i]', 'bbcode');
    bad('[b]X', 'bbcode');
  });
  test('HTML headings, text, alignment, nested masks and entities', () => {
    const result = imported('<h1>Орбита</h1><h4>Меню</h4><p style="text-align:center"><strong><em>X</em></strong> <span style="text-decoration:underline line-through">Y</span> &amp; &#x1F680; &lt;b&gt;</p>', 'html');
    expect(result.blocks[1].type).toBe('h2');
    expect(result.blocks[2].text).toBe('X Y & 🚀 <b>');
    expect(result.blocks[2].align).toBe('center');
    expect(result.blocks[2].format?.slice(0, 3)).toBe('30c');
  });
  test('HTML lists, br, quote and separator', () => {
    const blocks = imported('<div><p>A<br>B</p><ol><li>X</li><li>Y</li></ol><blockquote>Q</blockquote><hr></div>', 'html').blocks;
    expect(blocks).toEqual([{ type: 'p', text: 'A\nB' }, { type: 'list', text: 'X\nY', listStyle: 'number' }, { type: 'quote', text: 'Q' }, { type: 'hr', text: '' }]);
  });
  test('HTML tables with and without visible headers', () => {
    const blocks = imported('<table><thead><tr><th>A</th><th>B</th></tr></thead><tbody><tr><td><u>X</u></td><td></td></tr></tbody></table><table><tr><td>C</td><td>D</td></tr></table>', 'html').blocks;
    expect(blocks[0]).toEqual({ type: 'table', text: 'A\tB\nX\t', format: '000040' });
    expect(blocks[1]).toEqual({ type: 'table', text: '\t\nC\tD', header: 'hide' });
  });
  test('merged and multiline cells are rejected', () => {
    bad('<table><tr><td colspan="2">X</td></tr></table>', 'html');
    bad('<table><tr><td>X<br>Y</td><td>Z</td></tr></table>', 'html');
  });
  test('HTML dangerous elements excluded; all URLs remain inert strings', () => {
    const result = imported('<p onclick="alert(1)" style="background:url(https://example.test/x)">A</p><script>hiddenScript()</script><iframe src="https://example.test/frame">hiddenFrame</iframe><svg><script>hiddenSVG()</script></svg><style>hiddenCSS</style><link href="https://example.test/css"><form>hiddenForm</form><img src="https://example.test/img" alt="pic" onerror="x"><a href="javascript:alert(1)">L</a><p>&lt;script&gt;literal&lt;/script&gt;</p>', 'html');
    const text = result.blocks.map((block) => block.text).join('\n');
    for (const secret of ['hiddenScript', 'hiddenFrame', 'hiddenSVG', 'hiddenCSS', 'hiddenForm']) expect(text.includes(secret)).toBe(false);
    expect(text.includes('https://example.test/img')).toBe(true);
    expect(text.includes('<script>literal</script>')).toBe(true);
    expect(result.warnings.length > 5).toBe(true);
  });
  test('malformed HTML, Unicode and excessive nesting rejected', () => {
    bad('<p><b>A</p>', 'html');
    bad('<p>&#xD800;</p>', 'html');
    bad(`${'<div>'.repeat(40)}A${'</div>'.repeat(40)}`, 'html');
    bad(`${'[b]'.repeat(40)}A${'[/b]'.repeat(40)}`, 'bbcode');
  });
  test('attribute names cannot pollute prototypes', () => {
    const result = imported('<p __proto__="x" constructor="x">A</p>', 'html');
    expect(result.blocks[0].text).toBe('A');
    expect(result.warnings.length).toBe(2);
    expect(({} as Record<string, unknown>).polluted).toBeUndefined();
  });
});

describe('Page transfer: literal text, exports and atomic import', () => {
  test('plain text keeps literal syntax, CRLF and single LF', () => {
    expect(imported('**X**\r\n[b]Y[/b]\r\n<p>Z</p>\r\n\r\n🚀', 'plain').blocks).toEqual([{ type: 'p', text: '**X**\n[b]Y[/b]\n<p>Z</p>' }, { type: 'p', text: '🚀' }]);
  });
  test('all formats export supported visible content', () => {
    const blocks: SiteBlock[] = [{ type: 'h1', text: 'Орбита' }, { type: 'p', text: 'А Б', format: '102' }, { type: 'list', text: 'X\nY' }, { type: 'quote', text: 'Q' }, { type: 'table', text: 'A\tB\nX\t' }, { type: 'hr', text: '' }];
    for (const format of ['ntnet', 'markdown', 'discord', 'bbcode', 'html'] as const) expect(equalMarkupBlocks(imported(exported(blocks, format).text, format).blocks, blocks)).toBe(true);
    expect(exported(blocks, 'plain').text.includes('Орбита')).toBe(true);
  });
  test('literal special characters and entities round trip', () => {
    const blocks: SiteBlock[] = [{ type: 'p', text: 'Literal ** [b] &amp; <p> | \\ 🚀' }];
    for (const format of ['markdown', 'discord', 'bbcode', 'html'] as const) expect(imported(exported(blocks, format).text, format).blocks[0].text).toBe(blocks[0].text);
  });
  test('export HTML is escaped and has no active user markup', () => {
    const output = exported([{ type: 'p', text: '<script>alert(1)</script><img src=x onerror=y>' }], 'html');
    expect(output.text.includes('<script>')).toBe(false);
    expect(output.text.includes('<img')).toBe(false);
    expect(output.text.includes('&lt;script&gt;')).toBe(true);
  });
  test('loss warnings for special blocks and hidden header', () => {
    const blocks = native.filter((block) => ['price', 'table', 'info', 'spacer', 'quote'].includes(block.type));
    for (const format of ['markdown', 'discord', 'bbcode', 'html', 'plain'] as const) {
      const output = exported(blocks, format);
      expect(output.warnings.length > 0).toBe(true);
      expect(output.text.includes('Кофе')).toBe(true);
      expect(output.text.includes('Открыто')).toBe(true);
    }
  });
  test('unrepresentable Markdown masks do not add visible delimiters', () => {
    const output = exported([{ type: 'p', text: ' A ', format: '111' }], 'markdown');
    expect(output.text).toBe(' A ');
    expect(output.warnings.length > 0).toBe(true);
  });
  test('literal data and warning for unsupported formatting', () => {
    expect(exported([{ type: 'p', text: 'X', format: '4' }], 'markdown').warnings.length > 0).toBe(true);
    expect(imported(exported([{ type: 'p', text: 'X', format: '4' }], 'discord').text, 'discord').blocks[0].format).toBe('4');
    const quote: SiteBlock[] = [{ type: 'quote', text: 'X', author: '"A [B]"' }];
    expect(equalMarkupBlocks(imported(exported(quote, 'bbcode').text, 'bbcode').blocks, quote)).toBe(true);
  });
  test('limits enforced without truncation', () => {
    bad('X'.repeat(1501), 'plain');
    bad(Array(41).fill('X').join('\n\n'), 'plain');
    bad(Array(9).fill('X'.repeat(1500)).join('\n\n'), 'plain');
    bad('X'.repeat(256001), 'ntnet');
    bad('X'.repeat(128001), 'html');
    bad(String.fromCharCode(0xd800), 'plain');
    bad(`| A | B |\n| --- | --- |\n| ${'X'.repeat(101)} | Y |`, 'markdown');
  });
  test('append validates combined limit and leaves current immutable', () => {
    const current: SiteBlock[] = Array.from({ length: 40 }, () => ({ type: 'p', text: 'A' }));
    expect(() => planPageImport(current, [{ type: 'p', text: 'B' }], 'append')).toThrow();
    expect(current.length).toBe(40);
    expect(planPageImport(current, [{ type: 'p', text: 'B' }], 'replace')).toEqual([{ type: 'p', text: 'B' }]);
  });
  test('append preserves IDs, formatting and collapsed state, replace remounts grids', () => {
    const base = [{ type: 'table', text: 'A\tB\nX\tY', format: '1000000' }] satisfies SiteBlock[];
    const old = editBlock(createEditorState(base), 0, { collapsed: true });
    const added = planPageImport(base, [{ type: 'p', text: 'Z' }], 'append');
    const next = applyImportedPage(old, added, 'append', 1);
    expect(next.blocks[0]).toEqual(old.blocks[0]);
    expect(next.blocks[1].editorId).toBe(1);
    const replacement = [{ type: 'table', text: 'A\tB\nX\tY\nZ\tW' }] satisfies SiteBlock[];
    const replaced = applyImportedPage(next, replacement, 'replace', 2);
    expect(replaced.blocks[0].editorId).toBe(2);
    expect(serializeBlocks(replaced)).toEqual(replacement);
  });
  test('native generative round trips with Unicode, masks and empty blocks', () => {
    for (let n = 0; n < 100; n++) {
      const text = 'А🚀 *|\n\\'.repeat(1 + n % 10);
      const blocks: SiteBlock[] = [{ type: 'p', text, format: Array.from(text, (_, i) => ((n + i * 7) % 16).toString(16)).join('') }, { type: 'p', text: '' }];
      expect(equalMarkupBlocks(imported(exported(blocks, 'ntnet').text, 'ntnet').blocks, blocks)).toBe(true);
    }
  });
  test('native imported block models serialize identically', () => {
    const source = serializeMarkup(native);
    expect(exported(imported(source, 'ntnet').blocks, 'ntnet').text).toBe(source);
  });
});
