/** Submission intent is independent of a profile's publishing preference. */
export type PostIntent = 'save_draft' | 'schedule' | 'publish_now';

export function isPostIntent(value: unknown): value is PostIntent {
    return value === 'save_draft' || value === 'schedule' || value === 'publish_now';
}

export function resolveNewPostIntent(input: { intent?: PostIntent; scheduledAt?: string | null; autoPublish?: boolean }): PostIntent {
    return input.intent ?? (input.scheduledAt ? 'schedule' : input.autoPublish === true ? 'publish_now' : 'save_draft');
}

export function invalidIntentSchedule(intent: PostIntent, scheduledAt?: string | null): boolean {
    if (intent === 'schedule') return typeof scheduledAt !== 'string' || !Number.isFinite(Date.parse(scheduledAt));
    return scheduledAt !== undefined && scheduledAt !== null;
}
