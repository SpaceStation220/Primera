import { useEffect, useMemo, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
  Stack,
  Tabs,
  TextArea,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  type CrewMember,
  type Entry,
  type Task,
  taskStates,
  wholeNumber,
} from './data';
import {
  Credits,
  crewOption,
  EntrySelect,
  LoadDetails,
  Status,
} from './Fields';
import { useReturnScroll } from './useReturnScroll';

const taskFilters = [
  { id: '', name: 'Все состояния' },
  { id: 'decision', name: 'Ждут проверки' },
  ...Object.entries(taskStates).map(([id, [name]]) => ({ id, name })),
];

export function Tasks(props: {
  employee: boolean;
  reference?: string;
  decisionOnly?: boolean;
}) {
  const { employee, reference, decisionOnly } = props;
  const { data } = useBackend<CommandData>();
  const { tasks = [] } = data;
  const [filter, setFilter] = useState(decisionOnly ? 'decision' : '');
  const [query, setQuery] = useState('');
  const [selected, setSelected] = useState(reference ?? '');
  const [creating, setCreating] = useState<'task' | 'reward'>();
  const [board, setBoard] = useState(false);
  const canCreate = !employee && !!data.canWrite && !data.adjunct;
  const available = useMemo(
    () => tasks.filter((task) => task.canClaim).length,
    [tasks],
  );
  function showBoard(value: boolean) {
    setBoard(value);
    setFilter('');
    setQuery('');
  }
  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return tasks
      .filter((task) => {
        if (employee && !!task.canClaim !== board) return false;
        if (
          filter === 'decision' &&
          !(task.status === 'review' && task.canClose)
        )
          return false;
        if (filter && filter !== 'decision' && task.status !== filter)
          return false;
        return (
          !term ||
          [
            task.title,
            task.author,
            task.target,
            task.rewardAccount,
            `№${task.id}`,
          ].some((value) => value?.toLowerCase().includes(term))
        );
      })
      .reverse();
  }, [tasks, filter, query, employee, board]);
  const task = tasks.find((task) => task.id === selected);
  useEffect(() => {
    // A reward taken by someone else can disappear and later return to the board.
    if (employee && selected && !task) setSelected('');
  }, [employee, selected, task]);
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : task?.id,
  );

  if (creating && canCreate) {
    return (
      <TaskForm
        rewarded={creating === 'reward'}
        openTask={setSelected}
        close={() => setCreating(undefined)}
      />
    );
  }
  if (task) {
    if (task.summary) {
      return (
        <LoadDetails
          page="tasks"
          reference={selected}
          close={() => setSelected('')}
        />
      );
    }
    return (
      <TaskDetail
        key={task.reward ? `${task.id}:${task.revision}` : task.id}
        task={task}
        close={() => {
          if (employee && board !== !!task.canClaim) showBoard(!!task.canClaim);
          setSelected('');
        }}
      />
    );
  }

  return (
    <Section
      title={employee ? undefined : 'Поручения отдела'}
      buttons={
        canCreate && (
          <>
            {!!data.rewardBudgets?.length && (
              <Button
                icon="coins"
                id="tablet-create-reward"
                onClick={(event) => {
                  savePosition(event.currentTarget);
                  setCreating('reward');
                }}
              >
                Объявить награду
              </Button>
            )}
            <Button
              className="CommandTablet__primary"
              icon="plus"
              id="tablet-create-task"
              onClick={(event) => {
                savePosition(event.currentTarget);
                setCreating('task');
              }}
            >
              Новое поручение
            </Button>
          </>
        )
      }
    >
      {employee && (
        <Tabs fluid>
          <Tabs.Tab
            icon="clipboard-list"
            selected={!board}
            onClick={() => showBoard(false)}
          >
            Мои поручения · {tasks.length - available}
          </Tabs.Tab>
          <Tabs.Tab
            icon="coins"
            selected={board}
            onClick={() => showBoard(true)}
          >
            Доступные награды · {available}
          </Tabs.Tab>
        </Tabs>
      )}
      {tasks.length > 0 && (
        <Box
          mb={0.85}
          className={board ? undefined : 'CommandTabletRecords__tools'}
        >
          <Input
            fluid
            value={query}
            onChange={setQuery}
            aria-label="Поиск поручений"
            placeholder={
              board
                ? 'Название, отдел, автор или номер'
                : 'Название, исполнитель, автор или номер'
            }
          />
          {!board && (
            <EntrySelect
              options={
                employee
                  ? taskFilters.filter(
                      (entry) => entry.id !== 'decision' && entry.id !== 'open',
                    )
                  : taskFilters
              }
              value={filter}
              onChange={setFilter}
              placeholder="Все состояния"
            />
          )}
        </Box>
      )}
      {!visible.length ? (
        <Box color="label">
          {filter || query
            ? 'Подходящих поручений нет.'
            : board
              ? 'Свободных поручений с наградой пока нет.'
              : employee
                ? 'У вас пока нет поручений.'
                : 'Поручений за смену пока нет.'}
          {!!(filter || query) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setQuery('');
              }}
            >
              Сбросить фильтры
            </Button>
          )}
        </Box>
      ) : (
        <div>
          {visible.map((row) => (
            <button
              type="button"
              key={row.id}
              className="CommandTabletRecords__task"
              id={`tablet-task-${row.id}`}
              onClick={(event) => {
                savePosition(event.currentTarget);
                setSelected(row.id);
              }}
            >
              <span>
                <strong>{row.title}</strong>
                {!!row.reward && (
                  <span className="CommandTabletRecords__meta">
                    {row.rewardAccount}
                  </span>
                )}
                <span className="CommandTabletRecords__meta">
                  №{row.id} ·{' '}
                  {employee || !row.target ? `От ${row.author}` : row.target}
                  {employee &&
                    (row.assignees?.length ?? 0) > 1 &&
                    ` · ${row.target}`}
                </span>
              </span>
              <span>
                {!!row.reward && (
                  <Box
                    as="span"
                    color="average"
                    bold
                    style={{ display: 'block' }}
                  >
                    <Icon name="coins" /> <Credits value={row.reward} />
                  </Box>
                )}
                <Status value={row.status} states={taskStates} />
                {(row.priority === 'urgent' || row.deadline) && (
                  <span className="CommandTabletRecords__meta">
                    {[row.priority === 'urgent' && 'Срочное', row.deadline]
                      .filter(Boolean)
                      .join(' · ')}
                  </span>
                )}
              </span>
              <Icon color="label" name="chevron-right" aria-hidden="true" />
            </button>
          ))}
        </div>
      )}
    </Section>
  );
}

function AssigneePicker(props: {
  crew: CrewMember[];
  selected: Entry[];
  onChange: (selected: Entry[]) => void;
}) {
  const { crew, selected, onChange } = props;
  const [query, setQuery] = useState('');
  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return crew.filter((entry) =>
      crewOption(entry).name.toLowerCase().includes(term),
    );
  }, [crew, query]);

  const remove = (id: string) =>
    onChange(selected.filter((entry) => entry.id !== id));

  return (
    <Stack vertical>
      {selected.length > 0 && (
        <Stack.Item>
          <Stack wrap="wrap">
            {selected.map((entry) => (
              <Stack.Item key={entry.id}>
                <Button
                  compact
                  icon="xmark"
                  tooltip={`Убрать ${entry.name} из исполнителей`}
                  onClick={() => remove(entry.id)}
                >
                  {entry.name}
                </Button>
              </Stack.Item>
            ))}
          </Stack>
        </Stack.Item>
      )}
      <Stack.Item>
        <Input
          fluid
          value={query}
          onChange={setQuery}
          placeholder="Поиск по имени или должности"
        />
      </Stack.Item>
      <Stack.Item>
        <Box maxHeight={8} style={{ overflowY: 'auto' }}>
          {visible.map((entry) => {
            const checked = selected.some((member) => member.id === entry.id);
            return (
              <Button.Checkbox
                key={entry.id}
                fluid
                checked={checked}
                onClick={() =>
                  checked ? remove(entry.id) : onChange([...selected, entry])
                }
              >
                {crewOption(entry).name}
              </Button.Checkbox>
            );
          })}
          {!visible.length && (
            <Box color="label">
              {crew.length
                ? 'Сотрудники не найдены.'
                : 'Нет доступных сотрудников.'}
            </Box>
          )}
        </Box>
      </Stack.Item>
    </Stack>
  );
}

function TaskForm(props: {
  rewarded: boolean;
  openTask: (id: string) => void;
  close: () => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const { rewarded, openTask, close } = props;
  const { rewardBudgets = [], taskReply } = data;
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>([]);
  const [role, setRole] = useState('');
  const [assignRole, setAssignRole] = useState(false);
  const [priority, setPriority] = useState('');
  const [deadline, setDeadline] = useState('');
  const [account, setAccount] = useState(
    rewardBudgets.find((entry) => entry.id === data.role)?.id ??
      (rewardBudgets.length === 1 ? rewardBudgets[0].id : ''),
  );
  const [amount, setAmount] = useState('');
  const [requestId, setRequestId] = useState('');
  const waiting = !!requestId && requestId !== taskReply?.requestId;
  const source = rewardBudgets.find((entry) => entry.id === account);
  const reward = wholeNumber(amount);
  const funded = !!source && !!reward && reward <= source.available;
  useEffect(() => {
    if (requestId && requestId === taskReply?.requestId && taskReply.taskId) {
      openTask(taskReply.taskId);
      close();
    }
  }, [requestId, taskReply, openTask, close]);
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const roles = (data.roles ?? []).filter(
    (entry) => entry.id !== 'adjunct' && entry.id !== 'captain',
  );
  const validAssignees =
    assignees.length > 0 &&
    assignees.every((entry) =>
      crew.some((candidate) => candidate.id === entry.id),
    );
  const validRole = data.canAdmin && roles.some((entry) => entry.id === role);
  const minutes = wholeNumber(deadline);

  return (
    <Section
      title={rewarded ? 'Объявить награду' : 'Новое поручение'}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Название">
          <Input
            autoFocus
            fluid
            maxLength={120}
            value={title}
            onChange={setTitle}
            placeholder="Какой результат нужен"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Описание">
          <TextArea
            fluid
            height="5rem"
            maxLength={1000}
            value={description}
            onChange={setDescription}
            placeholder="Подробности, если нужны"
          />
        </LabeledList.Item>
        <LabeledList.Item label={rewarded ? 'Бюджет' : 'Кому'}>
          {!rewarded && !!data.canAdmin && roles.length > 0 && (
            <Box mb={0.75}>
              <Button
                selected={!assignRole}
                onClick={() => setAssignRole(false)}
              >
                Сотрудникам
              </Button>
              <Button selected={assignRole} onClick={() => setAssignRole(true)}>
                По должности
              </Button>
            </Box>
          )}
          {rewarded ? (
            <EntrySelect
              options={rewardBudgets}
              value={account}
              onChange={setAccount}
              placeholder="Выберите бюджет"
            />
          ) : assignRole ? (
            <EntrySelect
              options={roles}
              value={role}
              placeholder="Выберите должность главы"
              onChange={setRole}
            />
          ) : (
            <AssigneePicker
              crew={crew}
              selected={assignees}
              onChange={setAssignees}
            />
          )}
        </LabeledList.Item>
        {rewarded && (
          <LabeledList.Item label="Награда, кр.">
            <Input
              width={14}
              value={amount}
              onChange={setAmount}
              aria-label="Сумма награды, кр."
              placeholder="Целое число"
            />
            {source && (
              <Box inline color="label" ml={1}>
                Свободно <Credits value={source.available} />
              </Box>
            )}
            {!!amount && !reward && (
              <Box color="bad" mt={0.5}>
                Введите целую сумму от 1 до 10 000 000 кр.
              </Box>
            )}
            {source && reward && !funded && (
              <Box color="bad" mt={0.5}>
                Недостаточно свободных средств.
              </Box>
            )}
            <Box color="label" mt={0.5}>
              Поручение получит первый, кто возьмёт его на ПДА. Сумма
              резервируется в бюджете при публикации. Исполнитель получит деньги
              после приёмки отчёта. Отмена поручения снимает резерв.
            </Box>
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Приоритет">
          <EntrySelect
            options={[
              { id: 'normal', name: 'Обычный' },
              { id: 'urgent', name: 'Срочный' },
            ]}
            value={priority || 'normal'}
            onChange={setPriority}
            placeholder="Обычный"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Срок, мин.">
          <Input
            width={16}
            value={deadline}
            onChange={setDeadline}
            placeholder="Без срока"
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="check"
          disabled={
            waiting ||
            !title.trim() ||
            (rewarded ? !funded : assignRole ? !validRole : !validAssignees) ||
            (!!deadline && !minutes)
          }
          onClick={() => {
            const fields = {
              title: title.trim(),
              description: description.trim(),
              priority: priority || undefined,
              deadline: minutes ? `${minutes} мин.` : undefined,
            };
            if (rewarded) {
              const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
              setRequestId(id);
              act('create_task', { ...fields, account, reward, requestId: id });
              return;
            }
            act('create_task', {
              ...fields,
              targets: assignRole
                ? undefined
                : assignees.map((entry) => entry.id),
              role: assignRole ? role : undefined,
            });
            close();
          }}
        >
          {!rewarded ? (
            'Назначить поручение'
          ) : waiting ? (
            'Публикуем…'
          ) : reward ? (
            <>
              Опубликовать за <Credits value={reward} />
            </>
          ) : (
            'Опубликовать награду'
          )}
        </Button>
      </Box>
    </Section>
  );
}

function TaskDetail(props: { task: Task; close: () => void }) {
  const { task, close } = props;
  const { act, data } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>();
  const active = task.status !== 'closed' && task.status !== 'canceled';
  const report =
    active &&
    !!task.canReport &&
    !data.adjunct &&
    (!task.reward || task.status === 'working');
  const manage = active && !!task.canClose && !data.adjunct;
  const release = active && !!task.reward && !!task.canRelease && !data.adjunct;
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const currentAssignees = task.assignees ?? [];
  const ownReport = currentAssignees.some(
    (entry) => entry.id === data.memberId,
  );
  const changedAssignees =
    assignees?.length !== currentAssignees.length ||
    assignees.some(
      (entry) => !currentAssignees.some((current) => current.id === entry.id),
    );
  const update = (status: string) => {
    act('update_task', {
      id: task.id,
      ...(task.reward ? { revision: task.revision } : {}),
      status,
      comment: comment.trim(),
    });
    if (!task.reward) setComment('');
  };

  return (
    <Section
      title={task.title}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Состояние">
          <Status value={task.status} states={taskStates} />
        </LabeledList.Item>
        {!!task.reward && (
          <>
            <LabeledList.Item label="Награда">
              <Box inline color="average" bold>
                <Icon name="coins" /> <Credits value={task.reward} />
              </Box>
              {' · '}
              {active
                ? 'В резерве'
                : task.status === 'closed'
                  ? 'Выплачено'
                  : 'Резерв снят'}
            </LabeledList.Item>
            <LabeledList.Item label="Бюджет">
              {task.rewardAccount}
            </LabeledList.Item>
          </>
        )}
        <LabeledList.Item label="Автор">{task.author}</LabeledList.Item>
        <LabeledList.Item label={task.reward ? 'Исполнитель' : 'Исполнители'}>
          <Box style={{ overflowWrap: 'anywhere' }}>
            {task.target || 'Нет исполнителя'}
          </Box>
        </LabeledList.Item>
        {task.priority && (
          <LabeledList.Item label="Приоритет">
            {task.priority === 'urgent'
              ? 'Срочный'
              : task.priority === 'normal'
                ? 'Обычный'
                : task.priority}
          </LabeledList.Item>
        )}
        {task.deadline && (
          <LabeledList.Item label="Срок">{task.deadline}</LabeledList.Item>
        )}
      </LabeledList>
      {(!!task.description || !!task.comment) && (
        <dl className="CommandTabletRecords__notes">
          {!!task.description && (
            <>
              <dt>Описание</dt>
              <dd>{task.description}</dd>
            </>
          )}
          {!!task.comment && (
            <>
              <dt>
                {task.reward && task.status === 'review'
                  ? 'Отчёт исполнителя'
                  : 'Последний комментарий'}
              </dt>
              <dd>{task.comment}</dd>
            </>
          )}
        </dl>
      )}
      {!!task.reward &&
        !!task.canClaim &&
        task.status === 'open' &&
        !data.adjunct && (
          <Box mt={1}>
            <Button
              className="CommandTablet__primary"
              icon="play"
              onClick={() => update('claim')}
            >
              Взять за награду
            </Button>
            <Box color="label" mt={0.75}>
              Награда поступит на ваш счёт, когда глава отдела примет отчёт.
            </Box>
          </Box>
        )}
      {(report || manage || release) && (
        <Box mt={2}>
          <TextArea
            fluid
            height="4rem"
            maxLength={600}
            value={comment}
            onChange={setComment}
            aria-label="Комментарий к поручению"
            placeholder={
              !task.reward
                ? 'Результат, препятствие или причина изменения'
                : manage
                  ? 'Укажите причину возврата или отмены'
                  : report
                    ? 'Опишите выполненную работу для проверки'
                    : 'Причина отказа (необязательно)'
            }
          />
          <Box mt={1}>
            {report && (task.status === 'new' || task.status === 'blocked') && (
              <Button
                className="CommandTablet__primary"
                icon="play"
                onClick={() => update('working')}
              >
                Взять в работу
              </Button>
            )}
            {report && task.status === 'working' && (
              <>
                <Button
                  className="CommandTablet__primary"
                  icon="check"
                  disabled={!!task.reward && !comment.trim()}
                  onClick={() => update('review')}
                >
                  Сдать на проверку
                </Button>
                {!task.reward && (
                  <Button
                    icon="triangle-exclamation"
                    disabled={!comment.trim()}
                    onClick={() => update('blocked')}
                  >
                    Сообщить о препятствии
                  </Button>
                )}
              </>
            )}
            {manage && task.status === 'review' && (
              <>
                {task.reward && ownReport ? (
                  <Box color="label" mb={0.5}>
                    Ваш отчёт должен принять другой руководитель отдела.
                  </Box>
                ) : task.reward ? (
                  <Button.Confirm
                    className="CommandTablet__primary"
                    icon="coins"
                    confirmContent={
                      <>
                        Выплатить <Credits value={task.reward} />?
                      </>
                    }
                    onClick={() => update('closed')}
                  >
                    Принять и выплатить <Credits value={task.reward} />
                  </Button.Confirm>
                ) : (
                  <Button
                    className="CommandTablet__primary"
                    icon="check"
                    onClick={() => update('closed')}
                  >
                    Принять результат
                  </Button>
                )}
                <Button
                  icon="rotate-left"
                  disabled={!comment.trim()}
                  onClick={() => update('working')}
                >
                  Вернуть на доработку
                </Button>
              </>
            )}
            {release && (
              <Button.Confirm
                icon="rotate-left"
                disabled={manage && !comment.trim()}
                confirmContent={
                  manage ? 'Подтвердить возврат' : 'Подтвердить отказ'
                }
                onClick={() => update('release')}
              >
                {manage ? 'Вернуть на доску' : 'Отказаться'}
              </Button.Confirm>
            )}
            {manage && (
              <Button.Confirm
                color="bad"
                icon="xmark"
                disabled={!comment.trim()}
                confirmContent="Подтвердить отмену"
                onClick={() => update('canceled')}
              >
                Отменить поручение
              </Button.Confirm>
            )}
          </Box>
          {manage && !task.reward && crew.length > 0 && (
            <Box mt={1}>
              {assignees ? (
                <>
                  <AssigneePicker
                    crew={crew}
                    selected={assignees}
                    onChange={setAssignees}
                  />
                  <Box mt={1}>
                    <Button
                      className="CommandTablet__primary"
                      icon="check"
                      disabled={
                        !changedAssignees ||
                        !assignees.length ||
                        assignees.some(
                          (entry) =>
                            !crew.some(
                              (candidate) => candidate.id === entry.id,
                            ),
                        )
                      }
                      onClick={() => {
                        act('update_task', {
                          id: task.id,
                          targets: assignees.map((entry) => entry.id),
                          comment: comment.trim(),
                        });
                        setAssignees(undefined);
                        setComment('');
                      }}
                    >
                      Сохранить исполнителей
                    </Button>
                    <Button onClick={() => setAssignees(undefined)}>
                      Свернуть
                    </Button>
                  </Box>
                </>
              ) : (
                <Button
                  icon="user-pen"
                  onClick={() => setAssignees(currentAssignees)}
                >
                  Изменить исполнителей
                </Button>
              )}
            </Box>
          )}
        </Box>
      )}
      {!!task.history?.length && (
        <Box mt={2}>
          <Box bold mb={1}>
            Ход поручения
          </Box>
          <Stack vertical>
            {task.history.map((entry, index) => (
              <Stack.Item
                key={entry.id ?? index}
                className="candystripe"
                p={0.75}
              >
                <Box color="label">
                  {entry.time} · {entry.actor}
                </Box>
                <Status value={entry.type} states={taskStates} />
                {!!entry.reason && (
                  <Box style={{ overflowWrap: 'anywhere' }}>{entry.reason}</Box>
                )}
              </Stack.Item>
            ))}
          </Stack>
        </Box>
      )}
    </Section>
  );
}
