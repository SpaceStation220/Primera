import { expect, it } from 'bun:test';
import { groupTasks, type Task } from './data';

function task(id: string, status: string, reward = 100): Task {
  return {
    id,
    status,
    reward,
    title: id,
    description: '',
    author: 'Автор',
    target: '',
    canReport: 0,
    canClose: 0,
  };
}

it('groups rewards by the visible status, keeping list order within each group', () => {
  const rows = [
    task('6', 'canceled'),
    task('5', 'open'),
    task('4', 'rework'),
    task('3', 'closed'),
    task('2', 'working'),
    { ...task('1', 'review'), unitLimit: 10, unitsPending: 2 },
  ];
  expect(
    groupTasks(rows).map(({ items }) => items.map((row) => row.id)),
  ).toEqual([['1'], ['4', '2'], ['5'], ['6', '3']]);
});

it('keeps ordinary assignments separate and omits empty reward groups', () => {
  const ordinary = [task('3', 'blocked', 0), task('1', 'review', 0)];
  const reward = task('2', 'review');
  const groups = groupTasks([ordinary[0], reward, ordinary[1]]);
  expect(groups.map(({ items }) => items)).toEqual([ordinary, [reward]]);
  expect(groupTasks(ordinary)).toEqual([{ title: '', items: ordinary }]);
  expect(groupTasks([])).toEqual([]);
});
