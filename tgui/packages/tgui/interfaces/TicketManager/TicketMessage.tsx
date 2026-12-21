import DOMPurify from 'dompurify';
import { createElement, type ReactNode } from 'react';
import { Box, Stack } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { CONNECTED, DISCONNECTED, TICKET_LOG } from './constants';
import { toLocalTime } from './helpers';
import type { ManagerData, MessageProps } from './types';

const LOCAL_ASSET_PATH_REGEX =
  /^\/(?!\/)[a-zA-Z0-9._/-]+\.(?:png|jpe?g|gif|webp|svg|ogg|mp3|wav)$/i;
const BLOCKED_MEDIA_HOSTS = new Set(['localhost', '127.0.0.1', '[::1]', '0.0.0.0']);

function isAllowedLinkUrl(rawValue: string): boolean {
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

function isAllowedMediaUrl(rawValue: string): boolean {
  const value = rawValue.trim();
  if (!value) {
    return false;
  }
  if (LOCAL_ASSET_PATH_REGEX.test(value) && !value.includes('..')) {
    return true;
  }
  try {
    const parsed = new URL(value);
    return (
      parsed.protocol === 'https:' &&
      !BLOCKED_MEDIA_HOSTS.has(parsed.hostname.toLowerCase())
    );
  } catch {
    return false;
  }
}

function normalizeTicketElements(wrapper: HTMLElement) {
  for (const element of Array.from(wrapper.querySelectorAll('a, img, audio'))) {
    const tagName = element.tagName.toLowerCase();
    if (tagName === 'a') {
      const href = element.getAttribute('href');
      if (!href || !isAllowedLinkUrl(href)) {
        element.removeAttribute('href');
      } else {
        element.setAttribute('rel', 'noopener noreferrer');
        element.setAttribute('target', '_blank');
      }
      continue;
    }

    const src = element.getAttribute('src');
    if (!src || !isAllowedMediaUrl(src)) {
      element.remove();
    }
  }
}

function splitMessage(message: string) {
  const clean = DOMPurify.sanitize(message, {
    ALLOWED_TAGS: [
      'b',
      'i',
      'u',
      'span',
      'a',
      'strong',
      'em',
      'small',
      'abbr',
      'code',
      'br',
      'audio',
      'img',
    ],
    ALLOWED_ATTR: [
      'href',
      'src',
      'alt',
      'title',
      'controls',
      'type',
      'rel',
      'target',
      'class',
    ],
  });

  const wrapper = document.createElement('div');
  wrapper.innerHTML = clean;
  normalizeTicketElements(wrapper);

  let blockElement: ReactNode = null;
  for (const element of Array.from(wrapper.children)) {
    const tagName = element.tagName.toLowerCase();
    if (isInlineTag(tagName)) {
      continue;
    }

    if (!blockElement) {
      const props: Record<string, string> = {};
      for (const attribute of Array.from(element.attributes)) {
        props[attribute.name] = attribute.value;
      }
      blockElement = createElement(tagName, props);
    }
    element.remove();
  }

  return {
    textElements: wrapper.hasChildNodes() && (
      <Box as="span" dangerouslySetInnerHTML={{ __html: wrapper.innerHTML }} />
    ),
    blockElement,
  };
}

function isInlineTag(tag: string): boolean {
  return [
    'b',
    'i',
    'u',
    'span',
    'a',
    'strong',
    'em',
    'small',
    'abbr',
    'code',
    'br',
  ].includes(tag);
}

type TicketMessageProps = {
  hasStaffAccess: boolean;
  messageHolder: MessageProps;
};

export function TicketMessage(props: TicketMessageProps) {
  const { data } = useBackend<ManagerData>();
  const { userKey } = data;
  const { messageHolder, hasStaffAccess } = props;
  const { sender, message, time } = messageHolder;

  const messageSender = userKey === sender;

  if (sender === DISCONNECTED || sender === CONNECTED) {
    return (
      <Stack
        fill
        className={classes([
          'TicketMessage__Connection',
          sender === CONNECTED && 'TicketMessage__Connection--connected',
        ])}
      >
        <div className="ticket-message">{message}</div>
        <div className="ticket-time">{toLocalTime(time)}</div>
      </Stack>
    );
  }

  if (sender === TICKET_LOG) {
    return (
      hasStaffAccess && (
        <Stack fill className="TicketMessage TicketMessage__Log">
          <div className="ticket-message">{message}</div>
          <div className="ticket-time">{toLocalTime(time)}</div>
        </Stack>
      )
    );
  }

  const { textElements, blockElement } = splitMessage(message);
  return (
    <Stack fill reverse={messageSender} className="TicketMessage__Wrapper">
      <Stack.Item
        className={classes([
          'TicketMessage',
          messageSender && 'TicketMessage--sendedMessage',
        ])}
      >
        <div className="TicketMessage__Sender">{sender}</div>
        <div className="TicketMessage__Content">
          {blockElement && (
            <div className="TicketMessage__Embed">{blockElement}</div>
          )}
          {textElements}
          <div className="ticket-time">{toLocalTime(time)}</div>
        </div>
      </Stack.Item>
      <Stack.Item grow />
    </Stack>
  );
}
