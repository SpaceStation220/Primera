import type { KeyboardEvent } from 'react';
import { Box, Button, Stack } from 'tgui-core/components';

import { sanitizeText } from '../../sanitize';
import type { PaperReplacement } from './types';

type ReplacementHintProps = {
  paperReplacementHint: PaperReplacement[];
  selectedHintButtonId: number;
  onKeyDown: (event: KeyboardEvent<HTMLDivElement>) => void;
  onHintButtonClick: (buttonKey: string) => void;
};

export function ReplacementHint(props: ReplacementHintProps) {
  const {
    paperReplacementHint,
    selectedHintButtonId,
    onKeyDown,
    onHintButtonClick,
  } = props;

  return (
    <Stack id="Paper__Hints" vertical g={0} onKeyDown={onKeyDown}>
      {paperReplacementHint.map((value, index) => {
        return (
          <Stack.Item key={index} className="Paper__Hints--hint">
            <Button
              fluid
              color="transparent"
              className="Paper__Hints--button"
              selected={index === selectedHintButtonId}
              onClick={() => onHintButtonClick(value.key)}
            >
              <Box className="Paper__Hints--button--content">
                <span className="key">[{value.key}]</span>
                {' - '}
                <span
                  className="value"
                  dangerouslySetInnerHTML={{
                    __html: sanitizeText(value.value),
                  }}
                />
                <br />
                <span className="desc">{value.name}</span>
              </Box>
            </Button>
          </Stack.Item>
        );
      })}
    </Stack>
  );
}
