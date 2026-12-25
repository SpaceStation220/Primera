import { useLayoutEffect, useMemo, useRef, useState } from 'react';
import { Box, Button, Modal, NoticeBox, Section, Stack, TextArea } from 'tgui-core/components';
import type { SiteBlock } from './BlockData';
import { MarkupHintDialog } from './MarkupHintDialog';
import { analyzePage, EXTERNAL_LIMIT, exportPage, type ImportMode, pageContentLength, type PageFormat, pageFormats, planPageImport, SOURCE_LIMIT } from './PageTransfer';
import { applyQuickFix } from './QuickFix';
import { SiteView } from './Shared';

type Props = {
  blocks: SiteBlock[];
  markupError: string | null;
  title: string;
  category: string;
  owner: string;
  onApply: (blocks: SiteBlock[], mode: ImportMode) => boolean;
  onClose: () => void;
};
const formats = Object.keys(pageFormats) as PageFormat[];
function FormatButtons(props: { value: PageFormat | 'auto'; auto?: boolean; onSelect: (format: PageFormat | 'auto') => void }) {
  return <Box mb={0.5}>
    {props.auto && <Button selected={props.value === 'auto'} onClick={() => props.onSelect('auto')}>Авто</Button>}
    {formats.map((format) => <Button key={format} selected={props.value === format} onClick={() => props.onSelect(format)}>{pageFormats[format]}</Button>)}
  </Box>;
}
function Warnings(props: { warnings: string[] }) {
  const [expanded, setExpanded] = useState(false);
  if (!props.warnings.length) return null;
  return <NoticeBox>
    <Button icon={expanded ? 'chevron-down' : 'chevron-right'} color="transparent" onClick={() => setExpanded(!expanded)}>Предупреждения: {props.warnings.length} — {expanded ? 'свернуть' : 'развернуть'}</Button>
    {expanded ? props.warnings.map((message) => <Box key={message} mt={0.25}>{message}</Box>) : <Box color="label">Есть преобразования или потери оформления. Полный список доступен по раскрытию.</Box>}
  </NoticeBox>;
}
export function PageTransferPanel(props: Props) {
  const [tab, setTab] = useState<'import' | 'export'>('import');
  const [source, setSource] = useState('');
  const [view, setView] = useState<'source' | 'preview'>('source');
  const importField = useRef<HTMLTextAreaElement>(null);
  const [analyzed, setAnalyzed] = useState<string | null>(null);
  const [format, setFormat] = useState<PageFormat | 'auto'>('auto');
  const [exportFormat, setExportFormat] = useState<PageFormat>('ntnet');
  const [method, setMethod] = useState<ImportMode>('replace');
  const [confirm, setConfirm] = useState(false);
  const [failed, setFailed] = useState(false);
  const [hint, setHint] = useState(false);
  const exportField = useRef<HTMLTextAreaElement>(null);
  useLayoutEffect(() => { if (exportField.current) exportField.current.readOnly = true; }, [tab, exportFormat, props.markupError]);
  const inputLimit = format === 'auto' || format === 'ntnet' ? SOURCE_LIMIT : EXTERNAL_LIMIT;
  const current = analyzed !== null && analyzed === source;
  const result = useMemo(() => analyzed === null ? null : analyzePage(analyzed, format), [analyzed, format]);
  const plan = useMemo(() => {
    if (!result?.ok || !current) return null;
    if (method === 'append' && props.markupError) return { error: 'Сначала исправьте текущий свободный документ или выберите замену.' };
    try { return { blocks: planPageImport(props.blocks, result.blocks, method) }; }
    catch (error) { return { error: error instanceof Error ? error.message : 'Не удалось объединить страницы.' }; }
  }, [result, current, method, props.blocks, props.markupError]);
  const output = useMemo(() => tab === 'export' && !props.markupError ? exportPage(props.blocks, exportFormat) : null, [tab, props.blocks, props.markupError, exportFormat]);
  const reset = () => { setConfirm(false); setFailed(false); setHint(false); };
  const needsConfirmation = !!props.markupError || (method === 'replace' && props.blocks.length > 0) || !!result?.warnings.length;
  const failure = current && result && !result.ok ? result.failure : undefined;
  const changeSource = (value: string) => { setSource(value); setAnalyzed(null); reset(); };
  const button = plan && 'blocks' in plan && plan.blocks;
  const chooseFormat = (next: PageFormat | 'auto') => { setFormat(next); reset(); };
  return <>
    <Modal>
      <Box style={{ width: '40rem', maxWidth: '90vw', height: '78vh', maxHeight: '85vh', display: 'flex', flexDirection: 'column', textAlign: 'left', overflowWrap: 'anywhere', overflowY: 'auto' }}>
        <div style={{ flex: '0 0 auto' }}>
          <Section title="Импорт / экспорт" buttons={<Button icon="times" tooltip="Закрыть" onClick={props.onClose} />}>
            <Button selected={tab === 'import'} onClick={() => { setTab('import'); reset(); }}>Импорт</Button>
            <Button selected={tab === 'export'} onClick={() => { setTab('export'); reset(); }}>Экспорт</Button>
            {tab === 'import' ? <>
              <FormatButtons value={format} auto onSelect={chooseFormat} />
              <Button selected={view === 'source'} onClick={() => setView('source')}>Исходный текст</Button>
              <Button selected={view === 'preview'} onClick={() => setView('preview')}>Предпросмотр</Button>
              <Button icon="search" disabled={source.length > inputLimit} onClick={() => { setAnalyzed(source); reset(); setView('preview'); }}>Анализ</Button>
            </> : <FormatButtons value={exportFormat} onSelect={(next) => { if (next !== 'auto') setExportFormat(next); }} />}
          </Section>
        </div>
        <div style={{ overflowY: 'auto', minHeight: '4rem', flex: '1 1 auto' }}>
          {tab === 'import' ? <>
            {!current && <Box color="label" mb={0.5}>Нажмите «Анализ», чтобы обработать документ. Изменения текста требуют повторного анализа.</Box>}
            {current && result?.detection && <Box mb={0.5}>
              {result.detection.note}
              {!result.detection.format && <Box>{result.detection.candidates.map((candidate) => <Button key={candidate} onClick={() => chooseFormat(candidate)}>{pageFormats[candidate]}</Button>)}</Box>}
            </Box>}
            {current && result?.mismatch && <NoticeBox>
              {result.mismatch.note} Ручной выбор остаётся активным.
              <Box>{result.mismatch.candidates.map((candidate) => <Button key={candidate} onClick={() => chooseFormat(candidate)}>Выбрать {pageFormats[candidate]}</Button>)}</Box>
            </NoticeBox>}
            {current && result?.ok && <Box color="label">Формат: {pageFormats[result.format]} · {result.blocks.length} блоков · {result.length} символов · 0 ошибок</Box>}
            {current && result && !result.ok && <NoticeBox danger>{result.error}</NoticeBox>}
            {failure && <Button icon="question-circle" onClick={() => setHint(true)}>Как исправить?</Button>}
            {current && result && <Warnings warnings={result.warnings} />}
            {props.markupError && <NoticeBox danger>Текущий свободный редактор содержит ошибку. Добавление и экспорт недоступны; замена потребует явного подтверждения отбрасывания текста.</NoticeBox>}
            {plan && 'error' in plan && <NoticeBox danger>{plan.error}</NoticeBox>}
            <div style={{ display: view === 'source' ? undefined : 'none' }}>
              <TextArea ref={importField} fluid height="24em" value={source} placeholder="Вставьте документ через Ctrl+V" onChange={changeSource} />
              <Box color={source.length > inputLimit ? 'bad' : 'label'}>{source.length}/{inputLimit} единиц UTF-16</Box>
            </div>
            {view === 'preview' && (button ? <Section title="Предпросмотр итоговой страницы">
              <Box color="label">{button.length}/40 блоков · {pageContentLength(button)}/12000 символов · {result?.warnings.length || 0} предупреждений</Box>
              <SiteView title={props.title} category={props.category} owner={props.owner} blocks={button} />
            </Section> : <Box color="label">Предпросмотр недоступен. Проверьте исходный текст, формат и диагностику.</Box>)}
          </> : <>
            {props.markupError && <NoticeBox danger>Исправьте текущую разметку перед экспортом. Старый черновик не будет экспортирован.</NoticeBox>}
            {output && !output.ok && <NoticeBox danger>{output.error}</NoticeBox>}
            {output?.ok && <>
              <Warnings warnings={output.warnings} />
              {!output.warnings.length && <Box color="label">Потерь представления в проверенной модели не обнаружено.</Box>}
              <TextArea ref={exportField} fluid height="24em" value={output.text} onChange={() => {}} />
            </>}
          </>}
        </div>
        <Box mt={0.5} style={{ flex: '0 0 auto' }}>
          {tab === 'import' ? <>
            <Box>
              <Button selected={method === 'replace'} onClick={() => { setMethod('replace'); reset(); }}>Заменить страницу</Button>
              <Button selected={method === 'append'} onClick={() => { setMethod('append'); reset(); }}>Добавить в конец</Button>
            </Box>
            {confirm && <NoticeBox>{props.markupError ? 'Отбросить некорректный свободный текст и заменить его импортом? ' : method === 'replace' ? 'Заменить текущий черновик? ' : 'Добавить содержимое? '}{result?.warnings.length ? 'Подтвердите указанные преобразования и потери оформления.' : ''}</NoticeBox>}
            {failed && <NoticeBox danger>Импорт не применён: нативное редактирование недоступно. Черновик не изменён.</NoticeBox>}
            <Stack align="center" wrap="wrap">
              <Stack.Item><Button icon={confirm ? 'check' : 'download'} color={confirm ? 'bad' : 'good'} disabled={!button} onClick={() => {
                if (!button) return;
                if (needsConfirmation && !confirm) { setConfirm(true); return; }
                if (!props.onApply(button, method)) setFailed(true);
              }}>{confirm ? 'Подтвердить импорт' : method === 'replace' ? 'Заменить' : 'Добавить'}</Button></Stack.Item>
              {confirm && <Stack.Item><Button onClick={() => setConfirm(false)}>Не применять</Button></Stack.Item>}
              <Stack.Item><Button onClick={props.onClose}>Отмена</Button></Stack.Item>
              <Stack.Item grow><Box color="label">Только локальный черновик.</Box></Stack.Item>
            </Stack>
          </> : <>
            {output?.ok && <><Button icon="copy" onClick={() => { exportField.current?.focus(); exportField.current?.select(); }}>Выделить текст</Button><Box inline color="label" mr={1}>Ctrl+C — копировать</Box></>}
            <Button onClick={props.onClose}>Закрыть</Button>
          </>}
        </Box>
      </Box>
    </Modal>
    {tab === 'import' && hint && failure && <MarkupHintDialog failure={failure} source={source} onClose={() => setHint(false)} onJump={() => {
      setHint(false);
      setView('source');
      // The input remains mounted when the preview tab is active.
      window.requestAnimationFrame(() => { importField.current?.focus(); importField.current?.setSelectionRange(failure.diagnostic.from, failure.diagnostic.to); });
    }} onApply={(fix) => {
      const next = applyQuickFix(source, fix);
      if (next === null) return false;
      setSource(next);
      setAnalyzed(next);
      reset();
      return true;
    }} />}
  </>;
}
