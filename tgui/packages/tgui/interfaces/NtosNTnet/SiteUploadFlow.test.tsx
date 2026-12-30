import { expect, mock, test } from 'bun:test';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import type { SiteUploadStatus, SiteWritePayload } from './SiteUpload';
import { useSiteUpload } from './useSiteUpload';

const payload: SiteWritePayload = {
  address: 'orbita', id: 1, revision: 1, title: 'Орбита', category: 'Заведения',
  blocks: [{ type: 'p', text: 'Кофе', format: '1111' }],
};

for (const state of ['complete', 'error'] as const) {
  test(`NTnet upload commits once and displays ${state}`, async () => {
    const act = mock((_action: string, _payload?: Record<string, unknown>) => {});
    function Editor({ status }: { status?: SiteUploadStatus }) {
      const upload = useSiteUpload(act, status);
      return (
        <>
          <button disabled={upload.busy} onClick={() => upload.upload('site_publish', payload)}>Start</button>
          <div>{upload.error || upload.message}</div>
        </>
      );
    }
    const view = render(<Editor />);
    fireEvent.click(screen.getByText('Start'));
    await waitFor(() => expect(act).toHaveBeenCalledTimes(1));
    const [begin, data] = act.mock.calls[0];
    expect(begin).toBe('site_upload_begin');
    const id = data?.upload_id as string;
    view.rerender(<Editor status={{ id, next: 0, state: 'receiving' }} />);
    await waitFor(() => expect(act).toHaveBeenCalledTimes(2));
    expect(act.mock.calls[1][0]).toBe('site_upload_part');
    view.rerender(<Editor status={{ id, next: 0, state: 'receiving' }} />);
    expect(act.mock.calls.length).toBe(2);
    view.rerender(<Editor status={{ id, next: 1, state: 'receiving' }} />);
    await waitFor(() => expect(act).toHaveBeenCalledTimes(3));
    expect(act.mock.calls[2][0]).toBe('site_upload_commit');
    view.rerender(<Editor status={{ id, next: 1, state: 'receiving' }} />);
    expect(act.mock.calls.length).toBe(3);
    view.rerender(<Editor status={{ id, next: 1, state, error: 'Версия изменилась.' }} />);
    await waitFor(() => expect(screen.queryByText(state === 'complete' ? 'Сайт опубликован.' : 'Версия изменилась.')).not.toBeNull());
    expect(act.mock.calls.length).toBe(3);
    view.unmount();
  });
}

test('cancelling an incomplete NTnet upload prevents a late commit', async () => {
  const act = mock((_action: string, _payload?: Record<string, unknown>) => {});
  function Editor({ status }: { status?: SiteUploadStatus }) {
    const upload = useSiteUpload(act, status);
    return (
      <>
        <button onClick={() => upload.upload('site_save', payload)}>Start</button>
        <button disabled={!upload.busy || upload.committing} onClick={upload.cancel}>Cancel</button>
        <div>{upload.message}</div>
      </>
    );
  }
  const view = render(<Editor />);
  fireEvent.click(screen.getByText('Start'));
  await waitFor(() => expect(act).toHaveBeenCalledTimes(1));
  const id = act.mock.calls[0][1]?.upload_id as string;
  view.rerender(<Editor status={{ id, next: 0, state: 'receiving' }} />);
  await waitFor(() => expect(act).toHaveBeenCalledTimes(2));
  fireEvent.click(screen.getByText('Cancel'));
  expect(act.mock.calls[2]).toEqual(['site_upload_cancel', { upload_id: id }]);
  view.rerender(<Editor status={{ id, next: 1, state: 'receiving' }} />);
  expect(act.mock.calls.length).toBe(3);
  expect(screen.queryByText('Передача отменена. Документ остался в редакторе.')).not.toBeNull();
  view.unmount();
});
