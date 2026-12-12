import { useEffect, useMemo, useRef, useState } from 'react';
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
  cargoSupplier,
  type Entry,
  type Order,
  type OrderSource,
  personalAccount,
  wholeNumber,
} from './data';
import { Credits, crewOption, EntrySelect } from './Fields';

export function OrderForm(props: {
  sources: OrderSource[];
  close: () => void;
  openOrder: (id: string) => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const { crew = [], pda, orderReply } = data;
  const { sources, close, openOrder } = props;
  const [department, setDepartment] = useState(
    sources.find((source) => source.id === data.role)?.id ??
      data.budgets?.find((budget) => budget.canSpend)?.id ??
      sources.find((source) => source.id === data.preferredDepartment)?.id ??
      sources[0]?.id ??
      '',
  );
  const personal = department === personalAccount;
  const publicGoods = useMemo(
    () =>
      Object.entries(data.personalCatalog ?? {}).map(([id, name]) => ({
        id,
        name,
      })),
    [data.personalCatalog],
  );
  const [supplier, setSupplier] = useState(cargoSupplier.id);
  const [limit, setLimit] = useState<string>();
  const [rows, setRows] = useState([
    { key: 0, title: '', pack: '', count: '1' },
  ]);
  const nextRow = useRef(1);
  const [destination, setDestination] = useState('');
  const [reason, setReason] = useState('');
  const [recipient, setRecipient] = useState('');
  const [requestId, setRequestId] = useState('');
  const items = rows.map((row) => ({
    title: personal ? data.personalCatalog?.[row.pack] : row.title.trim(),
    pack: personal ? row.pack : undefined,
    count: wholeNumber(row.count, 100),
  }));
  function editRow(
    key: number,
    change: { title?: string; count?: string; pack?: string },
  ) {
    setRows((current) =>
      current.map((row) => (row.key === key ? { ...row, ...change } : row)),
    );
  }
  const source = sources.find((entry) => entry.id === department);
  const suppliers = (data.suppliers ?? [cargoSupplier]).filter(
    (entry) =>
      entry.id === cargoSupplier.id ||
      (!personal && entry.id !== source?.supplierRole),
  );
  const recipients = crew.filter((entry) => entry.canTask).map(crewOption);
  const waiting = !!requestId && requestId !== orderReply?.requestId;
  const cargoOrder = supplier === cargoSupplier.id;
  const autoApprove = cargoOrder && limit !== undefined;
  const autoApproveLimit = autoApprove ? wholeNumber(limit) : undefined;

  useEffect(() => {
    if (
      requestId &&
      requestId === orderReply?.requestId &&
      orderReply.orderId
    ) {
      openOrder(orderReply.orderId);
      close();
    }
  }, [requestId, orderReply, openOrder, close]);

  return (
    <Section
      title="Новая заявка"
      buttons={
        <Button icon="arrow-left" onClick={props.close}>
          К заявкам
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Счёт заказчика">
          {sources.length === 1 ? (
            cargoOrder ? (
              source?.name
            ) : (
              (data.suppliers?.find(
                (entry) => entry.id === source?.supplierRole,
              )?.name ?? source?.name)
            )
          ) : (
            <EntrySelect
              options={sources}
              value={department}
              onChange={(id) => {
                setDepartment(id);
                setLimit(undefined);
                if (
                  id === personalAccount ||
                  sources.find((entry) => entry.id === id)?.supplierRole ===
                    supplier
                ) {
                  setSupplier(cargoSupplier.id);
                }
              }}
              placeholder="Выберите счёт заказчика"
            />
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Исполнитель">
          <EntrySelect
            options={suppliers}
            value={supplier}
            onChange={(id) => {
              setSupplier(id);
              setLimit(undefined);
            }}
            placeholder="Выберите отдел-исполнитель"
          />
          <Box color="label" mt={0.5} mb={0.5}>
            {personal
              ? 'После согласования цены на вашем счёте будет зарезервирована сумма заказа.'
              : cargoOrder
                ? 'Снабжение может выдать товар со станции или предложить закупку в торговом узле.'
                : 'Отдел изготовит или выдаст товар из своих запасов. Оплата не требуется.'}
          </Box>
        </LabeledList.Item>
        <LabeledList.Item label="Состав заявки">
          {rows.map((row, index) => (
            <div className="CommandTabletOps__orderInputs" key={row.key}>
              {personal ? (
                <CatalogSelect
                  label={`Выберите товар для позиции ${index + 1}`}
                  options={publicGoods}
                  value={row.pack}
                  onChange={(entry) =>
                    editRow(row.key, { pack: entry.id, title: entry.name })
                  }
                />
              ) : (
                <Input
                  autoFocus
                  alwaysUpdate
                  fluid
                  aria-label={`Название позиции ${index + 1}`}
                  maxLength={120}
                  value={row.title}
                  onChange={(title) => editRow(row.key, { title })}
                  placeholder="Название товара"
                />
              )}
              <Input
                alwaysUpdate
                fluid
                aria-label={`Количество позиции ${index + 1}, от 1 до 100`}
                value={row.count}
                onChange={(count) => editRow(row.key, { count })}
              />
              <span>шт.</span>
              {rows.length > 1 && (
                <button
                  type="button"
                  className="CommandTabletOps__editLine"
                  aria-label={`Убрать позицию ${index + 1}`}
                  title="Убрать позицию"
                  onClick={() =>
                    setRows((current) =>
                      current.filter((entry) => entry.key !== row.key),
                    )
                  }
                >
                  <Icon name="xmark" aria-hidden="true" />
                </button>
              )}
            </div>
          ))}
          <button
            type="button"
            className="CommandTabletOps__editLine"
            disabled={rows.length >= 20}
            onClick={() => {
              const row = {
                key: nextRow.current++,
                title: '',
                pack: '',
                count: '1',
              };
              setRows((current) => [...current, row]);
            }}
          >
            <Icon name="plus" aria-hidden="true" /> Добавить позицию
          </button>
        </LabeledList.Item>
        {cargoOrder && (
          <LabeledList.Item label="Согласование цены">
            <Button.Checkbox
              color="default"
              checked={autoApprove}
              onClick={() => setLimit(autoApprove ? undefined : '')}
            >
              Согласовывать автоматически
            </Button.Checkbox>
            {autoApprove && (
              <Box mt={0.5}>
                До{' '}
                <Input
                  autoFocus
                  alwaysUpdate
                  width={9}
                  aria-label="Лимит на всю заявку, кр."
                  value={limit}
                  onChange={setLimit}
                />{' '}
                кр. за всю заявку
                <Box color="label" mt={0.5}>
                  {!!source?.needsReview &&
                    'Лимит должен одобрить глава отдела. '}
                  Если сумма выше лимита, цену нужно согласовать вручную.
                </Box>
              </Box>
            )}
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Место выдачи">
          <Input
            alwaysUpdate
            fluid
            maxLength={120}
            value={destination}
            onChange={setDestination}
            placeholder="Где получить заказ"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Основание">
          <Input
            fluid
            maxLength={400}
            value={reason}
            onChange={setReason}
            placeholder="Для какой работы нужен товар (необязательно)"
          />
        </LabeledList.Item>
        {!pda && !personal && !source?.needsReview && recipients.length > 0 && (
          <LabeledList.Item label="Получатель">
            <EntrySelect
              options={[{ id: '', name: 'Без назначения' }, ...recipients]}
              value={recipient}
              onChange={setRecipient}
              placeholder="Без назначения"
              search
            />
          </LabeledList.Item>
        )}
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="paper-plane"
          disabled={
            items.some(
              (item) => !item.title || !item.count || (personal && !item.pack),
            ) ||
            !destination.trim() ||
            (autoApprove && !autoApproveLimit) ||
            !source ||
            !suppliers.some((entry) => entry.id === supplier) ||
            waiting
          }
          onClick={() => {
            const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
            setRequestId(id);
            act('create_order', {
              requestId: id,
              items,
              destination: destination.trim(),
              reason: reason.trim(),
              department,
              supplier,
              autoApproveLimit,
              recipient: recipient || undefined,
            });
          }}
        >
          {waiting
            ? 'Отправляем…'
            : source?.needsReview
              ? 'На согласование главе'
              : 'Отправить заявку'}
        </Button>
      </Box>
    </Section>
  );
}

export function ProposalForm(props: { order: Order; close: () => void }) {
  const { order, close } = props;
  const { act, data } = useBackend<CommandData>();
  const { hubs = [] } = data;
  const [hub, setHub] = useState('');
  const [offerRevision] = useState(order.offerRevision);
  const [remaining] = useState(order.count - order.purchased);
  const stale =
    order.offerRevision !== offerRevision ||
    order.count - order.purchased !== remaining;
  const initialRow = { key: 0, pack: '', price: '', count: String(remaining) };
  const [rows, setRows] = useState([initialRow]);
  const nextRow = useRef(1);
  const [duration, setDuration] = useState('10');
  const hasHub = hubs.some((entry) => entry.id === hub);
  const catalogReady = hasHub && data.catalogHub === hub;
  const catalog = useMemo(() => {
    if (!catalogReady || !data.catalog) return [];
    if (!order.requestedPack) return data.catalog;
    return data.catalog.filter(
      (entry) => entry.public && entry.id === order.requestedPack,
    );
  }, [catalogReady, data.catalog, order.requestedPack]);
  const selected = useMemo(() => new Set(rows.map((row) => row.pack)), [rows]);
  const items = rows.map((row) => ({
    pack: row.pack,
    count: wholeNumber(row.count, 100),
    unitPrice: wholeNumber(row.price),
  }));
  const quantity = items.reduce((sum, item) => sum + (item.count ?? 0), 0);
  const total = items.reduce(
    (sum, item) => sum + (item.count ?? 0) * (item.unitPrice ?? 0),
    0,
  );
  const complete = items.every(
    (item) =>
      item.count &&
      item.unitPrice &&
      catalog.some((entry) => entry.id === item.pack),
  );
  const minutes = wholeNumber(duration, 60);
  const valid = !stale && complete && quantity === remaining && !!minutes;

  function editRow(
    key: number,
    change: { pack?: string; count?: string; price?: string },
  ) {
    setRows((current) =>
      current.map((row) => (row.key === key ? { ...row, ...change } : row)),
    );
  }

  function addRow() {
    const split = items.findIndex((item) => (item.count ?? 0) > 1);
    if (quantity === remaining && split >= 0) {
      editRow(rows[split].key, {
        count: String(Number(rows[split].count) - 1),
      });
    }
    const row = {
      key: nextRow.current++,
      pack: '',
      price: '',
      count: String(Math.max(1, remaining - quantity)),
    };
    setRows((current) => [...current, row]);
  }

  return (
    <Section
      title={`Предложение по заявке №${order.groupId ?? order.id}`}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К заявке
        </Button>
      }
    >
      <Box bold mb={1}>
        {order.title} · {remaining} шт. к закупке
      </Box>
      {stale && (
        <Box color="bad" mb={1}>
          Заявка изменилась. Вернитесь к заявке и откройте предложение заново.
        </Box>
      )}
      <LabeledList>
        <LabeledList.Item label="Торговый узел">
          <EntrySelect
            options={hubs}
            value={hub}
            onChange={(nextHub) => {
              if (nextHub !== hub) {
                setHub(nextHub);
                setRows([initialRow]);
              }
              act('select_catalog_hub', { hub: nextHub });
            }}
            placeholder={hubs.length ? 'Выберите узел' : 'Нет доступных узлов'}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Товары из каталога">
          {catalog.length ? (
            <>
              {rows.map((row, index) => (
                <Stack key={row.key} align="flex-start" mb={0.5}>
                  <Stack.Item grow minWidth={0}>
                    <CatalogSelect
                      label={`Товар ${index + 1}`}
                      options={catalog}
                      exclude={selected}
                      value={row.pack}
                      onChange={(entry) =>
                        editRow(row.key, {
                          pack: entry.id,
                          price: String(entry.price),
                        })
                      }
                    />
                  </Stack.Item>
                  <Stack.Item>
                    <Input
                      alwaysUpdate
                      width={4}
                      aria-label={`Количество товара ${index + 1}`}
                      value={row.count}
                      onChange={(count) => editRow(row.key, { count })}
                    />{' '}
                    шт. ×{' '}
                    <Input
                      alwaysUpdate
                      width={8}
                      aria-label={`Цена за единицу товара ${index + 1}`}
                      value={row.price}
                      onChange={(price) => editRow(row.key, { price })}
                    />{' '}
                    кр.
                  </Stack.Item>
                  {rows.length > 1 && (
                    <Stack.Item>
                      <Button
                        icon="xmark"
                        aria-label={`Убрать позицию ${index + 1}`}
                        tooltip="Убрать позицию"
                        onClick={() =>
                          setRows(rows.filter((item) => item.key !== row.key))
                        }
                      />
                    </Stack.Item>
                  )}
                </Stack>
              ))}
              {!order.requestedPack && remaining > 1 && (
                <Button
                  icon="plus"
                  disabled={
                    rows.length >= Math.min(20, remaining, catalog.length)
                  }
                  onClick={addRow}
                >
                  Добавить позицию
                </Button>
              )}
              <Box color="label" mt={0.5}>
                При покупке разница с ценой узла поступит в бюджет снабжения.
              </Box>
            </>
          ) : (
            <Box color="label">
              <span role="status">
                {!hasHub
                  ? 'Выберите торговый узел'
                  : catalogReady
                    ? 'В этом узле нет доступных товаров'
                    : 'Загружаем каталог узла…'}
              </span>
            </Box>
          )}
        </LabeledList.Item>
        {catalog.length > 0 && (
          <LabeledList.Item label="Итого">
            <Box inline bold color={quantity === remaining ? undefined : 'bad'}>
              {quantity} из {remaining} шт.
            </Box>
            {complete && (
              <>
                {' · '}
                <Credits value={total} />
              </>
            )}
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Срок действия, мин.">
          <Input
            width={12}
            value={duration}
            onChange={setDuration}
            placeholder="До 60 минут"
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="paper-plane"
          disabled={!valid}
          onClick={() => {
            act('propose_order', {
              id: order.id,
              hub,
              offerRevision,
              items,
              minutes,
            });
            close();
          }}
        >
          Отправить на согласование
        </Button>
      </Box>
    </Section>
  );
}

function CatalogSelect<T extends Entry>(props: {
  options: T[];
  exclude?: Set<string>;
  value: string;
  label?: string;
  onChange: (value: T) => void;
}) {
  const { options, exclude, value, onChange } = props;
  const inputRef = useRef<HTMLInputElement>(null);
  const [searching, setSearching] = useState(false);
  const [query, setQuery] = useState('');
  const selected = options.find((entry) => entry.id === value);
  const results = useMemo(() => {
    if (!searching) return [];
    const term = query.trim().toLowerCase();
    return options.filter(
      (entry) =>
        (entry.id === value || !exclude?.has(entry.id)) &&
        entry.name.toLowerCase().includes(term),
    );
  }, [searching, options, exclude, value, query]);

  function closeSearch() {
    setSearching(false);
    setQuery('');
  }

  function choose(entry: T) {
    onChange(entry);
    closeSearch();
  }

  return (
    <div
      onBlur={(event) => {
        if (!event.currentTarget.contains(event.relatedTarget)) {
          closeSearch();
        }
      }}
      onFocus={(event) => {
        if (event.target === inputRef.current) {
          setSearching(true);
        }
      }}
    >
      <Input
        ref={inputRef}
        aria-label={props.label ?? 'Поиск по каталогу узла'}
        alwaysUpdate
        fluid
        placeholder={selected?.name ?? 'Найти товар'}
        value={searching ? query : (selected?.name ?? '')}
        onChange={setQuery}
        onEnter={() => {
          if (searching && results[0]) {
            choose(results[0]);
          }
        }}
      />
      {searching && (
        <Box
          mt={0.5}
          height={Math.min(options.length, 5) * 1.8}
          style={{ overflowY: 'auto' }}
        >
          {results.length ? (
            results.map((entry) => (
              <Button
                key={entry.id}
                fluid
                compact
                selected={entry.id === value}
                onClick={() => choose(entry)}
              >
                {entry.name}
              </Button>
            ))
          ) : (
            <Box color="label">
              <span role="status">По вашему запросу ничего не найдено</span>
            </Box>
          )}
        </Box>
      )}
    </div>
  );
}
