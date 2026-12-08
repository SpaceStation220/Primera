import { useEffect, useRef, useState } from 'react';
import {
  nextSiteUploadAction,
  type SiteUpload,
  type SiteUploadStatus,
  type SiteWriteAction,
  type SiteWritePayload,
  splitSiteDocument,
} from './SiteUpload';

export function useSiteUpload(
  act: (action: string, payload?: Record<string, unknown>) => void,
  status?: SiteUploadStatus | null,
) {
  const [transfer, setTransfer] = useState<SiteUpload | null>(null);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const [committing, setCommitting] = useState(false);
  const active = useRef<SiteUpload | null>(null);
  const sent = useRef(new Set<string>());
  const serial = useRef(0);
  const send = useRef(act);
  send.current = act;
  const matched = transfer && status?.id === transfer.id ? status : null;
  const next = matched?.next;
  const state = matched?.state;
  const serverError = matched?.error;

  useEffect(() => {
    if (!transfer || active.current !== transfer) return;
    if (state === 'complete' || state === 'error') {
      active.current = null;
      setTransfer(null);
      setCommitting(false);
      setError(state === 'error' ? serverError || 'Сервер отклонил документ.' : '');
      setMessage(state === 'complete' ? (transfer.action === 'site_publish' ? 'Сайт опубликован.' : 'Черновик сохранён.') : '');
      return;
    }
    const command = nextSiteUploadAction(transfer, state && next !== undefined ? { id: transfer.id, state, next } : null);
    if (command && !sent.current.has(command.key)) {
      sent.current.add(command.key);
      if (command.key === 'commit') setCommitting(true);
      send.current(command.action, command.payload);
    }
    const timer = setTimeout(() => {
      if (active.current !== transfer) return;
      const finalSent = sent.current.has('commit');
      active.current = null;
      send.current('site_upload_cancel', { upload_id: transfer.id });
      setTransfer(null);
      setCommitting(false);
      setError(finalSent
        ? 'Сервер не подтвердил результат сохранения. Проверьте ревизию и содержимое перед повторной отправкой.'
        : 'Сервер не подтвердил передачу документа. Изменения остались в редакторе. Повторите попытку.');
    }, 15000);
    return () => clearTimeout(timer);
  }, [transfer, next, state, serverError]);

  const upload = (action: SiteWriteAction, payload: SiteWritePayload) => {
    if (active.current) return false;
    setError('');
    setMessage('');
    try {
      const parts = splitSiteDocument(payload);
      const job = { id: `${Date.now()}-${++serial.current}-${Math.random().toString(36).slice(2, 10)}`, action, payload, parts };
      sent.current.clear();
      active.current = job;
      setTransfer(job);
      return true;
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : 'Не удалось подготовить документ к передаче.');
      return false;
    }
  };
  const cancel = () => {
    if (!active.current || sent.current.has('commit')) return;
    send.current('site_upload_cancel', { upload_id: active.current.id });
    active.current = null;
    setTransfer(null);
    setCommitting(false);
    setMessage('Передача отменена. Документ остался в редакторе.');
  };
  return {
    upload,
    cancel,
    clearNotice: () => { setError(''); setMessage(''); },
    busy: !!transfer,
    committing,
    error,
    message,
    progress: transfer ? `${next ?? 0}/${transfer.parts.length}` : '',
  };
}
