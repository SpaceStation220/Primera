import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Box, Button, Floating, Input, Stack } from 'tgui-core/components';
import type { ReplicantIdentity, ServerData } from '../types';

type Props = {
  identity: ReplicantIdentity;
  rules: NonNullable<ServerData['replicant_identity']>;
  slot: number;
  openDossier?: () => void;
};

export function ReplicantProfile({
  identity,
  rules,
  slot,
  openDossier,
}: Props) {
  const { act } = useBackend();
  const [name, setName] = useState(identity.true_name);
  const [digits, setDigits] = useState(identity.iris_digits);
  const [query, setQuery] = useState('');
  const matches = rules.colors.filter((color) =>
    color.includes(query.trim().toLowerCase()),
  );
  const fullName = name.trim();
  const parts = fullName.split(/[ -]/);
  const first = initial(parts[0]);
  const last = parts.length > 1 ? initial(parts[parts.length - 1]) : '';
  const previewDigits = /^[0-9]{0,3}$/.test(digits) ? digits : '';
  const code = (first || '·') + (last || '·') + previewDigits.padEnd(3, '·');
  const changed =
    fullName !== identity.true_name || digits !== identity.iris_digits;
  const error = validationError();
  const canSave = !error && changed;

  function initial(part: string) {
    const letter = part.charAt(0).toUpperCase();
    return /^[A-Z]$/.test(letter) ? letter : rules.initials[letter];
  }

  function validationError() {
    if (fullName.length > rules.max_length) {
      return `В имени допускается до ${rules.max_length} символов.`;
    }
    if (parts.length < 2) {
      return 'Укажите имя из двух или более частей, например Миднайт Блэк.';
    }
    if (!/^[A-Za-zА-Яа-яЁё]+(?:[ '-][A-Za-zА-Яа-яЁё]+)*$/.test(fullName)) {
      return 'Используйте буквы, одиночные пробелы, дефисы и апострофы.';
    }
    if (!first || !last) {
      return 'Инициалы не могут быть мягким или твёрдым знаком.';
    }
    if (!parts.some((part) => rules.colors.includes(part.toLowerCase()))) {
      return 'Добавьте в имя название цвета из палитры.';
    }
    if (previewDigits.length !== 3) {
      return 'Введите ровно три цифры от 000 до 999.';
    }
  }

  function chooseColor(color: string) {
    const lastPart = parts[parts.length - 1];
    const prefix =
      parts.length > 1 && rules.colors.includes(lastPart.toLowerCase())
        ? fullName.slice(0, -lastPart.length)
        : fullName && `${fullName} `;
    setName(prefix + color[0].toUpperCase() + color.slice(1));
  }

  function save() {
    if (canSave) {
      act('set_preference', {
        preference: 'replicant_identity',
        slot,
        value: { true_name: fullName, iris_digits: digits },
      });
    }
  }

  return (
    <Box mb={1.5}>
      <Stack align="center">
        <Stack.Item grow bold>
          Личные данные репликанта
        </Stack.Item>
        {openDossier && (
          <Stack.Item>
            <Button icon="folder-closed" onClick={openDossier}>
              Личное досье
            </Button>
          </Stack.Item>
        )}
        <Stack.Item>
          <Floating
            placement="bottom-end"
            content={
              <Box
                width={30}
                p={1}
                backgroundColor="var(--color-base)"
                style={{ border: '1px solid var(--color-border-secondary)' }}
              >
                <Box bold mb={0.5}>
                  Добавьте в имя название цвета
                </Box>
                <Input
                  fluid
                  placeholder="Найти цвет или оттенок"
                  value={query}
                  onChange={setQuery}
                />
                <Box mt={0.75} height={15} overflowY="auto">
                  {matches.length === 0 && 'Цвет не найден'}
                  {matches.map((color) => (
                    <Button
                      key={color}
                      mb={0.5}
                      onClick={() => chooseColor(color)}
                    >
                      {color}
                    </Button>
                  ))}
                </Box>
              </Box>
            }
          >
            <Button icon="palette">Цвета</Button>
          </Floating>
        </Stack.Item>
      </Stack>
      <Box color="label" mb={0.75}>
        В документах будет имя под портретом. Маркировка начинается с инициалов
        настоящего имени.
      </Box>
      <Stack align="end">
        <Stack.Item grow>
          <Box mb={0.3}>Настоящее имя *</Box>
          <Input
            fluid
            value={name}
            placeholder="Миднайт Блэк"
            onChange={setName}
            onEnter={save}
          />
        </Stack.Item>
        <Stack.Item basis="7em">
          <Box mb={0.3}>Три цифры *</Box>
          <Input
            fluid
            monospace
            value={digits}
            placeholder="209"
            onChange={setDigits}
            onEnter={save}
          />
        </Stack.Item>
        <Stack.Item>
          <Button icon="check" disabled={!canSave} onClick={save}>
            Сохранить
          </Button>
        </Stack.Item>
      </Stack>
      <Stack mt={0.5} align="baseline">
        <Stack.Item bold nowrap>
          Маркировка {code}
        </Stack.Item>
        <Stack.Item grow color={error ? 'bad' : 'label'}>
          {error ||
            (changed
              ? 'Изменения пока не сохранены.'
              : 'Код на родной радужке виден после 3 секунд осмотра медицинским фонариком-ручкой.')}
        </Stack.Item>
      </Stack>
    </Box>
  );
}
