/**
 * Pinterest-specific settings for customization panel
 */

'use client';

import { PinterestBoardPicker } from './pinterest-board-picker';
import { SettingSection } from './customization-ui';
import type { PlatformSettings } from './customization-panel';
import type { SocialAccount } from './profile-selector';

interface PinterestSettingsProps {
    account: Pick<SocialAccount, 'id' | 'name'>;
    settings: PlatformSettings;
    onSettingChange: <K extends keyof PlatformSettings>(key: K, value: PlatformSettings[K]) => void;
}

/**
 * Pinterest-specific settings section
 * Why: Pinterest requires pin title, link, and board selection
 */
export function PinterestSettings({
    account,
    settings,
    onSettingChange,
}: PinterestSettingsProps) {
    return (
        <>
            {/* Pin Title */}
            <SettingSection title="Pin title">
                <input
                    type="text"
                    value={settings.pinTitle || ''}
                    onChange={(e) => onSettingChange('pinTitle', e.target.value)}
                    placeholder="Enter pin title..."
                    maxLength={100}
                    className="w-full rounded-lg border border-[var(--border)] bg-[var(--bg-tertiary)] px-3 py-2 text-sm outline-none focus:border-[var(--accent-gold)]"
                />
                <div className="mt-1 text-xs text-[var(--text-muted)]">
                    {(settings.pinTitle || '').length} / 100
                </div>
            </SettingSection>

            {/* Pin Link */}
            <SettingSection title="Pin link" subtitle="Destination URL when pin is clicked">
                <input
                    type="url"
                    value={settings.pinLink || ''}
                    onChange={(e) => onSettingChange('pinLink', e.target.value)}
                    placeholder="https://example.com/product"
                    className="w-full rounded-lg border border-[var(--border)] bg-[var(--bg-tertiary)] px-3 py-2 text-sm outline-none focus:border-[var(--accent-gold)]"
                />
            </SettingSection>

            <PinterestBoardPicker key={account.id} account={account} boardId={settings.boardId}
                onChange={id => onSettingChange('boardId', id)} />
        </>
    );
}
