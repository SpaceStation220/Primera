import { isEqual } from 'es-toolkit';
import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import {
  Box,
  Button,
  Input,
  Modal,
  Section,
  Stack,
  TextArea,
} from 'tgui-core/components';
import type { ReplicantDossierData, ServerData } from '../types';

type Props = {
  dossier: ReplicantDossierData;
  rules: NonNullable<ServerData['replicant_dossier']>;
  slot: number;
  close: () => void;
};

const emptyDossier: ReplicantDossierData = {
  creation_date: '',
  actual_age: '',
  biological_age: '',
  service_life: '',
  purpose: '',
  notes: '',
  memories: ['', '', ''],
};

const shortFields = [
  ['creation_date', 'Дата создания'],
  ['service_life', 'Срок эксплуатации'],
  ['actual_age', 'Фактический возраст'],
  ['biological_age', 'Биологический возраст'],
] as const;

export function ReplicantDossier({ dossier, rules, slot, close }: Props) {
  const { act } = useBackend();
  const [draft, setDraft] = useState(dossier);
  const changed = !isEqual(draft, dossier);
  const tooLong =
    shortFields.some(
      ([key]) => Array.from(draft[key]).length > rules.short_limit,
    ) ||
    Array.from(draft.purpose).length > rules.purpose_limit ||
    Array.from(draft.notes).length > rules.notes_limit ||
    draft.memories.some((text) => Array.from(text).length > rules.memory_limit);

  function save() {
    if (!changed || tooLong) return;
    act('set_preference', {
      preference: 'replicant_dossier',
      slot,
      value: draft,
    });
    close();
  }

  return (
    <Modal width="min(64em, 94vw)" onEscape={changed ? undefined : close}>
      <div role="dialog" aria-modal="true" aria-label="Личное досье репликанта">
        <Box bold fontSize="1.25em" mb={0.5}>
          Личное досье репликанта
        </Box>
        <Box color="label" mb={1}>
          Все поля необязательны. В смене вы сможете перечитать записи в панели
          воспоминаний. Экипаж их не увидит.
        </Box>
        <Stack maxHeight="68vh" overflowY="auto">
          <Stack.Item grow basis={0}>
            <Section fill title="Происхождение">
              <Box
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(2, minmax(0, 1fr))',
                  gap: 'var(--space-m)',
                }}
              >
                {shortFields.map(([key, label]) => (
                  <Field
                    key={key}
                    label={label}
                    limit={rules.short_limit}
                    value={draft[key]}
                    onChange={(value) => setDraft({ ...draft, [key]: value })}
                  />
                ))}
              </Box>
              <Field
                label="Первоначальное назначение"
                limit={rules.purpose_limit}
                height="4em"
                value={draft.purpose}
                onChange={(purpose) => setDraft({ ...draft, purpose })}
              />
              <Field
                label="Личные заметки"
                limit={rules.notes_limit}
                height="10em"
                value={draft.notes}
                onChange={(notes) => setDraft({ ...draft, notes })}
              />
            </Section>
          </Stack.Item>
          <Stack.Item grow basis={0}>
            <Section fill title="Имплантированные воспоминания">
              <Box color="label">
                Во время смены вам могут вспомниться эти события. Оставьте поля
                пустыми, если не хотите таких воспоминаний.
              </Box>
              {draft.memories.map((text, index) => (
                <Field
                  key={index}
                  label={`Воспоминание ${index + 1}`}
                  limit={rules.memory_limit}
                  height="5.6em"
                  value={text}
                  onChange={(value) => {
                    const memories: ReplicantDossierData['memories'] = [
                      ...draft.memories,
                    ];
                    memories[index] = value;
                    setDraft({ ...draft, memories });
                  }}
                />
              ))}
            </Section>
          </Stack.Item>
        </Stack>
        <Stack align="center" mt={1}>
          <Stack.Item>
            <Button.Confirm
              icon="eraser"
              color="transparent"
              confirmContent="Очистить все поля?"
              disabled={isEqual(draft, emptyDossier)}
              onClick={() => setDraft(emptyDossier)}
            >
              Очистить
            </Button.Confirm>
          </Stack.Item>
          <Stack.Item grow color={tooLong ? 'bad' : 'label'}>
            {tooLong
              ? 'Сократите текст в выделенных полях.'
              : 'Shift+Enter добавляет новую строку.'}
          </Stack.Item>
          <Stack.Item>
            <Button color="transparent" onClick={close}>
              {changed ? 'Отмена' : 'Закрыть'}
            </Button>
            <Button icon="check" onClick={save} disabled={!changed || tooLong}>
              Сохранить досье
            </Button>
          </Stack.Item>
        </Stack>
      </div>
    </Modal>
  );
}

type FieldProps = {
  label: string;
  limit: number;
  height?: string;
  value: string;
  onChange: (value: string) => void;
};

function Field({ label, limit, height, value, onChange }: FieldProps) {
  const length = Array.from(value).length;
  const over = length > limit;
  const props = { fluid: true, 'aria-label': label, value, onChange };
  return (
    <Box mt={height ? 1 : 0}>
      <Stack align="center" mb={0.3}>
        <Stack.Item grow color={over ? 'bad' : undefined}>
          {label}
        </Stack.Item>
        {(height || over) && (
          <Stack.Item color={over ? 'bad' : 'label'} fontSize="0.9em">
            {length}/{limit}
          </Stack.Item>
        )}
      </Stack>
      {height ? (
        <TextArea {...props} dontUseTabForIndent height={height} />
      ) : (
        <Input {...props} />
      )}
    </Box>
  );
}
