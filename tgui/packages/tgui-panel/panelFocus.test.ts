import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  mock,
  spyOn,
} from 'bun:test';

import { setupPanelFocusHacks } from './panelFocus';

describe('setupPanelFocusHacks side mouse buttons', () => {
  let cleanup: () => void;

  beforeEach(() => {
    cleanup = setupPanelFocusHacks();
  });

  afterEach(() => {
    cleanup?.();
    mock.restore();
  });

  it('does not steal focus back to map on Mouse4/Mouse5 release', async () => {
    const winset = spyOn(Byond, 'winset');
    const command = spyOn(Byond, 'command').mockImplementation(() => {});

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

    await new Promise((resolve) => setTimeout(resolve, 10));

    expect(command.mock.calls).toEqual([
      ['KeyDown "Mouse4" 0 0 0 0'],
      ['KeyUp "Mouse4" 0 0 0 0'],
    ]);
    expect(winset).not.toHaveBeenCalled();
  });

  it('still returns focus to map on ordinary left click', async () => {
    const winset = spyOn(Byond, 'winset');

    window.dispatchEvent(
      new MouseEvent('mousedown', {
        button: 0,
        screenX: 10,
        screenY: 10,
      }),
    );
    window.dispatchEvent(
      new MouseEvent('mouseup', {
        button: 0,
        screenX: 10,
        screenY: 10,
      }),
    );

    await new Promise((resolve) => setTimeout(resolve, 10));

    expect(winset).toHaveBeenCalledWith('mapwindow.map', { focus: true });
  });
});
