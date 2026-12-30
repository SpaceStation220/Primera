import { type FocusEvent, useLayoutEffect, useRef, useState } from 'react';
import { Button, DmIcon, Icon } from 'tgui-core/components';
import { useSharedState } from '../backend';
import {
  type CarrierStyle,
  type Draft,
  type Link,
  type LoadedItem,
  type PackerData,
  type Position,
  reconcile,
  type StubSource,
} from './Diner/packing';
import type { Act } from './Diner/shared';
import { useSampleCenter } from './DinerSample';

const classic: CarrierStyle = {
  id: 'classic',
  name: 'Классика',
  owned: true,
  bag: '',
  tray: '',
};

export function Packer(props: { data: PackerData; act: Act }) {
  const { data, act } = props;
  const { items, capacity, revision } = data;
  const centerSample = useSampleCenter();
  const receiptsEnabled = !!data.receipts_enabled;
  const receipts = receiptsEnabled ? data.receipts : [];
  const selective = receiptsEnabled && !!data.selective;
  const [hovered, setHovered] = useState<StubSource>();
  const [focused, setFocused] = useState<StubSource>();
  const [local, setLocal] = useState<Draft>(() => ({
    receipt: null,
    active: null,
    picks: new Map(),
  }));
  const [styleId, setStyle] = useSharedState('packagingStyle', 'classic');
  const [serve, setServe] = useState<{ receipt?: string; takeaway: boolean }>();
  const [strike, setStrike] = useState(0);
  const completed = useRef(data.packed_count);
  useLayoutEffect(() => {
    if (data.packed_count > completed.current) {
      setStrike(data.packed_count);
    }
    completed.current = data.packed_count;
  }, [data.packed_count]);
  const [expanded, setChoosing] = useState(false);
  const selector = useRef<HTMLDivElement>(null);
  const coats = useRef<HTMLDivElement>(null);

  function closeStyles() {
    setChoosing(false);
    selector.current?.querySelector<HTMLElement>('.Diner__packSwatch')?.focus();
  }

  useLayoutEffect(() => {
    if (!expanded) return;
    const current =
      coats.current?.querySelector<HTMLElement>('.Button--selected');
    current?.focus({ preventScroll: true });
    current?.scrollIntoView({ block: 'center' });
    const outside = (event: Event) => {
      if (!selector.current?.contains(event.target as Node)) setChoosing(false);
    };
    const close = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        event.stopPropagation();
        closeStyles();
      }
    };
    document.addEventListener('keydown', close, true);
    document.addEventListener('pointerdown', outside, true);
    document.addEventListener('focusin', outside, true);
    return () => {
      document.removeEventListener('keydown', close, true);
      document.removeEventListener('pointerdown', outside, true);
      document.removeEventListener('focusin', outside, true);
    };
  }, [expanded]);

  const receipt = selective
    ? receipts.find(({ id }) => id === local.receipt)
    : undefined;
  const ticket = selective ? receipt : receipts[0];
  const takeaway =
    serve && serve.receipt === ticket?.id
      ? serve.takeaway
      : !!(ticket?.takeaway ?? true);
  const limit = takeaway ? (data.bag_capacity ?? 7) : (data.tray_capacity ?? 8);
  const draft = reconcile(local, items, receipt, limit);
  useLayoutEffect(() => {
    if (draft !== local) setLocal(draft);
  }, [draft, local]);

  const currentTicket = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    setHovered(undefined);
    setFocused(undefined);
    // Expanding a slip near the cutter can leave the entire order below it.
    const slip = currentTicket.current;
    const rail = slip?.parentElement;
    if (!slip || !rail) return;
    const top = slip.offsetTop;
    const bottom = top + slip.offsetHeight;
    if (top < rail.scrollTop || bottom > rail.scrollTop + rail.clientHeight) {
      rail.scrollTop = Math.min(top, bottom - rail.clientHeight);
    }
  }, [receipt?.id]);

  // A dish can change position while the pointer is still over it.
  const source = hovered ?? focused;
  const highlight =
    source && 'item' in source
      ? draft.picks.get(source.item)
      : source?.position;
  const selected = items.filter(({ id }) => draft.picks.has(id));
  const stock = takeaway ? data.paper : data.plastic;
  const depleted = stock <= 0;
  const positions = receipt?.positions ?? [];
  const totalPortions = positions.reduce((sum, row) => sum + row.amount, 0);
  const targetIndex = positions.findIndex(({ id }) => id === draft.active);
  const target = positions[targetIndex];
  const count = items.length + receipts.length;
  const load = selective ? selected.length : items.length;
  const full = load >= limit;
  const excess = load - limit;
  const ready = stock > 0 && excess <= 0;
  const clear = full || (load > 0 && load === items.length);
  const links: Link[] = receipt
    ? selected.flatMap(({ id: item }) => {
        const position = draft.picks.get(item);
        return position ? [{ item, position }] : [];
      })
    : [];
  const styles = data.styles?.some(({ id }) => id === 'classic')
    ? data.styles
    : [classic, ...(data.styles ?? [])];
  const canUseStyle = (option: CarrierStyle) =>
    option.id === 'classic' ||
    (data.unlocked_styles
      ? data.unlocked_styles.includes(option.id)
      : !!(option.owned ?? true));
  const style =
    styles.find((option) => option.id === styleId && canUseStyle(option)) ??
    classic;

  function stubEvents(stub: StubSource) {
    return {
      onMouseEnter: () => setHovered(stub),
      onMouseLeave: () => setHovered(undefined),
      onFocus: (event: FocusEvent<HTMLElement>) => {
        if (event.target.matches(':focus-visible')) {
          setHovered(undefined);
          setFocused(stub);
        }
      },
      onBlur: () => setFocused(undefined),
    };
  }

  function portions(id: string) {
    return links.filter((link) => link.position === id).length;
  }

  function ticketStep(row: Position) {
    if (portions(row.id) === row.amount) return 'Строка собрана';
    if (
      full &&
      !selected.some(
        (item) => item.labelable && draft.picks.get(item.id) !== row.id,
      )
    ) {
      return 'Тара заполнена';
    }
    if (!items.some((item) => item.labelable)) return 'Загрузите блюда';
    return 'Выберите блюдо';
  }

  function chooseReceipt(id: string | null, position: string | null = null) {
    if (id === draft.receipt) {
      setLocal({ ...draft, active: position });
      return;
    }
    setServe(undefined);
    setLocal({
      receipt: id,
      active: position,
      picks: new Map([...draft.picks].filter(([, position]) => !position)),
    });
  }

  function toggleBatch() {
    const picks = new Map(draft.picks);
    if (clear) {
      picks.clear();
    } else {
      for (const { id } of items) {
        if (picks.size >= limit) break;
        if (!picks.has(id)) picks.set(id, null);
      }
    }
    setLocal({ ...draft, active: null, picks });
  }

  function toggleItem(item: LoadedItem) {
    if (full && !draft.picks.has(item.id)) return;
    const picks = new Map(draft.picks);
    let active = draft.active;
    if (target && item.labelable) {
      if (picks.get(item.id) === target.id) {
        picks.set(item.id, null);
      } else {
        const used = portions(target.id);
        if (used >= target.amount) return;
        picks.set(item.id, target.id);
        if (used + 1 === target.amount) active = null;
      }
    } else if (picks.has(item.id)) {
      picks.delete(item.id);
    } else {
      picks.set(item.id, null);
    }
    setLocal({ ...draft, picks, active });
  }

  function packLabel() {
    if (stock < 0)
      return takeaway ? 'Нет кассеты для бумаги' : 'Нет кассеты для пластика';
    if (excess > 0) return `До ${limit} предметов`;
    if (depleted) return takeaway ? 'Бумага кончилась' : 'Пластик кончился';
    if (!load) return takeaway ? 'Взять пакет' : 'Взять поднос';
    return takeaway ? 'Упаковать' : 'На поднос';
  }

  function pack() {
    if (!ready) return;
    const carrier = {
      revision,
      takeaway,
      style: style.id === 'classic' ? undefined : style.id,
    };
    if (!load) {
      act('dispense_empty', carrier);
      return;
    }
    act('pack', {
      ...carrier,
      items: selective ? selected.map(({ id }) => id) : undefined,
      receipt: selective ? receipt?.id : undefined,
      links: links.length ? links : undefined,
    });
  }

  const eject = (id: string) => act('eject_one', { revision, id });

  return (
    <div className="Diner__packing">
      <div className="Diner__packRail">
        <div
          className="Diner__packLoad"
          aria-label={`Занято ${count} из ${capacity} мест`}
        >
          <b>Загрузка</b>
          <progress value={count} max={capacity} />
          <span>
            {count} / {capacity}
          </span>
        </div>
        <div
          className="Diner__packStatus"
          data-locked={!selective}
          data-stub-tone={target ? targetIndex % 4 : undefined}
        >
          {target ? (
            <>
              <OrderStub index={targetIndex} />
              <b>{target.name}</b>
              <Button
                icon="xmark"
                aria-label="Закрыть строку чека"
                onClick={() => setLocal({ ...draft, active: null })}
              />
            </>
          ) : receipt && totalPortions > 0 ? (
            <>
              <Icon name="receipt" />
              <b>Заказ №{receipt.order_number}</b>
              <span>Порции</span>
              <strong>
                {links.length} / {totalPortions}
              </strong>
            </>
          ) : (
            <>
              <Icon name={selective ? 'list-check' : 'lock'} />
              <span>Раздельная сборка</span>
            </>
          )}
        </div>
      </div>

      <div className="Diner__packPress">
        <section className="Diner__packStation Diner__packStation--intake">
          <div className="Diner__packStationHead">
            <h2>Лоток</h2>
            <div className="Diner__packControls">
              {selective && (
                <Button disabled={!items.length} onClick={toggleBatch}>
                  {clear
                    ? 'Снять выбор'
                    : items.length <= limit
                      ? 'Выбрать всё'
                      : load
                        ? `Добрать ${limit - load}`
                        : `Выбрать ${limit}`}
                </Button>
              )}
              <Button
                icon="eject"
                disabled={!count}
                onClick={() => act('eject', { revision })}
              >
                Достать всё
              </Button>
            </div>
          </div>
          <div className="Diner__packScroll">
            {!items.length && (
              <div className="Diner__packIdle">
                <div className="Diner__packIdleMark">
                  <svg viewBox="0 0 36 22" aria-hidden="true">
                    <path d="M16 0h4v8h4v2h-2v2h-2v2h-4v-2h-2v-2h-2V8h4zM4 10h4v2H6v4h24v-4h-2v-2h4v4h2v2h2v4h-2v2H2v-2H0v-4h2v-2h2z" />
                  </svg>
                  Лоток пуст
                </div>
              </div>
            )}
            {items.map((item) => {
              const checked = !selective || draft.picks.has(item.id);
              const index = positions.findIndex(
                ({ id }) => id === draft.picks.get(item.id),
              );
              const position = positions[index];
              const attachable =
                !!target &&
                (checked || !full) &&
                !!item.labelable &&
                portions(target.id) < target.amount;
              const content = (
                <>
                  <span
                    className="Diner__packFood"
                    onLoadCapture={centerSample}
                  >
                    {item.image ? (
                      <img
                        src={`data:image/png;base64,${item.image}`}
                        alt=""
                        draggable={false}
                      />
                    ) : (
                      <DmIcon
                        icon={item.icon}
                        icon_state={item.icon_state}
                        fallback={<Icon name="utensils" />}
                      />
                    )}
                  </span>
                  <span className="Diner__packItemText">
                    <b>{position?.name ?? item.name}</b>
                    {position && item.name !== position.name && (
                      <span>{item.name}</span>
                    )}
                  </span>
                </>
              );
              return (
                <div
                  key={item.id}
                  className="Diner__packItem"
                  {...stubEvents({ item: item.id })}
                  data-focus={
                    !!position &&
                    (position.id === highlight || position.id === target?.id)
                  }
                  data-selected={checked}
                  data-linked={!!position}
                  data-attachable={attachable}
                  data-stub-tone={
                    position
                      ? index % 4
                      : attachable
                        ? targetIndex % 4
                        : undefined
                  }
                >
                  {selective ? (
                    <Button
                      className="Diner__packPick"
                      disabled={full && !checked}
                      aria-pressed={checked}
                      onClick={() => toggleItem(item)}
                    >
                      <span className="Diner__packCheck" aria-hidden="true" />
                      {content}
                      {(position || attachable) && (
                        <OrderStub index={position ? index : undefined} />
                      )}
                    </Button>
                  ) : (
                    <div className="Diner__packPick Diner__packPick--plain">
                      {content}
                    </div>
                  )}
                  <EjectButton
                    name={item.name}
                    onClick={() => eject(item.id)}
                  />
                </div>
              );
            })}
          </div>
        </section>

        <section className="Diner__packStation Diner__packStation--tickets">
          <div className="Diner__packStationHead">
            <h2>{selective ? 'Чеки' : 'Чек'}</h2>
            {selective ? (
              <>
                {target ? (
                  <span className="Diner__packStep" data-active>
                    <Icon name="arrow-left" />
                    {ticketStep(target)}
                  </span>
                ) : (
                  links.length < totalPortions && (
                    <span className="Diner__packStep">Выберите строку</span>
                  )
                )}
                <Button disabled={!receipt} onClick={() => chooseReceipt(null)}>
                  Без чека
                </Button>
              </>
            ) : (
              receiptsEnabled && (
                <span className="Diner__packStep">
                  Весь лоток по одному чеку
                </span>
              )
            )}
          </div>
          <div className="Diner__packScroll">
            {!receiptsEnabled && (
              <div className="Diner__packShutter">
                <div className="Diner__packSeal">
                  <Icon name="lock" />
                  <div>
                    <strong>Приёмник опломбирован</strong>
                    Допуск «Работа с чеками»
                  </div>
                </div>
              </div>
            )}
            {receiptsEnabled && !receipts.length && (
              <div className="Diner__packEmpty">
                <Icon name="receipt" />
                {selective ? 'Нет чеков' : 'Чек не вставлен'}
              </div>
            )}
            {receipts.map((slip) => {
              const checked = ticket?.id === slip.id;
              const rows = slip.positions;
              const details = checked && selective && rows.length > 0;
              const title = `Заказ №${slip.order_number}`;
              const heading = (
                <span className="Diner__packIdentity">
                  <b>
                    <span>Заказ </span>№{slip.order_number}
                  </b>
                  <span
                    className="Diner__serveStamp"
                    data-takeaway={Number(slip.takeaway)}
                  >
                    {slip.takeaway ? 'С собой' : 'Здесь'}
                  </span>
                  {!!slip.guest_name && (
                    <span className="Diner__packGuest">{slip.guest_name}</span>
                  )}
                </span>
              );
              return (
                <div
                  key={slip.id}
                  ref={checked ? currentTicket : null}
                  className="Diner__packTicket"
                  data-current={checked}
                >
                  <div className="Diner__packTicketHead">
                    {selective ? (
                      <Button
                        className="Diner__packTicketPick"
                        aria-pressed={checked}
                        onClick={() => chooseReceipt(checked ? null : slip.id)}
                      >
                        {heading}
                      </Button>
                    ) : (
                      heading
                    )}
                    <EjectButton name={title} onClick={() => eject(slip.id)} />
                  </div>
                  {(checked || !selective) && !!slip.pager_number && (
                    <div className="Diner__packPrint">
                      Пищалка №{slip.pager_number} — 0 кр.
                    </div>
                  )}
                  {!selective &&
                    rows.map((row) => (
                      <div className="Diner__packPrint" key={row.id}>
                        {row.name} — {row.amount} × {row.price} ={' '}
                        {row.price * row.amount} кр.
                      </div>
                    ))}
                  {details &&
                    rows.map((row, index) => (
                      <Button
                        key={row.id}
                        className="Diner__packLine"
                        {...stubEvents({ position: row.id })}
                        data-stub-tone={index % 4}
                        data-focus={row.id === highlight}
                        selected={target?.id === row.id}
                        aria-pressed={target?.id === row.id}
                        onClick={() =>
                          chooseReceipt(
                            slip.id,
                            target?.id === row.id ? null : row.id,
                          )
                        }
                      >
                        <OrderStub index={index} />
                        <span>{row.name}</span>
                        <span
                          className="Diner__portionStamp"
                          data-complete={portions(row.id) === row.amount}
                        >
                          {portions(row.id)}/{row.amount}
                        </span>
                        <span>{row.price * row.amount} кр.</span>
                      </Button>
                    ))}
                  {(details || !selective) && (
                    <div
                      className={
                        details ? 'Diner__packTotal' : 'Diner__packPrint'
                      }
                    >
                      Итого {slip.total} кр.
                    </div>
                  )}
                </div>
              );
            })}
          </div>
          {!selective && (
            <div className="Diner__packProof">
              <span className="Diner__packCopies" aria-hidden="true">
                <i />
                <i />
                <i />
              </span>
              <div>
                <strong>Несколько чеков</strong>
              </div>
              <Icon name="lock" />
            </div>
          )}
        </section>
      </div>

      <div className="Diner__packOutput">
        <div className="Diner__packCarriers">
          <div className="Diner__packModes">
            {([false, true] as const).map((output) => (
              <Button
                key={String(output)}
                selected={takeaway === output}
                aria-pressed={takeaway === output}
                onClick={() =>
                  setServe({ receipt: ticket?.id, takeaway: output })
                }
              >
                <Icon name={output ? 'bag-shopping' : 'rectangle-list'} />
                <span>{output ? 'Пакет' : 'Поднос'}</span>
                <FeedWindow
                  paper={output}
                  stock={output ? data.paper : data.plastic}
                />
              </Button>
            ))}
          </div>
          <div className="Diner__packSelector" ref={selector}>
            <Button
              className="Diner__packSwatch"
              aria-expanded={expanded}
              onClick={() => setChoosing(!expanded)}
            >
              <small>Серия</small>
              <span>
                <b>{style.name}</b>
                <Icon name={expanded ? 'chevron-down' : 'chevron-up'} />
              </span>
            </Button>
            {expanded && (
              <div className="Diner__packDrawer">
                <div className="Diner__packStationHead">
                  <h2>{takeaway ? 'Пакеты' : 'Подносы'}</h2>
                  <Button
                    className="Diner__packClose"
                    icon="xmark"
                    aria-label="Закрыть"
                    onClick={closeStyles}
                  />
                </div>
                <div className="Diner__packCoats" ref={coats}>
                  {styles.map((option) => (
                    <Button
                      key={option.id}
                      className="Diner__packCoat"
                      disabled={!canUseStyle(option)}
                      aria-pressed={option.id === style.id}
                      selected={option.id === style.id}
                      onClick={() => {
                        setStyle(option.id);
                        closeStyles();
                      }}
                    >
                      <CarrierArt style={option} takeaway={takeaway} />
                      <span>{option.name}</span>
                      {!canUseStyle(option) && (
                        <Icon name="lock" className="Diner__packCoatLock" />
                      )}
                    </Button>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>

        <div className="Diner__packExit" data-ready={ready}>
          <div
            className="Diner__packSlot"
            key={strike}
            data-sealing={strike > 0}
          >
            <div className="Diner__packCarriage">
              <div
                className="Diner__packSlotArt"
                key={`${style.id}:${takeaway}`}
              >
                <CarrierArt style={style} takeaway={takeaway} />
              </div>
            </div>
            {strike > 0 && (
              <div className="Diner__packStrike" aria-hidden="true">
                <i />
                <i />
                <i />
              </div>
            )}
          </div>
          <Button className="Diner__primary" disabled={!ready} onClick={pack}>
            {packLabel()}
            {load > 0 && excess <= 0 && (
              <span className="Diner__packQuantity">
                {load}/{limit}
              </span>
            )}
          </Button>
        </div>
      </div>
    </div>
  );
}

function OrderStub({ index }: { index?: number }) {
  return (
    <span
      className="Diner__orderStub"
      data-preview={index === undefined}
      aria-hidden="true"
    >
      {index === undefined ? (
        <Icon name="plus" />
      ) : (
        String(index + 1).padStart(2, '0')
      )}
    </span>
  );
}

function FeedWindow({ paper, stock }: { paper: boolean; stock: number }) {
  const feed =
    stock < 0 ? 'missing' : stock === 0 ? 'out' : stock <= 5 ? 'low' : 'ok';
  const medium = paper ? 'Бумага' : 'Пластик';
  const status = {
    missing: 'нет кассеты',
    out: 'пусто',
    low: `на исходе, осталось ${stock}`,
    ok: `в наличии ${stock}`,
  };

  return (
    <span
      className="Diner__packStock"
      data-stock={stock < 0 ? '—' : stock}
      data-medium={paper ? 'paper' : 'plastic'}
      data-feed={feed}
      role="img"
      aria-label={`${medium} — ${status[feed]}`}
    >
      <span className="Diner__packRoll" />
      <span className="Diner__packSensor" />
    </span>
  );
}

function EjectButton(props: { name: string; onClick: () => void }) {
  return (
    <Button
      className="Diner__packEject"
      aria-label={`Достать — ${props.name}`}
      icon="eject"
      onClick={props.onClick}
    />
  );
}

function CarrierArt({
  style,
  takeaway,
}: {
  style: CarrierStyle;
  takeaway: boolean;
}) {
  const sprite = takeaway ? style.bag : style.tray;
  return sprite ? (
    <img
      className="Diner__packSprite"
      src={`data:image/png;base64,${sprite}`}
      alt=""
      draggable={false}
    />
  ) : (
    <Icon
      className="Diner__packSpriteFallback"
      name={takeaway ? 'bag-shopping' : 'rectangle-list'}
    />
  );
}
