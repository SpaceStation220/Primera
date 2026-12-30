import type { Alignment, SiteBlock } from './BlockData';
import { decodeEntities, failTransfer, gridBlock, joinRich, MAX_DEPTH, normalizeLines, rich, type Rich, textBlock, type Warning } from './PageTransferData';

// Deliberately limited, strict, inert tree parser. No DOM, browser HTML parser,
// CSS evaluation or URL handling. Unsupported tags cannot execute anything.
type Node = { tag: string; attrs: Map<string, string>; children: Node[]; text?: string };
const node = (tag: string, attrs = new Map<string, string>()): Node => ({ tag, attrs, children: [] });
const textNode = (text: string): Node => ({ ...node('#text'), text });
const htmlVoid = new Set(['area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'param', 'source', 'track', 'wbr']);
const excluded = new Set(['script', 'style', 'iframe', 'object', 'embed', 'svg', 'math', 'head', 'link', 'meta', 'base', 'form', 'input', 'button', 'select', 'textarea', 'video', 'audio', 'source', 'track', 'canvas', 'template', 'noscript']);
const blockTags = new Set(['h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'p', 'div', 'ul', 'ol', 'list', 'li', 'quote', 'blockquote', 'hr', 'table', 'pre', 'left', 'center', 'right', 'align', 'section', 'article', 'header', 'footer', 'body', 'html', 'main', 'aside']);
const known = new Set([...blockTags, 'b', 'strong', 'i', 'em', 'u', 's', 'strike', 'del', 'span', 'br', 'thead', 'tbody', 'tfoot', 'tr', 'td', 'th', 'a', 'url', 'img', 'code', 'spoiler', 'color', 'size', 'font']);
const inlineStyle: Record<string, number> = { b: 1, strong: 1, i: 2, em: 2, u: 4, s: 8, strike: 8, del: 8 };
function textOf(value: Node): string { return value.text ?? value.children.map(textOf).join(''); }
function attributes(source: string, warn: Warning) {
  const attrs = new Map<string, string>();
  let rest = source.trim();
  while (rest) {
    if (attrs.size >= 64) failTransfer('Слишком много атрибутов HTML.');
    const match = /^([a-z_:][\w:.-]*)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'`=<>]+)))?/i.exec(rest);
    if (!match) failTransfer('Некорректный синтаксис атрибутов HTML.');
    const name = match[1].toLowerCase();
    if (attrs.has(name)) failTransfer(`Повторный атрибут HTML: ${name}.`);
    attrs.set(name, decodeEntities(match[2] ?? match[3] ?? match[4] ?? '', warn));
    if (!['style', 'align', 'href', 'src', 'alt', 'title', 'start', 'rowspan', 'colspan'].includes(name)) warn(`Атрибут HTML ${name} не применяется.`);
    rest = rest.slice(match[0].length).trimStart();
  }
  return attrs;
}
function tagEnd(source: string, start: number, closing: string) {
  let quote = '';
  for (let i = start; i < source.length; i++) {
    const char = source[i];
    if (quote) { if (char === quote) quote = ''; }
    else if (char === '"' || char === "'") quote = char;
    else if (char === closing) return i;
  }
  return -1;
}
function parseTree(source: string, html: boolean, warn: Warning): Node {
  const root = node('#root');
  const stack = [root];
  const opener = html ? '<' : '[';
  const closer = html ? '>' : ']';
  let index = 0;
  const top = () => stack[stack.length - 1];
  const addText = (text: string) => {
    if (text) top().children.push(textNode(decodeEntities(text, warn)));
  };
  const push = (value: Node, isVoid: boolean) => {
    top().children.push(value);
    if (!isVoid) {
      if (stack.length > MAX_DEPTH) failTransfer('Слишком глубокая вложенность тегов.');
      stack.push(value);
    }
  };
  const closeItem = () => { if (!html && top().tag === 'li') stack.pop(); };
  while (index < source.length) {
    const start = source.indexOf(opener, index);
    if (start < 0) { addText(source.slice(index)); break; }
    addText(source.slice(index, start));
    index = start;
    if (html && source.startsWith('<!--', start)) {
      const end = source.indexOf('-->', start + 4);
      if (end < 0) failTransfer('Незакрытый HTML-комментарий.');
      warn('HTML-комментарий исключён.'); index = end + 3; continue;
    }
    if (html && /^<!doctype\s/i.test(source.slice(start, start + 12))) {
      const end = source.indexOf('>', start + 2);
      if (end < 0) failTransfer('Незакрытый DOCTYPE.');
      index = end + 1; continue;
    }
    const prefix = html ? /^<\/?[a-z]/i : /^\[\/?(?:[a-z]|\*)/i;
    if (!prefix.test(source.slice(start, start + 4))) { addText(opener); index++; continue; }
    // BBCode permits apostrophes in unquoted [quote=...] values.
    const end = html ? tagEnd(source, start + 1, closer) : source.indexOf(closer, start + 1);
    if (end < 0) failTransfer(`Незакрытый ${html ? 'HTML' : 'BBCode'}-тег.`);
    if (end - start > 4096) failTransfer('Слишком длинный тег.');
    const raw = source.slice(start + 1, end);
    const match = html ? /^(\/?)([a-z][\w:-]*)([\s\S]*)$/i.exec(raw) : /^(\/?)([a-z][\w-]*|\*)(?:=([\s\S]*))?$/i.exec(raw);
    index = end + 1;
    if (!match || (html && match[3] && !/^[\s/]/.test(match[3]))) { addText(source.slice(start, index)); continue; }
    const tag = match[2].toLowerCase();
    if (!html && tag === '*') {
      closeItem();
      if (top().tag !== 'list' || match[1]) failTransfer('Маркер [*] допустим только внутри [list].');
      push(node('li'), false); continue;
    }
    if (match[1]) {
      if (!html && tag === 'list') closeItem();
      if (html && htmlVoid.has(tag)) { warn(`Лишний закрывающий тег ${tag} исключён.`); continue; }
      if (!html && !known.has(tag) && top().tag !== tag) { warn('Неизвестный тег BBCode сохранён буквально.'); addText(source.slice(start, index)); continue; }
      if (top().tag !== tag || stack.length === 1 || (html && match[3].trim())) failTransfer(`Некорректная вложенность: закрывающий тег ${tag}.`);
      stack.pop(); continue;
    }
    const tail = match[3] || '';
    const selfClosing = html && /(?:^|\s|["'])\/\s*$/.test(tail);
    const attrs = html ? attributes(selfClosing ? tail.replace(/\/\s*$/, '') : tail, warn) : new Map(tail ? [['value', decodeEntities(tail.replace(/^(["'])([\s\S]*)\1$/, '$2'), warn)]] : []);
    if (html && excluded.has(tag)) {
      warn(`Небезопасный или служебный элемент HTML <${tag}> исключён.`);
      if (!htmlVoid.has(tag) && !(selfClosing && (tag === 'svg' || tag === 'math'))) {
        // Raw content remains inert. Require explicit close, even for script
        // with a slash: in actual HTML that is not a self-closing script.
        const close = new RegExp(`</${tag}\\s*>`, 'gi');
        close.lastIndex = index;
        const stop = close.exec(source);
        if (!stop) failTransfer(`Незакрытый исключаемый элемент HTML: ${tag}.`);
        if (stop) index = close.lastIndex;
      }
      continue;
    }
    if (!html && !known.has(tag)) {
      warn(`Неизвестный тег BBCode [${tag}] сохранён буквально.`); addText(source.slice(start, index)); continue;
    }
    if (!html && tag === 'li') closeItem();
    if (!html && (tag === 'code' || tag === 'img')) {
      const close = new RegExp(`\\[/${tag}\\]`, 'gi'); close.lastIndex = index;
      const stop = close.exec(source);
      if (!stop) failTransfer(`Незакрытый тег BBCode [${tag}].`);
      const value = node(tag, attrs);
      value.children.push(textNode(source.slice(index, stop.index)));
      push(value, true); index = close.lastIndex; continue;
    }
    if (html && selfClosing && !htmlVoid.has(tag)) failTransfer(`Для элемента ${tag} требуется явный закрывающий тег.`);
    push(node(tag, attrs), html ? htmlVoid.has(tag) : tag === 'hr' || tag === 'br');
  }
  if (stack.length !== 1) failTransfer(`Незакрытый тег ${top().tag}.`);
  return root;
}
function presentation(value: Node, warn: Warning): { mask: number; align?: Alignment } {
  let mask = Object.hasOwn(inlineStyle, value.tag) ? inlineStyle[value.tag] : 0;
  let align: Alignment | undefined;
  const requested = ['left', 'center', 'right'].includes(value.tag) ? value.tag : value.attrs.get('align') || (value.tag === 'align' ? value.attrs.get('value') : undefined);
  if (requested) {
    if (['left', 'center', 'right'].includes(requested)) align = requested as Alignment;
    else warn('Неподдерживаемое выравнивание исключено.');
  }
  for (const declaration of (value.attrs.get('style') || '').split(';')) {
    if (!declaration.trim()) continue;
    const colon = declaration.indexOf(':');
    const property = declaration.slice(0, colon).trim().toLowerCase();
    const setting = declaration.slice(colon + 1).trim().toLowerCase();
    if (property === 'text-align' && ['left', 'center', 'right'].includes(setting)) align = setting as Alignment;
    else if (property === 'font-weight' && ['bold', 'bolder', '600', '700', '800', '900'].includes(setting)) mask |= 1;
    else if (property === 'font-style' && ['italic', 'oblique'].includes(setting)) mask |= 2;
    else if (property === 'text-decoration' && /^(?:underline|line-through)(?:\s+(?:underline|line-through))*$/.test(setting)) mask |= (setting.includes('underline') ? 4 : 0) | (setting.includes('line-through') ? 8 : 0);
    else warn(`Свойство CSS ${property || '(неизвестное)'} не применяется.`);
  }
  return { mask, align };
}
export function importTags(source: string, html: boolean, warn: Warning): SiteBlock[] {
  const root = parseTree(normalizeLines(source), html, warn);
  const blocks: SiteBlock[] = [];
  function inline(value: Node, inherited = 0): Rich {
    if (value.tag === '#text') return rich(html ? (value.text || '').replace(/[\t\n\f ]+/g, ' ') : value.text || '', inherited);
    const style = presentation(value, warn);
    const mask = inherited | style.mask;
    const tag = value.tag;
    if (!html && value.attrs.has('value') && !['url', 'color', 'size', 'font', 'align'].includes(tag)) warn(`Параметр тега ${tag} не поддерживается.`);
    if (style.align) warn('Выравнивание внутри текстового фрагмента не поддерживается.');
    if (tag === 'br') return rich('\n', mask);
    if (tag === 'img') {
      warn('Изображение не загружается; адрес и описание сохранены как текст.');
      return rich(html ? [value.attrs.get('alt'), value.attrs.get('src')].filter(Boolean).join(' — ') : textOf(value), mask);
    }
    if (tag === 'code' || tag === 'pre') { warn('Код сохранён как инертный текст.'); return rich(textOf(value), mask); }
    if (tag === 'url' || tag === 'a') {
      warn('Гиперссылка преобразована в текст; переход не активен.');
      const label = joinRich(value.children.map((child) => inline(child, mask)));
      const href = value.attrs.get(html ? 'href' : 'value');
      const title = value.attrs.get('title');
      return joinRich([label, rich(href && href !== label.text ? ` (${href})` : '', mask), rich(title ? ` — ${title}` : '', mask)]);
    }
    if (!known.has(tag) || ['color', 'size', 'font', 'spoiler'].includes(tag)) warn(`Оформление тега ${tag} не поддерживается; текст сохранён.`);
    if (blockTags.has(tag)) warn(`Вложенный элемент ${tag} преобразован в текст.`);
    const content = joinRich(value.children.map((child) => inline(child, mask)));
    return blockTags.has(tag) ? joinRich([rich('\n'), content, rich('\n')]) : content;
  }
  function trim(value: Rich): Rich {
    if (!html) return value;
    const chars = Array.from(value.text);
    let start = 0; let end = chars.length;
    // Preserve NBSP and explicit line breaks; trim indentation spaces only.
    while (chars[start] === ' ') start++;
    while (end > start && chars[end - 1] === ' ') end--;
    const text = chars.slice(start, end).join('');
    const format = value.format?.slice(start, end);
    return format ? { text, format } : { text };
  }
  const childContent = (value: Node, mask: number) => trim(joinRich(value.children.map((child) => inline(child, mask))));
  function table(value: Node, mask: number) {
    const rows: Node[] = [];
    for (const child of value.children) {
      if (child.tag === 'tr') rows.push(child);
      else if (['thead', 'tbody', 'tfoot'].includes(child.tag)) {
        for (const row of child.children) {
          if (row.tag === 'tr') rows.push(row);
          else if (textOf(row).trim() || row.tag !== '#text') failTransfer('Некорректная структура HTML-таблицы.');
        }
      } else if (textOf(child).trim() || child.tag !== '#text') failTransfer('Неподдерживаемая структура таблицы.');
    }
    const containsTable = (child: Node): boolean => child.tag === 'table' || child.children.some(containsTable);
    let header = false;
    const data = rows.map((row, i) => {
      const cells = row.children.filter((child) => child.tag !== '#text' || child.text?.trim());
      if (!cells.every((cell) => cell.tag === 'td' || cell.tag === 'th')) failTransfer('В строке таблицы допустимы только ячейки.');
      if (i === 0) header = cells.every((cell) => cell.tag === 'th');
      if (cells.some((cell) => cell.attrs.has('rowspan') || cell.attrs.has('colspan') || cell.children.some(containsTable))) failTransfer('Объединённые ячейки и вложенные таблицы не поддерживаются.');
      if (cells.some((cell) => (cell.tag === 'th') !== (i === 0 && header))) warn('Дополнительные заголовочные ячейки преобразованы в обычные.');
      return cells.map((cell) => trim(inline(cell, mask)));
    });
    blocks.push(gridBlock(data, header));
  }
  function walk(nodes: Node[], inherited = 0, inheritedAlign?: Alignment) {
    let pending: Rich[] = [];
    const flush = () => {
      const content = trim(joinRich(pending)); pending = [];
      if (!content.text.trim()) return;
      if (html) { blocks.push(textBlock('p', content, inheritedAlign)); return; }
      // Blank lines are conventional paragraph separators outside explicit BBCode blocks.
      const ranges: { from: number; to: number }[] = [];
      let from = 0;
      for (const match of content.text.matchAll(/\n(?:[ \t]*\n)+/g)) {
        ranges.push({ from, to: match.index! }); from = match.index! + match[0].length;
      }
      ranges.push({ from, to: content.text.length });
      if (ranges.length > 42) failTransfer('Превышен лимит: 40 блоков на страницу.');
      for (const range of ranges) {
        const text = content.text.slice(range.from, range.to);
        if (!text.trim()) continue;
        const start = Array.from(content.text.slice(0, range.from)).length;
        const format = content.format?.slice(start, start + Array.from(text).length);
        blocks.push(textBlock('p', format && /[1-9a-f]/.test(format) ? { text, format } : { text }, inheritedAlign));
      }
    };
    for (const value of nodes) {
      const tag = value.tag;
      if (!blockTags.has(tag)) {
        if (value.children.some((child) => blockTags.has(child.tag))) {
          flush(); warn(`Контейнер ${tag} упрощён; вложенные блоки сохранены.`);
          const style = presentation(value, warn);
          walk(value.children, inherited | style.mask, style.align || inheritedAlign);
        } else pending.push(inline(value, inherited));
        continue;
      }
      flush();
      const style = presentation(value, warn);
      const mask = inherited | style.mask;
      const align = style.align || inheritedAlign;
      if (/^h[1-6]$/.test(tag)) {
        if (tag !== 'h1' && tag !== 'h2') warn('Заголовок уровня 3–6 преобразован в подзаголовок.');
        blocks.push(textBlock(tag === 'h1' ? 'h1' : 'h2', childContent(value, mask), align));
      } else if (tag === 'hr') blocks.push({ type: 'hr', text: '' });
      else if (tag === 'table') table(value, mask);
      else if (tag === 'ul' || tag === 'ol' || tag === 'list') {
        const items = value.children.filter((child) => child.tag !== '#text' || child.text?.trim());
        if (!items.every((child) => child.tag === 'li')) failTransfer('Некорректная структура списка.');
        const ordered = tag === 'ol' || (tag === 'list' && value.attrs.get('value') === '1');
        if (value.attrs.has('start') && value.attrs.get('start') !== '1') warn('Нумерация списка начинается с 1.');
        if (tag === 'list' && value.attrs.has('value') && !ordered) warn('Неподдерживаемый тип нумерации заменён маркерами.');
        if (align) warn('Выравнивание списка не поддерживается.');
        const lines = items.map((item) => {
          const value = childContent(item, mask);
          if (html || !value.text.endsWith('\n')) return value;
          const text = value.text.slice(0, -1);
          const format = value.format?.slice(0, -1);
          return format ? { text, format } : { text };
        });
        if (lines.some((line) => line.text.includes('\n'))) warn('Многострочные и вложенные пункты списка упрощены.');
        blocks.push({ type: 'list', ...joinRich(lines, '\n'), ...(ordered ? { listStyle: 'number' } : {}) });
      } else if (tag === 'quote' || tag === 'blockquote') {
        const author = value.attrs.get('value');
        blocks.push({ ...textBlock('quote', childContent(value, mask), align), ...(author ? { author } : {}) });
      } else if (tag === 'pre') { warn('Блок кода сохранён как обычный текст.'); blocks.push(textBlock('p', rich(textOf(value), mask), align)); }
      else if (tag === 'p') blocks.push(textBlock('p', childContent(value, mask), align));
      else if (tag === 'li') failTransfer('Пункт списка находится вне списка.');
      else walk(value.children, mask, align);
    }
    flush();
  }
  walk(root.children);
  return blocks;
}
