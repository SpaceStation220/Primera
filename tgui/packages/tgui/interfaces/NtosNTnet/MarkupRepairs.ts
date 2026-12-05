import { canAlign, type BlockType } from './BlockData';
import type { DiagnosticEdit, SourceRange } from './Markup';

// Only generate single, local JSON syntax edits. Never rewrite the object or
// guess at arbitrary string contents. The normal parser verifies every offer.
export function jsonSyntaxEdits(argument: string, from: number): DiagnosticEdit[] {
  if (argument.length > 4096) return [];
  const tokens = Array.from(argument.matchAll(/"(?:\\[\s\S]|[^"\\])*"|[{},:]|[A-Za-z_][A-Za-z_0-9]*/g));
  const edits: DiagnosticEdit[] = [];
  const offer = (start: number, end: number, replacement: string, label: string) => {
    if (edits.length >= 8) return;
    try {
      const parsed = JSON.parse(argument.slice(0, start) + replacement + argument.slice(end));
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return;
      edits.push({ from: from + start, to: from + end, replacement, label });
    } catch { /* not a complete single syntax repair */ }
  };
  // Avoid guessing a repair inside a malformed/unterminated quoted string.
  const outsideStrings = argument.replace(/"(?:\\[\s\S]|[^"\\])*"/g, '');
  if (outsideStrings.includes('"')) return [];
  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i][0];
    const start = tokens[i].index!;
    const previous = tokens[i - 1]?.[0];
    const next = tokens[i + 1]?.[0];
    if (token === ',' && next === '}') {
      offer(start, start + 1, '', 'Удалить лишнюю запятую JSON');
    } else if (/^[A-Za-z_]/.test(token) && (previous === '{' || previous === ',') && next === ':') {
      offer(start, start + token.length, JSON.stringify(token), 'Заключить имя параметра в кавычки');
    } else if (/^[A-Za-z_]/.test(token) && previous === ':' && (next === '}' || next === ',') && !['true', 'false', 'null'].includes(token)) {
      offer(start, start + token.length, JSON.stringify(token), 'Заключить значение в кавычки');
    }
  }
  if (!argument.trimEnd().endsWith('}')) {
    const end = argument.trimEnd().length;
    offer(end, end, '}', 'Добавить закрывающую фигурную скобку');
  }
  return edits;
}

const allowedValues = (type: BlockType): Record<string, string[]> => ({
  ...(canAlign(type) ? { align: ['left', 'center', 'right'] } : {}),
  ...(type === 'list' ? { listStyle: ['bullet', 'number'] } : {}),
  ...(type === 'table' ? { header: ['show', 'hide'] } : {}),
  ...(type === 'info' ? { variant: ['info', 'success', 'warning', 'important'] } : {}),
  ...(type === 'spacer' ? { spacing: ['small', 'medium', 'large'] } : {}),
});

function oneTypo(a: string, b: string): boolean {
  if (a === b || Math.abs(a.length - b.length) > 1) return false;
  if (a.length > b.length) return oneTypo(b, a);
  let i = 0;
  while (i < a.length && a[i] === b[i]) i++;
  if (a.length !== b.length) return a.slice(i) === b.slice(i + 1);
  return a.slice(i + 1) === b.slice(i + 1) ||
    (a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2));
}

// JSON.parse has already accepted the argument. Track top-level property
// tokens (including escaped names) instead of searching inside user strings.
export function parameterRepair(type: BlockType, argument: string, from: number, parameter: string): { range?: SourceRange; edits: DiagnosticEdit[] } {
  if (argument.length > 4096) return { edits: [] };
  const fields: { name: string; key: SourceRange; value?: SourceRange }[] = [];
  const tokens = Array.from(argument.matchAll(/"(?:\\[\s\S]|[^"\\])*"|[{}[\]:,]|[^\s{}[\]:,"]+/g));
  let depth = 0;
  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i][0];
    if (depth === 1 && token.startsWith('"') && tokens[i + 1]?.[0] === ':') {
      const keyFrom = from + tokens[i].index!;
      const value = tokens[i + 2];
      const valueFrom = value ? from + value.index! : 0;
      fields.push({ name: JSON.parse(token), key: { from: keyFrom, to: keyFrom + token.length },
        ...(value && !['{', '['].includes(value[0]) ? { value: { from: valueFrom, to: valueFrom + value[0].length } } : {}) });
    }
    if (token === '{' || token === '[') depth++;
    else if (token === '}' || token === ']') depth--;
  }
  const matching = fields.filter((field) => field.name === parameter);
  if (matching.length !== 1) return { edits: [] };
  const field = matching[0];
  const values = allowedValues(type);
  if (Object.hasOwn(values, parameter)) {
    if (!field.value) return { range: field.key, edits: [] };
    // These are explicit choices of presentation, not inferred user intent.
    return { range: field.value, edits: values[parameter].map((value) => ({ ...field.value!, replacement: JSON.stringify(value), label: `Использовать ${parameter}: ${value}` })) };
  }
  const names = [...Object.keys(values), ...(type === 'quote' ? ['author'] : []), ...(type === 'info' ? ['infoTitle'] : [])];
  const near = names.filter((name) => oneTypo(parameter, name) && !fields.some((other) => other.name === name));
  return { range: field.key, edits: near.length === 1 ? [{ ...field.key, replacement: JSON.stringify(near[0]), label: `Заменить имя параметра на ${near[0]}` }] : [] };
}
