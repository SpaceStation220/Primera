import { type DiagnosticEdit, type MarkupFailure, parseMarkup } from './Markup';

export type QuickFix = DiagnosticEdit & { source: string; expected: string };

function changed(source: string, edit: DiagnosticEdit) {
  return source.slice(0, edit.from) + edit.replacement + source.slice(edit.to);
}

function validRange(source: string, edit: DiagnosticEdit) {
  return Number.isInteger(edit.from) && Number.isInteger(edit.to) && edit.from >= 0 && edit.to >= edit.from && edit.to <= source.length;
}

function verified(source: string, failure: MarkupFailure, edit: DiagnosticEdit): boolean {
  const { diagnostic } = failure;
  if (!validRange(source, edit) || edit.from < diagnostic.scope.from || edit.to > diagnostic.scope.to || source.slice(edit.from, edit.to) === edit.replacement) return false;
  const next = changed(source, edit);
  const parsed = parseMarkup(next);
  if (parsed.ok) return true;
  const delta = edit.replacement.length - (edit.to - edit.from);
  const end = diagnostic.scope.to + delta;
  // A later independent error must not block a repair. Prove the edited
  // block parses and that the same diagnostic exists in the untouched suffix.
  if (parsed.diagnostic.from >= end && parsed.diagnostic.code !== 'limit') {
    const local = parseMarkup(next.slice(diagnostic.scope.from, end));
    const tail = parseMarkup(source.slice(diagnostic.scope.to));
    if (local.ok && !tail.ok && tail.diagnostic.code === parsed.diagnostic.code &&
      tail.error === parsed.error && tail.diagnostic.from + end === parsed.diagnostic.from) return true;
  }
  // A malformed/missing fence can mask errors in the unchanged body. The
  // edit must make an exact closing line, and the newly visible error must
  // refer to the unchanged part of that same block, not the new marker.
  const bodyErrors = ['grid-structure', 'grid-content', 'unclosed-format', 'invalid-mask', 'invalid-json', 'invalid-parameter', 'invalid-text'];
  if ((diagnostic.code === 'invalid-closer' || diagnostic.code === 'unclosed-block') &&
    bodyErrors.includes(parsed.diagnostic.code) && parsed.diagnostic.scope.from === diagnostic.scope.from &&
    parsed.diagnostic.scope.to <= end && parsed.diagnostic.to <= edit.from &&
    next.slice(diagnostic.scope.from, end).trimEnd().endsWith('\n:::')) return true;
  // Repairing JSON syntax can uncover a later, independently invalid body.
  // The parser already accepted the new JSON before reaching that body.
  if (diagnostic.code === 'invalid-json' && ['grid-structure', 'grid-content', 'unclosed-format', 'invalid-mask'].includes(parsed.diagnostic.code) &&
    parsed.diagnostic.scope.from === diagnostic.scope.from &&
    parsed.diagnostic.from >= next.indexOf('\n', diagnostic.scope.from) + 1 &&
    parsed.diagnostic.from > edit.to + delta) return true;
  // Inline closures are already checked against the exact decoded text and
  // masks. A subsequent list item or cell may have its own inline error.
  const independent = ['unclosed-format', 'invalid-mask', 'grid-content'];
  if (diagnostic.code === 'unclosed-format' && independent.includes(parsed.diagnostic.code) &&
    parsed.diagnostic.from > diagnostic.to + delta && parsed.diagnostic.scope.from === diagnostic.scope.from) return true;
  // Block metadata is validated after decoding the body. An unchanged,
  // invalid presentation parameter in the header is independent of closing
  // inline styles; an explicit format mask is not necessarily independent.
  if (diagnostic.code === 'unclosed-format' && parsed.diagnostic.code === 'invalid-parameter' &&
    parsed.diagnostic.parameter && parsed.diagnostic.parameter !== 'format' &&
    parsed.diagnostic.parameter !== 'encoding' && parsed.diagnostic.scope.from === diagnostic.scope.from &&
    parsed.diagnostic.to <= diagnostic.from) return true;
  // A missing grid cell can be corrected while a later row still has a
  // structural error; the new failure must refer to an untouched later row.
  return diagnostic.code === 'grid-structure' && parsed.diagnostic.code === 'grid-structure' &&
    parsed.diagnostic.from > diagnostic.to + delta && parsed.diagnostic.scope.from === diagnostic.scope.from;
}

export function getQuickFixes(source: string, failure: MarkupFailure): QuickFix[] {
  return failure.diagnostic.edits.filter((edit) => verified(source, failure, edit)).map((edit) => ({
    ...edit, source, expected: source.slice(edit.from, edit.to),
  }));
}

// Verify again at the actual click, not just when rendering the suggestion.
export function applyQuickFix(source: string, fix: QuickFix): string | null {
  if (source !== fix.source || !validRange(source, fix) || source.slice(fix.from, fix.to) !== fix.expected) return null;
  const failure = parseMarkup(source);
  if (failure.ok || !failure.diagnostic.edits.some((edit) => edit.from === fix.from && edit.to === fix.to && edit.replacement === fix.replacement)) return null;
  return verified(source, failure, fix) ? changed(source, fix) : null;
}

export function mapQuickFixPosition(position: number, fix: DiagnosticEdit): number {
  if (position <= fix.from) return position;
  if (position >= fix.to) return position + fix.replacement.length - (fix.to - fix.from);
  return fix.from + Math.min(position - fix.from, fix.replacement.length);
}

// The exact touched lines are shown by default. Context is optional and
// never truncates the actual replacement (including multi-line edits).
export function quickFixPreview(source: string, edit: DiagnosticEdit, context = false) {
  let from = edit.from === 0 ? 0 : source.lastIndexOf('\n', edit.from - 1) + 1;
  let to = source.indexOf('\n', edit.to);
  if (to < 0) to = source.length;
  const lineStart = from;
  const lineEnd = to;
  if (context) {
    if (from > 0) from = from === 1 ? 0 : source.lastIndexOf('\n', from - 2) + 1;
    if (to < source.length) {
      const next = source.indexOf('\n', to + 1);
      to = next < 0 ? source.length : next;
    }
  } else {
    from = Math.max(from, edit.from - 24);
    to = Math.min(to, edit.to + 24);
    // Avoid cutting an unchanged surrogate pair at a preview boundary.
    const first = source.charCodeAt(from);
    const last = source.charCodeAt(to - 1);
    if (from > lineStart && first >= 0xdc00 && first <= 0xdfff) from--;
    if (to < lineEnd && last >= 0xd800 && last <= 0xdbff) to++;
  }
  const prefix = !context && from > lineStart ? '…' : '';
  const suffix = !context && to < lineEnd ? '…' : '';
  return {
    before: `${prefix}${source.slice(from, to)}${suffix}`,
    after: `${prefix}${source.slice(from, edit.from)}${edit.replacement}${source.slice(edit.to, to)}${suffix}`,
  };
}
