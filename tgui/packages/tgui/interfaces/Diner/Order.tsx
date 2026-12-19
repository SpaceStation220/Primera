import {
  type ReactNode,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';
import { Box, Button, Icon, Image, Input } from 'tgui-core/components';
import { maxDishAmount, orderSummary } from './catalog';
import { type Act, credits, type Dish, type MenuData } from './shared';

function ReceiptPaper({
  count,
  children,
}: {
  count: number;
  children: ReactNode;
}) {
  const previous = useRef({ count, children });
  const [slip, setSlip] = useState<ReactNode>();

  // Only release the old ticket when the printer confirms this guest's order.
  useLayoutEffect(() => {
    if (
      count > previous.current.count &&
      !window.matchMedia('(prefers-reduced-motion: reduce)').matches
    ) {
      setSlip(previous.current.children);
    }
    previous.current = { count, children };
  }, [count, children]);

  return (
    <>
      <Box className="Diner__counterPaper">{children}</Box>
      {slip && (
        <div
          key={count}
          className="Diner__counterPaper Diner__counterPaper--printed"
          inert
          aria-hidden="true"
          onAnimationEnd={(event) => {
            if (event.target === event.currentTarget) setSlip(undefined);
          }}
        >
          {slip}
        </div>
      )}
    </>
  );
}

export function Order(props: {
  withPager: boolean;
  data: MenuData;
  dishes: Dish[];
  amounts: Map<string, number>;
  changeQuantity: (id: string, delta: -1 | 1) => void;
  act: Act;
}) {
  const { data, dishes, amounts, changeQuantity, act } = props;
  const [takeaway, setTakeaway] = useState(false);
  const { withPager } = props;
  const { lines, total } = orderSummary(dishes, amounts);

  const [guest, setGuest] = useState('');
  const empty = !lines.length;
  useEffect(() => {
    if (empty) {
      setGuest('');
    }
  }, [empty]);

  if (!data.ordering) {
    return (
      <div
        className="Diner__counterSign"
        role="img"
        aria-label="Заказы у стойки"
      >
        <div className="Diner__counterPaper">
          <div className="Diner__ticketTitle">Ваш заказ</div>
          <div className="Diner__counterLines">
            <div className="Diner__counterStamp">
              Заказы
              <br />у стойки
            </div>
          </div>
        </div>
        <div className="Diner__counterGuard">
          <div className="Diner__counterKeys">
            <span>
              <Icon name="user" />
              <Image src={`data:image/png;base64,${data.card_image}`} fixBlur />
            </span>
            <span>
              <Icon name="bell-concierge" />
            </span>
            <span>
              <Icon name="bag-shopping" />
            </span>
          </div>
          <div className="Diner__counterPrint">Корзина и печать чеков</div>
        </div>
      </div>
    );
  }

  return (
    <Box className="Diner__order Diner__counterSign">
      <ReceiptPaper count={data.printed_count}>
        <Box className="Diner__ticketTitle">Ваш заказ</Box>
        <Box className="Diner__cartLines">
          {empty ? (
            <Box className="Diner__emptyCart">Корзина пуста</Box>
          ) : (
            lines.map((dish) => {
              const amount = amounts.get(dish.id) ?? 0;
              return (
                <Box key={dish.id} className="Diner__cartLine">
                  <Box className="Diner__description">{dish.name}</Box>
                  <Box className="Diner__price">
                    {credits(dish.price * amount)}
                  </Box>
                  <Box className="Diner__quantity">
                    <Button
                      aria-label={`Убрать порцию — ${dish.name}`}
                      icon="minus"
                      disabled={amount === 1}
                      onClick={() => changeQuantity(dish.id, -1)}
                    />
                    <span className="Diner__quantityValue">
                      {amount}
                      <span
                        key={amount}
                        className="Diner__quantityInk"
                        aria-hidden="true"
                      />
                    </span>
                    <Button
                      aria-label={`Добавить порцию — ${dish.name}`}
                      icon="plus"
                      disabled={amount >= maxDishAmount}
                      onClick={() => changeQuantity(dish.id, 1)}
                    />
                  </Box>
                  <Button
                    icon="trash-can"
                    className="Diner__remove"
                    aria-label={`Удалить из корзины — ${dish.name}`}
                    onClick={() =>
                      act('remove', {
                        id: dish.id,
                        revision: data.menu_revision,
                      })
                    }
                  />
                </Box>
              );
            })
          )}
        </Box>
        <Box className="Diner__total">
          Итого <span>{credits(total)}</span>
        </Box>
      </ReceiptPaper>
      <Box className="Diner__counterPanel">
        <Box className="Diner__guest">
          <Input
            aria-label="Имя на чеке"
            placeholder="Имя на чеке"
            maxLength={48}
            value={guest}
            onChange={setGuest}
            fluid
          />
          <Button
            aria-label="Имя с ID-карты"
            disabled={!data.id_name}
            onClick={() => setGuest((data.id_name || '').slice(0, 48))}
          >
            <Image src={`data:image/png;base64,${data.card_image}`} fixBlur />
          </Button>
        </Box>
        <Box className="Diner__serve">
          <Button selected={!takeaway} onClick={() => setTakeaway(false)}>
            Здесь
          </Button>
          <Button selected={takeaway} onClick={() => setTakeaway(true)}>
            С собой
          </Button>
        </Box>
        <Box className="Diner__counterTools">
          <Button
            className="Diner__primary"
            fluid
            textAlign="center"
            disabled={empty || data.paper <= 0}
            onClick={() =>
              act('print', {
                takeaway,
                guest: guest.trim() || undefined,
                revision: data.revision,
                pager:
                  withPager && data.pager_enabled && data.plastic > 0
                    ? (data.pager_offer ?? undefined)
                    : undefined,
              })
            }
          >
            {data.paper < 0
              ? 'Нет кассеты для бумаги'
              : data.paper === 0
                ? 'Бумага кончилась'
                : 'Напечатать чек'}
          </Button>
          <Button.Confirm
            className="Diner__clear"
            icon="trash-can"
            aria-label="Очистить корзину"
            confirmContent="Да?"
            disabled={empty}
            onClick={() => act('reset', { revision: data.revision })}
          />
        </Box>
      </Box>
    </Box>
  );
}

export function Pagers(props: {
  data: MenuData;
  withPager: boolean;
  setWithPager: (enabled: boolean) => void;
}) {
  const { data, withPager, setWithPager } = props;

  const locked = !data.pager_enabled;
  const available = !locked && data.plastic > 0 && data.pager_offer !== null;
  const enabled = available && withPager;
  const status = locked
    ? 'Под пломбой'
    : data.plastic < 0
      ? 'Нет кассеты для пластика'
      : data.plastic === 0
        ? 'Нет пластика'
        : !available
          ? 'Недоступна'
          : enabled
            ? `№${data.pager_offer}`
            : 'Только чек';

  return (
    <Box className="Diner__pagerBay">
      <Button
        className={`Diner__pagerRelease${locked ? ' Diner__pagerRelease--locked' : ''}`}
        aria-pressed={enabled}
        aria-disabled={!available}
        disabled={!available}
        onClick={() => setWithPager(!withPager)}
      >
        <span className="Diner__pagerFace">
          <span className="Diner__pagerWell" aria-hidden="true">
            {data.pager_image && (
              <Image
                className="Diner__pagerSprite"
                src={`data:image/png;base64,${data.pager_image}`}
                fixBlur
              />
            )}
          </span>
          <span className="Diner__pagerShelf" aria-hidden="true" />
          <span className="Diner__pagerPanel">
            <span className="Diner__pagerLabel">Пищалка к заказу</span>
            <span className="Diner__pagerControls">
              {available && (
                <span className="Diner__pagerSwitch" aria-hidden="true" />
              )}
              <span className="Diner__pagerStatus">{status}</span>
            </span>
          </span>
        </span>
      </Button>
    </Box>
  );
}
