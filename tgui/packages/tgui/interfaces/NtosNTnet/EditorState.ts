import type { SiteBlock } from './BlockData';
import { rebaseFormat } from './RichText';

export type EditorBlock = SiteBlock & {
  editorId: number;
  collapsed: boolean;
};

export type EditorState = {
  blocks: EditorBlock[];
  nextId: number;
};

export function createEditorState(blocks: SiteBlock[]): EditorState {
  return {
    blocks: blocks.map((block, editorId) => ({
      ...block,
      editorId,
      collapsed: false,
    })),
    nextId: blocks.length,
  };
}

export function serializeBlocks(state: EditorState): SiteBlock[] {
  return state.blocks.map((block) => {
    const { type, text, align, listStyle, header, variant, author, spacing, infoTitle, format } = block;
    return {
      type,
      text,
      ...(align === undefined ? {} : { align }),
      ...(listStyle === undefined ? {} : { listStyle }),
      ...(header === undefined ? {} : { header }),
      ...(variant === undefined ? {} : { variant }),
      ...(author === undefined ? {} : { author }),
      ...(spacing === undefined ? {} : { spacing }),
      ...(infoTitle === undefined ? {} : { infoTitle }),
      ...(format === undefined ? {} : { format }),
    };
  });
}

export function editBlock(
  state: EditorState,
  id: number,
  changes: Partial<Omit<EditorBlock, 'type' | 'editorId'>>,
): EditorState {
  return {
    ...state,
    blocks: state.blocks.map((block) =>
      block.editorId === id ? {
        ...block,
        ...(changes.text !== undefined && !Object.hasOwn(changes, 'format')
          ? { format: rebaseFormat(block.text, changes.text, block.format) }
          : {}),
        ...changes,
      } : block,
    ),
  };
}

export function collapseAll(state: EditorState, collapsed: boolean): EditorState {
  return {
    ...state,
    blocks: state.blocks.map((block) => ({ ...block, collapsed })),
  };
}

export function insertBlock(
  state: EditorState,
  block: SiteBlock,
  afterId: number | null,
): EditorState {
  if (state.blocks.length >= 40) {
    return state;
  }
  const index = afterId === null
    ? -1
    : state.blocks.findIndex((item) => item.editorId === afterId);
  if (afterId !== null && index < 0) {
    return state;
  }
  const blocks = [...state.blocks];
  blocks.splice(index + 1, 0, {
    ...block,
    editorId: state.nextId,
    collapsed: false,
  });
  return { blocks, nextId: state.nextId + 1 };
}

export function duplicateBlock(state: EditorState, id: number): EditorState {
  const block = state.blocks.find((item) => item.editorId === id);
  return block ? insertBlock(state, block, id) : state;
}

export function removeBlock(state: EditorState, id: number): EditorState {
  return {
    ...state,
    blocks: state.blocks.filter((block) => block.editorId !== id),
  };
}

export function moveBlock(state: EditorState, id: number, direction: -1 | 1): EditorState {
  const index = state.blocks.findIndex((block) => block.editorId === id);
  const target = index + direction;
  if (index < 0 || target < 0 || target >= state.blocks.length) {
    return state;
  }
  const blocks = [...state.blocks];
  [blocks[index], blocks[target]] = [blocks[target], blocks[index]];
  return { ...state, blocks };
}

// Reuse IDs for unchanged blocks, even when a block was inserted before them.
// A changed block at the same available position/type retains its UI state.
export function reconcileEditorBlocks(state: EditorState, blocks: SiteBlock[]): EditorState {
  const previous = serializeBlocks(state);
  const same = (a: SiteBlock, b: SiteBlock) => {
    const keys = new Set([...Object.keys(a), ...Object.keys(b)]);
    return [...keys].every((key) => a[key as keyof SiteBlock] === b[key as keyof SiteBlock]);
  };
  const matches = blocks.map(() => -1);
  const used = new Set<number>();
  for (const [index, block] of blocks.entries()) {
    const match = previous.findIndex((old, i) => !used.has(i) && same(old, block));
    if (match >= 0) {
      matches[index] = match;
      used.add(match);
    }
  }
  let nextId = state.nextId;
  return {
    blocks: blocks.map((block, index) => {
      let match = matches[index];
      if (match < 0 && !used.has(index) && previous[index]?.type === block.type) {
        match = index;
        used.add(match);
      }
      const old = state.blocks[match];
      return { ...block, editorId: old?.editorId ?? nextId++, collapsed: old?.collapsed ?? false };
    }),
    nextId,
  };
}

// A replacement must mount fresh block editors (table/price row keys are
// initialized on mount). Appending preserves the IDs and local UI state of
// existing blocks. The caller validates the whole planned page first.
export function applyImportedPage(state: EditorState, blocks: SiteBlock[], mode: 'replace' | 'append', previousCount: number): EditorState {
  const prefix = mode === 'append' ? reconcileEditorBlocks(state, blocks.slice(0, previousCount)) : { blocks: [], nextId: state.nextId };
  let nextId = prefix.nextId;
  return {
    blocks: [...prefix.blocks, ...blocks.slice(mode === 'append' ? previousCount : 0).map((block) => ({ ...block, editorId: nextId++, collapsed: false }))],
    nextId,
  };
}
