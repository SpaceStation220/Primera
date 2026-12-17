import type { Dish } from './shared';

export const maxDishAmount = 20;

export function dishCategories(dishes: Dish[]) {
  const names = dishes.flatMap((dish) =>
    dish.category ? [dish.category] : [],
  );
  return [...new Set(names)];
}

export function dishDraft(source: Dish) {
  return {
    source,
    name: source.name,
    description: source.description,
    price: String(source.price),
    category: source.category || '',
    active: !!source.active,
    effect: source.effect || null,
  };
}

export function matchesDish(draft: ReturnType<typeof dishDraft>, dish: Dish) {
  return (
    draft.name.trim() === dish.name &&
    draft.description.trim() === dish.description &&
    Number(draft.price) === dish.price &&
    draft.category.trim().toLowerCase() ===
      (dish.category || '').toLowerCase() &&
    draft.effect === (dish.effect || null) &&
    draft.active === !!dish.active
  );
}

export function orderSummary(dishes: Dish[], amounts: Map<string, number>) {
  const lines = dishes.filter((dish) => (amounts.get(dish.id) ?? 0) > 0);
  const total = lines.reduce(
    (price, dish) => price + dish.price * (amounts.get(dish.id) ?? 0),
    0,
  );
  return { lines, total };
}
