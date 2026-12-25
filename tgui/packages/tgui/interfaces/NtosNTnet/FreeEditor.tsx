import { type Ref, useImperativeHandle, useState } from 'react';
import { Box, Button, NoticeBox } from 'tgui-core/components';

import { MARKUP_LIMIT } from './Markup';
import { LineNumbers, useLineNumbers } from './LineNumbers';
import { applyMarkupTool, markupTools } from './MarkupTools';
import { applyQuickFix, mapQuickFixPosition, type QuickFix } from './QuickFix';

export type QuickFixHandle = { apply: (fix: QuickFix) => boolean; replaceDocument: (source: string, next: string) => boolean };

export function FreeEditor(props: { value: string; onChange: (value: string) => void; errorLine?: number; jumpRequest?: number; quickFixRef?: Ref<QuickFixHandle> }) {
  const { value, onChange, errorLine, jumpRequest } = props;
  const [area, setArea] = useState<HTMLTextAreaElement | null>(null);
  const [mirror, setMirror] = useState<HTMLDivElement | null>(null);
  const layout = useLineNumbers(area, mirror, value, errorLine, jumpRequest);
  const [help, setHelp] = useState(false);
  const [more, setMore] = useState(false);
  const [tooLarge, setTooLarge] = useState(false);
  const [toolError, setToolError] = useState(false);

  useImperativeHandle(props.quickFixRef, () => ({
    replaceDocument(source, next) {
      if (!area || area.value !== source || source !== value || next.length > MARKUP_LIMIT) return false;
      if (source === next) return true;
      const start = area.selectionStart;
      const end = area.selectionEnd;
      const direction = area.selectionDirection;
      const scroll = area.scrollTop;
      area.focus();
      area.setSelectionRange(0, area.value.length);
      try {
        document.execCommand?.(next ? 'insertText' : 'delete', false, next);
      } catch { /* do not replace value directly: preserve native undo */ }
      if (area.value !== next) {
        area.setSelectionRange(start, end, direction);
        area.scrollTop = scroll;
        return false;
      }
      onChange(next);
      area.setSelectionRange(Math.min(start, next.length), Math.min(end, next.length), direction);
      area.scrollTop = scroll;
      setToolError(false);
      setTooLarge(false);
      return true;
    },
    apply(fix) {
      if (!area || area.value !== value) return false;
      const next = applyQuickFix(area.value, fix);
      if (next === null) return false;
      const start = area.selectionStart;
      const end = area.selectionEnd;
      const direction = area.selectionDirection;
      const scroll = area.scrollTop;
      area.focus();
      area.setSelectionRange(fix.from, fix.to);
      // A single native edit preserves undo/redo. Do not silently fall back
      // to assigning value or setRangeText (those can destroy undo history).
      try {
        document.execCommand?.(fix.replacement ? 'insertText' : 'delete', false, fix.replacement);
      } catch { /* native editing is unavailable */ }
      if (area.value !== next) {
        area.setSelectionRange(start, end, direction);
        area.scrollTop = scroll;
        return false;
      }
      onChange(next);
      area.setSelectionRange(mapQuickFixPosition(start, fix), mapQuickFixPosition(end, fix), direction);
      area.scrollTop = scroll;
      setToolError(false);
      setTooLarge(false);
      return true;
    },
  }));

  function apply(tool: (typeof markupTools)[number]['id']) {
    if (!area) return;
    const edit = applyMarkupTool(area.value, area.selectionStart, area.selectionEnd, tool);
    if (!edit) {
      setToolError(true);
      return;
    }
    setToolError(false);
    if (edit.value.length > MARKUP_LIMIT) {
      setTooLarge(true);
      return;
    }
    const direction = area.selectionDirection;
    area.focus();
    area.setSelectionRange(edit.from, edit.to);
    // Same approach as IllustratedBook: native undo history in Chromium.
    let inserted = false;
    try {
      inserted = document.execCommand?.('insertText', false, edit.replacement) ?? false;
    } catch {
      // Some browser engines disable execCommand. The native range is safe.
    }
    if (!inserted) area.setRangeText(edit.replacement, edit.from, edit.to, 'end');
    onChange(area.value);
    area.setSelectionRange(edit.selectFrom, edit.selectTo, direction);
    setTooLarge(false);
  }

  return (
    <Box mt={1} style={{ display: 'flex', flexDirection: 'column', flex: '1 0 auto', minHeight: 0 }}>
      <Box mb={0.5}>
        <span onMouseDown={(event) => event.preventDefault()}>
          {markupTools.filter((tool) => !tool.extra || more).map((tool) => (
            <Button key={tool.id} icon={tool.icon} tooltip={tool.label} onClick={() => apply(tool.id)} />
          ))}
        </span>
        <Button icon="ellipsis-h" selected={more} onClick={() => setMore(!more)}>Ещё</Button>
        <Button icon="question-circle" selected={help} onClick={() => setHelp(!help)}>Разметка</Button>
      </Box>
      {help && (
        <NoticeBox>
          <Box>Пустая строка разделяет блоки. # Заголовок, ## Подзаголовок, - Список, 1. Нумерованный список, &gt; Цитата, --- Разделитель.</Box>
          <Box mt={0.5}>**жирный**, *курсив*, ++подчёркивание++, ~~зачёркивание~~, ***жирный курсив***. Обратный слеш экранирует знаки.</Box>
          <Box mt={0.5}>Специальные блоки начинаются с ::: и заканчиваются отдельной строкой :::. Параметры записываются в JSON после имени блока. Например, { ':::info {"variant":"success","infoTitle":"Открыто"}' }.</Box>
          <Box mt={0.5}>Таблицы и прайс-листы: столбцы разделяются |. Для точного представления сложных блоков Studio может использовать специальные последовательности {'\\n, \\t, \\m{f}, \\m{0}'}. Не удаляйте их без необходимости.</Box>
          <Box mt={0.5}>Ctrl+Z / Ctrl+Y — отмена / повтор (зависит от клиента BYOND).</Box>
        </NoticeBox>
      )}
      {toolError && <NoticeBox>Выберите текст блока, а не его служебную разметку. Для сложных параметров можно использовать синтаксис вручную.</NoticeBox>}
      {tooLarge && <NoticeBox danger>Превышен лимит исходной разметки. Текст не был обрезан.</NoticeBox>}
      <div style={{ position: 'relative', paddingLeft: '4.5em', display: 'flex', flex: '1 0 12rem', minHeight: '12rem' }}>
        <textarea
          ref={setArea}
          aria-label="Свободный редактор NTnet"
          className="TextArea"
          value={value}
          onChange={(event) => {
            const next = event.currentTarget.value;
            setToolError(false);
            if (next.length > MARKUP_LIMIT && next.length > value.length) {
              setTooLarge(true);
              return;
            }
            setTooLarge(false);
            onChange(next);
          }}
          spellCheck={false}
          placeholder="Начните писать страницу…"
          style={{
            display: 'block', boxSizing: 'border-box', width: '100%',
            flex: '1 1 auto', minHeight: '12rem', resize: 'none',
            overflow: 'auto', padding: '0.65rem', fontFamily: 'monospace',
            fontSize: '1em', lineHeight: 1.5, whiteSpace: 'pre-wrap', overflowWrap: 'break-word', wordBreak: 'normal', color: 'var(--color-text, inherit)',
            backgroundColor: 'var(--color-input, var(--color-base, var(--color-section, transparent)))',
            border: '1px solid var(--color-border, currentColor)', borderRadius: '3px',
          }}
        />
        <div aria-hidden="true" style={{ position: 'absolute', top: 0, left: 0, width: 0, height: 0, overflow: 'hidden', contain: 'strict', visibility: 'hidden', pointerEvents: 'none', userSelect: 'none' }}>
          <div ref={setMirror} style={{ boxSizing: 'border-box', height: 'auto', maxHeight: 'none', border: 0 }} />
        </div>
        <LineNumbers layout={layout} errorLine={errorLine} />
      </div>
      {value.length >= MARKUP_LIMIT * 0.9 && <Box color={value.length >= MARKUP_LIMIT ? 'bad' : 'label'} mt={0.25}>{value.length}/{MARKUP_LIMIT} символов исходной разметки</Box>}
    </Box>
  );
}
