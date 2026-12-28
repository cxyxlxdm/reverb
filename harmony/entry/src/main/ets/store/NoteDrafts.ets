import { readingKey } from './InboxReading';

export interface NoteDraft {
  key: string;
  positionMs: number;
  text: string;
}

// 按单集独立恢复，仅存本地键、原时间和正文，不保存音频地址。
export class NoteDrafts {
  private byEpisode: Map<string, NoteDraft> = new Map();

  constructor(saved: Object[]) {
    for (const item of saved) {
      if (!item) continue;
      const draft = item as NoteDraft;
      if (typeof draft.key === 'string' && typeof draft.text === 'string' &&
        draft.text.trim().length > 0 && Number.isFinite(draft.positionMs) && draft.positionMs >= 0) {
        this.byEpisode.set(draft.key, draft);
      }
    }
  }

  open(id: string, positionMs: number): NoteDraft {
    const key = readingKey(id);
    const empty: NoteDraft = { key, positionMs: Math.max(0, Math.floor(positionMs)), text: '' };
    return this.byEpisode.get(key) ?? empty;
  }

  update(id: string, positionMs: number, text: string): void {
    const key = readingKey(id);
    if (text.trim().length === 0) this.byEpisode.delete(key);
    else this.byEpisode.set(key, { key, positionMs, text });
  }

  snapshot(): NoteDraft[] {
    return Array.from(this.byEpisode.values());
  }
}
