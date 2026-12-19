import { Box } from 'tgui-core/components';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import type { DinerData } from './Diner/shared';
import { Register } from './DinerRegister';
import { Supply } from './DinerSupply';

const sizes = {
  register: { width: 720, height: 552 },
  supply: { width: 850, height: 670 },
};

const titles = {
  supply: 'Снабжение',
};

export function Diner() {
  const { act, data } = useBackend<DinerData>();

  return (
    <Window {...sizes[data.kind]}>
      <Window.Content fitted className={`Diner Diner--${data.kind}`}>
        {data.kind === 'register' ? (
          <Register data={data} act={act} />
        ) : (
          <Box className="Diner__inset">
            <Box className="Diner__sign">
              <div className="Diner__logo" role="img" aria-label="Хряк Форсаж">
                <Box>Бургеры, стейки, BBQ</Box>
              </div>
              <Box className="Diner__planet" />
              <Box className="Diner__title">{titles[data.kind]}</Box>
            </Box>
            <Box className="Diner__work">
              {data.kind === 'supply' && <Supply data={data} act={act} />}
            </Box>
          </Box>
        )}
      </Window.Content>
    </Window>
  );
}
