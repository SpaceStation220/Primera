import { useLayoutEffect, useMemo, useRef, useState } from 'react';
import { DmIcon, Icon, NumberInput } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';
import type { PackerData } from './Diner/packing';
import { type Account, type Act, credits } from './Diner/shared';
import { DinerDish, type DishEffect } from './DinerDish';

type SupplyProduct = {
  ref: string;
  name: string;
  cat: string;
  icon: string;
  icon_state: string;
  cost: number;
  max: number;
};

type Upgrade = {
  id: string;
  name: string;
  category: string;
  price: number;
  tier?: number;
  requires?: string | null;
};

type UpgradeStatus = {
  owned: BooleanLike;
  available: BooleanLike;
};

export type SupplyData = Account & {
  kind: 'supply';
  order_categories: string[];
  order_datums: SupplyProduct[];
  item_amts: { ref: string; amt: number }[];
  cart_revision: number;
  total_cost: number;
  last_batch_cost: number | null;
  last_batch_items: string[];
  off_cooldown: BooleanLike;
  unlocked: string[];
  can_unlock: BooleanLike;
  unlock_price: number;
  styles: PackerData['styles'];
  preview_dish: string;
  upgrades: Upgrade[];
  upgrade_status: Record<string, UpgradeStatus | undefined>;
};

type SupplyProps = { data: SupplyData; act: Act };
type CartLine = { item: SupplyProduct; amount: number };
type SupplyTab = 'catalog' | 'cart' | 'upgrades';

const supplyTabs = [
  { id: 'catalog', label: 'Каталог', icon: 'carrot' },
  { id: 'cart', label: 'Корзина', icon: 'receipt' },
  { id: 'upgrades', label: 'Допуски', icon: 'stamp' },
] as const;

const produceIcons: Record<string, string> = {
  Продукты: 'egg',
  'Мясо и рыба': 'fish',
  'Овощи и зелень': 'carrot',
  'Фрукты и ягоды': 'apple-alt',
  'Бакалея и десерты': 'bread-slice',
  'Соусы и приправы': 'pepper-hot',
  Посуда: 'utensils',
};
const permitIcons: Record<string, string> = {
  Меню: 'book-open',
  'Заказы и вызов': 'concierge-bell',
  'Сборка заказов': 'box-open',
  'Раздатчик содовой': 'glass-water',
  'Серии тары': 'swatchbook',
  'Подача блюд': 'fire',
};

export function Supply({ data, act }: SupplyProps) {
  const [tab, setTab] = useState<SupplyTab>('catalog');
  const amounts = useMemo(
    () => new Map(data.item_amts.map(({ ref, amt }) => [ref, amt])),
    [data.item_amts],
  );
  const lines = useMemo(
    () =>
      data.order_datums
        .filter((item) => item && amounts.get(item.ref))
        .map((item) => ({ item, amount: amounts.get(item.ref) ?? 0 })),
    [data.order_datums, amounts],
  );
  const balance = credits(data.balance);
  const count = data.item_amts.reduce((total, item) => total + item.amt, 0);

  return (
    <div className="Diner__supplies">
      <div className="Diner__supplyConsole">
        <nav className="Diner__supplySwitch" aria-label="Раздел снабжения">
          {supplyTabs.map(({ id, label, icon }) => (
            <button
              key={id}
              type="button"
              aria-current={tab === id ? 'page' : undefined}
              onClick={() => setTab(id)}
            >
              <Icon name={icon} />
              {label}
              {id === 'cart' && <b key={count}>{count}</b>}
            </button>
          ))}
        </nav>

        <div className="Diner__supplyAccount">
          <div className="Diner__supplyMeter">
            <span>Счёт филиала</span>
            <strong key={data.balance} data-compact={balance.length > 9}>
              {balance}
            </strong>
          </div>
          {!!data.can_manage && (
            <button
              type="button"
              className="Diner__supplyId"
              onClick={() => act(data.signed_in ? 'logout' : 'login')}
            >
              <Icon name="id-card" />
              {data.signed_in ? 'Выйти' : 'Войти по ID'}
            </button>
          )}
        </div>
      </div>
      <div className="Diner__supplyBody">
        <Catalog
          data={data}
          act={act}
          visible={tab === 'catalog'}
          amounts={amounts}
          lines={lines}
          openCart={() => setTab('cart')}
        />
        {tab === 'cart' && (
          <Checkout
            data={data}
            act={act}
            lines={lines}
            openCatalog={() => setTab('catalog')}
          />
        )}
        <Permits data={data} act={act} visible={tab === 'upgrades'} />
      </div>
    </div>
  );
}

function IngredientSprite({ item }: { item: SupplyProduct }) {
  return (
    <span className="Diner__supplySprite" aria-hidden="true">
      <DmIcon
        icon={item.icon}
        icon_state={item.icon_state}
        width="44px"
        height="44px"
        fallback={<Icon name={produceIcons[item.cat] ?? 'box'} />}
      />
    </span>
  );
}

function Quantity(props: {
  item: SupplyProduct;
  amount: number;
  revision: number;
  act: Act;
}) {
  const { item, amount, revision, act } = props;
  const editRevision = useRef(revision);

  return (
    <div
      className="Diner__supplyQuantity"
      onMouseDownCapture={(event) => {
        // Keep the cart revision from the start of typing or dragging.
        if (
          event.target !== event.currentTarget &&
          event.target instanceof Element &&
          !event.target.closest('button, input')
        ) {
          editRevision.current = revision;
        }
      }}
    >
      <button
        type="button"
        aria-label={`Убрать — ${item.name}`}
        disabled={amount === 0}
        onClick={() => act('remove_one', { target: item.ref })}
      >
        <Icon name="minus" />
      </button>
      <NumberInput
        // NumberInput does not forward ARIA attributes to its native editor.
        ref={(control) => {
          control?.inputRef.current?.setAttribute(
            'aria-label',
            `Количество — ${item.name}`,
          );
        }}
        value={amount}
        width="2.7rem"
        minValue={0}
        maxValue={item.max}
        step={1}
        onChange={(value) =>
          act('cart_set', {
            target: item.ref,
            amt: value,
            revision: editRevision.current,
          })
        }
      />
      <button
        type="button"
        aria-label={`Добавить — ${item.name}`}
        disabled={amount >= item.max}
        onClick={() => act('add_one', { target: item.ref })}
      >
        <Icon name="plus" />
      </button>
    </div>
  );
}

function Catalog(
  props: SupplyProps & {
    visible: boolean;
    amounts: Map<string, number>;
    lines: CartLine[];
    openCart: () => void;
  },
) {
  const { data, act, visible, amounts, lines, openCart } = props;
  const [offer, setOffer] = useState<{ id: string; price: number } | null>(
    null,
  );
  const [category, setCategory] = useState(data.order_categories[0]);
  const [query, setQuery] = useState('');
  const goodsRef = useRef<HTMLDivElement>(null);
  const unlocked = useMemo(() => new Set(data.unlocked), [data.unlocked]);
  const search = useMemo(
    () => createSearch<SupplyProduct>(query.trim(), (item) => item.name),
    [query],
  );

  const scroll = useRef({ category, query, top: 0 });
  useLayoutEffect(() => {
    if (!visible || !data.can_unlock) setOffer(null);
    if (!visible) return;
    if (
      scroll.current.category !== category ||
      scroll.current.query !== query
    ) {
      setOffer(null);
      scroll.current = { category, query, top: 0 };
    }
    goodsRef.current?.scrollTo(0, scroll.current.top);
  }, [visible, category, query, data.can_unlock]);

  if (!visible) return null;

  const goods = data.order_datums.filter(
    (item) => item && (query.trim() ? search(item) : item.cat === category),
  );

  const preview =
    data.can_unlock &&
    offer?.price === data.unlock_price &&
    !unlocked.has(offer.id)
      ? goods.find((item) => item.ref === offer.id)
      : undefined;

  const changeQuantity: Act = (action, params) => {
    setOffer(null);
    return act(action, params);
  };

  function selectShelf(name: string) {
    setCategory(name);
    setQuery('');
  }

  return (
    <div className="Diner__supplyCatalog">
      <div className="Diner__supplyStock">
        <div className="Diner__supplySearch">
          <Icon name="search" />
          <input
            aria-label="Поиск товаров"
            placeholder="Найти товар"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
          {!!query && (
            <button
              type="button"
              aria-label="Очистить поиск"
              onClick={() => setQuery('')}
            >
              <Icon name="times" />
            </button>
          )}
        </div>
        <select
          className="Diner__supplyShelfSelect"
          aria-label="Раздел товаров"
          value={query.trim() ? '' : category}
          onChange={(event) => selectShelf(event.currentTarget.value)}
        >
          {!!query.trim() && (
            <option value="" disabled>
              Все разделы
            </option>
          )}
          {data.order_categories.map((name) => (
            <option key={name}>{name}</option>
          ))}
        </select>
        <div className="Diner__supplyShelves">
          {data.order_categories.map((name) => (
            <button
              key={name}
              type="button"
              aria-pressed={!query.trim() && category === name}
              onClick={() => selectShelf(name)}
            >
              <Icon name={produceIcons[name] ?? 'box'} />
              {name}
            </button>
          ))}
        </div>
        <div className="Diner__supplyPriceBook">
          <div className="Diner__supplyLegend">
            <span>Товар</span>
            <span>За шт.</span>
            <span>
              {goods.every((item) => unlocked.has(item.ref))
                ? 'В заказ'
                : 'Допуск'}
            </span>
          </div>
          <div
            className="Diner__supplyGoods"
            ref={goodsRef}
            onScroll={(event) => {
              scroll.current.top = event.currentTarget.scrollTop;
            }}
          >
            {!goods.length && (
              <div className="Diner__supplyEmpty">Нет подходящих товаров</div>
            )}
            {goods.map((item) => {
              const amount = amounts.get(item.ref) ?? 0;
              const hasAccess = unlocked.has(item.ref);
              return (
                <article
                  key={item.ref}
                  className="Diner__supplyGood"
                  data-in-cart={amount > 0}
                >
                  <IngredientSprite item={item} />
                  <strong>{item.name}</strong>
                  <span className="Diner__supplyRate">
                    {credits(item.cost)}
                    <small> / шт.</small>
                  </span>
                  {hasAccess ? (
                    <Quantity
                      item={item}
                      amount={amount}
                      revision={data.cart_revision}
                      act={changeQuantity}
                    />
                  ) : (
                    <button
                      type="button"
                      className="Diner__supplyLicense"
                      disabled={!data.can_unlock}
                      title={
                        data.can_unlock
                          ? undefined
                          : 'С вашей ID-картой можно покупать только открытые товары'
                      }
                      aria-label={
                        data.can_unlock
                          ? `Допуск к товару «${item.name}» за ${credits(data.unlock_price)}`
                          : `Нет прав на открытие товара «${item.name}»`
                      }
                      aria-pressed={preview?.ref === item.ref}
                      onClick={() =>
                        setOffer(
                          preview?.ref === item.ref
                            ? null
                            : { id: item.ref, price: data.unlock_price },
                        )
                      }
                    >
                      <Icon name="lock" />
                      {data.can_unlock
                        ? `Допуск за ${credits(data.unlock_price)}`
                        : 'Нет прав по ID'}
                    </button>
                  )}
                </article>
              );
            })}
          </div>
        </div>
      </div>
      {preview ? (
        <aside
          className="Diner__supplySpool Diner__supplyContract"
          key={preview.ref}
        >
          <div className="Diner__supplySlot" aria-hidden="true" />
          <div className="Diner__supplyTicket">
            <strong>Допуск филиала</strong>
            <div className="Diner__supplyContractItem">
              <IngredientSprite item={preview} />
              <b>{preview.name}</b>
            </div>
            <div className="Diner__supplyTicketLine">
              <span>За штуку</span>
              <b>{credits(preview.cost)}</b>
            </div>
            <div className="Diner__supplyTicketLine">
              <span>Разовый взнос</span>
              <b>{credits(data.unlock_price)}</b>
            </div>
            <button
              type="button"
              className="Diner__supplyBuyLicense"
              disabled={data.unlock_price > data.balance}
              onClick={() =>
                act('unlock', { id: preview.ref, price: data.unlock_price })
              }
            >
              {data.unlock_price > data.balance
                ? 'Не хватает средств'
                : `Оплатить ${credits(data.unlock_price)}`}
            </button>
          </div>
          <div className="Diner__supplyPrinter" aria-hidden="true" />
          <button
            type="button"
            className="Diner__supplyReturn"
            onClick={() => setOffer(null)}
          >
            <Icon name="arrow-left" /> Назад
          </button>
        </aside>
      ) : (
        <aside className="Diner__supplySpool">
          <div className="Diner__supplySlot" aria-hidden="true" />
          <div className="Diner__supplyTicket">
            <strong>Накладная</strong>
            <div className="Diner__supplyTicketItems">
              {lines.length ? (
                lines.map(({ item, amount }) => (
                  <div key={item.ref} className="Diner__supplyTicketLine">
                    <span>{item.name}</span>
                    <b key={amount}>×{amount}</b>
                  </div>
                ))
              ) : (
                <div className="Diner__supplyEmpty">
                  <Icon name="boxes" />
                  Корзина пуста
                </div>
              )}
            </div>
            <div className="Diner__supplyTotal">
              <span>Итого</span>
              <strong key={data.total_cost}>{credits(data.total_cost)}</strong>
            </div>
          </div>
          <div className="Diner__supplyPrinter" aria-hidden="true" />
          <button
            type="button"
            className="Diner__supplyPrimary"
            disabled={!lines.length}
            onClick={openCart}
          >
            В корзину
            <Icon name="arrow-right" />
          </button>
        </aside>
      )}
    </div>
  );
}

function Checkout(
  props: SupplyProps & { lines: CartLine[]; openCatalog: () => void },
) {
  const { data, act, lines, openCatalog } = props;
  const busy = !data.off_cooldown;
  const receiptCost = busy && !lines.length ? data.last_batch_cost : null;
  const issued = receiptCost != null;
  const shipment = issued
    ? data.last_batch_items?.flatMap(
        (ref) => data.order_datums.find((item) => item.ref === ref) ?? [],
      )
    : null;
  const total = receiptCost ?? data.total_cost;
  const shortOnFunds = data.total_cost > data.balance;
  const canPurchase = lines.length > 0 && !shortOnFunds && !busy;

  return (
    <div className="Diner__supplyCheckout">
      <div className="Diner__supplyManifest">
        <div className="Diner__supplyManifestHead">
          <strong>Накладная</strong>
          <button type="button" onClick={openCatalog}>
            <Icon name="arrow-left" />
            Каталог
          </button>
        </div>
        <div className="Diner__supplyManifestLines" data-busy={issued}>
          {!lines.length && (
            <div className="Diner__supplyEmpty">
              {issued ? 'Выдано' : 'Корзина пуста'}
            </div>
          )}
          {lines.map(({ item, amount }) => (
            <div key={item.ref} className="Diner__supplyManifestLine">
              <IngredientSprite item={item} />
              <div>
                <strong>{item.name}</strong>
                <span>{credits(item.cost)} / шт.</span>
              </div>
              <Quantity
                item={item}
                amount={amount}
                revision={data.cart_revision}
                act={act}
              />
              <b key={amount}>{credits(item.cost * amount)}</b>
            </div>
          ))}
        </div>
      </div>
      <div className="Diner__supplyDispatch" data-busy={issued}>
        <div className="Diner__supplyHatch" aria-hidden="true">
          {issued && (
            <span className="Diner__supplyCrate">
              {shipment?.map((item) => (
                <DmIcon
                  key={item.ref}
                  icon={item.icon}
                  icon_state={item.icon_state}
                  width="64px"
                  height="64px"
                  fallback={<Icon name={produceIcons[item.cat] ?? 'box'} />}
                />
              ))}
            </span>
          )}
          <span className="Diner__supplyConveyor" />
        </div>
        <div className="Diner__supplyTotal">
          <span>{issued ? 'Списано' : 'Итого'}</span>
          <strong key={total}>{credits(total)}</strong>
        </div>
        <button
          type="button"
          className="Diner__supplyPrimary"
          disabled={!canPurchase}
          onClick={() => act('purchase', { revision: data.cart_revision })}
        >
          <Icon name={busy ? 'cog' : 'box'} />
          {shortOnFunds ? 'Не хватает средств' : 'Заказать'}
        </button>
      </div>
    </div>
  );
}

function Permits(props: SupplyProps & { visible: boolean }) {
  const { data, act, visible } = props;
  const [leaves, setLeaves] = useState([{ id: 0, name: '' }]);
  const groups = useMemo(() => {
    const categories = new Map<string, Upgrade[]>();
    for (const upgrade of data.upgrades) {
      const current = categories.get(upgrade.category);
      if (current) current.push(upgrade);
      else categories.set(upgrade.category, [upgrade]);
    }
    return categories;
  }, [data.upgrades]);

  useLayoutEffect(() => {
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)');
    const settle = () => {
      if (!visible || reduced.matches) {
        setLeaves((stack) => (stack.length > 1 ? [stack[0]] : stack));
      }
    };
    settle();
    reduced.addEventListener('change', settle);
    return () => reduced.removeEventListener('change', settle);
  }, [visible]);

  if (!visible) return null;

  const first = data.upgrades[0]?.category;
  const active = groups.has(leaves[0].name) ? leaves[0].name : first;

  function turn(name: string) {
    if (name === active) return;
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)');
    // Keep outgoing leaves in place, including their scroll offsets, until they clear the spine.
    setLeaves((stack) => {
      const next = { id: stack[0].id + 1, name };
      return reduced.matches ? [next] : [next, ...stack.slice(0, 3)];
    });
  }

  return (
    <div className="Diner__supplyPermits">
      <nav className="Diner__supplyFolders" aria-label="Раздел допусков">
        {[...groups.keys()].map((name) => (
          <button
            key={name}
            type="button"
            aria-current={active === name ? 'page' : undefined}
            onClick={() => turn(name)}
          >
            <Icon name={permitIcons[name] ?? 'stamp'} />
            {name}
          </button>
        ))}
      </nav>
      <div className="Diner__supplyLedger">
        <div className="Diner__supplyBinding" aria-hidden="true">
          <span />
          <span />
          <span />
        </div>
        <div className="Diner__supplyLeaves" inert={leaves.length > 1}>
          {leaves.map(({ id, name }, index) => {
            const section = groups.has(name) ? name : first;
            const permits = section ? groups.get(section) : undefined;
            return (
              <div
                key={id}
                className="Diner__supplyLeaf"
                inert={index > 0}
                onAnimationEnd={(event) => {
                  if (event.animationName !== 'diner-supply-page') return;
                  setLeaves((stack) => stack.filter((leaf) => leaf.id !== id));
                }}
              >
                <div className="Diner__supplyPaper">
                  <header className="Diner__supplyLedgerHead">
                    <span className="Diner__supplyBadge" aria-hidden="true" />
                    <strong>Допуски филиала</strong>
                    <div className="Diner__supplyLedgerAccess">
                      <Icon name="id-card" />
                      {data.signed_in
                        ? data.manager_name
                        : data.can_manage
                          ? 'Для оформления войдите по ID'
                          : 'Оформление доступно управляющему'}
                    </div>
                  </header>
                  <div className="Diner__supplyPages">
                    {section === 'Серии тары' &&
                      data.styles?.some((style) => style.mask) && (
                        <div className="Diner__supplyMaskTip">
                          <Icon name="scissors" />
                          Из пустого пакета без чека можно вырезать маску острым
                          предметом.
                        </div>
                      )}
                    {!permits?.length && (
                      <div className="Diner__supplyEmpty">Нет допусков</div>
                    )}
                    {permits?.map((upgrade, index) => (
                      <PermitRow
                        key={upgrade.id}
                        data={data}
                        act={act}
                        upgrade={upgrade}
                        step={
                          upgrade.tier ??
                          (section === 'Сборка заказов' ||
                          section === 'Заказы и вызов' ||
                          section === 'Раздатчик содовой'
                            ? index + 1
                            : undefined)
                        }
                      />
                    ))}
                  </div>
                </div>
                {index > 0 && (
                  <div className="Diner__supplyEyelets" aria-hidden="true">
                    <span />
                    <span />
                    <span />
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}

function PermitRow(props: SupplyProps & { upgrade: Upgrade; step?: number }) {
  const { data, act, upgrade, step } = props;
  const status = data.upgrade_status[upgrade.id];
  const owned = upgrade.price === 0 || !!status?.owned;
  const wasOwned = useRef(owned);
  const available = !!status?.available;
  const packaging = data.styles?.find((style) => style.id === upgrade.id);
  const showEffect = upgrade.category === 'Подача блюд' && data.preview_dish;

  return (
    <article
      className="Diner__supplyPermit"
      data-owned={owned}
      data-available={available}
      data-fresh={owned && !wasOwned.current}
    >
      {packaging ? (
        <div className="Diner__supplySample">
          {[packaging.bag, packaging.tray].map((image) => (
            <img
              key={image}
              src={`data:image/png;base64,${image}`}
              alt=""
              draggable={false}
            />
          ))}
          {packaging.mask && (
            <img
              src={`data:image/png;base64,${packaging.mask}`}
              alt="Маска"
              draggable={false}
            />
          )}
        </div>
      ) : showEffect ? (
        <div className="Diner__supplySample">
          <DinerDish
            image={data.preview_dish}
            effect={
              upgrade.id === 'showcase' ? null : (upgrade.id as DishEffect)
            }
          />
        </div>
      ) : (
        <span className="Diner__supplyStep">
          {step ? (
            String(step).padStart(2, '0')
          ) : (
            <Icon name={permitIcons[upgrade.category] ?? 'stamp'} />
          )}
        </span>
      )}
      <div>
        <strong>{upgrade.name}</strong>
        {!owned && !available && upgrade.requires && (
          <small>После допуска «{upgrade.requires}»</small>
        )}
      </div>
      {owned ? (
        <span className="Diner__supplySeal">
          <Icon name="check" />
          {upgrade.price ? 'Выдан' : 'Базовый'}
        </span>
      ) : available ? (
        <button
          type="button"
          className="Diner__supplyPrimary"
          disabled={!data.signed_in || upgrade.price > data.balance}
          onClick={() =>
            act('upgrade', { id: upgrade.id, price: upgrade.price })
          }
        >
          <Icon name="stamp" />
          Оформить за {credits(upgrade.price)}
        </button>
      ) : (
        <span className="Diner__supplyPermitCost">
          <Icon name="lock" />
          {credits(upgrade.price)}
        </span>
      )}
    </article>
  );
}
