import { describe, expect, it } from 'bun:test';
import { dishDraft, matchesDish } from './catalog';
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
});
