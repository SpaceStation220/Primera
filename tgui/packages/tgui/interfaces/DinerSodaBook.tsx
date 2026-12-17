import { useLayoutEffect, useMemo, useRef, useState } from 'react';
import { addScrollableNode, removeScrollableNode } from 'tgui-core/events';
import type { BooleanLike } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';
import { useBackend } from '../backend';
import type { Beaker } from './common/BeakerDisplay';
import { SodaGlyph, SodaIcon } from './DinerSodaArt';

type Ingredient = {
  typepath: string;
  name: string;
  amount: number;
};

type Recipe = {
  id: string;
  name: string;
  icon: number | null;
  color: string;
  description: string | null;
  bitflags: number;
  required_reagents: Ingredient[];
  required_catalysts: Ingredient[];
  lower_temperature: number;
  upper_temperature: number | null;
  isColdRecipe: BooleanLike;
  lower_ph: number | null;
  upper_ph: number | null;
};

type Tap = { id: string; typepath: string; art: number };
type Data = {
  amount: number;
  beaker: Beaker | null;
  recordingRecipe: Record<string, number> | null;
  chemicals: Tap[];
  book_unlocked: BooleanLike;
  pour_unlocked: BooleanLike;
  book_recipes?: Recipe[];
  book_tags?: Record<string, number>;
};

const tagNames = { DRINK: 'Напитки', FOOD: 'Еда', COMPONENT: 'Компоненты' };
const normalize = (text: string) =>
  text.trim().toLowerCase().replaceAll('ё', 'е').replaceAll('’', "'");
const nameOf = (recipe: Recipe) =>
  recipe.name.replace(/\s+\(Alt(?: #\d+)?\)$/i, '');
const keyOf = (recipe: Recipe) => normalize(nameOf(recipe));
const quantity = (n: number) => Math.round(n * 100) / 100;

function indexRecipes(recipes: Recipe[] = []) {
  const index = new Map<string, Recipe[]>();
  for (const recipe of recipes) {
    const key = keyOf(recipe);
    const group = index.get(key);
    if (group) {
      group.push(recipe);
    } else {
      index.set(key, [recipe]);
    }
  }
  return index;
}

function Pin() {
  return (
    <svg aria-hidden="true" viewBox="0 0 24 24">
      <path d="M5 2h14v3h-2v6l4 4v2h-8l-1 6-1-6H3v-2l4-4V5H5z" />
    </svg>
  );
}

function Seal({ pour = false }: { pour?: boolean }) {
  return (
    <div className={pour ? 'sealedTray' : 'sealedCover'}>
      <div className="labelSeal">
        <i className="stamp" aria-hidden="true" />
        <span>
          <strong>Под пломбой</strong>
          Допуск «{pour ? 'Розлив из рецепта' : 'Книга рецептов'}»
        </span>
      </div>
    </div>
  );
}

function SealedBook() {
  return (
    <div className="recess">
      <div className="binder" aria-hidden="true">
        <i className="ring" />
        <i className="ring" />
        <i className="ring" />
      </div>
      <Seal />
    </div>
  );
}

function Conditions({ recipe }: { recipe: Recipe }) {
  const {
    lower_temperature: low,
    upper_temperature: high,
    lower_ph: a,
    upper_ph: b,
    isColdRecipe,
  } = recipe;
  return (
    <>
      <h4>Условия</h4>
      {low > 0 && high !== null && low !== high && (
        <div className="pair">
          <span>{isColdRecipe ? 'Не выше' : 'Не ниже'}</span>
          <b>{low} K</b>
        </div>
      )}
      {(high !== null || low > 0) && (
        <div className="pair">
          <span>
            {high !== null ? 'Оптимальная температура' : 'Температура'}
          </span>
          <b>{high ?? low} K</b>
        </div>
      )}
      {a !== null && (
        <div className="pair">
          <span>Оптимальный pH</span>
          <b>
            {b === null || a === b ? a : `${Math.min(a, b)}–${Math.max(a, b)}`}
          </b>
        </div>
      )}
    </>
  );
}

type FormulaProps = {
  stack: Recipe[];
  choices: Recipe[];
  index: Map<string, Recipe[]>;
  taps: Map<string, Tap>;
  navigate: (stack: Recipe[]) => void;
};

function Formula({ stack, choices, index, taps, navigate }: FormulaProps) {
  const { data, act } = useBackend<Data>();
  const { beaker, amount, recordingRecipe, pour_unlocked } = data;
  const recipe = stack[stack.length - 1];
  const versions = stack.length > 1 ? index.get(keyOf(recipe))! : choices;
  const position = versions.findIndex((v) => v.id === recipe.id);
  const change = (delta: number) => {
    const next =
      versions[(position + delta + versions.length) % versions.length];
    navigate([...stack.slice(0, -1), next]);
  };
  const portion = recordingRecipe
    ? amount
    : beaker
      ? Math.min(amount, beaker.maxVolume - beaker.currentVolume)
      : 0;
  const ingredient = (item: Ingredient) => {
    const tap = taps.get(item.typepath);
    if (tap) {
      const current = beaker?.contents.find((c) => c.name === tap.id);
      return (
        <>
          <span>{item.name}</span>
          {pour_unlocked ? (
            <button
              className="tap"
              disabled={portion <= 0}
              title={`Порция аппарата — ${amount} ед.`}
              onClick={() => {
                navigate(stack);
                act('diner_dispense', { reagent: tap.id, recipe: recipe.id });
              }}
            >
              {portion > 0 ? (
                <>
                  <SodaGlyph index={6} />
                  {recordingRecipe ? 'В запись ' : 'Налить '}
                  {quantity(portion)}
                </>
              ) : beaker ? (
                'Полон'
              ) : (
                'Нет тары'
              )}
            </button>
          ) : (
            current && <small>В стакане {quantity(current.volume)}</small>
          )}
        </>
      );
    }
    const nested = index.get(normalize(item.name))?.[0];
    if (nested) {
      return (
        <button
          className="plain touch"
          title="Открыть состав"
          onClick={() => {
            // A chain of recipes can lead back to a parent ingredient.
            const previous = stack.findIndex((r) => keyOf(r) === keyOf(nested));
            navigate(
              previous < 0 ? [...stack, nested] : stack.slice(0, previous + 1),
            );
          }}
        >
          {item.name} ›
        </button>
      );
    }
    return (
      <>
        <span title="Нет в раздатчике и книге рецептов">{item.name}</span>
        <small>Извне</small>
      </>
    );
  };
  const section = (title: string, items: Ingredient[]) =>
    items?.length > 0 && (
      <>
        <h4>{title}</h4>
        {items.map((item) => (
          <div key={item.typepath} className="ingredient">
            <b>{item.amount}</b>
            {ingredient(item)}
          </div>
        ))}
      </>
    );
  return (
    <div className="sheet">
      {stack.length > 1 && (
        <div className="trail">
          <button onClick={() => navigate(stack.slice(0, -1))}>‹ Назад</button>
          <b>{recipe.name}</b>
        </div>
      )}
      {versions.length > 1 && (
        <div className="alt">
          <button title="Предыдущая формула" onClick={() => change(-1)}>
            ‹
          </button>
          <span>
            Вариант {position + 1} из {versions.length}
          </span>
          <button title="Следующая формула" onClick={() => change(1)}>
            ›
          </button>
        </div>
      )}
      {!!recipe.description && recipe.description !== 'A solution.' && (
        <p>{recipe.description}</p>
      )}
      {section('Состав в частях', recipe.required_reagents)}
      {section('Катализаторы', recipe.required_catalysts)}
      <Conditions recipe={recipe} />
    </div>
  );
}

type Props = {
  open: boolean;
  onClose: () => void;
  onMark: (arts: number[]) => void;
};

export function DinerSodaBook({ open, onClose, onMark }: Props) {
  const { data } = useBackend<Data>();
  const {
    book_recipes,
    book_unlocked,
    pour_unlocked,
    book_tags,
    beaker,
    chemicals,
  } = data;
  const [query, setQuery] = useState('');
  const [mask, setMask] = useState(0);
  const [glassFilter, setGlassFilter] = useState(false);
  const [pins, setPins] = useState(new Set<string>());
  const [opened, setOpened] = useState(new Map<string, Recipe[]>());
  const [active, setActive] = useState('');
  const list = useRef<HTMLDivElement>(null);
  const scroll = useRef(0);
  const index = useMemo(() => indexRecipes(book_recipes), [book_recipes]);
  const taps = new Map(chemicals.map((tap) => [tap.typepath, tap]));
  const showRecipes = open && !!book_unlocked;
  const rows = useMemo(() => {
    if (!showRecipes) return [];
    const search = createSearch<Recipe>(query, (recipe) => recipe.name);
    const filter = (recipe: Recipe) =>
      search(recipe) &&
      (recipe.bitflags & mask) === mask &&
      (!glassFilter ||
        !beaker ||
        beaker.contents.every((c) =>
          recipe.required_reagents.some((item) => item.name === c.name),
        ));
    const results = Array.from(index, ([key, versions]) => ({
      key,
      choices: versions.filter(filter),
    })).filter(({ choices }) => choices.length > 0);
    return results.sort(
      (a, b) =>
        Number(pins.has(b.key)) - Number(pins.has(a.key)) ||
        a.key.localeCompare(b.key),
    );
  }, [showRecipes, index, query, pins, mask, glassFilter, beaker]);

  // When the contents change, a different variant may now be the only match.
  const stackFor = (key: string, choices: Recipe[]) => {
    const stack = opened.get(key);
    if (!stack || choices.some((r) => r.id === stack[0].id)) return stack;
    return [choices[0]];
  };
  const selected = rows.find((row) => row.key === active);
  const recipe = selected && stackFor(active, selected.choices)?.at(-1);
  const marked =
    recipe?.required_reagents
      .map((item) => taps.get(item.typepath)?.art)
      .filter(Boolean)
      .join(',') || '';
  useLayoutEffect(() => {
    onMark(marked ? marked.split(',').map(Number) : []);
  }, [marked, onMark]);

  useLayoutEffect(() => {
    const node = list.current;
    if (!node) return;
    addScrollableNode(node);
    node.scrollTop = scroll.current;
    return () => removeScrollableNode(node);
  }, [showRecipes]);
  const resetScroll = () => {
    scroll.current = 0;
    if (list.current) list.current.scrollTop = 0;
  };
  const navigate = (key: string, stack: Recipe[]) => {
    const next = new Map(opened);
    if (stack.length) {
      next.set(key, stack);
      setActive(key);
    } else {
      next.delete(key);
      if (key === active) setActive('');
    }
    setOpened(next);
  };
  const pin = (key: string, stack: Recipe[], only = false) => {
    const next = new Set(only ? [] : pins);
    if (next.has(key)) {
      next.delete(key);
    } else {
      next.add(key);
      const expanded = new Map(opened);
      if (only) {
        for (const other of pins) expanded.delete(other);
      }
      expanded.set(key, stack);
      setOpened(expanded);
      setActive(key);
    }
    setPins(next);
    resetScroll();
  };
  if (!open) return null;
  return (
    <aside>
      <div className="cap">
        <strong>Книга рецептов</strong>
        <span className="count">
          {showRecipes && `${rows.length} / ${index.size}`}
        </span>
        <button className="close" aria-label="Закрыть книгу" onClick={onClose}>
          ×
        </button>
      </div>
      {!book_unlocked ? (
        <SealedBook />
      ) : (
        <>
          <div className="search">
            <input
              id="search"
              type="search"
              value={query}
              placeholder="Найти рецепт"
              aria-label="Найти рецепт"
              onChange={(e) => {
                setQuery(e.currentTarget.value);
                resetScroll();
              }}
            />
            <button
              title="Открепить все"
              aria-label="Открепить все"
              disabled={!pins.size}
              onClick={() => {
                setPins(new Set());
                setOpened(new Map());
                setActive('');
                resetScroll();
              }}
            >
              <Pin />×
            </button>
          </div>
          <div className="flags scroll">
            <div className="filters">
              {Object.entries(book_tags || {}).map(
                ([tag, flag]) =>
                  !!flag && (
                    <button
                      key={tag}
                      title={tag}
                      aria-pressed={!!(mask & flag)}
                      className={mask & flag ? 'on' : ''}
                      onClick={() => {
                        setMask(mask ^ flag);
                        resetScroll();
                      }}
                    >
                      {tagNames[tag] || tag}
                    </button>
                  ),
              )}
              {!!mask && (
                <button
                  onClick={() => {
                    setMask(0);
                    resetScroll();
                  }}
                >
                  Сбросить
                </button>
              )}
            </div>
          </div>
          <button
            id="matchGlass"
            className={glassFilter ? 'on' : ''}
            aria-pressed={glassFilter}
            disabled={!beaker}
            title={
              beaker
                ? 'Показать рецепты со всеми ингредиентами из стакана'
                : 'Вставьте стакан'
            }
            onClick={() => {
              setGlassFilter(!glassFilter);
              resetScroll();
            }}
          >
            <SodaGlyph index={6} />
            По составу стакана
          </button>
          <div
            className="paper scroll"
            ref={list}
            onScroll={(e) => {
              scroll.current = e.currentTarget.scrollTop;
            }}
          >
            {!rows.length && (
              <div className="empty">
                Рецептов не найдено
                {glassFilter && (
                  <button
                    onClick={() => {
                      setGlassFilter(false);
                      resetScroll();
                    }}
                  >
                    Не учитывать стакан
                  </button>
                )}
              </div>
            )}
            {rows.map(({ key, choices }) => {
              const pinned = pins.has(key);
              const label = pinned ? 'Открепить' : 'Закрепить';
              const stack = stackFor(key, choices);
              const initial = stack || [choices[0]];
              const first = initial[0];
              return (
                <div
                  key={key}
                  className={
                    stack && key === active ? 'group current' : 'group'
                  }
                  data-id={key}
                >
                  <div
                    className="line"
                    onContextMenu={(e) => {
                      e.preventDefault();
                      pin(key, initial, true);
                    }}
                  >
                    <button
                      className={pinned ? 'plain pin chosen' : 'plain pin'}
                      title={`${label} — ПКМ оставляет только этот рецепт`}
                      aria-label={label}
                      aria-pressed={pinned}
                      onClick={() => pin(key, initial)}
                    >
                      <Pin />
                    </button>
                    <button
                      className={stack ? 'plain link expanded' : 'plain link'}
                      aria-expanded={!!stack}
                      onClick={(e) => {
                        navigate(key, stack ? [] : initial);
                        if (!stack) {
                          const group = e.currentTarget.closest('.group');
                          requestAnimationFrame(() =>
                            group?.scrollIntoView({
                              block: 'nearest',
                              inline: 'nearest',
                            }),
                          );
                        }
                      }}
                    >
                      {first.icon ? (
                        <SodaIcon art={first.icon} className="art" />
                      ) : (
                        <div className="dotwrap">
                          <i
                            className="sample"
                            style={{
                              backgroundColor: first.color || '#b9afa6',
                            }}
                          />
                        </div>
                      )}
                      <span>{first.name}</span>
                      {choices.length > 1 && (
                        <small className="small">×{choices.length}</small>
                      )}
                      <b>{stack ? '−' : '+'}</b>
                    </button>
                  </div>
                  {stack && (
                    <Formula
                      stack={stack}
                      choices={choices}
                      index={index}
                      taps={taps}
                      navigate={(path) => navigate(key, path)}
                    />
                  )}
                </div>
              );
            })}
          </div>
          {!pour_unlocked && <Seal pour />}
        </>
      )}
    </aside>
  );
}
