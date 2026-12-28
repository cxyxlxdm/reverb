import { Episode } from '../model/Models';

// 播放模式按 tag 落盘。预览只影响显示条数，不能改变顺序、播放模式或队列边界。
export const TAG_INBOX = 'inbox';
export const HOME_LATEST_MAX = 3;

export function playInboxEpisode(item: Episode, all: Episode[],
  play: (e: Episode, queue: Episode[], tag: string) => void): void {
  // 刷新恰好移除当前行时避免回落到首集。
  if (all.some((e: Episode) => e.id === item.id)) play(item, all, TAG_INBOX);
}
