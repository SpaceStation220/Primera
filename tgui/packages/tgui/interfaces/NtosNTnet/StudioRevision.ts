import type { SiteBlock } from './BlockData';
import { equalMarkupBlocks } from './Markup';

export type DraftSnapshot = { title: string; category: string; blocks: SiteBlock[] };
export type RevisionSnapshot = DraftSnapshot & { revision: number };
export type LocalSnapshot = DraftSnapshot & { invalidMarkup: boolean };

export function sameDraft(a: DraftSnapshot, b: DraftSnapshot): boolean {
  return a.title === b.title && a.category === b.category && equalMarkupBlocks(a.blocks, b.blocks);
}

export function revisionDecision(base: RevisionSnapshot, local: LocalSnapshot, incoming: RevisionSnapshot, submitted: RevisionSnapshot | null): 'preserve' | 'adopt' | 'conflict' {
  // Publishing/unpublishing without content changes must not discard local edits.
  if (sameDraft(base, incoming) || (!local.invalidMarkup && sameDraft(local, incoming))) return 'preserve';
  // Acknowledgement of our own submission, including the server's title trim.
  if (submitted && incoming.revision === submitted.revision + 1 && sameDraft({ ...submitted, title: submitted.title.trim() }, incoming)) return 'preserve';
  if (!local.invalidMarkup && sameDraft(local, base)) return 'adopt';
  return 'conflict';
}
