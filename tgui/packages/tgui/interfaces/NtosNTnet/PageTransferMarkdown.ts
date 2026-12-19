import { Lexer, marked } from 'marked';
import type { SiteBlock } from './BlockData';
import { decodeEntities, failTransfer, gridBlock, joinRich, MAX_DEPTH, normalizeLines, rich, type Rich, styleRich, textBlock, type Warning } from './PageTransferData';

// Only the lexer's data tokens are consumed; never call an HTML renderer.
type Token = {
  type: string; raw?: string; text?: string; tokens?: Token[]; depth?: number;
  href?: string; title?: string | null; items?: Token[]; ordered?: boolean;
  start?: number | string; task?: boolean; checked?: boolean;
  header?: { text: string; tokens: Token[] }[];
  rows?: { text: string; tokens: Token[] }[][];
  align?: (string | null)[];
};
function mdText(token: Token, warn: Warning) {
  // Lexer text can contain HTML entities; decode only once into inert text.
  return decodeEntities(token.raw ?? token.text ?? '', warn);
}
function inline(tokens: Token[], discord: boolean, warn: Warning, depth = 0): Rich {
  if (depth > MAX_DEPTH) failTransfer('Слишком глубокая вложенность Markdown.');
  return joinRich(tokens.map((token): Rich => {
    const children = () => inline(token.tokens || [], discord, warn, depth + 1);
    switch (token.type) {
      case 'strong': return styleRich(children(), discord && token.raw?.startsWith('__') ? 4 : 1);
      case 'em': return styleRich(children(), 2);
      case 'del': return styleRich(children(), 8);
      case 'escape': return rich(token.raw?.slice(1) ?? token.text ?? '');
      case 'text': return token.tokens ? children() : rich(mdText(token, warn));
      case 'br': return rich('\n');
      case 'codespan': {
        warn('Встроенный код сохранён как обычный текст.');
        const fence = /^`+/.exec(token.raw || '')?.[0].length || 0;
        let text = fence ? token.raw!.slice(fence, -fence).replace(/\n/g, ' ') : token.text || '';
        if (text.startsWith(' ') && text.endsWith(' ') && /[^ ]/.test(text)) text = text.slice(1, -1);
        return rich(text);
      }
      case 'link': {
        warn('Гиперссылка преобразована в текст; переход не активен.');
        const label = token.tokens ? children() : rich(token.text || '');
        return joinRich([label, rich(token.href && label.text !== token.href ? ` (${token.href})` : ''), rich(token.title ? ` — ${token.title}` : '')]);
      }
      case 'image': warn('Изображение не загружается; описание и адрес сохранены как текст.'); return rich(`${decodeEntities(token.text || '', warn)}${token.href ? ` (${token.href})` : ''}${token.title ? ` — ${token.title}` : ''}`);
      case 'html': warn('Встроенный HTML сохранён буквально, без исполнения.'); return rich(token.raw || token.text || '');
      default: warn(`Неподдерживаемая конструкция Markdown (${token.type}) сохранена текстом.`); return rich(token.raw || token.text || '');
    }
  }));
}
export function readMarkdownInline(source: string, discord: boolean, warn: Warning): Rich {
  return inline(Lexer.lexInline(source, { gfm: true, breaks: false }) as unknown as Token[], discord, warn);
}
function countCells(line: string) {
  let value = line.trim();
  if (value.startsWith('|')) value = value.slice(1);
  // Match GFM's escaped-pipe convention, including a trailing escaped pipe.
  let count = 1;
  let escaped = false;
  for (const char of value) {
    if (char === '|' && !escaped) count++;
    if (char === '\\') escaped = !escaped;
    else escaped = false;
  }
  if (/(^|[^\\])(?:\\\\)*\|$/.test(value)) count--;
  return count;
}
export function importMarkdown(source: string, discord: boolean, warn: Warning): SiteBlock[] {
  const normalized = normalizeLines(source);
  // Prevent pathological nesting before calling the external lexer. The
  // source limit is shared with the existing editor; long delimiter runs are
  // rejected rather than expanded into recursive formatting.
  if (/[*_~`[\]()<>]{129,}/.test(normalized) || /^(?:[ \t]*>){33}/m.test(normalized) || /^[ \t]{132,}\S/m.test(normalized)) failTransfer('Слишком сложная вложенность или последовательность разметки Markdown.');
  if (/^[ \t]*\[\^?[^[\]\n]+\]:/m.test(normalized)) failTransfer('Определения ссылок и сноски не поддерживаются; используйте обычные ссылки или текст.');
  if (/\$[^$\n]+\$|\[\^[^\]\n]+\]/.test(normalized)) warn('Математические выражения и сноски остаются обычным текстом.');
  if (discord && /\|\||<[@#:]/.test(normalized)) warn('Спойлеры и упоминания Discord остаются обычным текстом.');
  const tokens = marked.lexer(normalized, { gfm: true, breaks: false }) as unknown as Token[];
  function blocksOf(items: Token[], depth = 0): SiteBlock[] {
    if (depth > MAX_DEPTH) failTransfer('Слишком глубокая вложенность Markdown.');
    const blocks: SiteBlock[] = [];
    for (const token of items) {
      const content = () => token.tokens ? inline(token.tokens, discord, warn) : rich(token.text ?? token.raw ?? '');
      switch (token.type) {
        case 'space': break;
        case 'heading':
          if ((token.depth || 1) > 2) warn('Заголовок уровня 3–6 преобразован в подзаголовок.');
          blocks.push(textBlock(token.depth === 1 ? 'h1' : 'h2', content())); break;
        case 'paragraph': case 'text': blocks.push(textBlock('p', content())); break;
        case 'hr': blocks.push({ type: 'hr', text: '' }); break;
        case 'code': warn('Блок кода сохранён как обычный текст.'); blocks.push({ type: 'p', text: token.text || '' }); break;
        case 'html': warn('Встроенный HTML сохранён буквально, без исполнения.'); blocks.push({ type: 'p', text: token.raw || token.text || '' }); break;
        case 'table': {
          const headers = token.header || [];
          const rows = token.rows || [];
          const lines = (token.raw || '').trim().split('\n');
          if (lines.some((line) => countCells(line) !== headers.length)) failTransfer('Строки Markdown-таблицы имеют различное число ячеек.');
          if (token.align?.some(Boolean)) warn('Выравнивание отдельных столбцов Markdown-таблицы не поддерживается.');
          blocks.push(gridBlock([headers, ...rows].map((row) => row.map((cell) => inline(cell.tokens, discord, warn))), true));
          break;
        }
        case 'list': {
          if (token.ordered && Number(token.start) !== 1) warn('Нумерация списка начинается с 1.');
          const lines: Rich[] = [];
          for (const item of token.items || []) {
            const children = blocksOf(item.tokens || [], depth + 1);
            if (children.some((child) => child.type === 'list')) {
              warn('Сложный или вложенный список упрощён; вложенные пункты перенесены в общий список.');
              if (children.some((child) => child.type !== 'p' && child.type !== 'list')) warn('Другие блоки внутри вложенного списка представлены читаемым текстом.');
              if (item.task) warn('Состояние задачи сохранено как текст.');
              const prefix = rich(item.task ? item.checked ? '[x] ' : '[ ] ' : '');
              for (const [index, child] of children.entries()) {
                // The nested list is already flattened and has no literal
                // markers. Preserve the Unicode mask instead of its raw MD.
                const value = child.type === 'hr' ? rich('---') : child;
                lines.push(index === 0 ? joinRich([prefix, value]) : value);
              }
            } else if (children.length !== 1 || children[0]?.type !== 'p' || children[0]?.text.includes('\n')) {
              warn('Сложный или вложенный список упрощён; содержимое сохранено обычным текстом.');
              // Keep complex items literally rather than silently dropping nested tables or formatting.
              lines.push(rich(item.raw?.trimEnd().replace(/^(?:[-+*]|\d+[.)])\s+/, '') || item.text || ''));
            } else {
              lines.push(joinRich([rich(item.task ? item.checked ? '[x] ' : '[ ] ' : ''), children[0]]));
              if (item.task) warn('Состояние задачи сохранено как текст.');
            }
          }
          blocks.push({ type: 'list', ...joinRich(lines, '\n'), ...(token.ordered ? { listStyle: 'number' } : {}) }); break;
        }
        case 'blockquote': {
          const children = blocksOf(token.tokens || [], depth + 1);
          if (children.every((block) => block.type === 'p')) blocks.push(textBlock('quote', joinRich(children, '\n\n')));
          else { warn('Сложная цитата сохранена как буквальный текст.'); blocks.push({ type: 'quote', text: token.text || '' }); }
          break;
        }
        default: warn(`Неподдерживаемый блок Markdown (${token.type}) сохранён текстом.`); blocks.push({ type: 'p', text: token.raw || token.text || '' });
      }
    }
    return blocks;
  }
  return blocksOf(tokens);
}
