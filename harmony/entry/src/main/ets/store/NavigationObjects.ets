import util from '@ohos.util';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { Podcast } from '../model/Models';
import { JsonFile } from './JsonFile';
import { NavStore } from './NavigationLayout';

export function channelKey(feed: string): string {
  if (!feed) return '';
  try {
    const md = cryptoFramework.createMd('SHA256');
    md.updateSync({ data: new util.TextEncoder().encodeInto(feed) } as cryptoFramework.DataBlob);
    const bytes = md.digestSync().data;
    let id = 'channel:';
    for (let i = 0; i < bytes.length; i++) id += bytes[i].toString(16).padStart(2, '0');
    return id;
  } catch (_) { return ''; }
}
interface Identity { name: string; id: string; }
interface Shelf { tags: Record<string, string[]>; lists: Identity[]; }

export function reconcileLists(tags: Record<string, string[]>, old: Identity[],
  from: string = '', to: string = ''): Identity[] {
  const names = new Set<string>();
  Object.keys(tags).forEach((song: string) => {
    tags[song].forEach((name: string) => { if (name && name !== '*') names.add(name); });
  });
  const result: Identity[] = [];
  names.forEach((name: string) => {
    const prior = old.find((item: Identity) => item.name === (name === to ? from : name));
    const value: Identity = { name: name, id: prior?.id ?? 'playlist:' + util.generateRandomUUID(true).toLowerCase() };
    result.push(value);
  });
  return result;
}

// 身份与成员一次写入同一个文件，不在布局中存名称、路径、订阅地址。
export class NavigationObjects {
  static channels: Map<string, Podcast> = new Map();
  static lists: Identity[] = [];
  private static readable: boolean = true;
  static setChannels(items: Podcast[]): void {
    const map = new Map<string, Podcast>();
    items.forEach((p: Podcast) => {
      const id = channelKey(p.feedUrl);
      if (id) map.set(id,p);
    });
    NavigationObjects.channels = map;
  }
  static load(): Record<string, string[]> {
    try {
      const text = JsonFile.readText('music_lists.json');
      if (text === null) return {};
      const raw = JSON.parse(text) as Shelf;
      const tags = Array.isArray(raw.lists) && raw.tags && !Array.isArray(raw.tags) ?
        raw.tags : JSON.parse(text) as Record<string, string[]>;
      NavigationObjects.lists = reconcileLists(tags, tags === raw.tags ? raw.lists : []);
      NavigationObjects.readable = true;
      return tags;
    } catch (_) {
      NavigationObjects.readable = false;
      return {};
    }
  }
  static save(tags: Record<string, string[]>, from: string = '', to: string = ''): boolean {
    if (!NavigationObjects.readable) return false;
    const old = NavigationObjects.lists;
    const lists = reconcileLists(tags,old,from,to);
    const data: Shelf = { tags: tags, lists: lists };
    const text = JSON.stringify(data);
    JsonFile.writeText('music_lists.json',text);
    if (JsonFile.readText('music_lists.json') !== text) return false;
    NavigationObjects.lists = lists;
    const removed = old.filter((item: Identity) => !lists.some((next: Identity) => item.id === next.id));
    if (removed.length) NavStore.removeObjects(removed.map((item: Identity) => item.id));
    if (from) NavStore.notify();
    return true;
  }
  static playlistName(id: string): string {
    return NavigationObjects.lists.find((item: Identity) => item.id === id)?.name ?? '';
  }
  static id(name: string): string {
    return NavigationObjects.lists.find((item: Identity) => item.name === name)?.id ?? '';
  }
  static rename(tags: Record<string, string[]>, from: string, to: string): Record<string, string[]> | null {
    if (!from || !to || to.length > 80 || to === '*' || NavigationObjects.id(to)) return null;
    const next: Record<string, string[]> = {};
    Object.keys(tags).forEach((song: string) => {
      next[song] = tags[song].map((key: string) => key === from ? to : key);
    });
    return NavigationObjects.save(next,from,to) ? next : null;
  }
}
