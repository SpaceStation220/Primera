import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import * as actions from 'tgui/events/act';
import { gameDataAtom, resetStore, store } from 'tgui/events/store';
import { DynamicAdmin } from './DynamicAdmin';

afterEach(resetStore);

function openBudget(phase: 'opening' | 'live', midround = 4) {
  const latejoin = midround < 0 ? 0 : 8;
  store.set(gameDataAtom, {
    budget_phase: phase,
    budgets: {
      roundstart: { available: 0, reserved: 0, spent: 40, adjustment: -2 },
      midround: { available: midround, reserved: 5, spent: 10, adjustment: 0 },
      latejoin: { available: latejoin, reserved: 0, spent: 0, adjustment: 0 },
    },
    midround_rate: phase === 'live' ? 0.01 : null,
    target_antag_ratio: 0.1,
    last_tick_income: phase === 'live' ? 1.25 : null,
    saving_for:
      phase === 'live'
        ? {
            name: 'Terror Spiders',
            cost: 40,
            available: midround + latejoin,
            ref: 'plan',
          }
        : null,
  });
  render(<DynamicAdmin />);
  fireEvent.click(screen.getByText('Budget'));
}

it('shows the last tick payment separately from the per-minute base rate', () => {
  openBudget('live');
  expect(screen.getByText('1.250 pts / tick')).toBeDefined();
  expect(screen.getByText('0.01 pts / crew / min')).toBeDefined();
});

it('shows a negative midround balance and explains repayment', () => {
  openBudget('live', -1.25);
  expect(screen.getByText('-1.25')).toBeDefined();
  expect(screen.getByText(/repay the negative midround balance/)).toBeDefined();
});

it('allows a zero rate override before the tier has been chosen', () => {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    openBudget('opening');
    expect(screen.getByText('Determined by tier')).toBeDefined();
    fireEvent.change(screen.getByPlaceholderText('Rate'), {
      target: { value: '0' },
    });
    fireEvent.click(screen.getAllByText('Apply')[0]);
    expect(send).toHaveBeenLastCalledWith('set_income_setting', {
      phase: 'opening',
      setting: 'midround_rate',
      value: 0,
    });
  } finally {
    send.mockRestore();
  }
});

it('allows a roundstart deduction before the tier has been chosen', () => {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    openBudget('opening');
    expect(screen.getByText('-2.00')).toBeDefined();
    fireEvent.change(screen.getAllByPlaceholderText('Points')[0], {
      target: { value: '3.5' },
    });
    fireEvent.click(screen.getAllByText('Subtract')[0]);
    expect(send).toHaveBeenLastCalledWith('adjust_budget', {
      pool: 'roundstart',
      phase: 'opening',
      delta: -3.5,
    });
  } finally {
    send.mockRestore();
  }
});

it('closes roundstart and limits deductions to available points in one pool', () => {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    openBudget('live');
    const inputs = screen.getAllByPlaceholderText('Points');
    expect(inputs).toHaveLength(2);
    fireEvent.change(inputs[0], { target: { value: '5' } });
    fireEvent.click(screen.getAllByText('Subtract')[0]);
    expect(send).not.toHaveBeenCalled();
    fireEvent.click(screen.getAllByText('Add')[0]);
    expect(send).toHaveBeenLastCalledWith('adjust_budget', {
      pool: 'midround',
      phase: 'live',
      delta: 5,
    });
  } finally {
    send.mockRestore();
  }
});

it('allows zero income and converts the target percentage to a fraction', () => {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    openBudget('live');
    fireEvent.change(screen.getByPlaceholderText('Rate'), {
      target: { value: '0' },
    });
    fireEvent.click(screen.getAllByText('Apply')[0]);
    expect(send).toHaveBeenLastCalledWith('set_income_setting', {
      phase: 'live',
      setting: 'midround_rate',
      value: 0,
    });
    fireEvent.change(screen.getByPlaceholderText('0–100%'), {
      target: { value: '12.5' },
    });
    fireEvent.click(screen.getAllByText('Apply')[1]);
    expect(send).toHaveBeenLastCalledWith('set_income_setting', {
      phase: 'live',
      setting: 'target_antag_ratio',
      value: 0.125,
    });
  } finally {
    send.mockRestore();
  }
});

it('confirms cancellation of the displayed savings plan by reference', () => {
  const send = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    openBudget('live');
    fireEvent.click(screen.getByText('Cancel plan'));
    expect(send).not.toHaveBeenCalled();
    fireEvent.click(screen.getByText(/Confirm/i));
    expect(send).toHaveBeenLastCalledWith('cancel_saving', {
      phase: 'live',
      ref: 'plan',
    });
  } finally {
    send.mockRestore();
  }
});
