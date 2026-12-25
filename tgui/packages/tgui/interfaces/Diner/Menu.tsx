import { useEffect, useMemo, useState } from 'react';
import { Box, Button, Icon } from 'tgui-core/components';
import { DinerDish } from '../DinerDish';
import { dishCategories, maxDishAmount } from './catalog';
import { MenuEditor } from './Editor';
import { FlyerAd } from './Flyer';
import { Order, Pagers } from './Order';
import { type Act, credits, type FlyerData, type MenuData } from './shared';

export function Menu(props: {
  data: MenuData | FlyerData;
  act: Act;
  editing: boolean;
}) {
  const { data, act, editing } = props;
  const [withPager, setWithPager] = useState(true);
  const [category, setCategory] = useState<string | null>(null);
  const dishes = useMemo(
    () => data.dishes.filter((dish) => dish.active),
    [data.dishes],
  );
  const categories = useMemo(() => dishCategories(dishes), [dishes]);
  const activeCategory =
    category && categories.includes(category) ? category : null;
  const visibleDishes = useMemo(
    () =>
      activeCategory
        ? dishes.filter((dish) => dish.category === activeCategory)
        : dishes,
    [activeCategory, dishes],
  );

  useEffect(() => {
    if (category && !activeCategory) {
      setCategory(null);
    }
  }, [activeCategory, category]);

  const cart = data.kind === 'menu' ? data.cart : undefined;
  const amounts = useMemo(
    () => new Map(cart?.map(({ id, amount }) => [id, amount])),
    [cart],
  );
  if (editing && data.kind === 'menu') {
    return <MenuEditor data={data} activeCount={dishes.length} act={act} />;
  }
  function changeQuantity(id: string, delta: -1 | 1) {
    if (data.kind === 'menu') {
      act('quantity', { id, delta, revision: data.menu_revision });
    }
  }

  return (
    <Box className="Diner__menuLayout">
      <Box className="Diner__catalog">
        {categories.length > 0 && (
          <Box className="Diner__bar">
            <div
              className="Diner__filters"
              role="group"
              aria-label="Категории меню"
            >
              {[null, ...categories].map((name) => (
                <Button
                  key={name ?? ''}
                  selected={activeCategory === name}
                  aria-pressed={activeCategory === name}
                  onClick={() => setCategory(name)}
                >
                  {name || 'Все блюда'}
                </Button>
              ))}
            </div>
          </Box>
        )}
        {visibleDishes.length ? (
          <Box className="Diner__dishGrid">
            {visibleDishes.map((dish) => {
              const amount = amounts.get(dish.id) ?? 0;
              const canOrder =
                data.kind === 'menu' && data.ordering && amount < maxDishAmount;
              return (
                <Box
                  className={`Diner__dishCard${dish.description ? '' : ' Diner__dishCard--short'}`}
                  key={dish.id}
                >
                  <div
                    className="Diner__dishArt"
                    role={dish.tower && !canOrder ? 'img' : undefined}
                    tabIndex={dish.tower && !canOrder ? 0 : undefined}
                    aria-label={dish.tower && !canOrder ? dish.name : undefined}
                  >
                    {dish.image ? (
                      <DinerDish
                        image={dish.image}
                        animation={dish.animation}
                        tower={dish.tower}
                        effect={dish.effect}
                      />
                    ) : (
                      <Icon name="utensils" size={2} />
                    )}
                  </div>
                  <Box className="Diner__dishBody">
                    <Box className="Diner__dishName">{dish.name}</Box>
                    {!!dish.description && (
                      <Box className="Diner__secondary Diner__description">
                        {dish.description}
                      </Box>
                    )}
                    <Box className="Diner__dishFooter">
                      <Box className="Diner__price">{credits(dish.price)}</Box>
                      {data.kind === 'menu' && (
                        <Button
                          className={`Diner__primary${data.ordering ? '' : ' Diner__addLocked'}`}
                          aria-label={`Добавить — ${dish.name}`}
                          aria-disabled={!canOrder}
                          icon={data.ordering ? 'plus' : 'lock'}
                          disabled={!canOrder}
                          onClick={() => changeQuantity(dish.id, 1)}
                        >
                          Добавить
                        </Button>
                      )}
                    </Box>
                  </Box>
                </Box>
              );
            })}
          </Box>
        ) : (
          <OpeningSign />
        )}
      </Box>
      {data.kind === 'flyer' ? (
        <FlyerAd data={data} />
      ) : (
        <Box className="Diner__aside">
          <Order
            withPager={withPager}
            data={data}
            dishes={dishes}
            amounts={amounts}
            changeQuantity={changeQuantity}
            act={act}
          />
          <Pagers
            data={data}
            withPager={withPager}
            setWithPager={setWithPager}
          />
        </Box>
      )}
    </Box>
  );
}

function OpeningSign() {
  return (
    <Box className="Diner__opening">
      <span className="Diner__openingMark" aria-hidden="true">
        <svg
          viewBox="0 0 34 22"
          fill="currentColor"
          shapeRendering="crispEdges"
        >
          <path d="M14 5h6v2h-2v2h-2V7h-2zM11 9h12v1h3v2h2v2h1v3h-2v-3h-1v-1h-2v-2H10v2H8v1H7v3H5v-3h1v-2h2v-2h3z" />
          <path d="M2 17h30v2h-2v1h-3v1H7v-1H4v-1H2zM11 13h3v1h-2v2h-2v-2h1z" />
          <path
            fill="var(--diner-amber)"
            d="M8 1h1v2h2v1H9v2H8V4H6V3h2zM26 4h1v1h1v1h-1v1h-1V6h-1V5h1z"
          />
        </svg>
      </span>
      Скоро открытие
    </Box>
  );
}

// Keep the editor in place when the gallery is below the fold.
