import { blockLength, type SiteBlock } from './BlockData';
import { equalMarkupBlocks, type MarkupFailure, parseMarkup, serializeMarkup } from './Markup';
import { checkExternalSource, checkSource, EXTERNAL_LIMIT, failTransfer, importPlain, normalizeLines, type ImportMode, type PageFormat, pageFormats, validatePage } from './PageTransferData';
import { exportExternal } from './PageTransferExport';
import { importMarkdown } from './PageTransferMarkdown';
import { importTags } from './PageTransferTags';
export { type ImportMode, type PageFormat, pageFormats, SOURCE_LIMIT, EXTERNAL_LIMIT } from './PageTransferData';

export type Detection = { candidates: PageFormat[]; format?: PageFormat; note: string; compatible?: boolean };
export type FormatMismatch = { candidates: PageFormat[]; note: string };
export type PageImport = { ok: true; blocks: SiteBlock[]; warnings: string[]; format: PageFormat; length: number } | { ok: false; error: string; warnings: string[]; failure?: MarkupFailure };
export type PageExport = { ok: true; text: string; warnings: string[] } | { ok: false; error: string; warnings: string[] };
const warningCollector = () => {
  const warnings: string[] = [];
  const seen = new Set<string>();
  const warn = (message: string) => {
    if (message.length > 240) message = `${message.slice(0, 237)}…`;
    if (seen.has(message)) return;
    if (warnings.length >= 40) {
      if (warnings.length === 40) warnings.push('Дополнительные предупреждения не показаны.');
      return;
    }
    seen.add(message); warnings.push(message);
  };
  return { warnings, warn };
};
const messageOf = (error: unknown) => error instanceof Error ? error.message : 'Не удалось обработать документ.';
export function importPage(source: string, format: PageFormat): PageImport {
  const { warnings, warn } = warningCollector();
  try {
    checkSource(source);
    if (format !== 'ntnet') checkExternalSource(source);
    let blocks: SiteBlock[];
    if (format === 'ntnet') {
      const result = parseMarkup(source);
      if (!result.ok) return { ok: false, error: `Строка ${result.line}: ${result.error}`, warnings, failure: result };
      blocks = result.blocks;
    } else if (format === 'plain') blocks = importPlain(source);
    else if (format === 'markdown' || format === 'discord') blocks = importMarkdown(source, format === 'discord', warn);
    else blocks = importTags(source, format === 'html', warn);
    return { ok: true, blocks, format, warnings, length: validatePage(blocks) };
  } catch (error) { return { ok: false, error: messageOf(error), warnings }; }
}
export function detectPageFormat(source: string): Detection {
  checkSource(source);
  const text = normalizeLines(source);
  const native = /^:::(?:[a-z][\w-]*(?:\s|$)|\s*$)/m.test(text) || /\\[ms]\{[0-9a-f]\}/.test(text) || /\+\+[^+\n]+\+\+/.test(text);
  const hasPair = (pattern: RegExp) => {
    const opened = new Set<string>();
    for (const match of text.matchAll(pattern)) {
      const name = match[2].toLowerCase();
      if (match[1]) {
        if (opened.has(name)) return true;
      } else opened.add(name);
    }
    return false;
  };
  const html = hasPair(/<(\/?)(h[1-6]|p|div|strong|em|span|b|i|u|s|strike|del|ul|ol|li|blockquote|table|thead|tbody|tr|th|td|html|body|section|article|main|pre|code|script|iframe|svg|style|a|form)\b[^<>]*>/gi) || /<(?:hr|br|img|link|meta|input)\b[^<>]*>/i.test(text) || /<!doctype\s+html/i.test(text);
  const bb = hasPair(/\[(\/?)(b|i|u|s|p|h[1-6]|quote|list|table|tr|td|th|center|left|right|align|url|img|code|color|size|font|spoiler)(?:=[^[\]\n]*)?\]/gi) || /\[hr\]/i.test(text);
  const md = /^(?:#{1,6}\s+|[-+*]\s+|\d+[.)]\s+|>\s?|(?:-{3,}|\*{3,}|_{3,})\s*$|```|~~~)/m.test(text) || /(?:\*\*[^*\n]+\*\*|__[^_\n]+__|~~[^~\n]+~~|(?:^|\s)[*_][^*_\n]+[*_](?=\s|[.,!?]|$)|\[[^[\]\n]+\]\([^\n()]+\)|`[^`\n]+`)/m.test(text) || /^[ \t]*\|.*\|[ \t]*$/m.test(text);
  const markdownOnly = /^(?:#{3,6}\s+|[ \t]{2,}(?:[-+*]|\d+[.)])\s+|```|~~~)/m.test(text) || /(?:\[[^[\]\n]+\]\([^\n()]+\)|`[^`\n]+`|(?:^|\n)[ \t]*[-+*]\s+\[[ xX]\]\s+)/m.test(text) || /^(?:[ \t]*\|)?[ \t]*:?-{3,}:?[ \t]*\|[ \t]*:?-{3,}/m.test(text);
  const markdown = md || markdownOnly;
  const underscores = /__[^_\n]+__/.test(text);
  const candidates: PageFormat[] = [];
  if (native) candidates.push('ntnet');
  if (html) candidates.push('html');
  if (bb) candidates.push('bbcode');
  // Structural native syntax takes precedence over its Markdown subset.
  if (!native && !html && !bb && markdown) {
    candidates.push('markdown', 'ntnet');
    if (underscores) candidates.push('discord');
  } else if (markdown && (html || bb)) candidates.push('markdown');
  if (!candidates.length) return { candidates: ['plain'], format: 'plain', note: 'Характерная разметка не найдена: обычный текст.' };
  if (candidates.length === 1) return { candidates, format: candidates[0], note: `Предполагаемый формат: ${pageFormats[candidates[0]]}.` };
  const results = candidates.map((format) => importPage(source, format));
  const first = results[0];
  if (first.ok && results.every((result) => result.ok && equalMarkupBlocks(first.blocks, result.blocks))) return { candidates, format: candidates[0], compatible: true, note: `Совместимые варианты: ${candidates.map((format) => pageFormats[format]).join(', ')}.` };
  // Native/Markdown overlap is common. A Markdown-specific construct or a
  // successful Markdown parse when the native parser rejects shared syntax
  // is stronger evidence than the mere presence of a heading or list.
  if (!native && !html && !bb && markdown) {
    if (underscores && results[0].ok && results[2]?.ok && !equalMarkupBlocks(results[0].blocks, results[2].blocks)) {
      return { candidates, note: 'Markdown и Discord Markdown по-разному трактуют __текст__: жирный или подчёркнутый. Выберите формат.' };
    }
    if (first.ok && (markdownOnly || !results[1].ok)) return { candidates, format: 'markdown', note: 'Предполагаемый Markdown: характерные конструкции или корректный разбор Markdown при несовместимой разметке NTnet.' };
    if (!first.ok && results[1].ok && !markdownOnly) return { candidates, format: 'ntnet', note: 'Предполагаемый NTnet Markup: родной синтаксис успешно разобран.' };
  }
  return { candidates, note: `Неоднозначный формат: ${candidates.map((format) => pageFormats[format]).join(', ')}. Выберите формат вручную.` };
}
export function analyzePage(source: string, selection: PageFormat | 'auto'): PageImport & { detection?: Detection; mismatch?: FormatMismatch } {
  try {
    const detection = selection === 'plain' ? undefined : detectPageFormat(source);
    const format = selection === 'auto' ? detection?.format : selection;
    if (!format) return { ok: false, error: 'Необходимо выбрать формат вручную.', warnings: [], detection };
    const alternatives = detection?.candidates.filter((candidate) => candidate !== 'plain') || [];
    const compatibleSelection = selection === 'discord' && alternatives.includes('markdown') || selection === 'ntnet' && !!detection?.compatible;
    const stronglyPreferred = selection === 'ntnet' && detection?.format === 'markdown' && !detection.compatible;
    const mismatch = selection !== 'auto' && selection !== 'plain' && !compatibleSelection && alternatives.length && (!alternatives.includes(selection) || stronglyPreferred)
      ? { candidates: detection?.format && detection.format !== 'plain' ? [detection.format] : alternatives, note: `Выбран ${pageFormats[selection]}, однако документ содержит признаки другого формата: ${alternatives.map((candidate) => pageFormats[candidate]).join(', ')}.` } : undefined;
    return { ...importPage(source, format), detection: selection === 'auto' ? detection : undefined, mismatch };
  } catch (error) { return { ok: false, error: messageOf(error), warnings: [] }; }
}
export function planPageImport(current: SiteBlock[], incoming: SiteBlock[], mode: ImportMode): SiteBlock[] {
  const blocks = [...(mode === 'append' ? current : []), ...incoming].map((block) => ({ ...block }));
  validatePage(blocks);
  return blocks;
}
export function exportPage(blocks: SiteBlock[], format: PageFormat): PageExport {
  const { warnings, warn } = warningCollector();
  try {
    validatePage(blocks);
    const text = format === 'ntnet' ? serializeMarkup(blocks) : exportExternal(blocks, format, warn);
    if (format === 'ntnet') {
      const result = parseMarkup(text);
      if (!result.ok || !equalMarkupBlocks(blocks, result.blocks)) failTransfer('Не удалось гарантировать точный экспорт NTnet Markup.');
    } else if (format !== 'plain') {
      const roundTrip = importPage(text, format);
      if (!roundTrip.ok || !equalMarkupBlocks(blocks, roundTrip.blocks)) warn('В этом формате точное обратное преобразование не гарантируется. Для полного сохранения используйте NTnet Markup.');
    }
    if (text.length > (format === 'ntnet' ? 256_000 : EXTERNAL_LIMIT)) warn('Экспорт превышает лимит исходного текста импорта NTnet.');
    return { ok: true, text, warnings };
  } catch (error) { return { ok: false, error: messageOf(error), warnings }; }
}
export const pageContentLength = (blocks: SiteBlock[]) => blocks.reduce((sum, block) => sum + blockLength(block), 0);
