import type { SiteBlock } from './BlockData';

export type SiteWriteAction = 'site_save' | 'site_publish';
export type SiteWritePayload = {
  address: string;
  id: number;
  revision: number;
  title: string;
  category: string;
  blocks: SiteBlock[];
};
export type SiteUploadStatus = {
  id: string;
  next: number;
  state: 'receiving' | 'complete' | 'error';
  error?: string;
};
export type SiteUpload = {
  id: string;
  action: SiteWriteAction;
  payload: SiteWritePayload;
  parts: string[];
};

// Budget the escaped JSON string, not just its UTF-16 length. Each action
// remains well below the default 32 TGUI transport chunks, including metadata.
export const SITE_UPLOAD_PART_BUDGET = 8192;
export const SITE_UPLOAD_MAX_PARTS = 64;
export const SITE_UPLOAD_MAX_BYTES = 128000;

export function splitSiteDocument(payload: SiteWritePayload): string[] {
  const text = JSON.stringify({
    title: payload.title,
    category: payload.category,
    blocks: payload.blocks,
  });
  const parts: string[] = [];
  let part = '';
  let size = 0;
  let bytes = 0;
  for (const character of text) {
    // JSON.stringify escapes isolated UTF-16 surrogates in the original document.
    const encoded = encodeURIComponent(JSON.stringify(character).slice(1, -1)).length;
    bytes += encodeURIComponent(character).replace(/%[0-9A-F]{2}/g, 'x').length;
    if (bytes > SITE_UPLOAD_MAX_BYTES) {
      throw new Error('Документ превышает технический лимит передачи NTnet.');
    }
    if (size + encoded > SITE_UPLOAD_PART_BUDGET) {
      parts.push(part);
      part = '';
      size = 0;
    }
    part += character;
    size += encoded;
  }
  if (part) parts.push(part);
  if (parts.length > SITE_UPLOAD_MAX_PARTS) {
    throw new Error('Слишком много частей документа NTnet.');
  }
  return parts;
}

export function nextSiteUploadAction(transfer: SiteUpload, status?: SiteUploadStatus | null) {
  const { id, action, payload, parts } = transfer;
  if (!status || status.id !== id) {
    return {
      key: 'begin',
      action: 'site_upload_begin',
      payload: { upload_id: id, operation: action, address: payload.address, id: payload.id, revision: payload.revision, count: parts.length },
    };
  }
  if (status.state !== 'receiving' || !Number.isInteger(status.next) || status.next < 0 || status.next > parts.length) return null;
  if (status.next === parts.length) {
    return { key: 'commit', action: 'site_upload_commit', payload: { upload_id: id } };
  }
  return {
    key: `part:${status.next}`,
    action: 'site_upload_part',
    payload: { upload_id: id, index: status.next, part: parts[status.next] },
  };
}
