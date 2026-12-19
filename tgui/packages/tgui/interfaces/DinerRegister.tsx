import { useEffect, useMemo, useRef, useState } from 'react';
import { Box, Button } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import type { Act } from './Diner/shared';

type RegisterPager = {
  number: number;
  guest?: string | null;
  calling?: BooleanLike;
};

export type RegisterData = {
  kind: 'register';
  balance: number;
  drawer_open: BooleanLike;
  lock_broken: BooleanLike;
  bills: { value: number }[];
  can_call: BooleanLike;
  pager_enabled: BooleanLike;
  pagers: RegisterPager[];
};

const billAtlas = [1, 10, 20, 50, 100, 200, 500, 1000, 10000];
const numberFormat = new Intl.NumberFormat('ru-RU');

function RegisterBalance({ balance }: { balance: number }) {
  const previous = useRef(balance);
  const [change, setChange] = useState(0);

  useEffect(() => {
    const delta = balance - previous.current;
    previous.current = balance;
    if (!delta) {
      return;
    }
    setChange(delta);
    const timeout = window.setTimeout(() => setChange(0), 1450);
    return () => window.clearTimeout(timeout);
  }, [balance]);

  const pulse = change > 0 ? 'deposit' : 'payout';
  return (
    <Box className="DinerTill__balance">
      <Box className="DinerTill__balanceLabel">На счёте</Box>
      <Box className="DinerTill__balanceTotal" aria-live="polite">
        {numberFormat.format(balance)} <span>кр.</span>
      </Box>
      {!!change && (
        <Box
          key={balance}
          aria-hidden="true"
          className={`DinerTill__pulse DinerTill__pulse--${pulse}`}
        >
          <span>
            {change > 0 ? '+' : '−'}
            {numberFormat.format(Math.abs(change))}
          </span>
        </Box>
      )}
    </Box>
  );
}

function RegisterBill(props: { value: number; count: number; act: Act }) {
  const { value, count, act } = props;
  const atlasPosition =
    (billAtlas.indexOf(value) * 100) / (billAtlas.length - 1);
  const layers = count >= 50 ? 8 : count >= 10 ? 5 : count >= 2 ? 2 : count;
  const edgeHeight = 0.56;
  const stackHeight = (layers - 1) * edgeHeight;
  const offsets = [0, -0.22, 0.12, -0.08, 0.27, 0, -0.16, 0.1];

  return (
    <Box className="DinerTill__pocket">
      <Box className="DinerTill__denomination" aria-hidden={count > 0}>
        {value}
      </Box>
      {count > 0 && (
        <Button
          className={`DinerTill__note${layers < 5 ? ' DinerTill__note--low' : ''}`}
          aria-label={`Снять купюру ${value} кр. Доступно ${count}`}
          onClick={() => act('bill', { amount: value })}
        >
          <span
            className="DinerTill__bundle"
            style={{
              backgroundPositionX: `${atlasPosition}%`,
              top: `${2.22 - stackHeight}cqw`,
            }}
            aria-hidden="true"
          >
            {Array.from(
              { length: layers },
              (_, index) => layers - index - 1,
            ).map((depth) => (
              <span
                className={`DinerTill__sheet${depth === 0 ? ' DinerTill__sheet--top' : ''}`}
                key={depth}
                style={{
                  top: `${depth * edgeHeight}cqw`,
                  left: `${offsets[depth]}cqw`,
                }}
              />
            ))}
          </span>
        </Button>
      )}
    </Box>
  );
}

function RegisterCalls(props: {
  enabled: BooleanLike;
  pagers: RegisterPager[];
  act: Act;
}) {
  const { pagers, enabled, act } = props;
  const [page, setPage] = useState(0);
  const [query, setQuery] = useState('');
  const previous = useRef(pagers);
  const [signal, setSignal] = useState({ id: 0, numbers: new Set<number>() });
  const pageSize = 6;
  const pages = Math.ceil(pagers.length / pageSize);
  const match = query
    ? pagers.findIndex((pager) => pager.number === Number(query))
    : -1;
  const current =
    match >= 0
      ? Math.floor(match / pageSize)
      : Math.max(0, Math.min(page, pages - 1));

  function turnPage(next: number) {
    setQuery('');
    setPage(next);
  }

  useEffect(() => {
    const ready = new Set(
      previous.current
        .filter((slot) => !slot.calling)
        .map((slot) => slot.number),
    );
    previous.current = pagers;
    const numbers = new Set(
      pagers
        .filter((slot) => slot.calling && ready.has(slot.number))
        .map((slot) => slot.number),
    );
    if (numbers.size) {
      setSignal((prev) => ({ id: prev.id + 1, numbers }));
    }
  }, [pagers]);

  useEffect(() => {
    if (!signal.numbers.size) {
      return;
    }
    const timer = window.setTimeout(
      () => setSignal({ id: signal.id, numbers: new Set<number>() }),
      950,
    );
    return () => window.clearTimeout(timer);
  }, [signal]);

  return (
    <Box className="DinerTill__announcer" aria-label="Вызов гостей">
      <Box className="DinerTill__announcerLabel">
        Вызов гостей
        {!!enabled && (
          <span className="DinerTill__selector">
            <label className="DinerTill__find">
              {query && '№'}
              <input
                type="search"
                inputMode="numeric"
                aria-label="Найти пищалку по номеру заказа"
                placeholder="Номер заказа"
                value={query}
                maxLength={9}
                onChange={(event) =>
                  setQuery(event.currentTarget.value.replace(/\D/g, ''))
                }
                onFocus={(event) => event.currentTarget.select()}
                onKeyDown={(event) => {
                  if (event.key === 'Escape') {
                    turnPage(current);
                    event.currentTarget.blur();
                  } else if (event.key === 'Enter' && match >= 0) {
                    event.currentTarget.blur();
                  }
                }}
              />
            </label>
            <Button
              className="DinerTill__step"
              aria-label="Предыдущая страница"
              disabled={current === 0}
              onClick={() => turnPage(current - 1)}
            >
              ◀
            </Button>
            <span className="DinerTill__counter">
              {pages ? current + 1 : 0} / {pages}
            </span>
            <Button
              className="DinerTill__step"
              aria-label="Следующая страница"
              disabled={current + 1 >= pages}
              onClick={() => turnPage(current + 1)}
            >
              ▶
            </Button>
          </span>
        )}
        <span className="DinerTill__line" aria-hidden="true">
          Линия
          <span
            key={signal.id}
            className={signal.numbers.size ? 'is-sending' : ''}
          />
        </span>
      </Box>
      {enabled && query && match < 0 ? (
        <div className="DinerTill__blank" role="status">
          Пищалка №{query} не найдена
        </div>
      ) : (
        <Box className={`DinerTill__pagers${enabled ? '' : ' is-sealed'}`}>
          {Array.from({ length: pageSize }, (_, index) => {
            const position = current * pageSize + index;
            const pager = enabled ? pagers[position] : undefined;
            const number = pager?.number ?? 0;
            const guest = pager?.guest;
            const busy = !!pager?.calling;
            const sending = busy && signal.numbers.has(number);
            return (
              <Button
                key={number || `empty-${index}`}
                className={`DinerTill__pager${busy ? ' is-calling' : ''}${position === match ? ' is-found' : ''}`}
                aria-label={
                  pager
                    ? [
                        busy
                          ? `Вызов отправлен, заказ №${number}`
                          : `Вызвать пищалку №${number}`,
                        guest,
                      ]
                        .filter(Boolean)
                        .join(', ')
                    : 'Нет пищалки'
                }
                aria-disabled={!pager || busy}
                disabled={!pager || busy}
                onClick={() => act('call', { number })}
              >
                <span
                  className={`DinerTill__cap${sending ? ' is-sending' : ''}`}
                >
                  <span className="DinerTill__lens" />
                  <span
                    className={`DinerTill__pagerNumber${number >= 1000 ? ' is-long' : ''}`}
                  >
                    {pager ? `№${number}` : '—'}
                  </span>
                  <span className="DinerTill__pagerGuest">{guest}</span>
                </span>
              </Button>
            );
          })}
          {!enabled && (
            <span className="DinerTill__cover">
              <span className="DinerTill__seal">
                <span className="DinerTill__padlock" aria-hidden="true" />
                <span>
                  <strong>Линия опломбирована</strong>
                  Допуск «Печать пищалок»
                </span>
              </span>
            </span>
          )}
        </Box>
      )}
    </Box>
  );
}

export function Register(props: { data: RegisterData; act: Act }) {
  const { data, act } = props;
  const opened = !!data.drawer_open;
  const bills = useMemo(
    () =>
      billAtlas.filter(
        (value) =>
          value <= 200 && data.bills?.some((bill) => bill.value === value),
      ),
    [data.bills],
  );

  return (
    <>
      <Box className="DinerTill">
        <RegisterBalance balance={data.balance} />
        <div
          className="DinerTill__keypad"
          role="group"
          aria-label="Снять одну купюру"
        >
          {bills.map((amount) => (
            <button
              type="button"
              key={amount}
              disabled={!opened || data.balance < amount}
              aria-label={`Снять одну купюру в ${amount} кр.`}
              onClick={() => act('bill', { amount })}
            >
              {amount}
            </button>
          ))}
        </div>
        <Box
          className={`DinerTill__indicator${opened ? ' DinerTill__indicator--open' : ''}`}
          data-broken={!!data.lock_broken}
        >
          {data.lock_broken
            ? 'Замок сломан'
            : opened
              ? 'Ящик открыт'
              : 'Ящик закрыт'}
        </Box>
        <Button
          className="DinerTill__key"
          aria-pressed={opened}
          onClick={() => act('toggle_drawer', { open: !opened })}
        >
          {opened ? 'Закрыть кассу' : 'Открыть кассу'}
        </Button>
        {opened ? (
          <>
            <Box className="DinerTill__money">
              {bills.map((value) => (
                <RegisterBill
                  key={value}
                  value={value}
                  count={Math.max(0, Math.floor(data.balance / value))}
                  act={act}
                />
              ))}
            </Box>
            <Box className="DinerTill__clips" aria-hidden="true" />
          </>
        ) : (
          <Box className="DinerTill__shutter" aria-hidden="true" />
        )}
        <div className="DinerTill__sign" role="img" aria-label="Хряк Форсаж">
          <span className="DinerTill__wordmark" />
          <span className="DinerTill__hog">
            <span className="DinerTill__jet" />
          </span>
        </div>
      </Box>
      {!!data.can_call && (
        <RegisterCalls
          enabled={data.pager_enabled}
          act={act}
          pagers={Array.isArray(data.pagers) ? data.pagers : []}
        />
      )}
    </>
  );
}
