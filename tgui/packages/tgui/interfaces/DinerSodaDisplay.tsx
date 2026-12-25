import { useBackend } from '../backend';
import { Window } from '../layouts';
import { DinerSodaScene, type SodaScene } from './DinerSodaScene';

export function DinerSodaDisplay() {
  const { data } = useBackend<{ scene: SodaScene }>();
  return (
    <Window width={502} height={480}>
      <Window.Content fitted className="Diner DinerSodaDisplay">
        <div className="Diner__inset">
          <div className="Diner__sign">
            <div className="Diner__logo" role="img" aria-label="Хряк Форсаж">
              <div>Бургеры, стейки, BBQ</div>
            </div>
            <div className="Diner__planet" />
            <div className="Diner__title">Содовая</div>
          </div>
          <div className="DinerSodaDisplay__well">
            <DinerSodaScene scene={data.scene} />
          </div>
        </div>
      </Window.Content>
    </Window>
  );
}
