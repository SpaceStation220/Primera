import { useMemo, useState } from 'react';
import { Box, Button, Modal, NoticeBox, Section } from 'tgui-core/components';
import type { MarkupFailure } from './Markup';
import { getMarkupHint } from './MarkupHints';
import { getQuickFixes, type QuickFix, quickFixPreview } from './QuickFix';

const codeStyle = { whiteSpace: 'pre-wrap', overflowWrap: 'anywhere', userSelect: 'text', margin: '0.25em 0 0.5em' } as const;

export function MarkupHintDialog(props: {
  failure: MarkupFailure;
  source: string;
  onApply: (fix: QuickFix) => boolean;
  onClose: () => void;
  onJump?: () => void;
}) {
  const { failure, source, onApply, onClose, onJump } = props;
  const { error, line, diagnostic } = failure;
  const hint = getMarkupHint(error);
  const fixes = useMemo(() => getQuickFixes(source, failure), [source, failure]);
  const [selected, setSelected] = useState(0);
  const [context, setContext] = useState(false);
  const [details, setDetails] = useState(false);
  const [failed, setFailed] = useState(false);
  const fix = fixes[selected] || fixes[0];
  const preview = fix && quickFixPreview(source, fix, context);
  const column = diagnostic.from === 0 ? 1 : diagnostic.from - source.lastIndexOf('\n', diagnostic.from - 1);
  return <Modal>
    <Box style={{ width: '32rem', maxWidth: '90vw', maxHeight: '80vh', display: 'flex', flexDirection: 'column', textAlign: 'left', overflowWrap: 'anywhere', overflowY: 'auto' }}>
      <Section title="Как исправить?" buttons={<Button icon="times" tooltip="Закрыть" onClick={onClose} />}>
        <Box bold>Строка {line}, столбец {column}: {error}</Box>
      </Section>
      <div style={{ minHeight: '4rem', overflowY: 'auto', flex: '1 1 auto' }}>
        {diagnostic.detail && <Box bold mb={0.5}>{diagnostic.detail}</Box>}
        {fix && preview ? <>
          {fixes.length > 1 && <Box mb={0.5}>{fixes.map((option, index) => <Button key={`${option.from}:${option.to}:${option.replacement}`} selected={index === selected} onClick={() => { setSelected(index); setFailed(false); }}>{option.label}</Button>)}</Box>}
          <Box bold>{fix.label}</Box>
          <Box color="bad">До</Box>
          <pre style={codeStyle}>{preview.before || '(пустая строка)'}</pre>
          <Box color="good">После</Box>
          <pre style={codeStyle}>{preview.after || '(пустая строка)'}</pre>
          <Button selected={context} onClick={() => setContext(!context)}>{context ? 'Скрыть контекст' : 'Показать контекст'}</Button>
          <Button selected={details} onClick={() => setDetails(!details)}>{details ? 'Скрыть справку' : 'Подробнее'}</Button>
        </> : <Box color="label">Безопасное точечное исправление не найдено.</Box>}
        {(!fix || details) && <Box mt={0.5}>
          <Box>{hint.explanation}</Box>
          {hint.example && <>
            <Box color="bad" bold>Неправильно — пример</Box><pre style={codeStyle}>{hint.example.incorrect}</pre>
            <Box color="good" bold>Правильно — пример</Box><pre style={codeStyle}>{hint.example.correct}</pre>
          </>}
        </Box>}
      </div>
      <Box mt={0.5} style={{ flex: '0 0 auto' }}>
        {failed && <NoticeBox danger>Исправление не применено: текст изменился или нативное редактирование недоступно.</NoticeBox>}
        {fix && <Button icon="wrench" onClick={() => { if (!onApply(fix)) setFailed(true); }}>Применить исправление</Button>}
        {onJump && <Button icon="arrow-right" onClick={onJump}>К строке {line}</Button>}
        <Button onClick={onClose}>Закрыть</Button>
      </Box>
    </Box>
  </Modal>;
}
