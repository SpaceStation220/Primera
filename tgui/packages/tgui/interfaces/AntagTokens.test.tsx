import { afterEach, describe, expect, it } from 'bun:test';
import { render, screen } from '@testing-library/react';
import { gameDataAtom, resetStore, store } from '../events/store';
import { AntagTokens } from './AntagTokens';

afterEach(resetStore);

describe('Antag token requests', () => {
  it('explains priority and payment while the chosen role is pending', () => {
    store.set(gameDataAtom, {
      roles: [{ id: 'traitor', name: 'Предатель' }],
      tokens: 1,
      available: 1,
      storage_enabled: 1,
      loading: 0,
      next_token_at: null,
      selected: 'traitor',
      enabled: 1,
      can_select: 1,
      message: null,
    });

    render(<AntagTokens />);

    expect(screen.getByText('Заявка: Предатель')).toBeDefined();
    const note = screen.getByText(/приоритет при выборе роли и игрока/i);
    expect(note.textContent).toContain('общего бюджета антагонистов');
    expect(note.textContent).toContain('Получение роли не гарантировано');
    expect(note.textContent).toContain('только при выдаче выбранной роли');
    expect(screen.queryByText(/дополнительная роль/i)).toBeNull();
  });
});
