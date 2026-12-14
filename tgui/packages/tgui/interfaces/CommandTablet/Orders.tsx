import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier as cargo,
  groupOrders,
  type Order,
  type OrderGroup,
  orderActionLabel,
  orderGroupActionLabel,
  orderGroupTitle,
  orderStates,
} from './data';
import {
  Credits,
  EntrySelect,
  LoadDetails,
  PriceRange,
  Status,
} from './Fields';
import { HubApproval } from './HubApproval';
import { OrderForm, ProposalForm } from './OrderForms';
import { OrderLine } from './OrderLine';
import { useReturnScroll } from './useReturnScroll';

const orderFilters = [
  { id: '', name: 'Все состояния' },
  ...Object.entries(orderStates).map(([id, [name]]) => ({ id, name })),
];
const cargoOrderFilters = [
  orderFilters[0],
  { id: 'to_buy', name: 'К закупке' },
  { id: 'to_deliver', name: 'К доставке' },
  ...orderFilters.slice(1),
];
const queueLabels = {
  all: 'Все',
  incoming: 'Входящие',
  outgoing: 'Исходящие',
  pending: 'Требуют решения',
};
type Queue = keyof typeof queueLabels;
const emptyQueues: Record<Queue, string> = {
  all: 'Заявок за смену пока нет.',
  incoming: 'Вашему отделу пока ничего не заказали.',
  outgoing: 'Ваш отдел пока не отправлял заявок.',
  pending: 'Сейчас ни одна заявка не требует вашего решения.',
};

export function Orders(props: {
  reference?: string;
  decisionOnly?: boolean;
  create?: boolean;
  openHistory?: (reference: string) => void;
}) {
  const { data } = useBackend<CommandData>();
  const { orders = [], budgets = [], pda, requestDepartments } = data;
  const cargoView = !!(data.canCargo || data.cargoLogistics);
  const reviewsSecurity = requestDepartments?.some(
    (source) => source.canOrderCargo,
  );
  const [filter, setFilter] = useState('');
  const [queue, setQueue] = useState<Queue>(
    props.decisionOnly ? 'pending' : 'all',
  );
  const [search, setSearch] = useState('');
  const [selected, setSelected] = useState(props.reference ?? '');
  const [creating, setCreating] = useState(!!props.create);
  const sources = useMemo(
    () => requestDepartments ?? budgets.filter((budget) => budget.canSpend),
    [requestDepartments, budgets],
  );
  const queues = useMemo(() => {
    const accounts = new Set(
      budgets.filter((budget) => budget.canSpend).map((budget) => budget.id),
    );
    const all = groupOrders(orders).sort((a, b) => Number(b.id) - Number(a.id));
    return {
      all,
      incoming: all.filter(
        ({ items }) =>
          ((items[0].supplier || cargo.id) === data.role ||
            (data.canCargo && (items[0].supplier || cargo.id) === cargo.id)) &&
          items.some(
            (row) =>
              row.status !== 'department_review' && row.status !== 'rejected',
          ),
      ),
      outgoing: all.filter(
        ({ items }) =>
          items[0].isRequester || accounts.has(items[0].departmentId),
      ),
      pending: all.filter(orderGroupActionLabel),
    };
  }, [orders, data.role, data.canCargo, budgets]);
  const visible = useMemo(() => {
    const query = search.trim().toLowerCase();
    return queues[queue].flatMap((group) => {
      const matches = group.items.filter((row) => {
        if (
          query &&
          ![
            `№${group.id}`,
            row.title,
            row.department,
            row.supplierName || cargo.name,
          ].some((value) => value.toLowerCase().includes(query))
        )
          return false;
        switch (filter) {
          case 'to_buy':
            return row.status === 'approved' && row.purchased < row.count;
          case 'to_deliver':
            return row.purchased > row.delivered;
          default:
            return !filter || row.status === filter;
        }
      });
      if (!matches.length) return [];
      return [{ group, match: matches.find(orderActionLabel) ?? matches[0] }];
    });
  }, [queues, queue, filter, search]);
  const group = queues.all.find(
    (entry) =>
      entry.id === selected || entry.items.some((item) => item.id === selected),
  );
  const canCreate = sources.length > 0;
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : group?.id,
  );
  const availableQueues: Queue[] = ['all'];
  if (!data.adjunct) availableQueues.push('pending');
  if (!pda && !data.adjunct) {
    if (data.suppliers?.some((supplier) => supplier.id === data.role)) {
      availableQueues.push('incoming');
    }
    if (sources.length) availableQueues.push('outgoing');
  }

  if (creating && canCreate) {
    return (
      <OrderForm
        sources={sources}
        close={() => setCreating(false)}
        openOrder={setSelected}
      />
    );
  }
  if (group) {
    if (group.items[0].summary) {
      return (
        <LoadDetails
          page="orders"
          reference={selected}
          close={() => setSelected('')}
        />
      );
    }
    return (
      <OrderDetail
        key={group.id}
        group={group}
        selected={selected}
        close={() => setSelected('')}
        openHistory={props.openHistory}
      />
    );
  }

  return (
    <Section
      title={
        reviewsSecurity
          ? 'Закупки СБ и мои заявки'
          : pda && !cargoView
            ? 'Мои заявки и грузы'
            : 'Заявки отделов'
      }
      buttons={
        canCreate && (
          <Button
            className="CommandTablet__primary"
            icon="plus"
            id="tablet-create-order"
            onClick={(event) => {
              savePosition(event.currentTarget);
              setCreating(true);
            }}
          >
            Новая заявка
          </Button>
        )
      }
    >
      {availableQueues.length > 1 && (
        <Box mb={1}>
          {availableQueues.map((key) => (
            <Button
              key={key}
              icon={
                key === 'pending' && queues.pending.length > 0
                  ? 'clock'
                  : undefined
              }
              selected={queue === key}
              onClick={() => setQueue(key)}
            >
              {queueLabels[key]} · {queues[key].length}
            </Button>
          ))}
        </Box>
      )}
      {orders.length > 0 && (
        <Stack mb={1} align="center" wrap="wrap">
          <Stack.Item grow basis="16rem">
            <Input
              fluid
              aria-label="Поиск заявок"
              placeholder="Название, номер или отдел"
              value={search}
              onChange={setSearch}
            />
          </Stack.Item>
          <Stack.Item width={16} maxWidth="100%">
            <EntrySelect
              options={cargoView ? cargoOrderFilters : orderFilters}
              value={filter}
              onChange={setFilter}
              placeholder="Все состояния"
            />
          </Stack.Item>
        </Stack>
      )}
      {!visible.length ? (
        <Box color="label">
          {filter || search.trim()
            ? 'По заданным условиям заявок нет.'
            : emptyQueues[queue]}
          {!!(filter || search.trim()) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setSearch('');
              }}
            >
              Сбросить поиск и статус
            </Button>
          )}
        </Box>
      ) : (
        <Box>
          {visible.map(({ group, match }) => {
            const row = group.items[0];
            const title = orderGroupTitle(group);
            return (
              <button
                type="button"
                key={group.id}
                className="CommandTabletOps__orderRow candystripe"
                aria-label={`Открыть заявку №${group.id} · ${title}`}
                id={`tablet-order-${group.id}`}
                onClick={(event) => {
                  savePosition(event.currentTarget);
                  setSelected(match.id);
                }}
              >
                <span className="CommandTabletOps__orderInfo">
                  <strong>
                    {title}
                    {group.items.length === 1 && ` · ${row.count} шт.`}
                  </strong>
                  <span className="CommandTabletOps__orderMeta">
                    №{group.id} · {row.department} <Icon name="arrow-right" />{' '}
                    {row.supplierName || cargo.name}
                  </span>
                  {cargoView &&
                    (!row.supplier || row.supplier === cargo.id) && (
                      <CargoRoute group={group} />
                    )}
                </span>
                <span>
                  <GroupStatus group={group} />
                  <span className="CommandTabletOps__orderMeta">
                    {orderGroupActionLabel(group)}
                  </span>
                </span>
                <Icon name="chevron-right" color="label" aria-hidden="true" />
              </button>
            );
          })}
        </Box>
      )}
    </Section>
  );
}

function GroupStatus({ group }: { group: OrderGroup }) {
  const { items } = group;
  if (items.every((item) => item.status === items[0].status))
    return <Status value={items[0].status} states={orderStates} />;
  const received = items.filter((item) => item.status === 'received').length;
  return (
    <span>
      Выдано {received} из {items.length} поз.
    </span>
  );
}

function CargoRoute({ group }: { group: OrderGroup }) {
  const order = group.items[0];
  return (
    <span className="CommandTabletOps__pickup">
      {group.items.map((item) => (
        <span key={item.id}>
          {item.status === 'approved' &&
            !!item.hub &&
            item.offerItems?.map((product) =>
              product.remaining ? (
                <span key={product.id}>
                  Закупить {product.remaining} шт. · {product.pack} · {item.hub}
                </span>
              ) : null,
            )}
          {item.pickups?.map((pickup) => (
            <span key={pickup.id}>
              {pickup.collector} · к доставке {pickup.remaining} шт. ·{' '}
              {pickup.pack} · {pickup.hub}
            </span>
          ))}
          {!!item.stationStock && item.status === 'in_progress' && (
            <span>
              Со станции · {item.title} · {item.count} шт.
            </span>
          )}
        </span>
      ))}
      <span className="CommandTabletOps__orderMeta">
        Выдача · {order.destination}
        {order.recipientName && ` · ${order.recipientName}`}
      </span>
    </span>
  );
}

function OrderDetail(props: {
  group: OrderGroup;
  selected: string;
  close: () => void;
  openHistory?: (reference: string) => void;
}) {
  const { group, selected, close, openHistory } = props;
  const { data } = useBackend<CommandData>();
  const { items } = group;
  const first = items[0];
  const [lineId, setLineId] = useState(selected);
  const order = items.find((item) => item.id === lineId) ?? first;
  const [proposing, setProposing] = useState(false);
  const showProposal = proposing && !data.adjunct && !!order.canPropose;
  const review = !data.adjunct && !!first.canReview;
  const hubReview = review && !!first.requestedPack && !!data.canCargo;
  const pending = useMemo(
    () => (hubReview ? items : items.filter((item) => item.canApproveHub)),
    [hubReview, items],
  );
  const savePosition = useReturnScroll(showProposal ? 'proposal' : undefined);
  if (showProposal) {
    return <ProposalForm order={order} close={() => setProposing(false)} />;
  }
  const awaitingReview = first.status === 'department_review';
  const choosingHubs = pending.length === items.length;
  const firstBatch = batchCount(first);
  const split = firstBatch < first.count;
  let minTotal = 0;
  let maxTotal = 0;
  if (first.requestedPack) {
    for (const item of items) {
      if (item.status === 'canceled' || item.status === 'rejected') continue;
      const remaining = item.count - item.purchased;
      minTotal += item.total ?? remaining * (item.minPrice ?? 0);
      maxTotal += item.total ?? remaining * (item.maxPrice ?? 0);
    }
  }
  return (
    <Stack vertical>
      <Stack.Item>
        <Section
          title={`Заявка №${group.id}`}
          buttons={
            <>
              {openHistory && (
                <Button
                  icon="clock-rotate-left"
                  onClick={() => openHistory(group.id)}
                >
                  Журнал
                </Button>
              )}
              <Button icon="arrow-left" onClick={close}>
                К заявкам
              </Button>
            </>
          }
        >
          <Stack align="baseline" wrap="wrap" mb={1}>
            <Stack.Item grow basis="16rem">
              <Box bold fontSize="1.35rem" style={{ overflowWrap: 'anywhere' }}>
                {items.length === 1
                  ? `${first.title} · ${first.count} шт.`
                  : choosingHubs
                    ? first.department
                    : `Позиций в заявке · ${items.length}`}
              </Box>
            </Stack.Item>
            <Stack.Item>
              <GroupStatus group={group} />
            </Stack.Item>
          </Stack>
          {!choosingHubs && (
            <Box className="CommandTabletOps__route" mb={1}>
              <Box>
                <Box color="label">Заказчик</Box>
                {first.department}
              </Box>
              <Icon name="arrow-right" color="label" />
              <Box>
                <Box color="label">Исполнитель</Box>
                {first.supplierName || cargo.name}
              </Box>
            </Box>
          )}
          <LabeledList>
            {choosingHubs && items.length === 1 && (
              <LabeledList.Item label="Счёт">
                {first.department}
              </LabeledList.Item>
            )}
            {!!first.requestedPack && items.length === 1 && (
              <>
                {!!first.hub && (
                  <LabeledList.Item
                    label={split ? 'Узел последней партии' : 'Торговый узел'}
                  >
                    {first.hub}
                  </LabeledList.Item>
                )}
                {!!first.minPrice && first.count > 1 && (
                  <LabeledList.Item
                    label={
                      split
                        ? first.hub
                          ? 'Последняя партия'
                          : 'Остаток'
                        : 'Цена за единицу'
                    }
                  >
                    {split && `${firstBatch} шт. × `}
                    <UnitPrice item={first} />
                  </LabeledList.Item>
                )}
              </>
            )}
            {maxTotal > 0 && (
              <LabeledList.Item label="К закупке">
                <PriceRange min={minTotal} max={maxTotal} />
              </LabeledList.Item>
            )}
            {!!order.requestedPack && order.status === 'approved' && (
              <LabeledList.Item label="Резерв до">
                {order.expires}
              </LabeledList.Item>
            )}
            {!!first.requesterName && (
              <LabeledList.Item label="Заявитель">
                {first.requesterName}
              </LabeledList.Item>
            )}
            <LabeledList.Item label="Место выдачи">
              {first.destination}
            </LabeledList.Item>
            {!!first.recipientName &&
              (!choosingHubs ||
                first.recipientName !== first.requesterName) && (
                <LabeledList.Item label="Получатель">
                  {first.recipientName}
                </LabeledList.Item>
              )}
            {!!first.reason && (
              <LabeledList.Item label="Основание">
                {first.reason}
              </LabeledList.Item>
            )}
            {!!first.autoApproveLimit && (
              <LabeledList.Item label="Автосогласование">
                {awaitingReview ? 'Запрошено до ' : 'До '}
                <Credits value={first.autoApproveLimit} /> за всю заявку
              </LabeledList.Item>
            )}
            {first.status === 'rejected' && !!first.rejectionComment && (
              <LabeledList.Item label="Причина отказа">
                {first.rejectionComment}
              </LabeledList.Item>
            )}
          </LabeledList>
          {items.length > 1 && !choosingHubs && (
            <div
              className="CommandTabletOps__lineList"
              role="group"
              aria-label="Состав заявки"
            >
              {items.map((item) => {
                const batch = batchCount(item);
                const content = (
                  <>
                    <strong>
                      {item.title} · {item.count} шт.
                      {!!item.minPrice && (
                        <>
                          {batch < item.count
                            ? ` · ${item.hub ? 'последняя партия' : 'остаток'} ${batch} шт. × `
                            : ' × '}
                          <UnitPrice item={item} />
                        </>
                      )}
                      {!!item.requestedPack && !!item.hub && (
                        <Box color="label">{item.hub}</Box>
                      )}
                    </strong>
                    <Status value={item.status} states={orderStates} />
                  </>
                );
                return awaitingReview || first.status === 'rejected' ? (
                  <div key={item.id} className="CommandTabletOps__lineRow">
                    {content}
                  </div>
                ) : (
                  <button
                    key={item.id}
                    className="CommandTabletOps__lineRow"
                    type="button"
                    aria-pressed={item.id === order.id}
                    onClick={() => {
                      setProposing(false);
                      setLineId(item.id);
                    }}
                  >
                    {content}
                  </button>
                );
              })}
            </div>
          )}
          {!!first.requestedPack &&
            !data.canCargo &&
            (awaitingReview ||
              items.some((item) => item.status === 'submitted')) && (
              <Box color="label" mt={0.75}>
                Снабжение выберет узел для каждой позиции. Итоговая стоимость не
                превысит указанную сумму.
              </Box>
            )}
          {order.status === 'approved' && (
            <Box color="label" mt={0.75}>
              Любой грузчик может забрать товар в разделе «Согласованные
              закупки» терминала узла.
            </Box>
          )}
        </Section>
      </Stack.Item>
      {(pending.length > 0 || review) && (
        <Stack.Item>
          <Section
            title={pending.length ? 'Закупка на узлах' : 'Согласование заявки'}
          >
            {pending.length === 1 && !choosingHubs && (
              <Box bold mb={0.5}>
                {pending[0].title} · {pending[0].count - pending[0].purchased}{' '}
                шт.
              </Box>
            )}
            {pending.length > 0 && (
              <HubApproval
                items={pending}
                activeId={order.id}
                onSelect={setLineId}
                review={hubReview}
              />
            )}
            {review && (
              <ReviewOrder
                id={group.id}
                limit={first.autoApproveLimit}
                approveHub={hubReview}
              />
            )}
          </Section>
        </Stack.Item>
      )}
      {!awaitingReview && first.status !== 'rejected' && (
        <Stack.Item>
          <OrderLine
            key={order.id}
            order={order}
            propose={(control) => {
              savePosition(control);
              setProposing(true);
            }}
          />
        </Stack.Item>
      )}
    </Stack>
  );
}

// Renewing an expired reservation may move the remaining quantity to another hub.
function batchCount(item: Order) {
  return item.offerItems?.[0]?.count ?? item.count - item.purchased;
}

function UnitPrice({ item }: { item: Order }) {
  const price = item.offerItems?.[0]?.unitPrice;
  if (price) return <Credits value={price} />;
  if (!item.minPrice || !item.maxPrice) return null;
  return <PriceRange min={item.minPrice} max={item.maxPrice} />;
}

function ReviewOrder({
  id,
  limit,
  approveHub,
}: {
  id: string;
  limit?: number;
  approveHub: boolean;
}) {
  const { act } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [automatic, setAutomatic] = useState(false);
  return (
    <>
      {!!limit && (
        <Box mb={1}>
          <Button.Checkbox
            color="default"
            checked={automatic}
            onClick={() => setAutomatic(!automatic)}
          >
            Разрешить автосогласование до <Credits value={limit} />
          </Button.Checkbox>
          <Box color="label" mt={0.5}>
            Без этой отметки цены снабжения нужно будет утвердить вручную.
          </Box>
        </Box>
      )}
      {!approveHub && (
        <Button
          className="CommandTablet__primary"
          icon="check"
          onClick={() =>
            act('review_order', {
              id,
              approve: true,
              autoApproveLimit: automatic ? limit : undefined,
            })
          }
        >
          Согласовать и отправить исполнителю
        </Button>
      )}
      <Box mt={1}>
        <Input
          width={20}
          maxWidth="100%"
          maxLength={400}
          value={comment}
          onChange={setComment}
          placeholder="Причина отказа"
        />
        <Button.Confirm
          color="bad"
          icon="xmark"
          ml={1}
          disabled={!comment.trim()}
          confirmContent="Подтвердить отказ"
          onClick={() =>
            act('review_order', { id, approve: false, comment: comment.trim() })
          }
        >
          Отклонить заявку
        </Button.Confirm>
      </Box>
    </>
  );
}
