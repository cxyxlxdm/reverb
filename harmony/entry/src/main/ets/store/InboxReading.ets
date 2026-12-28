import { Episode } from '../model/Models';

// 本地阅读标记无需保存订阅地址或单集链接。两个独立整数共同标识一个字符串。
export function readingKey(text: string): string {
  let a = text.length;
  let b = 5381;
  for (let i = 0; i < text.length; i++) {
    a = (a * 31 + text.charCodeAt(i)) | 0;
    b = (b * 33) ^ text.charCodeAt(i);
  }
  return 'r' + a + '_' + b;
}

export class InboxReading {
  heads: Record<string, string> = {};
  added: Set<string> = new Set<string>();
  rows: Episode[] = [];
  boundary: number = 0;

  constructor(all: Episode[], previous: Record<string, string>, feed: string, heard: Set<string>) {
    const pending = new Map<string, string[]>();
    const closed = new Set<string>();
    for (const e of all) {
      const url = e.feedUrl;
      if (closed.has(url)) continue;
      const key = readingKey(url);
      const id = readingKey(e.id);
      if (!this.heads[key]) this.heads[key] = id;
      if (!previous[key] || id === previous[key]) {
        // 首次订阅或原锚点不在截断列表时，不能把全部存档当成新增。
        const ids = pending.get(url);
        if (ids) ids.forEach((v: string) => { this.added.add(v); });
        closed.add(url);
      } else {
        const ids: string[] = pending.get(url) ?? [];
        ids.push(e.id);
        pending.set(url, ids);
      }
    }
    const older: Episode[] = [];
    for (const e of all) {
      if ((feed.length > 0 && e.feedUrl !== feed) || heard.has(e.id)) continue;
      if (this.added.has(e.id)) this.rows.push(e);
      else older.push(e);
    }
    this.boundary = this.rows.length;
    this.rows = this.rows.concat(older);
  }
}

// 只计算可见筛选结果前端插入的行，尾部补齐和不存在共同锚点的列表不推算。
export function inboxPrefixCount(before: Episode[], after: Episode[]): number {
  if (before.length === 0 || after.length === 0 || before[0].id === after[0].id) return 0;
  const ids = new Set<string>(before.map((e: Episode) => e.id));
  return Math.max(0, after.findIndex((e: Episode) => ids.has(e.id)));
}
