import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import type { Beaker } from './common/BeakerDisplay';

const kinds = ['paper', 'glass'] as const;
// The sprite columns match the dispenser's physical cup limits.
const limits = { paper: 7, glass: 8 };
type CupKind = (typeof kinds)[number];
type Data = {
  beaker: Beaker | null;
  cups_unlocked: BooleanLike;
  cup_counts: Record<CupKind, number>;
  store_kind: CupKind | null;
};

const seal =
  'Гнёзда опломбированы. Допуск «Подача стаканов» продаётся в «Дозаправке».';

export function DinerSodaCups() {
  const { data, act } = useBackend<Data>();
  const { beaker, cups_unlocked, cup_counts, store_kind } = data;

  return (
    <div className="cupRack">
      {kinds.map((kind) => {
        const name =
          kind === 'paper' ? 'Бумажный стаканчик' : 'Стеклянный стакан';
        const label = kind === 'paper' ? 'Бумага' : 'Стекло';
        const count = cups_unlocked ? cup_counts[kind] : 0;
        const stocked = count > 0;
        const store = !!cups_unlocked && store_kind === kind;
        const place = !beaker && stocked;
        const hint = [
          name,
          `Осталось ${count} из ${limits[kind]}`,
          store
            ? 'ЛКМ — вернуть из-под крана'
            : place
              ? 'ЛКМ — поставить под кран'
              : '',
          stocked
            ? 'ПКМ — взять в руку'
            : !store &&
              'Пусто. Приложите к раздатчику коробку или поднос с пустыми стаканами.',
        ]
          .filter(Boolean)
          .join('\n');
        return (
          <button
            key={kind}
            className="cupSlot"
            data-kind={kind}
            data-empty={!stocked}
            disabled={!stocked && !store}
            style={{ backgroundPositionX: `${-88 * count}px` }}
            aria-label={cups_unlocked ? hint : name}
            onClick={() => {
              if (store || place) {
                act(store ? 'store_cup' : 'place_cup', { kind });
              }
            }}
            onContextMenu={(event) => {
              event.preventDefault();
              if (stocked) {
                act('take_cup', { kind });
              }
            }}
          >
            <span>
              {label}
              {!!cups_unlocked && ` ${count}/${limits[kind]}`}
            </span>
          </button>
        );
      })}
      {!cups_unlocked && (
        <div className="sealedCover">
          <div className="labelSeal" role="img" aria-label={seal}>
            <i className="stamp" />
          </div>
        </div>
      )}
    </div>
  );
}
