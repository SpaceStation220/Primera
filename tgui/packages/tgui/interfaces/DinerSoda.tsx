import {
  type CSSProperties,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';
import { addScrollableNode, removeScrollableNode } from 'tgui-core/events';
import { listenForKeyEvents } from 'tgui-core/hotkeys';
import { type BooleanLike, classes } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import type { Beaker } from './common/BeakerDisplay';
import { SodaGlyph, SodaIcon, type SodaTap, tapLabel } from './DinerSodaArt';
import { DinerSodaBook } from './DinerSodaBook';
import { DinerSodaCups } from './DinerSodaCups';
import { sodaColors } from './DinerSodaFountain';
import { DinerSodaScene, type SodaScene } from './DinerSodaScene';

type Mix = Record<string, number>;
type Data = {
  chemicals: SodaTap[];
  amount: number;
  displayedUnits: number;
  displayedMaxUnits: number;
  beaker: (Beaker & { transferAmounts: number[] }) | null;
  hasBeakerInHand: BooleanLike;
  scene: SodaScene;
  recordingRecipe: Mix | null;
  recipes: Record<string, Mix>;
  book_unlocked: BooleanLike;
};
const categories = [
  { title: 'Газировка', keys: [7, 8, 15, 9, 10, 14, 13, 11, 12, 2, 33, 3] },
  { title: 'Соки', keys: [27, 28, 30, 6, 25] },
  { title: 'Добавки', keys: [1, 4, 5, 22, 23, 24, 26, 29, 3] },
  { title: 'Особые', keys: [16, 17, 31, 32] },
];
const defaultAmounts = [5, 10, 15, 20, 25, 30, 50];
const ownTab = categories.length;
const fmt = (n: number) => Math.round(n * 100) / 100;
function SavedRecipes({ onStart }: { onStart: () => void }) {
  const { data, act } = useBackend<Data>();
  const { beaker, recipes, recordingRecipe, chemicals } = data;
  const free = beaker ? beaker.maxVolume - beaker.currentVolume : 0;
  const known = Object.entries(recipes);
  return (
    <div className="savedRecipes">
      {!recordingRecipe && (
        <div className="controlrow">
          <button className="on" disabled={!beaker} onClick={onStart}>
            Записать рецепт
          </button>
          {!!known.length && (
            <button onClick={() => act('clear_recipes')}>Очистить все</button>
          )}
        </div>
      )}
      <div className="saved scroll">
        {!known.length && (
          <div className="empty">
            {recordingRecipe
              ? 'Выберите ингредиенты на клавишах аппарата.'
              : 'Сохранённых рецептов пока нет.'}
          </div>
        )}
        {known.map(([name, mix]) => {
          const total = Object.values(mix).reduce((a, b) => a + b, 0);
          const portion = fmt(Math.min(total, free));
          const pour = recordingRecipe
            ? `В запись +${fmt(total)}`
            : free > 0
              ? `Налить ${portion}`
              : 'Налить';
          const title = recordingRecipe
            ? name
            : !beaker
              ? 'Нет стакана'
              : !free
                ? 'Стакан полон'
                : total > free
                  ? `Поместится ${portion} из ${fmt(total)} ед. по порядку записи`
                  : name;
          return (
            <div className="row" key={name}>
              <div>
                <b>{name}</b>
                <small>
                  {Object.entries(mix)
                    .map(([id, n]) => {
                      const tap = chemicals.find((t) => t.id === id);
                      return `${tap ? tapLabel(tap) : id} ${fmt(n)}`;
                    })
                    .join(', ')}
                </small>
              </div>
              <button
                disabled={!recordingRecipe && free <= 0}
                title={title}
                onClick={() => act('dispense_recipe', { recipe: name })}
              >
                {pour}
              </button>
              {!recordingRecipe && (
                <button
                  className="del"
                  aria-label={`Удалить «${name}»`}
                  title={`Удалить «${name}»`}
                  onClick={() => act('delete_recipe', { recipe: name })}
                >
                  ×
                </button>
              )}
            </div>
          );
        })}
      </div>
    </div>
  );
}

const displayLimit = 30;
const pageSize = 26;

function MixDisplay({ active }: { active?: number }) {
  const { data } = useBackend<Data>();
  const { recordingRecipe, scene, beaker, chemicals } = data;
  const [page, setPage] = useState(0);
  const list = useRef<HTMLDivElement>(null);
  const entries = recordingRecipe
    ? Object.entries(recordingRecipe).map(([id, volume]) => {
        const tap = chemicals.find((t) => t.id === id);
        return { id, art: tap?.art || 0, color: tap?.color, volume };
      })
    : scene.contents;
  const total = recordingRecipe
    ? entries.reduce((a, b) => a + b.volume, 0)
    : beaker?.currentVolume || 0;
  const scale = recordingRecipe ? total : beaker?.maxVolume || 1;
  const count = entries.length;
  const paged = count > displayLimit;
  const pages = paged ? Math.ceil(count / pageSize) : 1;
  const current = Math.min(page, pages - 1);
  const first = current * pageSize;
  const visible = paged ? entries.slice(first, first + pageSize) : entries;
  const pouring = recordingRecipe ? undefined : active;
  const highlight = pouring
    ? entries.findIndex((item) => item.art === pouring)
    : -1;
  useLayoutEffect(() => {
    if (!paged || scene.event_type === 'reset') {
      setPage(0);
    } else if (highlight >= 0) {
      setPage(Math.floor(highlight / pageSize));
    }
  }, [paged, highlight, scene.event_id, scene.event_type]);
  useLayoutEffect(() => {
    const node = list.current;
    if (!node) return;
    addScrollableNode(node);
    return () => removeScrollableNode(node);
  }, []);
  useLayoutEffect(() => {
    if (list.current) list.current.scrollTop = 0;
  }, [current, !!recordingRecipe]);
  useLayoutEffect(() => {
    // Follow the active dose inside the readout without scrolling the window.
    const node = list.current;
    const row = node?.children[highlight - first];
    if (!node || !row) return;
    const cell = row.getBoundingClientRect();
    const area = node.getBoundingClientRect();
    if (cell.top < area.top) node.scrollTop += cell.top - area.top;
    if (cell.bottom > area.bottom) node.scrollTop += cell.bottom - area.bottom;
  }, [highlight, first]);

  return (
    <div
      className={classes(['lcd', !!recordingRecipe && 'writing'])}
      aria-live="polite"
    >
      <h3>
        {recordingRecipe
          ? 'ЗАПИСЬ РЕЦЕПТА'
          : beaker
            ? 'В СТАКАНЕ'
            : 'КРАН СВОБОДЕН'}
        {(!!beaker || !!recordingRecipe) && (
          <span>
            {fmt(total)}
            {recordingRecipe ? ' ед.' : ` / ${scale}`}
          </span>
        )}
      </h3>
      <div className="bar">
        {entries.map(({ id, art, volume, color }) => (
          <i
            key={id}
            style={{
              background: art ? sodaColors[art] : color,
              width: `${(volume / scale) * 100}%`,
            }}
          />
        ))}
      </div>
      <div className="mix" ref={list}>
        {!!recordingRecipe && !count && 'Выберите ингредиенты'}
        {visible.map(({ id, volume, art, color }) => {
          const amount = fmt(volume);
          const tap = chemicals.find((t) => t.id === id);
          const name = tap ? tapLabel(tap) : id;
          return (
            <div
              key={id}
              className={art === pouring ? 'active' : undefined}
              title={`${name} — ${amount} ед.`}
            >
              <i style={{ background: art ? sodaColors[art] : color }} />
              <span className="name">{name}</span>
              <b>{amount}</b>
            </div>
          );
        })}
      </div>
      {paged && (
        <div className="mixPages">
          <button
            aria-label="Предыдущая страница состава"
            disabled={!current}
            onClick={() => setPage(current - 1)}
          >
            ‹
          </button>
          {first + 1}–{first + visible.length} из {count}
          <button
            aria-label="Следующая страница состава"
            disabled={current === pages - 1}
            onClick={() => setPage(current + 1)}
          >
            ›
          </button>
        </div>
      )}
    </div>
  );
}

function Charge({ low }: { low: boolean }) {
  const { data } = useBackend<Data>();
  const { displayedUnits: stock, displayedMaxUnits: capacity } = data;
  return (
    <div
      className={classes(['power', low && 'alarm'])}
      title={`Доступно для розлива — ${fmt(stock)} ед. из ${capacity}`}
      style={
        {
          '--reserve': `${capacity ? (stock / capacity) * 100 : 0}%`,
        } as CSSProperties
      }
    >
      <span>Заряд</span>
      <i />
      <b>
        {fmt(stock)} / {fmt(capacity)}
      </b>
    </div>
  );
}

export function DinerSoda() {
  const { data, act } = useBackend<Data>();
  const { amount, chemicals, beaker, recordingRecipe, book_unlocked, scene } =
    data;
  const [tab, setTab] = useState(0);
  const [bookOpen, setBookOpen] = useState(false);
  const [targets, setTargets] = useState<number[]>([]);
  const [active, setActive] = useState<number>();
  const free = beaker
    ? Math.max(0, beaker.maxVolume - beaker.currentVolume)
    : 0;
  const portion = recordingRecipe ? amount : Math.min(amount, free);
  const amounts = beaker?.transferAmounts ?? defaultAmounts;
  const low = !recordingRecipe && !!beaker && data.displayedUnits < portion;
  const canPour = !!recordingRecipe || free > 0;
  const own = tab === ownTab;
  const taps =
    categories[tab]?.keys
      .map((art) => chemicals.find((t) => t.art === art))
      .filter((t): t is SodaTap => !!t) ?? [];
  useEffect(
    () =>
      listenForKeyEvents((key) => {
        const { event } = key;
        if (
          !bookOpen ||
          key.isUp() ||
          event.key !== 'Escape' ||
          event.defaultPrevented ||
          event.target instanceof HTMLInputElement
        )
          return;
        event.preventDefault();
        setBookOpen(false);
      }),
    [bookOpen],
  );
  return (
    <Window width={bookOpen ? 1013 : 682} height={700}>
      <Window.Content fitted scrollable className="DinerSodaOperator">
        <div className="machine">
          <article>
            <div className="sign">
              <div className="brand" role="img" aria-label="Хряк Форсаж">
                <span>Бургеры, стейки, BBQ</span>
              </div>
              <div className="planet" />
              <strong>Содовая</strong>
            </div>
            <nav aria-label="Что налить">
              {categories.map(({ title, keys }, i) => (
                <button
                  key={title}
                  className={classes([
                    tab === i && 'on',
                    keys.some((art) => targets.includes(art)) && 'suggest',
                  ])}
                  aria-pressed={tab === i}
                  onClick={() => setTab(i)}
                >
                  <SodaGlyph index={i} />
                  {title}
                </button>
              ))}
              <button
                className={classes([own && 'on', !!recordingRecipe && 'lit'])}
                aria-pressed={own}
                onClick={() => setTab(own ? 0 : ownTab)}
              >
                <SodaGlyph index={7} />
                Свои рецепты
              </button>
            </nav>
            <section className="board panel">
              {own ? (
                <SavedRecipes
                  onStart={() => {
                    act('record_recipe');
                    setTab(0);
                  }}
                />
              ) : (
                <div className="keys">
                  {taps.map((tap) => (
                    <button
                      key={tap.id}
                      className={classes([
                        'key',
                        targets.includes(tap.art) && 'marked',
                      ])}
                      data-art={tap.art}
                      style={
                        {
                          '--t': sodaColors[tap.art] || tap.color,
                        } as CSSProperties
                      }
                      disabled={!canPour}
                      title={
                        !canPour
                          ? beaker
                            ? 'Стакан полон'
                            : 'Нет стакана'
                          : `${recordingRecipe ? 'Записать' : 'Налить'} ${fmt(portion)} ед. — ${tapLabel(tap)}`
                      }
                      onClick={() => act('dispense', { reagent: tap.id })}
                    >
                      <SodaIcon art={tap.art} />
                      <span>{tapLabel(tap)}</span>
                    </button>
                  ))}
                  {Array.from({ length: 12 - taps.length }, (_, i) => (
                    <div key={i} className="hole" />
                  ))}
                </div>
              )}
            </section>
            <div className="dose">
              <strong>ПОРЦИЯ</strong>
              {amounts.map((n) => (
                <button
                  key={n}
                  className={n === amount ? 'on' : ''}
                  aria-pressed={n === amount}
                  disabled={!beaker}
                  onClick={() => act('amount', { target: n })}
                >
                  {n}
                </button>
              ))}
            </div>
            <footer>
              <DinerSodaCups />
              <section className="bay panel">
                <Charge low={low} />
                <div className="well">
                  <DinerSodaScene scene={scene} onActive={setActive} />
                  {!!recordingRecipe && <em>Запись без розлива</em>}
                  {low && (
                    <div className="warning" role="alert">
                      Не хватает заряда
                    </div>
                  )}
                </div>
              </section>
              <section className="console panel">
                <MixDisplay active={active} />
              </section>
            </footer>
            <div className="dock">
              <div className="act panel">
                {recordingRecipe ? (
                  <>
                    <button
                      className="drain stop"
                      onClick={() => act('cancel_recording')}
                    >
                      Отменить
                    </button>
                    <button
                      className="pickup"
                      disabled={!Object.keys(recordingRecipe).length}
                      onClick={() => act('save_recording')}
                    >
                      Сохранить
                    </button>
                  </>
                ) : (
                  <>
                    <button
                      className="drain"
                      disabled={
                        !beaker?.currentVolume || !amounts.includes(amount)
                      }
                      onClick={() => act('remove', { amount })}
                    >
                      <SodaGlyph index={6} />
                      Слить{' '}
                      {Math.min(amount, fmt(beaker?.currentVolume || amount))}
                    </button>
                    <button
                      className="pickup"
                      disabled={!beaker && !data.hasBeakerInHand}
                      onClick={() => act(beaker ? 'eject' : 'insert')}
                    >
                      <SodaGlyph index={5} />
                      {beaker ? 'Забрать' : 'Из руки'}
                    </button>
                  </>
                )}
              </div>
              <div className="tools panel">
                <button
                  className={classes([
                    'guide',
                    bookOpen && 'on',
                    !book_unlocked && 'sealed',
                  ])}
                  aria-pressed={bookOpen}
                  onClick={() => setBookOpen(!bookOpen)}
                >
                  <SodaGlyph index={4} />
                  Книга рецептов
                </button>
              </div>
            </div>
          </article>
          <DinerSodaBook
            open={bookOpen}
            onClose={() => setBookOpen(false)}
            onMark={setTargets}
          />
        </div>
      </Window.Content>
    </Window>
  );
}
