import {
  Button,
  LabeledList,
  NoticeBox,
  Section,
  Slider,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  hidden: BooleanLike;
  huds: BooleanLike;
  wallhack: BooleanLike;
  night_vision: BooleanLike;
  interface: BooleanLike;
  stat_panel: BooleanLike;
  position_tts: BooleanLike;
  hide_ghosts: BooleanLike;
  clean_frame: BooleanLike;
  following: string | null;
  choosing_target: BooleanLike;
  presets: BooleanLike[];
  speed: number;
  tile_scale: number;
  view_range: number;
  max_view: number;
  view_locked: BooleanLike;
  view_capped: BooleanLike;
};

export function Cameraman() {
  const { act, data } = useBackend<Data>();
  const toggles = [
    ['hidden', 'Hide own ghost'],
    ['hide_ghosts', 'Hide other ghosts'],
    ['huds', 'Data HUDs'],
    ['wallhack', 'See through walls'],
    ['night_vision', 'Night vision'],
    ['interface', 'Game controls'],
    ['stat_panel', 'Stat panel'],
    ['position_tts', 'Directional TTS'],
  ] as const;

  return (
    <Window width={420} height={700} title="Cameraman">
      <Window.Content scrollable>
        <Section title="Recording">
          <Button.Checkbox
            checked={!!data.clean_frame}
            onClick={() => act('clean_frame')}
            tooltip="Hide HUDs, controls, the entire stat sidebar, speech text, bubbles and hover labels. Enabling closes this window; Ctrl+Shift+C reopens it."
          >
            Clean frame
          </Button.Checkbox>
          <Stack mt={1} align="center">
            <Stack.Item grow>
              {data.following ? `Following: ${data.following}` : 'Free camera'}
            </Stack.Item>
            <Stack.Item>
              <Button
                disabled={!!data.choosing_target}
                onClick={() => act('follow')}
              >
                Follow target
              </Button>
              <Button
                disabled={!data.following}
                onClick={() => act('stop_follow')}
              >
                Stop
              </Button>
            </Stack.Item>
          </Stack>
        </Section>
        <Section title="Visibility & audio">
          <LabeledList>
            {toggles.map(([key, label]) => (
              <LabeledList.Item key={key} label={label}>
                <Button.Checkbox
                  checked={!!data[key]}
                  disabled={
                    !!data.clean_frame &&
                    ['huds', 'interface', 'stat_panel'].includes(key)
                  }
                  onClick={() => act(key)}
                >
                  {data[key] ? 'On' : 'Off'}
                </Button.Checkbox>
              </LabeledList.Item>
            ))}
          </LabeledList>
        </Section>
        <Section
          title="Camera"
          buttons={
            <Button onClick={() => act('reset_camera')}>Reset camera</Button>
          }
        >
          <LabeledList>
            <LabeledList.Item label="Movement speed">
              <Slider
                value={data.speed}
                minValue={0}
                maxValue={100}
                step={1}
                unit="%"
                onChange={(_, value) => act('speed', { value })}
              />
            </LabeledList.Item>
            <LabeledList.Item label="Tile scale (Fit)">
              <Slider
                value={data.tile_scale}
                minValue={0.1}
                maxValue={9}
                step={0.1}
                format={(value) => `${value}× Fit`}
                onChange={(_, value) => act('tile_scale', { value })}
              />
            </LabeledList.Item>
            <LabeledList.Item label="Base view radius">
              <Slider
                value={data.view_range}
                minValue={7}
                maxValue={data.max_view}
                step={1}
                disabled={!!data.view_locked}
                unit=" tiles"
                onChange={(_, value) => act('view_range', { value })}
              />
            </LabeledList.Item>
          </LabeledList>
        </Section>
        {!!data.view_capped && (
          <NoticeBox>
            Server view limit reached. Edges may remain blank at this scale.
          </NoticeBox>
        )}
        <Section title="Camera presets">
          <Stack>
            {data.presets.map((saved, index) => (
              <Stack.Item key={index} grow>
                <Button
                  fluid
                  disabled={!saved || !!data.view_locked}
                  onClick={() => act('load_preset', { slot: index + 1 })}
                >
                  Load {index + 1}
                </Button>
                <Button
                  fluid
                  tooltip="Save current movement speed, tile scale and map visibility in this slot for this connection."
                  onClick={() => act('save_preset', { slot: index + 1 })}
                >
                  {saved ? 'Overwrite' : 'Save'} {index + 1}
                </Button>
              </Stack.Item>
            ))}
          </Stack>
        </Section>
        <NoticeBox>
          Speed: 0% is normal running; 100% is normal ghost speed. TTS uses
          visible sources without hearing distance limits. Tile scale 1× is Fit;
          0.5× halves it and 2× doubles it. Hiding the stat panel reveals more
          tiles at the same scale. Zoom stays centered in the game window. Wheel
          up/down over the map zooms in/out; Shift+wheel adjusts base view
          range. Reopen with Ctrl+Shift+C or the Cameraman verb. Settings reset
          on reconnect or leaving ghost mode.
        </NoticeBox>
      </Window.Content>
    </Window>
  );
}
