import { Button, Dropdown, Section, Stack } from 'tgui-core/components';

import { useBackend, useSharedState } from '../backend';
import { JOBS_RU } from '../bandastation/ru_jobs';
import { Window } from '../layouts';

const PDA_LABELS = {
  'assistant PDA': JOBS_RU.Assistant,
  'atmospherics PDA': JOBS_RU['Atmospheric Technician'],
  'bartender PDA': JOBS_RU.Bartender,
  'bit runner PDA': JOBS_RU.Bitrunner,
  'blueshield PDA': JOBS_RU.Blueshield,
  'botanist PDA': JOBS_RU.Botanist,
  'captain PDA': JOBS_RU.Captain,
  'cargo technician PDA': JOBS_RU['Cargo Technician'],
  'chaplain PDA': JOBS_RU.Chaplain,
  'chemist PDA': JOBS_RU.Chemist,
  'chief engineer PDA': JOBS_RU['Chief Engineer'],
  'chief medical officer PDA': JOBS_RU['Chief Medical Officer'],
  'clown PDA': JOBS_RU.Clown,
  'cook PDA': JOBS_RU.Cook,
  'coroner PDA': JOBS_RU.Coroner,
  'curator PDA': JOBS_RU.Curator,
  'detective PDA': JOBS_RU.Detective,
  'engineering PDA': JOBS_RU['Station Engineer'],
  'explorer PDA': JOBS_RU.Explorer,
  'head of personnel PDA': JOBS_RU['Head of Personnel'],
  'head of security PDA': JOBS_RU['Head of Security'],
  'janitor PDA': JOBS_RU.Janitor,
  'lawyer PDA': JOBS_RU.Lawyer,
  'magistrate PDA': JOBS_RU.Magistrate,
  'medical PDA': JOBS_RU['Medical Doctor'],
  'mime PDA': JOBS_RU.Mime,
  'nanotrasen representative PDA': JOBS_RU['Nanotrasen Representative'],
  'paramedic PDA': JOBS_RU.Paramedic,
  'psychologist PDA': JOBS_RU.Psychologist,
  'quartermaster PDA': JOBS_RU.Quartermaster,
  'research director PDA': JOBS_RU['Research Director'],
  'roboticist PDA': JOBS_RU.Roboticist,
  'scientist PDA': JOBS_RU.Scientist,
  'security PDA': JOBS_RU['Security Officer'],
  'shaft miner PDA': JOBS_RU['Shaft Miner'],
  'warden PDA': JOBS_RU.Warden,
};

const getPainterLabel = (name) => PDA_LABELS[name] || JOBS_RU[name] || name;

export const PaintingMachine = (props) => {
  const { act, data } = useBackend();

  const { pdaTypes, cardTrims, hasPDA, pdaName, hasID, idName } = data;

  const [selectedPDA] = useSharedState(
    'pdaSelection',
    pdaTypes[Object.keys(pdaTypes)[0]],
  );

  const [selectedTrim] = useSharedState(
    'trimSelection',
    cardTrims[Object.keys(cardTrims)[0]],
  );

  return (
    <Window title="Покрасчик КПК и ID-карт" width={500} height={620}>
      <Window.Content scrollable>
        <Section
          title="КПК"
          buttons={
            <>
              <Button.Confirm
                disabled={!hasPDA}
                content="Покрасить"
                confirmContent="Подтвердить?"
                onClick={() =>
                  act('trim_pda', {
                    selection: selectedPDA,
                  })
                }
              />
              <Button.Confirm
                disabled={!hasPDA}
                content="Сбросить владельца"
                confirmContent="Подтвердить?"
                onClick={() => {
                  act('reset_pda');
                }}
              />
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
              <PainterDropdown stateKey="pdaSelection" options={pdaTypes} />
            </Stack.Item>
          </Stack>
        </Section>
        <Section
          title="ID-карта"
          buttons={
            <>
              <Button.Confirm
                disabled={!hasID}
                content="Сбросить счёт"
                confirmContent="Подтвердить?"
                onClick={() => act('reset_card')}
              />
              <Button.Confirm
                disabled={!hasID}
                content="Нанести оформление"
                confirmContent="Подтвердить?"
                onClick={(sel) =>
                  act('trim_card', {
                    selection: selectedTrim,
                  })
                }
              />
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
              <PainterDropdown stateKey="trimSelection" options={cardTrims} />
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
  const { stateKey, options } = props;

  const [selectedOption, setSelectedOption] = useSharedState(
    stateKey,
    options[Object.keys(options)[0]],
  );

  return (
    <Dropdown
      width="100%"
      selected={selectedOption}
      displayText={getPainterLabel(selectedOption)}
      disabled={!Object.keys(options).length}
      placeholder="Нет доступных оформлений"
      options={Object.values(options)
        .map((value) => ({
          value,
          displayText: getPainterLabel(value),
        }))
        .sort((a, b) => a.displayText.localeCompare(b.displayText, 'ru'))}
      onSelected={(sel) => setSelectedOption(sel)}
    />
  );
};
