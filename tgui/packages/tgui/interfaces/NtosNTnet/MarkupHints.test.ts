import { describe, expect, test } from 'bun:test';

import { MARKUP_LIMIT, parseMarkup } from './Markup';
import { getMarkupHint } from './MarkupHints';

function checkExample(source: string, expected: string) {
  const result = parseMarkup(source);
  expect(result.ok).toBe(false);
  if (result.ok) throw new Error('Expected invalid markup');
  expect(result.error).toBe(expected);
  const hint = getMarkupHint(result.error);
  expect(hint.explanation.length > 0).toBe(true);
  const example = hint.example;
  if (!example) throw new Error(`Missing example for ${expected}`);
  const incorrect = parseMarkup(example.incorrect);
  expect(incorrect.ok).toBe(false);
  if (incorrect.ok) throw new Error(`Invalid example accepted for ${expected}`);
  expect(incorrect.error).toBe(expected);
  expect(parseMarkup(example.correct).ok).toBe(true);
}

describe('NTnet markup error hints', () => {
  test('unclosed formatting and invalid style masks', () => {
    checkExample('**Текст', 'Незакрытое форматирование');
    checkExample('\\m{z}Текст', 'Некорректная маска форматирования');
    expect(getMarkupHint('Незакрытое форматирование').example?.correct).toBe('**Текст**');
  });

  test('special block syntax and missing terminator', () => {
    checkExample('::: info\nТекст\n:::', 'Некорректное начало специального блока');
    checkExample(':::info\nТекст', 'Специальный блок не закрыт строкой :::');
    expect(getMarkupHint('Специальный блок не закрыт строкой :::').example?.correct.endsWith('\n:::')).toBe(true);
    checkExample(':::notice\nТекст\n:::', 'Неизвестный блок: notice');
    const unknown = getMarkupHint('Неизвестный блок: imaginary');
    expect(unknown.explanation.includes('spacer')).toBe(true);
  });

  test('JSON syntax and structure', () => {
    checkExample(':::info {variant:"success"}\nТекст\n:::', 'Параметры блока должны быть объектом JSON');
    checkExample(':::info []\nТекст\n:::', 'Некорректные параметры блока');
    checkExample(':::p {"encoding":"html"}\nТекст\n:::', 'Неизвестное кодирование блока');
    checkExample(':::p {"format":"11111"}\n**Текст**\n:::', 'Нельзя одновременно задавать маску и форматирование текста');
  });

  test('all eight supported parameters receive specific valid examples', () => {
    const cases = [
      [':::p {"align":"middle"}\nТекст\n:::', 'align'],
      [':::list {"listStyle":"ordered"}\nТекст\n:::', 'listStyle'],
      [':::table {"header":false}\n| A | B |\n:::', 'header'],
      [':::info {"variant":"error"}\nТекст\n:::', 'variant'],
      [':::spacer {"spacing":"huge"}\n:::', 'spacing'],
      [':::quote {"author":123}\nТекст\n:::', 'author'],
      [':::info {"infoTitle":true}\nТекст\n:::', 'infoTitle'],
      [':::p {"format":"1"}\nТекст\n:::', 'format'],
    ];
    for (const [source, parameter] of cases) {
      checkExample(source, `Некорректный параметр: ${parameter}`);
      expect(getMarkupHint(`Некорректный параметр: ${parameter}`).explanation.includes(parameter)).toBe(true);
    }
  });

  test('unknown parameter and inherited property names use safe generic guidance', () => {
    checkExample(':::info {"color":"green"}\nТекст\n:::', 'Некорректный параметр: color');
    const generic = getMarkupHint('Некорректный параметр: color');
    for (const key of ['constructor', '__proto__', 'toString', 'unknown']) {
      expect(getMarkupHint(`Некорректный параметр: ${key}`)).toEqual(generic);
    }
  });

  test('table rows, separators, cell contents and price list limits', () => {
    checkExample('| A | B |\n| --- | --- | --- |', 'Число столбцов в разделителе таблицы не совпадает');
    checkExample('| A | B |\n| --- | --- |\n| X |', 'Число столбцов в строке таблицы не совпадает');
    checkExample('| A | B |\n| --- | --- |\n| X\\tY | 1 |', 'Ячейка не может содержать перенос строки или табуляцию');
    checkExample(':::table\n| A |\n:::', 'Некорректная таблица: 2–4 столбца, до 20 строк данных, до 100 символов в ячейке');
    checkExample(':::price\n| X |\n:::', 'Некорректный прайс-лист: до 20 строк, название до 100 и цена до 40 символов');
  });

  test('blocks that cannot contain text', () => {
    checkExample(':::hr\nТекст\n:::', 'Этот блок не содержит текста');
  });

  test('limit hints explain actual limits without suggesting a false syntax repair', () => {
    const cases = [
      ['a'.repeat(1501), '1500'],
      [Array.from({ length: 10 }, () => 'a'.repeat(1201)).join('\n\n'), '12 000'],
      [Array.from({ length: 41 }, () => '# A').join('\n'), '40'],
      ['a'.repeat(MARKUP_LIMIT + 1), '256 000'],
      [String.fromCharCode(0), '1500'],
    ];
    for (const [source, limit] of cases) {
      const result = parseMarkup(source);
      expect(result.ok).toBe(false);
      if (result.ok) throw new Error('Expected limit violation');
      const hint = getMarkupHint(result.error);
      expect(hint.explanation.includes(limit)).toBe(true);
      expect(hint.example).toBeUndefined();
    }
  });

  test('ambiguous and unexpected errors do not claim a particular repair', () => {
    const unknown = getMarkupHint('Ошибка преобразования');
    for (const error of ['Unexpected error', 'constructor', '__proto__', '<img src=x>', '']) {
      expect(getMarkupHint(error)).toEqual(unknown);
    }
    expect(unknown.example).toBeUndefined();
    expect(unknown.explanation.includes('Не удалось однозначно')).toBe(true);
    expect(getMarkupHint('Неизвестный тип блока').example).toBeUndefined();
  });
});
