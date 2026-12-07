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
import { globalEvents } from 'tgui-core/events';

import { KeyComboModal } from './KeyComboModal';

describe('KeyComboModal side mouse button capture', () => {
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

  it('captures side mouse button with modifiers, suppresses passthrough, and submits', () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});

    store.set(gameDataAtom, {
      init_value: '',
      large_buttons: 0,
      message: 'Пожалуйста, привяжите клавишу для этого действия.',
      timeout: 0,
      title: 'Назначение клавиши',
    });

    render(<KeyComboModal />);
    expect(screen.getByText('Ожидание ввода...')).toBeTruthy();

    act(() => {
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 4,
          ctrlKey: true,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('mouseup', {
          button: 4,
          ctrlKey: true,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
      document.dispatchEvent(
        new MouseEvent('auxclick', {
          button: 4,
          ctrlKey: true,
          shiftKey: true,
          bubbles: true,
          cancelable: true,
        }),
      );
    });

    expect(screen.getByText('CtrlShiftMouse5')).toBeTruthy();
    expect(passthroughCommand).not.toHaveBeenCalled();

    fireEvent.click(screen.getByText('Готово'));
    expect(sendAct).toHaveBeenCalledWith('submit', {
      entry: 'CtrlShiftMouse5',
    });

    // Normal side button click outside capture still passes through with modifiers
    document.dispatchEvent(
      new MouseEvent('mousedown', {
        button: 3,
        altKey: true,
        bubbles: true,
        cancelable: true,
      }),
    );
    expect(passthroughCommand).toHaveBeenCalledWith(
      'KeyDown "Mouse4" 0 0 0 0 1',
    );
  });

  it('does not swallow future mouseup if auxclick never fired after capture', async () => {
    spyOn(actions, 'sendAct').mockImplementation(() => {});

    store.set(gameDataAtom, {
      init_value: '',
      large_buttons: 0,
      message: 'Пожалуйста, привяжите клавишу для этого действия.',
      timeout: 0,
      title: 'Назначение клавиши',
    });

    render(<KeyComboModal />);

    act(() => {
      document.dispatchEvent(
        new MouseEvent('mousedown', {
          button: 4,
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

    await new Promise((resolve) => setTimeout(resolve, 10));

    document.dispatchEvent(
      new MouseEvent('mouseup', {
        button: 4,
        bubbles: true,
        cancelable: true,
      }),
    );
    expect(passthroughCommand).toHaveBeenCalledWith('KeyUp "Mouse5" 0 0 0 0');
  });

  it('captures server-forwarded side mouse button combos when cursor is outside modal', () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
    const sendMessage = spyOn(Byond, 'sendMessage');

    store.set(gameDataAtom, {
      init_value: '',
      large_buttons: 0,
      message: 'Пожалуйста, привяжите клавишу для этого действия.',
      timeout: 0,
      title: 'Назначение клавиши',
    });

    render(<KeyComboModal />);
    expect(sendMessage).toHaveBeenCalledWith('keybind/capturing', {
      capturing: true,
    });

    act(() => {
      bus.dispatch({
        type: 'keybind/capture',
        payload: { combo: 'AltMouse5' },
      });
    });

    expect(screen.getByText('AltMouse5')).toBeTruthy();
    expect(sendMessage).toHaveBeenCalledWith('keybind/capturing', {
      capturing: false,
    });

    fireEvent.click(screen.getByText('Готово'));
    expect(sendAct).toHaveBeenCalledWith('submit', { entry: 'AltMouse5' });
  });

  it('focuses modal on window-geometry-finished and prevents default on modifier keys at document level', () => {
    const winset = spyOn(Byond, 'winset');

    store.set(gameDataAtom, {
      init_value: '',
      large_buttons: 0,
      message: 'Пожалуйста, привяжите клавишу для этого действия.',
      timeout: 0,
      title: 'Назначение клавиши',
    });

    render(<KeyComboModal />);

    act(() => {
      globalEvents.emit('window-geometry-finished');
    });

    expect(winset).toHaveBeenCalledWith(Byond.windowId, { focus: true });

    const altEvent = new KeyboardEvent('keydown', {
      key: 'Alt',
      altKey: true,
      bubbles: true,
      cancelable: true,
    });
    document.dispatchEvent(altEvent);
    expect(altEvent.defaultPrevented).toBe(true);
    expect(screen.getByText('Ожидание ввода...')).toBeTruthy();
  });
});
