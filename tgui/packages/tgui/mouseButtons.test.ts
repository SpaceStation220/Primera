import { afterEach, beforeEach, describe, expect, mock, test } from 'bun:test';

import {
  formatMouseButtonEvent,
  getMouseModifierFlags,
  mouseButtonToByond,
  setupMouseButtonPassthrough,
} from './mouseButtons';

const mouse = (
  type: string,
  button: number,
  mods: Partial<{ altKey: boolean; ctrlKey: boolean; shiftKey: boolean }> = {},
) =>
  new MouseEvent(type, {
    button,
    bubbles: true,
    cancelable: true,
    ...mods,
  });

describe('mouseButtonToByond', () => {
  test.each([
    [0, undefined],
    [1, undefined],
    [2, undefined],
    [3, 'Mouse4'],
    [4, 'Mouse5'],
  ])('button %i -> %s', (button, expected) => {
    expect(mouseButtonToByond(button)).toBe(expected);
  });
});

describe('formatMouseButtonEvent', () => {
  test('formats modifiers in BYOND order', () => {
    expect(
      formatMouseButtonEvent('Mouse4', {
        altKey: false,
        ctrlKey: false,
        shiftKey: false,
      }),
    ).toBe('Mouse4');
    expect(
      formatMouseButtonEvent('Mouse5', {
        altKey: true,
        ctrlKey: true,
        shiftKey: true,
      }),
    ).toBe('AltCtrlShiftMouse5');
  });
});

describe('getMouseModifierFlags', () => {
  test('encodes Alt, Ctrl, and Shift bits', () => {
    expect(getMouseModifierFlags({})).toBe(0);
    expect(getMouseModifierFlags({ altKey: true })).toBe(1);
    expect(getMouseModifierFlags({ ctrlKey: true })).toBe(2);
    expect(getMouseModifierFlags({ shiftKey: true })).toBe(4);
    expect(
      getMouseModifierFlags({ altKey: true, ctrlKey: true, shiftKey: true }),
    ).toBe(7);
  });
});

describe('setupMouseButtonPassthrough', () => {
  let command: ReturnType<typeof mock>;
  let cleanup: () => void;

  beforeEach(() => {
    command = mock();
    cleanup = setupMouseButtonPassthrough({ command });
  });

  afterEach(() => {
    cleanup?.();
  });

  test('side buttons press and release as keys', () => {
    document.dispatchEvent(mouse('mousedown', 3));
    document.dispatchEvent(mouse('mouseup', 3));
    document.dispatchEvent(mouse('mousedown', 4));
    document.dispatchEvent(mouse('mouseup', 4));
    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse4" 0 0 0 0'],
      ['KeyUp "Mouse4" 0 0 0 0'],
      ['KeyDown "Mouse5" 0 0 0 0'],
      ['KeyUp "Mouse5" 0 0 0 0'],
    ]);
  });

  test('side buttons do not navigate the browser', () => {
    for (const type of ['mousedown', 'mouseup', 'auxclick']) {
      const event = mouse(type, 3);
      document.dispatchEvent(event);
      expect(event.defaultPrevented).toBe(true);
    }
  });

  test('ordinary buttons are left alone', () => {
    for (const button of [0, 1, 2]) {
      const event = mouse('mousedown', button);
      document.dispatchEvent(event);
      expect(event.defaultPrevented).toBe(false);
    }
    expect(command).not.toHaveBeenCalled();
  });

  test('a lost release does not leave the key stuck', () => {
    document.dispatchEvent(mouse('mousedown', 3));
    document.dispatchEvent(mouse('mousedown', 3));
    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse4" 0 0 0 0'],
      ['KeyUp "Mouse4" 0 0 0 0'],
      ['KeyDown "Mouse4" 0 0 0 0'],
    ]);
  });

  test('release of a press made outside this window is still sent', () => {
    document.dispatchEvent(mouse('mouseup', 4));
    expect(command.mock.calls).toEqual([['KeyUp "Mouse5" 0 0 0 0']]);
  });

  test('a release is sent once', () => {
    document.dispatchEvent(mouse('mousedown', 3));
    document.dispatchEvent(mouse('mouseup', 3));
    window.dispatchEvent(new Event('blur'));
    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse4" 0 0 0 0'],
      ['KeyUp "Mouse4" 0 0 0 0'],
    ]);
  });

  test('window blur releases held side buttons', () => {
    document.dispatchEvent(mouse('mousedown', 4));
    window.dispatchEvent(new Event('blur'));
    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse5" 0 0 0 0'],
      ['KeyUp "Mouse5" 0 0 0 0'],
    ]);
  });

  test('a press already handled by the page is not forwarded', () => {
    const event = mouse('mousedown', 3);
    event.preventDefault();
    document.dispatchEvent(event);
    expect(command).not.toHaveBeenCalled();
  });

  test('forwards held keyboard modifiers without adding modifier keys to keys_held', () => {
    document.dispatchEvent(
      mouse('mousedown', 3, { altKey: true, shiftKey: true }),
    );
    document.dispatchEvent(mouse('mouseup', 3));
    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse4" 0 0 0 0 5'],
      ['KeyUp "Mouse4" 0 0 0 0'],
    ]);
  });
});
