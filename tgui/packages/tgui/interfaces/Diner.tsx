import { useEffect, useState } from 'react';
import { Box, Button } from 'tgui-core/components';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import { Menu } from './Diner/Menu';
import type { DinerData } from './Diner/shared';
import { Packer } from './DinerPacker';
import { Register } from './DinerRegister';
import { Supply } from './DinerSupply';

const sizes = {
  register: { width: 720, height: 552 },
  supply: { width: 850, height: 670 },
  flyer: { width: 820, height: 604 },
  menu: { width: 820, height: 604 },
  packer: { width: 820, height: 610 },
};

const titles = {
  flyer: 'Меню',
  menu: 'Меню',
  supply: 'Снабжение',
  packer: 'Упаковщик',
};

export function Diner() {
  const { act, data } = useBackend<DinerData>();
  const [editOpen, setEditOpen] = useState(false);
  const canEdit = data.kind === 'menu' && !!data.editor;
  const editing = canEdit && editOpen;

  useEffect(() => {
    if (!canEdit) setEditOpen(false);
  }, [canEdit]);

  return (
    <Window
      {...sizes[data.kind]}
      height={
        data.kind === 'register' && data.can_call
          ? 668
          : sizes[data.kind].height
      }
    >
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
              {canEdit ? (
                <div
                  className="Diner__modes"
                  role="group"
                  aria-label="Режим меню"
                >
                  <Button
                    selected={!editing}
                    aria-pressed={!editing}
                    onClick={() => setEditOpen(false)}
                  >
                    Меню
                  </Button>
                  <Button
                    className="Diner__chef"
                    selected={editing}
                    aria-pressed={editing}
                    onClick={() => setEditOpen(true)}
                  >
                    <svg viewBox="0 0 32 28" aria-hidden="true">
                      <path d="M6 17a7 7 0 0 1 1-14 8 8 0 0 1 13 0 7 7 0 1 1 6 13l-1 10H7Z" />
                      <path d="M7 20h18M12 19l-1-7m8 7 1-7" />
                    </svg>
                    Кухня
                  </Button>
                </div>
              ) : (
                <Box className="Diner__title">{titles[data.kind]}</Box>
              )}
            </Box>
            <Box className="Diner__work">
              {data.kind === 'supply' && <Supply data={data} act={act} />}
              {(data.kind === 'menu' || data.kind === 'flyer') && (
                <Menu data={data} act={act} editing={editing} />
              )}
              {data.kind === 'packer' && <Packer data={data} act={act} />}
            </Box>
          </Box>
        )}
      </Window.Content>
    </Window>
  );
}
