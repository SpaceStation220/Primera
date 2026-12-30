import { Button, Dropdown, Section, Stack } from 'tgui-core/components';

import { useBackend, useSharedState } from '../backend';
import { getTemplateOptions } from '../bandastation/ru_jobs';
import { Window } from '../layouts';

const usePainterSelection = (key, presets) => {
  const values = Object.values(presets);
  const [selection, onSelected] = useSharedState(key, values[0]);
  const options = getTemplateOptions(values);
  const current = options.find((option) => option.value === selection);
  return {
    options,
    selected: current?.value,
    displayText: current?.displayText,
    onSelected,
  };
};

export const PaintingMachine = (props) => {
  const { act, data } = useBackend();

  const { pdaTypes, cardTrims, hasPDA, pdaName, hasID, idName } = data;

  const pda = usePainterSelection('pdaSelection', pdaTypes);
  const trim = usePainterSelection('trimSelection', cardTrims);

  return (
    <Window title="Покрасчик КПК и ID-карт" width={500} height={620}>
      <Window.Content scrollable>
        <Section
          title="КПК"
          buttons={
            <>
              <Button.Confirm
                disabled={!hasPDA || !pda.selected}
                confirmContent="Подтвердить?"
                onClick={() =>
                  act('trim_pda', {
                    selection: pda.selected,
                  })
                }
              >
                Покрасить
              </Button.Confirm>
              <Button.Confirm
                disabled={!hasPDA}
                confirmContent="Подтвердить?"
                onClick={() => {
                  act('reset_pda');
                }}
              >
                Сбросить владельца
              </Button.Confirm>
            </>
          }
        >
          <Stack vertical>
            <Stack.Item height="100%">
              <EjectButton
                name={pdaName || '-----'}
                onClickEject={() => act('eject_pda')}
              />
            </Stack.Item>
            <Stack.Item height="100%">
              <PainterDropdown {...pda} />
            </Stack.Item>
          </Stack>
        </Section>
        <Section
          title="ID-карта"
          buttons={
            <>
              <Button.Confirm
                disabled={!hasID}
                confirmContent="Подтвердить?"
                onClick={() => act('reset_card')}
              >
                Сбросить счёт
              </Button.Confirm>
              <Button.Confirm
                disabled={!hasID || !trim.selected}
                confirmContent="Подтвердить?"
                onClick={() =>
                  act('trim_card', {
                    selection: trim.selected,
                  })
                }
              >
                Нанести оформление
              </Button.Confirm>
              <Button
                icon="question-circle"
                tooltip={
                  'Внимание: нанесение оформления удалит ВСЕ доступы с карты.'
                }
                tooltipPosition="left"
              />
            </>
          }
        >
          <Stack vertical>
            <Stack.Item height="100%">
              <EjectButton
                name={idName || '-----'}
                onClickEject={() => act('eject_card')}
              />
            </Stack.Item>
            <Stack.Item height="100%">
              <PainterDropdown {...trim} />
            </Stack.Item>
          </Stack>
        </Section>
      </Window.Content>
    </Window>
  );
};

export const EjectButton = (props) => {
  const { name, onClickEject } = props;

  return (
    <Button
      fluid
      ellipsis
      icon="eject"
      content={name}
      onClick={() => onClickEject()}
    />
  );
};

export const PainterDropdown = (props) => {
  const { options } = props;

  return (
    <Dropdown
      {...props}
      width="100%"
      disabled={!options.length}
      placeholder={
        options.length ? 'Выбрать оформление...' : 'Нет доступных оформлений'
      }
    />
  );
};
