import { JsonFile } from './JsonFile';
import { Log } from '../util/Logger';

/// 登录态快照。`cookie` 是拼好的请求头值(如 `SESSDATA=…; bili_jct=…`)。
export class BiliAuth {
  readonly cookie: string;
  readonly mid: string;
  readonly uname: string;
  readonly face: string;
  readonly savedAt: number;

  constructor(cookie: string, mid: string, uname: string, face: string, savedAt: number) {
    this.cookie = cookie;
    this.mid = mid;
    this.uname = uname;
    this.face = face;
    this.savedAt = savedAt;
  }
}

class StoredBiliAuth {
  cookie: string;
  mid: string;
  uname: string;
  face: string;
  savedAt: number;

  constructor(cookie: string, mid: string, uname: string, face: string, savedAt: number) {
    this.cookie = cookie;
    this.mid = mid;
    this.uname = uname;
    this.face = face;
    this.savedAt = savedAt;
  }
}

/**
 * B 站账号登录态账本:`bilibili_auth.json`。与 Android `BilibiliAuthStore.kt` 同一口径。
 *
 *  1. **只存本机、不进任何备份**(`BackupManager` 不导出它;系统备份也不含应用私有 JSON 之外的东西)。
 *  2. **只发给 B 站自己的接口域**(由 `BilibiliSource` 拼进请求头)。
 *  3. **日志只记 mid 与昵称,不记 Cookie** —— `SESSDATA` 等同于登录口令。
 *
 * 单例:`BilibiliSource` 与 UI 读同一个实例,避免「一边已登录、另一边还是未登录」。
 */
export class BilibiliAuthStore {
  private static readonly FILE = 'bilibili_auth.json';
  private static instance: BilibiliAuthStore | null = null;

  private mem: BiliAuth | null = null;
  private loaded = false;

  static get(): BilibiliAuthStore {
    if (BilibiliAuthStore.instance === null) BilibiliAuthStore.instance = new BilibiliAuthStore();
    return BilibiliAuthStore.instance;
  }

  load(): void {
    this.loaded = true;
    const root = JsonFile.readObject(BilibiliAuthStore.FILE);
    if (root === null) {
      this.mem = null;
      return;
    }
    const cookie = root['cookie'];
    const mid = root['mid'];
    if (typeof cookie !== 'string' || cookie.length === 0) {
      this.mem = null;
      return;
    }
    if (typeof mid !== 'string' || mid.length === 0) {
      this.mem = null;
      return;
    }
    const uname = root['uname'];
    const face = root['face'];
    const savedAt = root['savedAt'];
    this.mem = new BiliAuth(
      cookie,
      mid,
      typeof uname === 'string' ? uname : '',
      typeof face === 'string' ? face : '',
      typeof savedAt === 'number' ? savedAt : 0
    );
  }

  current(): BiliAuth | null {
    if (!this.loaded) this.load();
    return this.mem;
  }

  cookieHeader(): string {
    const a = this.current();
    return a === null ? '' : a.cookie;
  }

  currentMid(): string {
    const a = this.current();
    return a === null ? '' : a.mid;
  }

  save(cookie: string, mid: string, uname: string, face: string): void {
    if (cookie.length === 0 || mid.length === 0) return;
    const auth = new BiliAuth(cookie.trim(), mid.trim(), uname, face, Date.now());
    this.mem = auth;
    this.loaded = true;
    JsonFile.writeJson(BilibiliAuthStore.FILE,
      new StoredBiliAuth(auth.cookie, auth.mid, auth.uname, auth.face, auth.savedAt));
    Log.i('BiliAuth', `save mid=${mid} uname=${uname}`);
  }

  clear(): void {
    this.mem = null;
    this.loaded = true;
    JsonFile.writeJson(BilibiliAuthStore.FILE, new StoredBiliAuth('', '', '', '', 0));
    Log.i('BiliAuth', 'clear');
  }
}
