import { resolveAsset } from '../../assets';
import { blankPropRegex, propRegex } from './helpers';

export const TEXTAREA_INPUT_HEIGHT = 300;
export const REPLACEMENT_TOKEN_START_REGEX = /\[(\w*)$/;

const DEFAULT_BLANK_INFO =
  'Перед заполнением прочитать от начала до конца | Во всех PDA имеется ручка';
const DIGITS_ONLY_REGEX = /^\d{1,4}$/;

export type BlankBlock =
  | {
      kind: 'blank_header';
      id: string;
      name: string;
      station: string;
      category: string;
      info: string;
    }
  | {
      kind: 'blank_footer';
      content: string;
    };

export function parseBlankBlock(raw: string): BlankBlock | null {
  if (/^\[blank_header\b/i.test(raw)) {
    const content = raw.replace(/^\[blank_header\s*|\]$/gi, '').trim();
    return {
      kind: 'blank_header',
      id: content.match(blankPropRegex('id'))?.[1]?.trim() || '',
      name: content.match(blankPropRegex('name'))?.[1]?.trim() || '',
      station: content.match(blankPropRegex('station'))?.[1]?.trim() || '',
      category: content.match(blankPropRegex('category'))?.[1]?.trim() || '',
      info:
        content.match(blankPropRegex('info'))?.[1]?.trim() ||
        DEFAULT_BLANK_INFO,
    };
  }
  if (/^\[blank_footer\b/i.test(raw)) {
    const content = raw.replace(/^\[blank_footer\s*|\]$/gi, '').trim();
    return {
      kind: 'blank_footer',
      content: content.match(blankPropRegex('content'))?.[1]?.trim() || '',
    };
  }
  return null;
}

export function createLogoElement(
  assetName: string,
  widthValue: string,
): HTMLImageElement {
  const img = document.createElement('img');
  img.src = resolveAsset(assetName);
  if (widthValue && DIGITS_ONLY_REGEX.test(widthValue)) {
    img.setAttribute('width', widthValue);
  }
  return img;
}

export function createBlankElement(block: BlankBlock): HTMLElement {
  if (block.kind === 'blank_footer') {
    const footer = document.createElement('div');
    footer.className = 'blank_footer';
    footer.appendChild(document.createElement('hr'));
    footer.appendChild(document.createTextNode(block.content));
    return footer;
  }

  const blank = document.createElement('div');
  blank.className = 'blank';

  const header = document.createElement('div');
  header.className = 'blank_header';

  const logo = document.createElement('div');
  logo.className = 'blank_logo';
  logo.appendChild(createLogoElement('nanotrasen-logo', ''));

  const content = document.createElement('div');
  content.className = 'blank_content';

  const idSpan = document.createElement('span');
  idSpan.className = 'id';
  idSpan.textContent = `Форма ${block.id}`;

  const nameSpan = document.createElement('span');
  nameSpan.className = 'name';
  nameSpan.textContent = block.name;

  const stationSpan = document.createElement('span');
  stationSpan.className = 'station';
  stationSpan.appendChild(
    document.createTextNode('Научная станция Nanotrasen'),
  );
  stationSpan.appendChild(document.createElement('br'));

  const stationNameSpan = document.createElement('span');
  stationNameSpan.className = 'station_name';
  stationNameSpan.textContent = block.station;
  stationSpan.appendChild(stationNameSpan);

  const categorySpan = document.createElement('span');
  categorySpan.className = 'category';
  categorySpan.textContent = block.category;

  content.append(
    idSpan,
    nameSpan,
    document.createElement('hr'),
    stationSpan,
    categorySpan,
  );
  header.append(logo, content);

  const notice = document.createElement('span');
  notice.className = 'blank_notice';
  notice.append(
    document.createElement('hr'),
    document.createTextNode(block.info),
    document.createElement('hr'),
  );

  blank.append(header, notice);
  return blank;
}

export function createLogoFromToken(token: string): HTMLImageElement | null {
  const widthValue = token.match(propRegex('width'))?.[1] || '';
  if (/^\[nt_logo\b/i.test(token)) {
    return createLogoElement('nanotrasen-logo', widthValue);
  }
  if (/^\[syndie_logo\b/i.test(token)) {
    return createLogoElement('syndielogo.png', widthValue);
  }
  return null;
}
