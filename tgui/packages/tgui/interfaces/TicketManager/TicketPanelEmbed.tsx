import { useState } from 'react';
import {
  Button,
  Floating,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';

import { isAllowedTicketAttachment } from './helpers';
import type { TicketAttachment, TicketAttachmentType } from './types';

type TicketPanelEmbedProps = {
  disabled?: boolean;
  onAddAttachment: (attachment: TicketAttachment) => void;
};

export function TicketPanelEmbed(props: TicketPanelEmbedProps) {
  const { disabled, onAddAttachment } = props;
  const [open, setOpen] = useState(false);

  function preCommit(value: string, type: TicketAttachmentType) {
    if (disabled) {
      return;
    }
    const attachment: TicketAttachment = {
      type,
      url: value.trim(),
    };
    if (!isAllowedTicketAttachment(attachment)) {
      return;
    }
    onAddAttachment(attachment);
  }

  return (
    <Floating
      onOpenChange={(nextOpen) => setOpen(!disabled && nextOpen)}
      content={
        <Stack className="TicketPanel__Embed">
          <Stack.Item grow>
            <Section fill>
              <LabeledList>
                <LabeledList.Item label="Аудио">
                  <Button.Input
                    buttonText="Вставьте ссылку"
                    disabled={disabled}
                    onCommit={(value) => preCommit(value, 'audio')}
                  />
                </LabeledList.Item>
                <LabeledList.Item label="Изображение">
                  <Button.Input
                    buttonText="Вставьте ссылку"
                    disabled={disabled}
                    onCommit={(value) => preCommit(value, 'image')}
                  />
                </LabeledList.Item>
                <LabeledList.Item label="Ссылка">
                  <Button.Input
                    buttonText="Вставьте ссылку"
                    disabled={disabled}
                    onCommit={(value) => preCommit(value, 'link')}
                  />
                </LabeledList.Item>
              </LabeledList>
            </Section>
          </Stack.Item>
        </Stack>
      }
    >
      <div style={{ display: 'inline-flex' }}>
        <Button
          icon="circle-plus"
          color="transparent"
          tooltip="Добавить вложение"
          disabled={disabled}
          selected={open && !disabled}
        />
      </div>
    </Floating>
  );
}
