import { afterEach, expect, it, mock, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import * as actions from '../events/act';
import {
  gameDataAtom,
  gameStaticDataAtom,
  resetStore,
  store,
} from '../events/store';
import { DinerSodaCups } from './DinerSodaCups';

afterEach(() => {
  mock.restore();
  resetStore();
});

function load({
  unlocked = true,
  occupied = false,
  paper = 1,
  storeKind = null,
}: {
  unlocked?: boolean;
  occupied?: boolean;
  paper?: number;
  storeKind?: 'paper' | 'glass' | null;
} = {}) {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  store.set(gameStaticDataAtom, { cups_unlocked: Number(unlocked) });
  store.set(gameDataAtom, {
    cup_counts: { paper, glass: 1 },
    store_kind: storeKind,
    beaker: occupied ? { currentVolume: storeKind ? 0 : 35 } : null,
  });
  render(<DinerSodaCups />);
  return {
    send,
    paperSlot: screen.getByRole('button', { name: /^Бумажный стаканчик/ }),
    glassSlot: screen.getByRole('button', { name: /^Стеклянный стакан/ }),
  };
}

it('keeps both slots empty and inert while sealed even with stale counts', () => {
  const { send, paperSlot, glassSlot } = load({ unlocked: false });
  for (const slot of [paperSlot, glassSlot]) {
    expect(slot.textContent).not.toContain('/');
    expect(slot.style.backgroundPositionX).toBe('0px');
    expect(slot.dataset.empty).toBe('true');
    expect(slot.hasAttribute('disabled')).toBe(true);
    fireEvent.click(slot);
    fireEvent.contextMenu(slot);
  }
  expect(send).not.toHaveBeenCalled();
});

it('matches the two feed limits without exposing mouse instructions', () => {
  const { paperSlot, glassSlot } = load({ paper: 7 });
  expect(paperSlot.textContent).toBe('Бумага 7/7');
  expect(glassSlot.textContent).toBe('Стекло 1/8');
  expect(paperSlot.style.backgroundPositionX).toBe('-616px');
  expect(glassSlot.style.backgroundPositionX).toBe('-88px');
  expect(paperSlot.title).toBe('');
  expect(glassSlot.title).toBe('');
});

it('feeds either cup to a free tap and also allows taking it directly', () => {
  const { send, paperSlot, glassSlot } = load();
  fireEvent.click(paperSlot);
  expect(send).toHaveBeenLastCalledWith('place_cup', { kind: 'paper' });
  fireEvent.click(glassSlot);
  expect(send).toHaveBeenLastCalledWith('place_cup', { kind: 'glass' });
  fireEvent.contextMenu(paperSlot);
  expect(send).toHaveBeenLastCalledWith('take_cup', { kind: 'paper' });
});

it('allows hand pickup without replacing an occupied cup', () => {
  const { send, paperSlot, glassSlot } = load({ occupied: true });
  fireEvent.click(paperSlot);
  fireEvent.click(glassSlot);
  expect(send).not.toHaveBeenCalled();
  fireEvent.contextMenu(glassSlot);
  expect(send).toHaveBeenLastCalledWith('take_cup', { kind: 'glass' });
});

it('returns an empty cup only to its own slot even when it was the last cup', () => {
  const { send, paperSlot, glassSlot } = load({
    occupied: true,
    paper: 0,
    storeKind: 'paper',
  });
  fireEvent.contextMenu(paperSlot);
  fireEvent.click(glassSlot);
  expect(send).not.toHaveBeenCalled();
  fireEvent.click(paperSlot);
  expect(send).toHaveBeenLastCalledWith('store_cup', { kind: 'paper' });
});

it('does not feed or hand out a missing cup', () => {
  const { send, paperSlot } = load({ paper: 0 });
  fireEvent.click(paperSlot);
  fireEvent.contextMenu(paperSlot);
  expect(send).not.toHaveBeenCalled();
});
