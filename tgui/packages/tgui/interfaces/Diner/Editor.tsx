import { useLayoutEffect, useMemo, useRef, useState } from 'react';
import { Box, Button, Icon, Input, TextArea } from 'tgui-core/components';
import { DinerDish, type DishEffect } from '../DinerDish';
import { useSampleCenter } from '../DinerSample';
import { dishCategories, dishDraft, matchesDish } from './catalog';
import { type Act, credits, type Dish, type MenuData } from './shared';

function revealSelection(list: HTMLDivElement | null) {
  const selected = list?.querySelector('.Button--selected');
  if (!list || !selected) {
    return;
  }
  const viewport = list.getBoundingClientRect();
  const item = selected.getBoundingClientRect();
  if (!viewport.height) {
    return;
  }
  // Client rects include TGUI zoom, scrollTop uses unscaled CSS pixels.
  const scale = list.offsetHeight / viewport.height;
  if (item.top < viewport.top) {
    list.scrollTop += (item.top - viewport.top) * scale;
  } else if (item.bottom > viewport.bottom) {
    list.scrollTop += (item.bottom - viewport.bottom) * scale;
  }
}

export function MenuEditor(props: {
  data: MenuData;
  activeCount: number;
  act: Act;
}) {
  const { data, activeCount, act } = props;
  const centerSample = useSampleCenter();
  const entries = useMemo(
    () => [
      ...data.dishes.filter((dish) => !dish.active),
      ...data.dishes.filter((dish) => dish.active),
    ],
    [data.dishes],
  );
  const [selected, setSelected] = useState(
    () =>
      [...entries].reverse().find((dish) => !dish.active)?.id ?? entries[0]?.id,
  );
  const current = entries.find((dish) => dish.id === selected) ?? entries[0];
  const categories = useMemo(() => dishCategories(entries), [entries]);
  const index = current ? entries.indexOf(current) : -1;
  const list = useRef<HTMLDivElement>(null);

  useLayoutEffect(() => {
    revealSelection(list.current);
  }, [current?.id, index]);

  function canMove(direction: -1 | 1) {
    const adjacent = entries[index + direction];
    return !!current && !!adjacent && !!current.active === !!adjacent.active;
  }

  function move(direction: -1 | 1) {
    if (current && canMove(direction)) {
      setSelected(current.id);
      act('move_dish', {
        id: current.id,
        direction,
        revision: data.catalog_revision,
      });
    }
  }

  return (
    <Box className="Diner__studio">
      <Box className="Diner__rail">
        <div className="Diner__railHead">
          <span>В меню</span>
          <span className="Diner__slots" data-full={activeCount >= data.limit}>
            {activeCount} из {data.limit}
          </span>
        </div>
        <Button
          className="Diner__barker"
          aria-pressed={!!data.barker}
          onClick={() => act('barker', { enabled: !data.barker })}
        >
          <Icon name={data.barker ? 'volume-high' : 'volume-xmark'} />
          Зазывала
          <span className="Diner__showcaseSwitch" aria-hidden="true" />
        </Button>
        <Button
          className="Diner__flyerPrint"
          disabled={!data.can_print_flyer}
          onClick={() => act('print_flyer')}
        >
          <Icon name="print" />
          Печать флаера
          <span>{data.plastic > 0 ? '1 заготовка' : 'Нет пластика'}</span>
        </Button>
        <div className="Diner__entries" ref={list}>
          {entries.map((dish) => (
            <div className="Diner__entryRow" key={dish.id}>
              <Button
                className="Diner__entry"
                data-published={!!dish.active}
                selected={dish === current}
                aria-pressed={dish === current}
                onClick={() => setSelected(dish.id)}
              >
                <span className="Diner__sample" onLoadCapture={centerSample}>
                  <img alt="" src={`data:image/png;base64,${dish.image}`} />
                </span>
                <span className="Diner__entryText">
                  <b>{dish.name}</b>
                  <span className="Diner__entryPrice">
                    <strong>{dish.active ? 'В меню' : 'Черновик'}</strong>
                    <b>{credits(dish.price)}</b>
                  </span>
                </span>
              </Button>
              {!!dish.active && (
                <Button
                  className="Diner__showcase"
                  aria-label={`Внешний экран — ${dish.name}`}
                  aria-pressed={data.showcase.includes(dish.id)}
                  onClick={() =>
                    act('showcase', {
                      id: dish.id,
                      version: dish.version,
                      enabled: !data.showcase.includes(dish.id),
                    })
                  }
                >
                  <Icon name="tv" />
                  Внешний экран
                  <span className="Diner__showcaseSwitch" aria-hidden="true" />
                </Button>
              )}
            </div>
          ))}
        </div>
        {current && (
          <div
            className="Diner__positionControls"
            role="group"
            aria-label="Порядок блюд"
          >
            <Button
              icon="arrow-up"
              aria-label={`Выше — ${current.name}`}
              disabled={!canMove(-1)}
              onClick={() => move(-1)}
            >
              Выше
            </Button>
            <Button
              icon="arrow-down"
              aria-label={`Ниже — ${current.name}`}
              disabled={!canMove(1)}
              onClick={() => move(1)}
            >
              Ниже
            </Button>
          </div>
        )}
      </Box>
      {current ? (
        <DishForm
          key={current.id}
          dish={current}
          data={data}
          act={act}
          categories={categories}
          full={!current.active && activeCount >= data.limit}
        />
      ) : (
        <Box className="Diner__noDishes">
          <div className="Diner__sampleBay" aria-hidden="true" />
          <b>Приложите блюдо или напиток к Меню</b>
        </Box>
      )}
    </Box>
  );
}

function DishForm(props: {
  data: MenuData;
  dish: Dish;
  categories: string[];
  full: boolean;
  act: Act;
}) {
  const { dish, data, act, categories, full } = props;
  const [draft, setDraft] = useState(() => dishDraft(dish));
  const { name, description, price, category, active, effect } = draft;
  const reload = () => setDraft(dishDraft(dish));
  const changed = !matchesDish(draft, draft.source);
  const conflict = draft.source.version !== dish.version;
  if (conflict && (!changed || matchesDish(draft, dish))) {
    reload();
  }
  const previews = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    revealSelection(previews.current);
  }, [effect]);

  const publish = active && !full;
  const value = Number(price);
  const valid =
    name.trim().length > 0 &&
    /^\d+$/.test(price) &&
    value >= 1 &&
    value <= 10000;
  function tile(id: DishEffect | null, label: string, cost?: number) {
    const locked = !!id && !data.unlocked_effects.includes(id);
    return (
      <Button
        key={id || 'plain'}
        className="Diner__style"
        aria-label={
          locked ? `${label}, нужен допуск за ${credits(cost || 0)}` : label
        }
        aria-pressed={id === effect}
        disabled={locked}
        selected={id === effect}
        data-effect={id}
        onClick={() => setDraft({ ...draft, effect: id })}
      >
        <Box className="Diner__dishArt">
          <DinerDish
            image={dish.image}
            animation={dish.animation}
            tower={dish.tower}
            effect={id}
          />
        </Box>
        <Box className="Diner__styleName">{label}</Box>
        {locked ? (
          <Box className="Diner__lock">
            <Icon name="lock" /> {credits(cost || 0)}
          </Box>
        ) : (
          id === effect && (
            <Box className="Diner__tick">
              <Icon name="check" />
            </Box>
          )
        )}
      </Button>
    );
  }

  return (
    <>
      <Box className="Diner__recipe">
        <div
          className="Diner__dishArt"
          role={dish.tower ? 'img' : undefined}
          tabIndex={dish.tower ? 0 : undefined}
          aria-label={dish.tower ? dish.name : undefined}
        >
          <DinerDish
            image={dish.image}
            animation={dish.animation}
            tower={dish.tower}
            effect={effect}
          />
        </div>
        <Box as="label">
          Название
          <Input
            fluid
            maxLength={48}
            value={name}
            onChange={(name) => setDraft({ ...draft, name })}
          />
        </Box>
        <div className="Diner__rate">
          <Box as="label">
            Категория
            <input
              className="Input Input--fluid"
              list="diner-categories"
              maxLength={24}
              value={category}
              onChange={(event) =>
                setDraft({ ...draft, category: event.currentTarget.value })
              }
            />
            <datalist id="diner-categories">
              {categories.map((text) => (
                <option value={text} key={text} />
              ))}
            </datalist>
          </Box>
          <Box as="label">
            Цена, кр.
            <Input
              fluid
              maxLength={5}
              value={price}
              onChange={(price) => setDraft({ ...draft, price })}
            />
          </Box>
        </div>
        <Box as="label">
          Описание
          <TextArea
            fluid
            maxLength={160}
            value={description}
            onChange={(description) => setDraft({ ...draft, description })}
          />
        </Box>
        <div
          className="Diner__publish"
          role="group"
          aria-label="Публикация при сохранении"
        >
          <Button
            selected={!publish}
            aria-pressed={!publish}
            onClick={() => setDraft({ ...draft, active: false })}
          >
            Черновик
          </Button>
          <Button
            selected={publish}
            aria-pressed={publish}
            disabled={full}
            onClick={() => setDraft({ ...draft, active: true })}
          >
            {full ? 'Меню заполнено' : 'В меню'}
          </Button>
        </div>
        {conflict ? (
          <div className="Diner__save Diner__conflict">
            <span role="alert">Блюдо изменено</span>
            <Button className="Diner__reloadDish" onClick={reload}>
              Загрузить новую версию
            </Button>
          </div>
        ) : (
          <div className="Diner__save">
            <Button.Confirm
              icon="trash"
              color="transparent"
              confirmColor="bad"
              confirmContent="Удалить?"
              onClick={() =>
                act('delete', { id: dish.id, version: dish.version })
              }
            >
              Удалить
            </Button.Confirm>
            <Button
              className="Diner__saveDish"
              disabled={!valid || !changed || (active && full)}
              onClick={() =>
                act('save_dish', {
                  id: dish.id,
                  version: dish.version,
                  name,
                  price: value,
                  description,
                  category,
                  effect,
                  active: publish,
                })
              }
            >
              {publish === !!dish.active
                ? 'Сохранить'
                : publish
                  ? 'Опубликовать'
                  : 'Убрать из меню'}
            </Button>
          </div>
        )}
      </Box>
      <Box className="Diner__styles">
        <div className="Diner__editorTitle">Подача</div>
        {tile(null, 'Витрина')}
        <div className="Diner__styleList" ref={previews}>
          {data.effects.map(({ id, name, price }) => tile(id, name, price))}
        </div>
      </Box>
    </>
  );
}
