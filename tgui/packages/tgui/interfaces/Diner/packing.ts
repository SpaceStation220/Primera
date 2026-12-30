import type { BooleanLike } from 'tgui-core/react';

export type Position = {
  id: string;
  name: string;
  price: number;
  amount: number;
};

export type Receipt = {
  id: string;
  order_number: number;
  guest_name: string | null;
  total: number;
  pager_number: number | null;
  positions: Position[];
  takeaway: BooleanLike;
};

export type LoadedItem = {
  id: string;
  name: string;
  icon: string;
  icon_state: string;
  image?: string | null;
  labelable: BooleanLike;
};

export type CarrierStyle = {
  id: string;
  name: string;
  owned?: BooleanLike;
  bag: string;
  tray: string;
  mask?: string;
};

export type PackerData = {
  kind: 'packer';
  revision: number;
  capacity: number;
  bag_capacity: number;
  tray_capacity: number;
  packed_count: number;
  paper: number;
  plastic: number;
  receipts_enabled: BooleanLike;
  selective: BooleanLike;
  styles: CarrierStyle[];
  unlocked_styles?: string[];
  items: LoadedItem[];
  receipts: Receipt[];
};

type Picks = Map<string, string | null>;
export type Link = { item: string; position: string };
export type StubSource = { item: string } | { position: string };
export type Draft = {
  receipt: string | null;
  active: string | null;
  picks: Picks;
};

export function reconcile(
  draft: Draft,
  items: LoadedItem[],
  ticket: Receipt | undefined,
  limit: number,
) {
  const positions = ticket?.positions ?? [];
  const remaining = new Map(positions.map((row) => [row.id, row.amount]));
  const loaded = new Map(items.map((item) => [item.id, item]));
  const picks: Picks = new Map();
  // Map insertion order tracks clicks, even when the last pick is first in the tray.
  for (const [id, position] of draft.picks) {
    const item = loaded.get(id);
    if (!item) continue;
    if (picks.size >= limit) break;
    if (position) {
      const room = remaining.get(position) ?? 0;
      if (!room || !item.labelable) continue;
      remaining.set(position, room - 1);
    }
    picks.set(id, position);
  }
  const receipt = ticket?.id ?? null;
  const active = positions.some(({ id }) => id === draft.active)
    ? draft.active
    : null;
  if (
    receipt === draft.receipt &&
    active === draft.active &&
    picks.size === draft.picks.size &&
    [...picks].every(([id, value]) => draft.picks.get(id) === value)
  ) {
    return draft;
  }
  return { receipt, active, picks };
}
