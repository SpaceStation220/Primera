import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { TEXTAREA_INPUT_HEIGHT } from './constants';
import { canEdit } from './helpers';
import { PrimaryView } from './PrimaryView';
import type { PaperContext } from './types';

export function PaperSheet(props) {
  const { data } = useBackend<PaperContext>();
  const { paper_color, paper_name, diner_receipt, held_item_details } = data;
  const readingReceipt = diner_receipt && !canEdit(held_item_details);

  return (
    <Window
      title={paper_name}
      theme="paper220"
      width={diner_receipt ? 448 : 600}
      height={readingReceipt ? 504 : 500 + TEXTAREA_INPUT_HEIGHT}
    >
      <Window.Content backgroundColor={paper_color}>
        <PrimaryView />
      </Window.Content>
    </Window>
  );
}
