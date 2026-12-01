'use client';

import { useEffect, useId, useRef, useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus, RefreshCw } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { usePermissions } from '@/hooks/usePermissions';
import type { PinterestBoard } from '@/lib/api/pinterest-boards';
import { PERMISSIONS } from '@/lib/auth/permissions';
import { PLATFORM_LIMITS } from '@/lib/validation/limits';
import { SettingSection } from './customization-ui';
import type { SocialAccount } from './profile-selector';

interface PinterestBoardPickerProps {
    account: Pick<SocialAccount, 'id' | 'name'>;
    boardId?: string;
    onChange: (boardId: string | undefined) => void;
}

async function boardRequest<T>(url: string, options: RequestInit, fallback: string): Promise<T> {
    const response = await fetch(url, options).catch(() => { throw new Error(fallback); });
    const data = await response.json().catch(() => null);
    if (!response.ok || !data) throw new Error(data?.error || fallback);
    return data;
}

/** Mounted per account so a late creation cannot change another account's selection. */
export function PinterestBoardPicker({ account, boardId, onChange }: PinterestBoardPickerProps) {
    const queryClient = useQueryClient();
    const queryKey = ['pinterest-boards', account.id];
    const url = `/api/platforms/pinterest/boards?accountId=${encodeURIComponent(account.id)}`;
    const { hasPermission } = usePermissions();
    const canCreate = hasPermission(PERMISSIONS.POSTS_PUBLISH);
    const [name, setName] = useState<string | null>(null);
    const formId = useId();
    const addButton = useRef<HTMLButtonElement>(null);
    const select = useRef<HTMLSelectElement>(null);
    const submitting = useRef(false);

    const loadBoards = async (refresh: boolean, signal: AbortSignal) => {
        const data = await boardRequest<{ boards: PinterestBoard[] }>(
            refresh ? `${url}&refresh=true` : url, { signal }, 'Could not load Pinterest boards.'
        );
        return data.boards;
    };
    const list = useQuery({ queryKey, queryFn: ({ signal }) => loadBoards(false, signal), retry: false });
    const create = useMutation({
        mutationFn: async (boardName: string) => {
            const data = await boardRequest<{ board: PinterestBoard }>(url, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ name: boardName }),
            }, 'Could not confirm board creation. Refresh the board list before trying again.');
            return data.board;
        },
        retry: false,
        networkMode: 'always', // Do not queue an offline public write for later.
        onSuccess: async board => {
            await queryClient.cancelQueries({ queryKey, exact: true });
            queryClient.setQueryData<PinterestBoard[]>(queryKey, (boards = []) =>
                [...boards.filter(b => b.id !== board.id), board].sort((a, b) => a.name.localeCompare(b.name))
            );
        },
        onSettled: () => { submitting.current = false; },
    });
    const busy = list.isFetching || create.isPending;

    useEffect(() => { if (create.isSuccess) select.current?.focus(); }, [create.isSuccess]);

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        const boardName = name?.trim();
        if (!boardName || busy || submitting.current) return;
        submitting.current = true;
        create.mutate(boardName, { onSuccess: board => {
            onChange(board.id);
            setName(null);
        } });
    }

    return (
        <SettingSection title="Select a board" subtitle="Required for Pinterest posts" fullWidth>
            <div className="flex items-center gap-2">
                <select
                    ref={select}
                    aria-label="Pinterest board"
                    value={boardId || ''}
                    onChange={e => onChange(e.target.value || undefined)}
                    disabled={busy}
                    className="min-w-0 flex-1 rounded-lg border border-[var(--border)] bg-[var(--bg-tertiary)] px-3 py-2 text-sm outline-none focus:border-[var(--accent-gold)] disabled:opacity-50"
                >
                    <option value="">{list.isFetching ? 'Loading boards...' : 'Select a board'}</option>
                    {list.data?.map(board => (
                        <option key={board.id} value={board.id}>
                            {board.name}{board.pinCount !== undefined ? ` (${board.pinCount} pins)` : ''}
                        </option>
                    ))}
                </select>
                <Button variant="secondary" size="icon" className="h-9 w-9 shrink-0" disabled={busy}
                    title="Refresh boards" aria-label="Refresh boards"
                    onClick={() => queryClient.prefetchQuery({
                        queryKey, queryFn: ({ signal }) => loadBoards(true, signal), staleTime: 0, retry: false,
                    })}>
                    <RefreshCw className={`h-4 w-4 ${list.isFetching ? 'animate-spin' : ''}`} />
                </Button>
                {canCreate && (
                    <Button ref={addButton} variant="secondary" size="icon" className="h-9 w-9 shrink-0" disabled={busy}
                        title="Create a board" aria-label="Create a board" aria-expanded={name !== null} aria-controls={formId}
                        onClick={() => { create.reset(); setName(name === null ? '' : null); }}>
                        <Plus className="h-4 w-4" />
                    </Button>
                )}
            </div>
            {list.error && <p role="alert" className="mt-2 text-xs text-[var(--error)]">{list.error.message}</p>}
            {canCreate && name !== null && (
                <form id={formId} className="mt-3 space-y-2" onSubmit={submit}>
                    <label className="block text-sm font-medium">Board name
                        <input autoFocus required maxLength={PLATFORM_LIMITS.pinterest.boardName.max}
                            value={name} disabled={create.isPending} onChange={e => setName(e.target.value)}
                            className="mt-1 w-full rounded-lg border border-[var(--border)] bg-[var(--bg-tertiary)] px-3 py-2 text-sm outline-none focus:border-[var(--accent-gold)]" />
                    </label>
                    <p className="text-xs text-[var(--text-muted)]">This board will be public on the Pinterest profile <strong>{account.name}</strong> immediately.</p>
                    {create.error && <p role="alert" className="text-xs text-[var(--error)]">{create.error.message}</p>}
                    <div className="flex justify-end gap-2">
                        <Button size="sm" variant="ghost" disabled={create.isPending}
                            onClick={() => { setName(null); addButton.current?.focus(); }}>Cancel</Button>
                        <Button size="sm" type="submit" disabled={busy || !name.trim()} isLoading={create.isPending}>
                            {create.isPending ? 'Creating…' : 'Create board'}
                        </Button>
                    </div>
                </form>
            )}
        </SettingSection>
    );
}
