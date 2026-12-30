import { describe, expect, test } from 'bun:test';
import { renderToStaticMarkup } from 'react-dom/server';

import type { SiteBlock } from './BlockData';
import { RichTextView } from './RichTextView';
import { SiteView } from './Shared';

function renderSite(blocks: SiteBlock[]) {
  return renderToStaticMarkup(
    <SiteView title="Орбита" category="Заведения" owner="Повар" blocks={blocks} />,
  );
}

describe('NTnet published rich text', () => {
  test('combines all four styles without interpreting user markup', () => {
    const html = renderToStaticMarkup(<RichTextView text="<script>" format="ffffffff" />);
    expect(html).toContain('font-weight:700');
    expect(html).toContain('font-style:italic');
    expect(html).toContain('text-decoration:underline line-through');
    expect(html).toContain('&lt;script&gt;');
    expect(html).not.toContain('<script>');
  });

  test('legacy info blocks and explicitly empty titles render without service labels', () => {
    const html = renderSite([
      { type: 'info', text: 'Нет кофе', variant: 'warning' },
      { type: 'info', text: 'Открыто', variant: 'success', infoTitle: '' },
    ]);
    expect(html).toContain('Нет кофе');
    expect(html).toContain('Открыто');
    expect(html).not.toContain('Предупреждение');
    expect(html).not.toContain('Успешное сообщение');
    expect(html).toContain('var(--color-average, currentColor)');
    expect(html).toContain('var(--color-good, currentColor)');
  });

  test('custom info titles are literal text and title-only blocks are visible', () => {
    const html = renderSite([{ type: 'info', text: '', infoTitle: '<b>Меню</b>', variant: 'warning' }]);
    expect(html).toContain('&lt;b&gt;Меню&lt;/b&gt;');
    expect(html).not.toContain('<b>Меню</b>');
    expect(html).not.toContain('На этой странице пока нет содержимого');
  });

  test('list, price and table cells retain their independent text styles', () => {
    const html = renderSite([
      { type: 'list', text: 'A\nB', format: '102', listStyle: 'number' },
      { type: 'price', text: 'Кофе\t5', format: '888801' },
      { type: 'table', text: 'A\tB\nC\tD', format: '1000402' },
    ]);
    expect(html).toContain('<ol');
    expect(html).toContain('text-decoration:line-through">Кофе');
    expect(html).toContain('font-weight:700">5');
    expect(html).toContain('text-decoration:underline">C');
    expect(html).toContain('font-style:italic">D');
  });
});
