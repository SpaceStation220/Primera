import { describe, expect, it } from 'bun:test';
import { type Draft, type Receipt, reconcile } from './packing';

const receipt: Receipt = {
  id: 'slip',
  order_number: 1,
  guest_name: null,
  pager_number: null,
  total: 30,
  takeaway: false,
  positions: [{ id: '1:1', name: 'Бургер', amount: 2, price: 15 }],
};
const items = ['a', 'b', 'c', 'plate'].map((id) => ({
  id,
  name: id,
  icon: '',
  icon_state: '',
  labelable: id !== 'plate',
}));

function selection(...entries: [string, string | null][]): Draft {
  return { receipt: receipt.id, active: '1:1', picks: new Map(entries) };
}

describe('Diner packer selection', () => {
  it('keeps click order and retains the original draft when nothing changed', () => {
    const draft = selection(['c', '1:1'], ['a', null], ['b', '1:1']);
    expect(reconcile(draft, items, receipt, 3)).toBe(draft);
    expect([...reconcile(draft, items, receipt, 2).picks]).toEqual([
      ['c', '1:1'],
      ['a', null],
    ]);
  });
  it('rejects missing items, plate labels and portions above the printed amount', () => {
    const draft = selection(
      ['gone', null],
      ['plate', '1:1'],
      ['b', '1:1'],
      ['c', '1:1'],
      ['a', '1:1'],
    );
    expect([...reconcile(draft, items, receipt, 8).picks]).toEqual([
      ['b', '1:1'],
      ['c', '1:1'],
    ]);
  });
  it('clears stale assignments after ejection and keeps unlabelled picks', () => {
    const next = reconcile(
      selection(['a', '1:1'], ['plate', null]),
      items,
      undefined,
      7,
    );
    expect(next).toEqual({
      receipt: null,
      active: null,
      picks: new Map([['plate', null]]),
    });
  });
});
