import { describe, expect, test } from 'bun:test';
import { applyMarkupTool } from './MarkupTools';
import { parseInline, parseMarkup, serializeInline } from './Markup';

function apply(value: string, start: number, end: number, tool: Parameters<typeof applyMarkupTool>[3]) {
  const result = applyMarkupTool(value, start, end, tool);
  if (!result) throw new Error('Tool rejected selection');
  return result;
}

describe('NTnet free editor tools', () => {
  test('formatting preserves selection and can be toggled', () => {
    const bold = apply('abc', 0, 3, 'bold');
    expect(bold.value).toBe('**abc**');
    expect(bold.value.slice(bold.selectFrom, bold.selectTo)).toBe('abc');
    expect(apply(bold.value, bold.selectFrom, bold.selectTo, 'bold').value).toBe('abc');
    const italic = apply(bold.value, bold.selectFrom, bold.selectTo, 'italic');
    expect(parseMarkup(italic.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'abc', format: '333' }] });
  });
  test('empty selection leaves cursor inside markup', () => {
    const edit = apply('abc', 1, 1, 'underline');
    expect(edit.value).toBe('a++++bc');
    expect(edit.selectFrom).toBe(3);
    expect(edit.selectTo).toBe(3);
  });
  test('multiline list formatting preserves structural prefixes', () => {
    const text = '- A\n- B';
    const edit = apply(text, 0, text.length, 'bold');
    expect(edit.value).toBe('- **A**\n- **B**');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'list', text: 'A\nB', format: '101' }] });
  });
  test('toolbar style overlay composes with explicit masks', () => {
    const text = '\\m{1}a\\m{2}b\\m{0}';
    const edit = apply(text, 0, text.length, 'underline');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'ab', format: '56' }] });
  });
  test('repeated formatting of several list items never accumulates style switches', () => {
    const text = '- Бургеры\n- Кофе и чай\n- Сезонные блюда';
    const original = parseMarkup(text);
    let edit = apply(text, 0, text.length, 'bold');
    expect(edit.value).toBe('- **Бургеры**\n- **Кофе и чай**\n- **Сезонные блюда**');
    const bold = edit.value;
    for (let i = 0; i < 50; i++) {
      for (const style of ['italic', 'underline', 'strike', 'bold', 'bold', 'strike', 'underline', 'italic'] as const) {
        edit = apply(edit.value, edit.selectFrom, edit.selectTo, style);
        expect(edit.value.includes('\\s{')).toBe(false);
        expect(edit.value.includes('\\m{')).toBe(false);
      }
      expect(edit.value).toBe(bold);
    }
    edit = apply(edit.value, edit.selectFrom, edit.selectTo, 'bold');
    expect(edit.value).toBe(text);
    expect(parseMarkup(edit.value)).toEqual(original);
  });
  test('redundant and cancelling service markers are removed only in touched items', () => {
    const untouched = '- \\s{2}D\\s{2}';
    const text = `- **A**\\s{1}\\s{1}\n- \\s{1}\\s{1}**B**\n${untouched}`;
    const edit = apply(text, 0, text.indexOf(untouched) - 1, 'italic');
    expect(edit.value).toBe(`- ***A***\n- ***B***\n${untouched}`);
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'list', text: 'A\nB\nD', format: '30302' }] });
  });
  test('partially intersecting ranges keep every character mask and selected Unicode text', () => {
    let edit = apply('abc🙂def', 0, 5, 'bold');
    const start = edit.value.indexOf('c');
    const end = edit.value.indexOf('e') + 1;
    edit = apply(edit.value, start, end, 'italic');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'abc🙂def', format: '1133220' }] });
    const before = edit.value;
    for (let i = 0; i < 20; i++) {
      edit = apply(edit.value, edit.selectFrom, edit.selectTo, 'underline');
      expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'abc🙂def', format: i % 2 ? '1133220' : '1177660' }] });
    }
    expect(edit.value).toBe(before);
  });
  test('existing cross-line style remains intact outside the selected characters', () => {
    const text = '**one\ntwo**';
    const edit = apply(text, text.indexOf('two'), text.indexOf('two') + 3, 'italic');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'one\ntwo', format: '1111333' }] });
    expect(edit.value.slice(edit.selectFrom, edit.selectTo)).toBe('two');
  });
  test('numbered list prefixes, blank lines, escapes and other blocks are unchanged', () => {
    const prefix = '# Заголовок\n\n';
    const text = `${prefix}1. A\\*\n2. B\n\n> untouched`;
    const edit = apply(text, prefix.length, text.indexOf('\n\n>'), 'bold');
    expect(edit.value).toBe(`${prefix}1. **A\\***\n2. **B**\n\n> untouched`);
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'h1', text: 'Заголовок' }, { type: 'list', text: 'A*\nB', listStyle: 'number', format: '1101' }, { type: 'quote', text: 'untouched' }] });
  });
  test('formatting a table cell preserves escaped pipes, other cells and whitespace', () => {
    const text = ':::price\n| ** A\\|B** | 10 |\n:::';
    const start = text.indexOf(' A');
    const edit = apply(text, start, text.indexOf('**', start), 'bold');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'price', text: ' A|B\t10' }] });
    expect(edit.value.endsWith(' | 10 |\n:::')).toBe(true);
  });
  test('empty typing pairs toggle without leaving orphan markers', () => {
    for (const style of ['bold', 'italic', 'underline', 'strike'] as const) {
      const edit = apply('abc', 1, 1, style);
      expect(parseMarkup(edit.value)).toEqual(parseMarkup('abc'));
      expect(apply(edit.value, edit.selectFrom, edit.selectTo, style).value).toBe('abc');
      const empty = apply('', 0, 0, style);
      expect(parseMarkup(empty.value).ok).toBe(true);
      expect(apply(empty.value, empty.selectFrom, empty.selectTo, style).value).toBe('');
    }
  });
  test('different empty typing styles collapse into one balanced pair without accumulation', () => {
    let text = 'abc';
    let caret = 1;
    for (let i = 0; i < 50; i++) {
      for (const style of ['bold', 'italic', 'underline', 'bold', 'strike', 'italic', 'underline', 'strike'] as const) {
        const edit = apply(text, caret, caret, style);
        text = edit.value;
        caret = edit.selectFrom;
        expect(text.length <= 17).toBe(true);
        expect(parseMarkup(text)).toEqual(parseMarkup('abc'));
      }
      expect(text).toBe('abc');
      expect(caret).toBe(1);
    }
    const bold = apply('abc', 1, 1, 'bold');
    const italic = apply(bold.value, bold.selectFrom, bold.selectTo, 'italic');
    const typed = `${italic.value.slice(0, italic.selectFrom)}X${italic.value.slice(italic.selectTo)}`;
    expect(parseMarkup(typed)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'aXbc', format: '0300' }] });
  });
  test('a valid separate paragraph remains editable when another block is unfinished', () => {
    const text = '**unfinished\n\nhello | world';
    const start = text.indexOf('hello');
    const edit = apply(text, start, text.length, 'bold');
    expect(edit.value).toBe('**unfinished\n\n**hello \\| world**');
    expect(edit.value).toBe(text.slice(0, edit.from) + edit.replacement + text.slice(edit.to));
    expect(apply(edit.value, edit.selectFrom, edit.selectTo, 'bold').value).toBe('**unfinished\n\nhello \\| world');
  });
  test('edits are one native replacement with valid UTF-16 boundaries', () => {
    const text = 'left **🙂** right';
    const from = text.indexOf('🙂');
    const edit = apply(text, from, from + 2, 'italic');
    expect(edit.value).toBe('left ***🙂*** right');
    expect(text.slice(0, edit.from) + edit.replacement + text.slice(edit.to)).toBe(edit.value);
    expect(edit.value.slice(edit.selectFrom, edit.selectTo)).toBe('🙂');
  });
  test('generated overlapping selections preserve masks and exact edit ranges', () => {
    const text = 'ABC я🙂 *|\\ #> ~++ 012345';
    const styles = ['bold', 'italic', 'underline', 'strike'] as const;
    const masks = Array.from(text, () => 0);
    let source = serializeInline(text);
    let seed = 123;
    const random = (max: number) => {
      seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
      return seed % max;
    };
    for (let i = 0; i < 250; i++) {
      const ranges: { from: number; to: number }[] = [];
      parseInline(source, (from, to) => ranges.push({ from, to }));
      const start = random(masks.length);
      const end = start + 1 + random(masks.length - start);
      const style = random(4);
      const edit = apply(source, ranges[start].from, ranges[end - 1].to, styles[style]);
      for (let j = start; j < end; j++) masks[j] ^= 1 << style;
      const format = masks.map((mask) => mask.toString(16)).join('');
      expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'p', text, ...(/[1-9a-f]/.test(format) ? { format } : {}) }] });
      expect(source.slice(0, edit.from) + edit.replacement + source.slice(edit.to)).toBe(edit.value);
      source = edit.value;
    }
  });
  test('alignment preserves other parameters and complete paragraphs', () => {
    const value = ':::quote {"author":"A"}\ntext\n:::';
    const caret = value.indexOf('text');
    const edit = apply(value, caret, caret, 'right');
    expect(parseMarkup(edit.value)).toEqual({ ok: true, blocks: [{ type: 'quote', text: 'text', align: 'right', author: 'A' }] });
    const multi = apply('a\nb\nc', 2, 2, 'center');
    expect(parseMarkup(multi.value)).toEqual({ ok: true, blocks: [{ type: 'p', text: 'a\nb\nc', align: 'center' }] });
  });
  test('structural insertion does not split a fenced block', () => {
    const value = ':::info {"variant":"success"}\nhello\n:::';
    const caret = value.indexOf('hello');
    const edit = apply(value, caret, caret, 'table');
    const parsed = parseMarkup(edit.value);
    expect(parsed.ok).toBe(true);
    if (!parsed.ok) throw new Error(parsed.error);
    expect(parsed.blocks.map((block) => block.type)).toEqual(['info', 'table']);
    expect(parsed.blocks[0].text).toBe('hello');
  });
  test('unsafe selection across control syntax or columns is not rewritten', () => {
    const text = ':::price\n| A | B |\n:::';
    expect(applyMarkupTool(text, 0, text.length, 'bold')).toBe(null);
    expect(applyMarkupTool(text, text.indexOf('A'), text.indexOf('B') + 1, 'bold')).toBe(null);
    expect(applyMarkupTool(text, text.indexOf('A'), text.indexOf('A') + 1, 'heading')).toBe(null);
  });
});
