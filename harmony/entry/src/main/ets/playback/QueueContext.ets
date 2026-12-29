import { Episode } from '../model/Models';

/// 播放手动项后回到原来源。插播不会重洗随机表，也不会重播已手动排入的单集。
export class QueueContext {
  episodes: Episode[];
  index: number;
  shuffle: number[];
  cursor: number;

  constructor(episodes: Episode[], index: number, shuffle: number[] = [], cursor: number = -1) {
    this.episodes = episodes;
    this.index = index;
    this.shuffle = shuffle;
    this.cursor = cursor;
  }

  // 解析下一集时队列游标可能已经移动，撤销必须从关闭时真正听到的单集继续。
  snapshot(item: Episode): QueueContext {
    const index = this.episodes[this.index]?.id === item.id ? this.index :
      this.episodes.findIndex((e: Episode) => e.id === item.id);
    if (index < 0) return new QueueContext([item], 0);
    return new QueueContext(this.episodes.slice(), index, this.shuffle.slice(), this.shuffle.indexOf(index));
  }

  inserting(item: Episode): QueueContext {
    const before = this.episodes.slice(0, this.index + 1).filter((e: Episode) => e.id !== item.id);
    const after = this.episodes.slice(this.index + 1).filter((e: Episode) => e.id !== item.id);
    const list = before.concat([item], after);
    if (this.shuffle.length === 0) return new QueueContext(list, before.length);
    const ordered = this.shuffle.map((i: number) => this.episodes[i]);
    const order = new QueueContext(ordered, this.cursor).inserting(item);
    const positions = new Map<string, number>();
    list.forEach((e: Episode, i: number) => { positions.set(e.id, i); });
    const shuffle = order.episodes.map((e: Episode) => positions.get(e.id) ?? 0);
    return new QueueContext(list, before.length, shuffle, order.index);
  }

  following(manual: Episode[]): Episode | null {
    const reserved = new Set<string>(manual.map((e: Episode) => e.id));
    const shuffled = this.shuffle.length > 0;
    const count = shuffled ? this.shuffle.length : this.episodes.length;
    const position = shuffled ? this.cursor : this.index;
    for (let i = position + 1; i < count; i++) {
      const item = this.episodes[shuffled ? this.shuffle[i] : i];
      if (item && !reserved.has(item.id)) return item;
    }
    return null;
  }
}
