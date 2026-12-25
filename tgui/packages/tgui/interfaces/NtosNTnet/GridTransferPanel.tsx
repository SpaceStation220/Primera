import { useLayoutEffect, useRef, useState } from 'react';
import { Box, Button, NoticeBox, TextArea } from 'tgui-core/components';

import type { SiteBlock } from './BlockData';
import {
  availableFormats,
  detectFormats,
  exportGrid,
  type GridFormat,
  type GridKind,
  gridFormats,
  type ImportMode,
  type ImportPlan,
  maxImportLength,
  parseGrid,
  type ParsedGrid,
  planGridImport,
} from './GridTransfer';
import { useAutoTextArea } from './RichTextEditor';

function FormatPicker(props: {
  kind: GridKind;
  value: GridFormat | 'auto';
  auto?: boolean;
  onChange: (format: GridFormat | 'auto') => void;
}) {
  const { kind, value, auto, onChange } = props;
  return (
    <Box mb={0.5}>
      {!!auto && <Button selected={value === 'auto'} onClick={() => onChange('auto')}>Авто</Button>}
      {availableFormats(kind).map((format) => (
        <Button key={format} selected={value === format} onClick={() => onChange(format)}>
          {gridFormats[format]}
        </Button>
      ))}
    </Box>
  );
}

function GridPreview(props: { rows: string[][]; firstHeader: boolean }) {
  const { rows, firstHeader } = props;
  return (
    <Box mt={0.5}>
      <Box color="label" mb={0.25}>Распознанные строки: {rows.length}{firstHeader ? ' (первая — заголовок)' : ''}. Пустые ячейки обозначены тире.</Box>
      <table style={{ width: '100%', tableLayout: 'fixed', borderCollapse: 'collapse' }}>
        <tbody>
          {rows.slice(0, 21).map((row, r) => (
            <tr key={r}>
              {row.slice(0, 4).map((cell, c) => (
                <td key={c} style={{ overflowWrap: 'anywhere', whiteSpace: 'pre-wrap', padding: '0.25em 0.4em', borderBottom: '1px solid var(--input-border-color, currentColor)', fontWeight: r === 0 && firstHeader ? 600 : 400 }}>
                  {cell || <Box color="label">—</Box>}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      {(rows.length > 21 || rows.some((row) => row.length > 4)) && <Box color="label">Предпросмотр ограничен; исходные данные не обрезаны.</Box>}
    </Box>
  );
}

export function GridImportPanel(props: {
  block: SiteBlock;
  kind: GridKind;
  otherPageLength: number;
  onApply: (plan: ImportPlan) => void;
  onCancel: () => void;
}) {
  const { block, kind, otherPageLength, onApply, onCancel } = props;
  const [source, setSource] = useState('');
  const pasteArea = useAutoTextArea(source, 14, 2);
  const [format, setFormat] = useState<GridFormat | 'auto'>('auto');
  const [headerChoice, setHeaderChoice] = useState<boolean | null>(null);
  const [mode, setMode] = useState<ImportMode>('replace');
  const [confirm, setConfirm] = useState(false);
  const candidates = format === 'auto' ? detectFormats(source, kind) : [format];
  const resolved = candidates.length === 1 ? candidates[0] : undefined;
  let parsed: ParsedGrid | undefined;
  let plan: ImportPlan | undefined;
  let error = '';
  let firstHeader = headerChoice ?? false;
  if (source.length > maxImportLength) {
    error = 'Вставленный текст слишком большой (максимум 64000 единиц UTF-16).';
  } else if (source) {
    if (!resolved) {
      error = candidates.length > 1 ? 'Найдено несколько подходящих форматов. Выберите нужный вручную.' : 'Формат не распознан. Выберите разделитель вручную и проверьте данные.';
    } else {
      try {
        parsed = parseGrid(source, resolved, kind);
        firstHeader = headerChoice ?? parsed.hasHeader;
        plan = planGridImport(block, parsed, firstHeader, mode, otherPageLength);
      } catch (failure) {
        error = failure instanceof Error ? failure.message : 'Не удалось обработать данные.';
      }
    }
  }
  return (
    <Box style={{ minWidth: 0 }}>
      <Box bold mb={0.5}>Импорт {kind === 'price' ? 'прайс-листа' : 'таблицы'}</Box>
      <FormatPicker kind={kind} value={format} auto onChange={(next) => {
        setFormat(next);
        setHeaderChoice(null);
        setConfirm(false);
      }} />
      <div ref={pasteArea.wrapper} style={{ minWidth: 0 }}>
        <TextArea fluid height={pasteArea.height} value={source} placeholder="Вставьте данные через Ctrl+V" onChange={(text) => {
          setSource(text);
          setConfirm(false);
        }} />
      </div>
      <Box color="label" mt={0.5} mb={0.5}>
        {resolved && source ? `Формат: ${gridFormats[resolved]}` : candidates.length > 1 ? `Возможные форматы: ${candidates.map((item) => gridFormats[item]).join(', ')}` : 'Формат пока не определён'}
      </Box>
      <Box mb={0.5}>
        <Button selected={firstHeader} onClick={() => { setHeaderChoice(true); setConfirm(false); }}>Первая строка — заголовок</Button>
        <Button selected={!firstHeader} onClick={() => { setHeaderChoice(false); setConfirm(false); }}>Первая строка — данные</Button>
      </Box>
      <Box mb={0.5}>
        <Button selected={mode === 'replace'} onClick={() => { setMode('replace'); setConfirm(false); }}>Заменить содержимое</Button>
        <Button selected={mode === 'append'} onClick={() => { setMode('append'); setConfirm(false); }}>Добавить строки</Button>
      </Box>
      {kind === 'table' && mode === 'append' && <Box color="label">Существующие названия столбцов сохранятся; число столбцов должно совпадать.</Box>}
      {kind === 'table' && mode === 'replace' && !firstHeader && <Box color="label">Будут созданы скрытые стандартные названия столбцов.</Box>}
      {kind === 'price' && firstHeader && <Box color="label">Первая строка не будет добавлена: прайс-лист использует стандартные названия столбцов.</Box>}
      {!!error && <NoticeBox danger>{error}</NoticeBox>}
      {!!parsed && parsed.rows.length > 0 && <GridPreview rows={parsed.rows} firstHeader={firstHeader} />}
      {!!plan && <Box color="label" mt={0.5}>Строк данных после импорта: {plan.rows.length - (kind === 'table' ? 1 : 0)}. Сайт не будет сохранён или опубликован автоматически.</Box>}
      {confirm && <NoticeBox>Заменить существующие данные и их форматирование? Действие изменит только текущий черновик в редакторе.</NoticeBox>}
      <Box mt={0.5}>
        <Button icon={confirm ? 'check' : 'download'} color={confirm ? 'bad' : 'good'} disabled={!plan} onClick={() => {
          if (!plan) {
            return;
          }
          if (mode === 'replace' && !confirm) {
            setConfirm(true);
            return;
          }
          onApply(plan);
        }}>{confirm ? 'Подтвердить замену' : mode === 'replace' ? 'Заменить' : 'Добавить строки'}</Button>
        {confirm && <Button onClick={() => setConfirm(false)}>Не заменять</Button>}
        <Button onClick={onCancel}>Отмена</Button>
      </Box>
    </Box>
  );
}

export function GridExportPanel(props: { block: SiteBlock; kind: GridKind; onCancel: () => void }) {
  const { block, kind, onCancel } = props;
  const [format, setFormat] = useState<GridFormat>('markdown');
  const field = useRef<HTMLTextAreaElement>(null);
  const output = exportGrid(block, format);
  const exportArea = useAutoTextArea(output);
  useLayoutEffect(() => {
    if (field.current) {
      field.current.readOnly = true;
      field.current.setAttribute('aria-label', `Экспорт: ${gridFormats[format]}`);
    }
  }, [format]);
  return (
    <Box style={{ minWidth: 0 }}>
      <Box bold mb={0.5}>Экспорт {kind === 'price' ? 'прайс-листа' : 'таблицы'}</Box>
      <FormatPicker kind={kind} value={format} onChange={(next) => {
        if (next !== 'auto') {
          setFormat(next);
        }
      }} />
      <Box color="label" mb={0.5}>Только текст, без начертаний. {kind === 'table' ? 'Первая строка содержит названия столбцов, даже если они скрыты на сайте.' : format === 'markdown' ? 'Первая строка содержит стандартные заголовки.' : 'Без служебных заголовков.'}</Box>
      <div ref={exportArea.wrapper} style={{ minWidth: 0 }}>
        <TextArea ref={field} fluid height={exportArea.height} value={output} onChange={() => {}} />
      </div>
      <Box mt={0.5}>
        <Button icon="copy" onClick={() => { field.current?.focus(); field.current?.select(); }}>Выделить текст</Button>
        <Box inline color="label" mr={0.5}>Ctrl+C — копировать</Box>
        <Button onClick={onCancel}>Закрыть</Button>
      </Box>
    </Box>
  );
}

export function GridTransferButtons(props: { onImport: () => void; onExport: () => void }) {
  return (
    <Box mb={0.5}>
      <Button icon="download" color="transparent" onClick={props.onImport}>Импорт</Button>
      <Button icon="upload" color="transparent" onClick={props.onExport}>Экспорт</Button>
    </Box>
  );
}
