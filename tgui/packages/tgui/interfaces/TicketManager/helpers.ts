import type { TicketAttachment } from './types';

const LOCAL_ASSET_PATH_REGEX =
  /^\/(?!\/)[a-zA-Z0-9._/-]+\.(?:png|jpe?g|gif|webp|svg|ogg|mp3|wav)$/i;
const BLOCKED_MEDIA_HOSTS = new Set([
  'localhost',
  '127.0.0.1',
  '[::1]',
  '[::]',
  '0.0.0.0',
]);

export function isAllowedLinkUrl(rawValue: string): boolean {
  const value = rawValue.trim();
  if (!value) {
    return false;
  }
  try {
    const parsed = new URL(value);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:';
  } catch {
    return false;
  }
}

export function isAllowedExternalMediaUrl(rawValue: string): boolean {
  const value = rawValue.trim();
  if (!value) {
    return false;
  }
  try {
    const parsed = new URL(value);
    const hostname = parsed.hostname.toLowerCase();
    return (
      parsed.protocol === 'https:' &&
      !BLOCKED_MEDIA_HOSTS.has(hostname) &&
      !hostname.startsWith('127.') &&
      !hostname.endsWith('.localhost')
    );
  } catch {
    return false;
  }
}

export function isAllowedMediaUrl(rawValue: string): boolean {
  const value = rawValue.trim();
  if (!value) {
    return false;
  }
  if (LOCAL_ASSET_PATH_REGEX.test(value) && !value.includes('..')) {
    return true;
  }
  return isAllowedExternalMediaUrl(value);
}

export function isAllowedTicketAttachment(
  attachment: TicketAttachment,
): boolean {
  if (attachment.type === 'link') {
    return isAllowedLinkUrl(attachment.url);
  }
  if (attachment.type === 'image' || attachment.type === 'audio') {
    return isAllowedExternalMediaUrl(attachment.url);
  }
  return false;
}

export function toLocalTime(date: string) {
  return new Date(`${date} UTC`).toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
  });
}
