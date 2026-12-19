import { useEffect, useMemo, useRef, useState } from 'react';
import { Box, Button } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import type { Act } from './Diner/shared';

export type RegisterData = {
  kind: 'register';
  balance: number;
  drawer_open: BooleanLike;
  lock_broken: BooleanLike;
  bills: { value: number }[];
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
  );
}
