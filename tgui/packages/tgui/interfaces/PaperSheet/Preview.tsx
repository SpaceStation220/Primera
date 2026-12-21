import { Marked } from 'marked';
import { markedSmartypants } from 'marked-smartypants';
import { type RefObject, type SetStateAction, useEffect, useMemo } from 'react';
import { Box, Section } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { sanitizeText } from '../../sanitize';
import {
  type BlankBlock,
  createBlankElement,
  createLogoFromToken,
  parseBlankBlock,
} from './constants';
import {
  canEdit,
  createWriteButtonId,
  getWriteButtonLocation,
  walkTokens,
} from './helpers';
import { StampView } from './StampView';
import type { PaperContext, PaperInput, PaperReplacement } from './types';

interface CustomToken {
  token: string;
  element: string;
  isBlock?: boolean;
  closingTag?: boolean;
}

const CUSTOM_TOKENS: CustomToken[] = [
  {
    token: '!',
    element: 'strong',
    isBlock: false,
  },
  {
    token: '-#',
    element: 'small',
    isBlock: true,
  },
  {
    token: '---',
    element: 'hr',
    isBlock: false,
  },
  {
    token: '===',
    element: 'center',
    isBlock: false,
    closingTag: true,
  },
];

type PreviewViewProps = {
  paperContext: PaperContext;
  scrollableRef: RefObject<HTMLDivElement | null>;
  activeWriteButtonId: string;
  textAreaTextForPreview: string;
  usedReplacementsRef: RefObject<PaperReplacement[]>;
  handleOnScroll: (this: GlobalEventHandlers, event: Event) => any;
  setActiveWriteButtonId: (value: SetStateAction<string>) => void;
  setTextAreaActive: (value: SetStateAction<boolean>) => void;
};

const FIELD_REGEX: RegExp = /\[input_field(?:\]|\s+autofill_type=(\w+)\])/gi;
const CHILD_INPUT_REGEX: RegExp = /\[child_(\d+)\]/gi;
const BLANK_BLOCK_REGEX: RegExp = /\[(blank_header|blank_footer)[^[]*?\]/gi;
const LOGO_TOKEN_REGEX: RegExp = /\[(nt_logo|syndie_logo)[^[]*?\]/gi;
const REPLACEMENT_TOKEN_REGEX: RegExp = /\[(\w+)\]/gi;
const COLOR_VALUE_REGEX: RegExp =
  /^(?:#[0-9a-fA-F]{3,8}|[a-zA-Z]{1,32}|rgb\(\s*\d{1,3}\s*,\s*\d{1,3}\s*,\s*\d{1,3}\s*\))$/;
const FONT_VALUE_REGEX: RegExp = /^[a-zA-Z0-9\s,'-]{1,80}$/;

const DOCUMENT_END_BUTTON_ID = 'document_end';
const INPUT_FIELD_BUTTON_AUTOFILL_TYPE_ATTRIBUTE = 'autofill-type';

function normalizeColor(color: string): string {
  const trimmed = color.trim();
  return COLOR_VALUE_REGEX.test(trimmed) ? trimmed : '#000000';
}

function normalizeFont(font: string): string {
  const trimmed = font.trim();
  return FONT_VALUE_REGEX.test(trimmed) ? trimmed : 'Verdana';
}

function replaceTextTokens(
  root: Node,
  pattern: RegExp,
  buildReplacement: (match: RegExpExecArray) => Node | string | null,
) {
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  const textNodes: Text[] = [];
  let current = walker.nextNode();
  while (current) {
    textNodes.push(current as Text);
    current = walker.nextNode();
  }

  for (const textNode of textNodes) {
    const value = textNode.nodeValue;
    if (!value) {
      continue;
    }

    const regex = new RegExp(pattern.source, pattern.flags);
    let lastIndex = 0;
    let changed = false;
    const fragment = document.createDocumentFragment();
    let match = regex.exec(value);

    while (match !== null) {
      const replacement = buildReplacement(match);
      if (replacement === null) {
        fragment.appendChild(
          document.createTextNode(
            value.slice(lastIndex, match.index + match[0].length),
          ),
        );
      } else {
        changed = true;
        if (match.index > lastIndex) {
          fragment.appendChild(
            document.createTextNode(value.slice(lastIndex, match.index)),
          );
        }
        if (typeof replacement === 'string') {
          if (replacement) {
            fragment.appendChild(document.createTextNode(replacement));
          }
        } else {
          fragment.appendChild(replacement);
        }
      }
      lastIndex = match.index + match[0].length;
      if (match[0].length === 0) {
        regex.lastIndex++;
      }
      match = regex.exec(value);
    }

    if (!changed) {
      continue;
    }
    if (lastIndex < value.length) {
      fragment.appendChild(document.createTextNode(value.slice(lastIndex)));
    }
    textNode.replaceWith(fragment);
  }
}

function extractBlankBlocks(
  rawText: string,
  nonce: string,
): { text: string; blocks: Map<string, BlankBlock> } {
  const blocks = new Map<string, BlankBlock>();
  let index = 0;
  const text = rawText.replace(BLANK_BLOCK_REGEX, (match) => {
    const parsed = parseBlankBlock(match);
    if (!parsed) {
      return match;
    }
    const marker = `PAPERBLOCK${nonce}N${index++}END`;
    blocks.set(marker, parsed);
    return marker;
  });
  return { text, blocks };
}

function applyTextReplacementsToBlank(
  block: BlankBlock,
  replacements: PaperReplacement[],
): BlankBlock {
  const replacePlain = (input: string) =>
    input.replace(REPLACEMENT_TOKEN_REGEX, (match, key) => {
      const entry = replacements.find((item) => item.key === key);
      if (!entry) {
        return match;
      }
      const temp = document.createElement('div');
      temp.innerHTML = sanitizeText(entry.value, false);
      return temp.textContent ?? match;
    });

  if (block.kind === 'blank_footer') {
    return { kind: 'blank_footer', content: replacePlain(block.content) };
  }
  return {
    kind: 'blank_header',
    id: replacePlain(block.id),
    name: replacePlain(block.name),
    station: replacePlain(block.station),
    category: replacePlain(block.category),
    info: replacePlain(block.info),
  };
}

/**
 * Real-time text preview section. When not editing, this is simply
 * the component that builds and renders the final HTML output.
 */
export function PreviewView(props: PreviewViewProps) {
  const { act } = useBackend();

  const {
    paperContext,
    scrollableRef,
    handleOnScroll,
    activeWriteButtonId,
    setActiveWriteButtonId,
    setTextAreaActive,
    textAreaTextForPreview,
    usedReplacementsRef,
  } = props;

  const {
    raw_text_input,
    default_pen_font,
    default_pen_color,
    held_item_details,
    advanced_html_user,
    paper_color,
    replacements,
  } = paperContext;

  const editMode = canEdit(held_item_details);
  const fontFace = held_item_details?.font || default_pen_font;
  const fontColor = held_item_details?.color || default_pen_color;
  const fontBold = held_item_details?.use_bold || false;
  const marked = useMemo(() => createAndConfigureMarked(), []);

  function runMarkedDefault(rawText: string) {
    return marked.parse(rawText) as string;
  }

  function createWriteButton(id?: string, autofillType?: string): Node {
    if (!editMode) {
      return document.createTextNode('');
    }

    const inputFieldButton = document.createElement('button');
    if (id) {
      inputFieldButton.id = id;
    }
    if (autofillType) {
      inputFieldButton.setAttribute(
        INPUT_FIELD_BUTTON_AUTOFILL_TYPE_ATTRIBUTE,
        autofillType,
      );
    }
    inputFieldButton.classList.add('icon_only');
    const icon = document.createElement('i');
    icon.className = 'fa fa-pen';
    inputFieldButton.appendChild(icon);

    return inputFieldButton;
  }

  function buildPaperInputNode(
    rawText: string,
    font: string,
    color: string,
    bold: boolean = false,
    advancedHtml: boolean = false,
    paperInputRef?: string,
    children?: PaperInput[],
    previewReplacements?: PaperReplacement[],
  ): HTMLElement {
    const wrapper = document.createElement('span');
    wrapper.style.color = normalizeColor(color);
    wrapper.style.fontFamily = normalizeFont(font);
    if (bold) {
      wrapper.style.fontWeight = 'bold';
    }

    if (!rawText) {
      return wrapper;
    }

    const nonce = Math.random().toString(36).slice(2, 10).toUpperCase();
    const { text: textWithMarkers, blocks } = extractBlankBlocks(
      rawText,
      nonce,
    );
    const parsedText = runMarkedDefault(textWithMarkers);
    const sanitizedText = sanitizeText(parsedText, advancedHtml);

    const container = document.createElement('div');
    container.innerHTML = sanitizedText;

    if (previewReplacements?.length) {
      replaceTextTokens(container, REPLACEMENT_TOKEN_REGEX, (match) => {
        const found = previewReplacements.find((item) => item.key === match[1]);
        if (!found) {
          return null;
        }
        const span = document.createElement('span');
        span.innerHTML = sanitizeText(found.value, false);
        const frag = document.createDocumentFragment();
        while (span.firstChild) {
          frag.appendChild(span.firstChild);
        }
        return frag;
      });
    }

    if (blocks.size > 0) {
      const markerRegex = new RegExp(`PAPERBLOCK${nonce}N\\d+END`, 'g');
      replaceTextTokens(container, markerRegex, (match) => {
        const block = blocks.get(match[0]);
        if (!block) {
          return null;
        }
        const resolved = previewReplacements?.length
          ? applyTextReplacementsToBlank(block, previewReplacements)
          : block;
        return createBlankElement(resolved);
      });
    }

    replaceTextTokens(container, LOGO_TOKEN_REGEX, (match) =>
      createLogoFromToken(match[0]),
    );

    let fieldCounter = 0;
    replaceTextTokens(container, FIELD_REGEX, (match) =>
      createWriteButton(
        paperInputRef
          ? createWriteButtonId(paperInputRef, fieldCounter++)
          : undefined,
        match[1],
      ),
    );

    if (children?.length) {
      replaceTextTokens(container, CHILD_INPUT_REGEX, (match) => {
        const childIndex = Number(match[1]);
        if (childIndex < 1 || childIndex > children.length) {
          return '';
        }
        const child = children[childIndex - 1];
        return buildPaperInputNode(
          child.raw_text,
          child.font || default_pen_font,
          child.color || default_pen_color,
          child.bold || false,
          child.advanced_html,
          child.ref,
          child.children,
        );
      });
    }

    while (container.firstChild) {
      wrapper.appendChild(container.firstChild);
    }

    return wrapper;
  }

  function onWriteButtonClick(event: MouseEvent) {
    const button = event.currentTarget as HTMLButtonElement;
    if (button.id === activeWriteButtonId) {
      setActiveWriteButtonId('');
    } else {
      setActiveWriteButtonId(button.id);
      setTextAreaActive(true);
    }
  }

  function onEndWriteButtonClick() {
    if (activeWriteButtonId) {
      setActiveWriteButtonId('');
    }

    setTextAreaActive(true);
  }

  function onAutofillButtonContextMenu(event: MouseEvent) {
    const button = event.currentTarget as HTMLButtonElement;
    const autofillType = button.getAttribute(
      INPUT_FIELD_BUTTON_AUTOFILL_TYPE_ATTRIBUTE,
    );

    if (!autofillType) {
      return;
    }

    const activeReplacements = usedReplacementsRef.current;
    if (!Array.isArray(activeReplacements)) {
      return;
    }

    const replacement = activeReplacements.find((r) => r.key === autofillType);

    if (!replacement) {
      return;
    }

    event.preventDefault();
    const location = getWriteButtonLocation(button.id);
    act('add_text', {
      text: replacement.value,
      paper_input_ref: location.paperInputRef,
      field_id: location.fieldId + 1,
    });
  }

  function createAndConfigureMarked() {
    const markedInstance = new Marked();

    const customRules = CUSTOM_TOKENS.map((token) => ({
      pattern: new RegExp(
        `^${token.token}\\s+(.+?)(?:\\s*${token.closingTag ? token.token : ''}$|$)`,
        'm',
      ),
      render: (match: RegExpExecArray) => {
        const content = markedInstance.parseInline(match[1]);
        return `<${token.element}>${content}</${token.element}>${token.isBlock ? '<br>' : ''}`;
      },
    }));

    markedInstance.use(
      {
        breaks: true,
        gfm: true,
        walkTokens: walkTokens,
        renderer: {
          paragraph(tokens) {
            return markedInstance.parseInline(tokens.text) as string;
          },
          text(tokens) {
            const result = tokens.text;
            for (const rule of customRules) {
              const match = rule.pattern.exec(result);
              if (match) {
                return rule.render(match);
              }
            }
            return result;
          },
        },
      },
      markedSmartypants(),
    );
    return markedInstance;
  }

  const previewText = useMemo(() => {
    const root = document.createElement('span');
    root.className = 'paper-text';

    if (raw_text_input?.length) {
      for (const paperInput of raw_text_input) {
        if (!paperInput.raw_text) {
          continue;
        }
        root.appendChild(
          buildPaperInputNode(
            paperInput.raw_text,
            paperInput.font || default_pen_font,
            paperInput.color || default_pen_color,
            paperInput.bold || false,
            paperInput.advanced_html,
            paperInput.ref,
            paperInput.children,
          ),
        );
      }
    }

    if (editMode) {
      const replacementList = Array.isArray(replacements) ? replacements : [];
      const draftNode = buildPaperInputNode(
        textAreaTextForPreview,
        fontFace,
        fontColor,
        fontBold,
        advanced_html_user,
        undefined,
        undefined,
        replacementList,
      );
      const highlighted = document.createElement('span');
      highlighted.style.backgroundColor = 'yellow';
      highlighted.appendChild(draftNode);

      const targetButton = activeWriteButtonId
        ? Array.from(root.querySelectorAll('button')).find(
            (button) => button.id === activeWriteButtonId,
          )
        : undefined;
      if (targetButton?.parentNode) {
        targetButton.parentNode.insertBefore(highlighted, targetButton);
      } else {
        root.appendChild(highlighted);
      }

      const endButton = document.createElement('button');
      endButton.id = DOCUMENT_END_BUTTON_ID;
      const endIcon = document.createElement('i');
      endIcon.className = 'fa fa-file-pen';
      endButton.append(endIcon, document.createTextNode(' Писать в конец'));
      root.appendChild(endButton);
    }

    return root.outerHTML;
  }, [
    raw_text_input,
    default_pen_font,
    default_pen_color,
    editMode,
    textAreaTextForPreview,
    fontFace,
    fontColor,
    fontBold,
    advanced_html_user,
    replacements,
    activeWriteButtonId,
  ]);

  useEffect(() => {
    const buttons = document.querySelectorAll("[id^='paperfield_']");

    buttons.forEach((button: HTMLButtonElement) => {
      if (button.id === activeWriteButtonId) {
        button.ariaChecked = 'true';
      }
      button.addEventListener('click', onWriteButtonClick);

      const autofillType = button.getAttribute(
        INPUT_FIELD_BUTTON_AUTOFILL_TYPE_ATTRIBUTE,
      );
      if (autofillType) {
        button.addEventListener('contextmenu', onAutofillButtonContextMenu);
      }
    });

    return () =>
      buttons.forEach((button: HTMLButtonElement) => {
        if (button.id === activeWriteButtonId) {
          button.ariaChecked = 'false';
        }
        button.removeEventListener('contextmenu', onAutofillButtonContextMenu);
        button.removeEventListener('click', onWriteButtonClick);
      });
  }, [previewText, activeWriteButtonId]);

  useEffect(() => {
    const endButton = document.getElementById(DOCUMENT_END_BUTTON_ID);
    if (endButton) {
      endButton.addEventListener('click', onEndWriteButtonClick);
      if (!activeWriteButtonId) {
        endButton.ariaChecked = 'true';
      }
    }

    return () => {
      if (endButton) {
        endButton.removeEventListener('click', onEndWriteButtonClick);
        if (!activeWriteButtonId) {
          endButton.ariaChecked = 'false';
        }
      }
    };
  }, [previewText, activeWriteButtonId]);

  useEffect(() => {
    usedReplacementsRef.current = Array.isArray(replacements) ? replacements : [];
    return () => {
      usedReplacementsRef.current = [];
    };
  }, [
    textAreaTextForPreview,
    fontFace,
    fontColor,
    fontBold,
    advanced_html_user,
  ]);

  const textHTML = useMemo(
    () => ({
      __html: previewText,
    }),
    [previewText],
  );

  return (
    <Section
      fill
      fitted
      scrollable
      ref={scrollableRef}
      onScroll={handleOnScroll as any}
    >
      <Box
        fillPositionedParent
        position="relative"
        bottom="100%"
        minHeight="100%"
        backgroundColor={paper_color}
        className="Paper__Page"
        dangerouslySetInnerHTML={textHTML}
        p="10px"
      />
      <StampView />
    </Section>
  );
}
