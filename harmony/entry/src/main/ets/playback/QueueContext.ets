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
