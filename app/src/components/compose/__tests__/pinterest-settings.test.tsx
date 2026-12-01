import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { useState } from 'react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { PinterestSettings } from '../pinterest-settings';
import type { PlatformSettings } from '../customization-panel';

vi.mock('@/hooks/usePermissions', () => ({ usePermissions: () => ({ hasPermission: () => true }) }));
const fetchMock = vi.fn<typeof fetch>();
const original = { id: '1', name: 'Travel', privacy: 'PUBLIC' };
const created = { id: '2', name: 'Recipes', privacy: 'PUBLIC' };
const initialSettings: PlatformSettings = { postType: 'pin', autoPublish: true, pinTitle: 'My draft', boardId: '1' };

beforeEach(() => { fetchMock.mockReset(); vi.stubGlobal('fetch', fetchMock); });
afterEach(() => vi.unstubAllGlobals());

function Composer({ accountId, onSelect }: { accountId: string; onSelect: (id: string) => void }) {
    const [settings, setSettings] = useState(initialSettings);
    return <PinterestSettings account={{ id: accountId, name: 'Test profile' }} settings={settings} onSettingChange={(key, value) => {
        setSettings(current => ({ ...current, [key]: value }));
        if (key === 'boardId') onSelect(String(value));
    }} />;
}

async function openCreator() {
    const client = new QueryClient({ defaultOptions: { queries: { retry: false, gcTime: 0 } } });
    const onSelect = vi.fn();
    const view = (accountId: string) => <QueryClientProvider client={client}>
        <Composer accountId={accountId} onSelect={onSelect} />
    </QueryClientProvider>;
    fetchMock.mockResolvedValueOnce(Response.json({ boards: [original] }));
    const { rerender } = render(view('account-a'));
    await screen.findByRole('option', { name: 'Travel' });
    fireEvent.click(screen.getByRole('button', { name: 'Create a board' }));
    return { client, onSelect, switchAccount: () => rerender(view('account-b')) };
}

function submitBoard() {
    fireEvent.change(screen.getByLabelText('Board name'), { target: { value: ' Recipes ' } });
    fireEvent.click(screen.getByRole('button', { name: 'Create board' }));
}

it('selects the new board in the existing draft without a refresh and retains manual refresh', async () => {
    await openCreator();
    fetchMock.mockResolvedValueOnce(Response.json({ board: created }, { status: 201 }));
    submitBoard();
    const select = screen.getByRole<HTMLSelectElement>('combobox');
    await waitFor(() => expect(select.value).toBe('2'));
    expect(Array.from(select.options, option => option.text)).toEqual(['Select a board', 'Recipes', 'Travel']);
    expect(screen.getByDisplayValue('My draft')).toBeTruthy();
    expect(fetchMock).toHaveBeenCalledTimes(2);
    fetchMock.mockResolvedValueOnce(Response.json({ boards: [created, original, { id: '3', name: 'Trips' }] }));
    fireEvent.click(screen.getByRole('button', { name: 'Refresh boards' }));
    await screen.findByRole('option', { name: 'Trips' });
    expect(fetchMock.mock.lastCall?.[0]).toBe('/api/platforms/pinterest/boards?accountId=account-a&refresh=true');
});

it('keeps the previous board and entered name when Pinterest refuses creation', async () => {
    const { onSelect } = await openCreator();
    fetchMock.mockResolvedValueOnce(Response.json({ error: 'A board with that name already exists.' }, { status: 400 }));
    submitBoard();
    expect((await screen.findByRole('alert')).textContent).toContain('already exists');
    expect(screen.getByRole<HTMLSelectElement>('combobox').value).toBe('1');
    expect(screen.getByLabelText<HTMLInputElement>('Board name').value).toBe(' Recipes ');
    fireEvent.click(screen.getByRole('button', { name: 'Cancel' }));
    expect(onSelect).not.toHaveBeenCalled();
    expect(fetchMock).toHaveBeenCalledTimes(2);
});

it('does not apply a late creation to a different Pinterest account', async () => {
    const { switchAccount, client, onSelect } = await openCreator();
    let finish!: (response: Response) => void;
    fetchMock.mockReturnValueOnce(new Promise(resolve => { finish = resolve; }));
    submitBoard();
    await screen.findByRole('button', { name: 'Creating…' });
    fetchMock.mockResolvedValueOnce(Response.json({ boards: [{ id: '3', name: 'Other account board' }] }));
    switchAccount();
    await screen.findByRole('option', { name: 'Other account board' });
    finish(Response.json({ board: created }, { status: 201 }));
    await waitFor(() => expect(client.isMutating()).toBe(0));
    expect(screen.queryByRole('option', { name: 'Recipes' })).toBeNull();
    expect(onSelect).not.toHaveBeenCalled();
});
