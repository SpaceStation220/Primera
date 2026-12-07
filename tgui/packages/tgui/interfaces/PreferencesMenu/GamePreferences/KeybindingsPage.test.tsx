import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  mock,
  spyOn,
} from 'bun:test';
import { act, fireEvent, render, screen } from '@testing-library/react';
import * as actions from 'tgui/events/act';
import { bus } from 'tgui/events/listeners';
import { gameDataAtom, resetStore, store } from 'tgui/events/store';
import { setupMouseButtonPassthrough } from 'tgui/mouseButtons';
import * as http from 'tgui-core/http';

import { KeybindingsPage } from './KeybindingsPage';

const keybindingsAsset = {
  Общение: {
    say: {
      name: 'Говорить',
      description: 'Открыть окно чата',
      can_edit: 1,
      default: ['F3', 'T'],
    },
  },
};

describe('KeybindingsPage side mouse button capture', () => {
  let passthroughCommand: ReturnType<typeof mock>;
  let cleanupPassthrough: () => void;

  beforeEach(() => {
    passthroughCommand = mock();
    cleanupPassthrough = setupMouseButtonPassthrough({
      command: passthroughCommand,
    });
  });

  afterEach(() => {
    cleanupPassthrough?.();
    resetStore();
    mock.restore();
  });

  it('captures side mouse button with modifiers and suppresses passthrough', async () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
    spyOn(http, 'fetchRetry').mockResolvedValue({
      json: async () => keybindingsAsset,
    } as Response);

    store.set(gameDataAtom, {
      keybindings: {
        say: ['F3', 'T'],
      },
    });

    render(<KeybindingsPage />);

    const slotButton = await screen.findByText('F3');
    fireEvent.click(slotButton);
    expect(screen.getByText('Set New / ESC to Clear')).toBeTruthy();

    act(() => {
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 3,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mouseup', {
          button: 3,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('auxclick', {
          button: 3,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
    });

    expect(sendAct).toHaveBeenCalledWith('set_keybindings', {
      keybind_name: 'say',
      hotkeys: ['ShiftMouse4', 'T'],
    });
    expect(passthroughCommand).not.toHaveBeenCalled();

    // Subsequent normal side button click outside rebinding still passes through
    document.dispatchEvent(
      new MouseEvent('mousedown', {
        button: 4,
        bubbles: true,
        cancelable: true,
      }),
    );
    expect(passthroughCommand).toHaveBeenCalledWith('KeyDown "Mouse5" 0 0 0 0');
  });

  it('does not swallow future mouseup if auxclick never fired after rebinding', async () => {
    spyOn(actions, 'sendAct').mockImplementation(() => {});
    spyOn(http, 'fetchRetry').mockResolvedValue({
      json: async () => keybindingsAsset,
    } as Response);

    store.set(gameDataAtom, {
      keybindings: {
        say: ['F3', 'T'],
      },
    });

    render(<KeybindingsPage />);

    const slotButton = await screen.findByText('F3');
    fireEvent.click(slotButton);

    act(() => {
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 3,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mouseup', {
          button: 3,
          bubbles: true,
          cancelable: true,
        }),
      );
    });

    await new Promise((resolve) => setTimeout(resolve, 10));

    document.dispatchEvent(
      new MouseEvent('mouseup', {
        button: 3,
        bubbles: true,
        cancelable: true,
      }),
    );
    expect(passthroughCommand).toHaveBeenCalledWith('KeyUp "Mouse4" 0 0 0 0');
  });

  it('does not double-capture or leak mouseup when another side button is pressed before re-render', async () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
    spyOn(http, 'fetchRetry').mockResolvedValue({
      json: async () => keybindingsAsset,
    } as Response);

    store.set(gameDataAtom, {
      keybindings: {
        say: ['F3', 'T'],
      },
    });

    render(<KeybindingsPage />);

    const slotButton = await screen.findByText('F3');
    fireEvent.click(slotButton);

    act(() => {
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 3,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 4,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mouseup', {
          button: 3,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('auxclick', {
          button: 3,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mouseup', {
          button: 4,
          bubbles: true,
          cancelable: true,
        }),
      );
    });

    expect(sendAct).toHaveBeenCalledTimes(1);
    expect(sendAct).toHaveBeenCalledWith('set_keybindings', {
      keybind_name: 'say',
      hotkeys: ['Mouse4', 'T'],
    });
    expect(passthroughCommand.mock.calls).toEqual([
      ['KeyDown "Mouse5" 0 0 0 0'],
      ['KeyUp "Mouse5" 0 0 0 0'],
    ]);
  });

  it('captures server-forwarded side mouse button combos when cursor leaves preferences window', async () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
    const sendMessage = spyOn(Byond, 'sendMessage');
    spyOn(http, 'fetchRetry').mockResolvedValue({
      json: async () => keybindingsAsset,
    } as Response);

    store.set(gameDataAtom, {
      keybindings: {
        say: ['F3', 'T'],
      },
    });

    render(<KeybindingsPage />);

    const slotButton = await screen.findByText('F3');
    fireEvent.click(slotButton);

    expect(sendMessage).toHaveBeenCalledWith('keybind/capturing', {
      capturing: true,
    });

    act(() => {
      bus.dispatch({
        type: 'keybind/capture',
        payload: { combo: 'AltMouse5' },
      });
    });

    expect(sendAct).toHaveBeenCalledWith('set_keybindings', {
      keybind_name: 'say',
      hotkeys: ['AltMouse5', 'T'],
    });
    expect(sendMessage).toHaveBeenCalledWith('keybind/capturing', {
      capturing: false,
    });
  });
});
