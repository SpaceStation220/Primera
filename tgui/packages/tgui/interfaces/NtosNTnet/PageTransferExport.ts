import { canAlign, type SiteBlock } from './BlockData';
import { formatMask, formattedGrid, formattedLines, styledRuns } from './RichText';
import type { PageFormat, Rich, Warning } from './PageTransferData';
import { readMarkdownInline } from './PageTransferMarkdown';

const htmlEscape = (value: string) => value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
// BBCode has no universal escape syntax. This profile uses literal numeric
// entities for brackets; the importer decodes them only in text/parameters.
const bbEscape = (value: string) => value.replace(/&/g, '&amp;').replace(/\[/g, '&#91;').replace(/\]/g, '&#93;');
const mdEscape = (value: string) => value.replace(/[!"#$%&'()*+,\-./:;<=>?@[\\\]^_`{|}~]/g, '\\$&');
function wrapTags(text: string, mask: number, html: boolean) {
  const tags = html ? ['strong', 'em', 'u', 's'] : ['b', 'i', 'u', 's'];
  const open = html ? '<' : '[';
  const close = html ? '>' : ']';
  for (let index = 3; index >= 0; index--) {
    if (mask & (1 << index)) text = `${open}${tags[index]}${close}${text}${open}/${tags[index]}${close}`;
  }
  return text;
}
function inline(value: Rich, format: PageFormat, warn: Warning): string {
  if (format === 'plain') {
    if (value.format && /[1-9a-f]/.test(value.format)) warn('Начертания текста не сохраняются в обычном тексте.');
    return value.text;
  }
  const html = format === 'html';
  const bb = format === 'bbcode';
  if (html || bb) {
    if (bb && /[[\]&]/.test(value.text)) warn('Буквальные скобки и амперсанды BBCode экранированы сущностями; некоторые форумы могут показывать их буквально.');
    return styledRuns(value.text, value.format).map((run) => wrapTags(html ? htmlEscape(run.text).replace(/\n/g, '<br>') : bbEscape(run.text), run.mask, html)).join('');
  }
  const discord = format === 'discord';
  // Keep the delimiter stack common prefix for adjacent masks. Markdown
  // cannot express every arbitrary overlap; round-trip verification adds an
  // explicit warning when the external syntax cannot preserve a style.
  const markers = ['**', '*', '__', '~~'];
  let previous: number[] = [];
  let result = '';
  for (const run of styledRuns(value.text, value.format)) {
    if (!discord && (run.mask & 4)) warn('Подчёркивание не поддерживается обычным Markdown.');
    const bits = [0, 1, 2, 3].filter((bit) => (run.mask & (1 << bit)) && (bit !== 2 || discord));
    let common = 0;
    while (common < bits.length && common < previous.length && bits[common] === previous[common]) common++;
    result += previous.slice(common).reverse().map((bit) => markers[bit]).join('');
    result += bits.slice(common).map((bit) => markers[bit]).join('');
    result += mdEscape(run.text);
    previous = bits;
  }
  const candidate = result + previous.reverse().map((bit) => markers[bit]).join('');
  // Standard Markdown delimiters cannot always wrap whitespace or overlap.
  // If they become visible text, prefer the literal text to broken markup.
  const parsed = readMarkdownInline(candidate, discord, () => {});
  if (parsed.text !== value.text) {
    warn('Сложное форматирование фрагмента заменено обычным текстом, чтобы сохранить его содержимое.');
    return mdEscape(value.text);
  }
  if (formatMask(parsed.text, parsed.format) !== formatMask(value.text, value.format)) warn('Часть начертаний не представима в выбранном Markdown.');
  return candidate;
}
export function exportExternal(blocks: SiteBlock[], format: PageFormat, warn: Warning) {
  const html = format === 'html';
  const bb = format === 'bbcode';
  const plain = format === 'plain';
  const md = !html && !bb && !plain;
  const tag = (name: string, body: string, attr = '') => html ? `<${name}${attr}>${body}</${name}>` : `[${name}${attr}]${body}[/${name}]`;
  const render = (value: Rich) => inline(value, format, warn);
  function align(block: SiteBlock, content: string, name: string) {
    if (block.align && block.align !== 'left' && canAlign(block.type)) {
      if (html) return tag(name, content, ` style="text-align:${block.align}"`);
      if (bb) return tag(block.align, tag(name, content));
      warn('Выравнивание блоков не сохраняется в выбранном формате.');
    }
    if (html) return tag(name, content);
    if (bb) return tag(name, content);
    return content;
  }
  if (bb) warn('Экспорт BBCode использует профиль NTnet (включая [p], [h1], [h2] и таблицы); поддержка зависит от форума.');
  if (plain) warn('Обычный текст не сохраняет визуальное форматирование и структуру блоков.');
  const result = blocks.map((block): string => {
    if (block.type === 'hr') return html ? '<hr>' : bb ? '[hr]' : '---';
    if (block.type === 'spacer') { warn('Размер отступа не сохраняется в выбранном формате.'); return ''; }
    if (block.type === 'price' || block.type === 'table') {
      let rows: Rich[][] = formattedGrid(block);
      let header = block.type === 'price' || block.header !== 'hide';
      if (block.type === 'price') {
        warn('Прайс-лист экспортирован как обычная таблица.');
        rows = [[{ text: 'Позиция' }, { text: 'Цена' }], ...rows];
      } else if (!header) {
        warn('Скрытые заголовки таблицы сохранены как видимые, чтобы не потерять данные.');
        header = true;
      }
      if (plain) return rows.map((row) => row.map(render).join('\t')).join('\n');
      if (md) return rows.map((row, i) => `| ${row.map(render).join(' | ')} |${i === 0 ? `\n| ${row.map(() => '---').join(' | ')} |` : ''}`).join('\n');
      return tag('table', rows.map((row, i) => tag('tr', row.map((cell) => tag(i === 0 && header ? 'th' : 'td', render(cell))).join(''))).join('\n'));
    }
    if (block.type === 'list') {
      const lines = formattedLines(block);
      const ordered = block.listStyle === 'number';
      if (html) return tag(ordered ? 'ol' : 'ul', lines.map((line) => tag('li', render(line))).join(''));
      if (bb) return tag('list', `\n${lines.map((line) => `[*]${render(line)}`).join('\n')}\n`, ordered ? '=1' : '');
      return lines.map((line, i) => `${ordered ? `${i + 1}.` : '-'} ${render(line)}`).join('\n');
    }
    let content = render(block);
    if (block.type === 'info') {
      warn('Информационный блок преобразован в абзац; его вариант оформления не сохраняется.');
      if (block.infoTitle !== undefined) content = `${render({ text: block.infoTitle })}${html ? '<br>' : '\n'}${content}`;
      return align(block, content, 'p');
    }
    if (block.type === 'quote') {
      if (bb && block.author && !/[\r\n]/.test(block.author)) {
        const body = tag('quote', content, `=${bbEscape(block.author).replace(/"/g, '&quot;').replace(/'/g, '&#39;')}`);
        return block.align && block.align !== 'left' ? tag(block.align, body) : body;
      }
      if (block.author) { warn('Автор цитаты сохранён как часть текста, а не отдельный параметр.'); content += `${html ? '<br>' : '\n'}— ${render({ text: block.author })}`; }
      if (md || plain) {
        if (block.align && block.align !== 'left') warn('Выравнивание цитаты не сохраняется.');
        return content.split('\n').map((line) => `> ${line}`).join('\n');
      }
      return align(block, content, html ? 'blockquote' : 'quote');
    }
    if (md && (block.type === 'h1' || block.type === 'h2')) return `${block.type === 'h1' ? '#' : '##'} ${align(block, content, block.type)}`;
    return align(block, content, block.type);
  });
  return result.join('\n\n');
}
