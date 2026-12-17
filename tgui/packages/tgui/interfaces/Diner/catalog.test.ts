import { describe, expect, it } from 'bun:test';
import { dishDraft, matchesDish, orderSummary } from './catalog';
import type { Dish } from './shared';

const burger: Dish = {
  id: '1',
  name: 'Бургер',
  price: 35,
  active: true,
  description: '',
  version: 1,
  image: '',
};

describe('Diner menu', () => {
  it('distinguishes a concurrent edit from a normalized save', () => {
    const draft = dishDraft(burger);
    draft.name = ' Новый бургер ';
    draft.category = ' горячее ';
    draft.price = '42';
    const saved = {
      ...burger,
      version: 2,
      price: 42,
      name: 'Новый бургер',
      category: 'Горячее',
    };
    expect(matchesDish(draft, burger)).toBe(false);
    expect(matchesDish(draft, saved)).toBe(true);
    expect(matchesDish(draft, { ...saved, price: 41 })).toBe(false);
    expect(draft.source.version).toBe(1);
  });

  it('recalculates the whole order independently of category and drops missing dishes', () => {
    const drink = { ...burger, id: '2', category: 'Напитки', price: 12 };
    const amounts = new Map([
      ['1', 2],
      ['2', 1],
      ['gone', 8],
    ]);
    expect(orderSummary([drink, burger], amounts)).toEqual({
      lines: [drink, burger],
      total: 82,
    });
    amounts.delete('1');
    expect(orderSummary([drink, burger], amounts)).toEqual({
      lines: [drink],
      total: 12,
    });
    expect(orderSummary([burger], amounts)).toEqual({ lines: [], total: 0 });
  });
});
