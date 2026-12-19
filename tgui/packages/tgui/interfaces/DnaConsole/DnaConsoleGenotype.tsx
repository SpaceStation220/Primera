import { useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  Dropdown,
  Icon,
  LabeledList,
  Modal,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { AppearanceSequences } from './GeneticMakeupInfo';

type GenotypeData = {
  isBrain: BooleanLike;
  isScannerConnected: BooleanLike;
  scannerOpen: BooleanLike;
  subjectRef: string | null;
  originalAppearance: {
    name: string;
    species: string;
    UI: string;
    UF: string;
    subject_ref: string;
  } | null;
  makeupCapacity: number;
  makeupStorage: Record<
    string,
    { label: string; UI: string; UF: string; UE?: string; name: string } | null
  >;
  transformation: {
    current: string;
    duration: number;
    species: { id: string; name: string }[];
  } | null;
  activeTransformation: {
    cycle_id: number;
    name: string;
    duration: number;
    remaining: number;
    subject_ref: string;
  } | null;
};

function OriginalAppearance() {
  const { act, data } = useBackend<GenotypeData>();
  const { originalAppearance, makeupCapacity, makeupStorage } = data;
  if (!originalAppearance) {
    return <Box color="average">Исходный генотип не обнаружен.</Box>;
  }
  const { name, species, subject_ref, UI, UF } = originalAppearance;
  return (
    <>
      <LabeledList>
        <LabeledList.Item label="Владелец">{name}</LabeledList.Item>
        <LabeledList.Item label="Исходная раса">{species}</LabeledList.Item>
        <LabeledList.Item label="Сохранить в">
          {Array.from({ length: makeupCapacity }, (_, i) => {
            const index = String(i + 1);
            const stored = makeupStorage[index];
            const save = () =>
              act('save_original_appearance', { subject_ref, index });
            if (
              stored &&
              !stored.UE &&
              stored.name === name &&
              stored.UI === UI &&
              stored.UF === UF
            ) {
              return (
                <Button
                  key={index}
                  icon="check"
                  selected
                  tooltip="Генотип сохранён"
                >
                  Ячейка {index}
                </Button>
              );
            }
            return stored ? (
              <Button.Confirm
                key={index}
                icon="file-pen"
                tooltip={stored.label}
                confirmContent="Заменить?"
                onClick={save}
              >
                Ячейка {index}
              </Button.Confirm>
            ) : (
              <Button key={index} icon="save" onClick={save}>
                Ячейка {index}
              </Button>
            );
          })}
        </LabeledList.Item>
      </LabeledList>
      <Box color="label" my={1}>
        В разделе «Внешность» можно применить базовую и видовую ДНК из ячейки.
      </Box>
      <Collapsible title="Последовательности ДНК">
        <LabeledList>
          <AppearanceSequences makeup={originalAppearance} />
        </LabeledList>
      </Collapsible>
    </>
  );
}

function SpeciesChange() {
  const { act, data } = useBackend<GenotypeData>();
  const { transformation, subjectRef } = data;
  const [selected, setSelected] = useState('');
  if (!transformation) {
    return <Box color="average">Смена расы недоступна.</Box>;
  }
  const { current, duration, species } = transformation;
  const target = species.find(({ id }) => id === selected);
  return (
    <>
      <Stack align="center">
        <Stack.Item>{current}</Stack.Item>
        <Stack.Item>
          <Icon color="label" name="long-arrow-alt-right" />
        </Stack.Item>
        <Stack.Item grow minWidth={0}>
          <Dropdown
            fluid
            placeholder="Выберите расу"
            selected={target?.id}
            displayText={target?.name}
            options={species.map(({ id, name }) => ({
              value: id,
              displayText: name,
            }))}
            onSelected={setSelected}
          />
        </Stack.Item>
        <Stack.Item>
          <Button.Confirm
            key={selected}
            icon="dna"
            disabled={!target}
            confirmContent="Начать?"
            onClick={() =>
              act('start_transformation', {
                species: selected,
                subject_ref: subjectRef,
              })
            }
          >
            Преобразовать · {duration} с
          </Button.Confirm>
        </Stack.Item>
      </Stack>
      <Box mt={1} color="average">
        <Icon name="exclamation-triangle" mr={0.5} />
        При аварийной остановке могут смешаться органы и конечности двух рас.
      </Box>
      {selected === 'vox' && (
        <Box mt={1} color="bad">
          Подготовьте маску и баллон с азотом. Кислород токсичен для воксов.
        </Box>
      )}
      {selected === 'plasmaman' && (
        <Box mt={1} color="bad">
          Подготовьте защитный костюм, шлем и баллон с плазмой. В кислороде
          плазмамен загорится.
        </Box>
      )}
    </>
  );
}

export function DnaConsoleGenotype() {
  const { data } = useBackend<GenotypeData>();
  if (!data.isScannerConnected || data.scannerOpen) {
    return (
      <Section title="Исходный генотип внешности">
        Поместите в сканер тело или извлечённый мозг и закройте дверцу.
      </Section>
    );
  }
  return (
    <>
      <Section title="Исходный генотип внешности">
        <OriginalAppearance />
      </Section>
      {!data.isBrain && (
        <Section title="Смена расы">
          <SpeciesChange />
        </Section>
      )}
    </>
  );
}

export function TransformationProgress() {
  const { act, data } = useBackend<GenotypeData>();
  if (!data.activeTransformation) {
    return null;
  }
  const { name, duration, remaining, subject_ref, cycle_id } =
    data.activeTransformation;
  return (
    <Modal textAlign="center">
      <Section title="Идёт преобразование" width="330px">
        <Box mb={1}>{name}</Box>
        <ProgressBar value={duration - remaining} maxValue={duration}>
          Осталось {remaining} с
        </ProgressBar>
        <Box my={1} color="average">
          Прерывание может привести к частичной мутации.
        </Box>
        <Button.Confirm
          color="bad"
          icon="stop"
          confirmContent="Прервать преобразование?"
          onClick={() => act('stop_transformation', { subject_ref, cycle_id })}
        >
          Аварийная остановка
        </Button.Confirm>
      </Section>
    </Modal>
  );
}
