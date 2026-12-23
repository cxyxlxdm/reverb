import { JsonFile } from './JsonFile';
import { Prefs } from './Prefs';
import { Log } from '../util/Logger';

/// Spotify 登录态快照。
export class SpotifyAuth {
  readonly accessToken: string;
  readonly refreshToken: string;
  readonly expiresAt: number;
  readonly userId: string;
  readonly displayName: string;
  readonly imageUrl: string;
  readonly savedAt: number;

  constructor(accessToken: string, refreshToken: string, expiresAt: number,
    userId: string, displayName: string, imageUrl: string, savedAt: number) {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
    this.expiresAt = expiresAt;
    this.userId = userId;
    this.displayName = displayName;
    this.imageUrl = imageUrl;
    this.savedAt = savedAt;
  }
}

class StoredSpotifyAuth {
  accessToken: string;
  refreshToken: string;
  expiresAt: number;
  userId: string;
  displayName: string;
  imageUrl: string;
  savedAt: number;

  constructor(a: SpotifyAuth) {
    this.accessToken = a.accessToken;
    this.refreshToken = a.refreshToken;
    this.expiresAt = a.expiresAt;
    this.userId = a.userId;
    this.displayName = a.displayName;
    this.imageUrl = a.imageUrl;
    this.savedAt = a.savedAt;
  }
}

/**
 * Spotify 账号登录态账本:`spotify_auth.json`。与 Android `SpotifyAuthStore.kt` 同一口径。
 *
 *  1. **只存本机、不进任何备份**(`BackupManager` 不导出它)。
 *  2. **只发给 Spotify 自己的接口域**(`accounts.spotify.com` / `api.spotify.com`)。
 *  3. **日志只记用户 id 与昵称,不记 token**。
 *
 * Client ID(公开的应用标识,不是机密)存 `Prefs` 的 `spotify_client_id`,退出登录不丢;
 * 授权请求的 PKCE verifier / state 也先落 Prefs,浏览器授权期间进程可能被回收。
 */
export class SpotifyAuthStore {
  private static readonly FILE = 'spotify_auth.json';
  private static readonly KEY_CLIENT_ID = 'spotify_client_id';
  private static readonly KEY_PENDING_VERIFIER = 'spotify_pending_verifier';
  private static readonly KEY_PENDING_STATE = 'spotify_pending_state';
  private static instance: SpotifyAuthStore | null = null;

  private mem: SpotifyAuth | null = null;
  private loaded = false;
  private pendingCallback: string = '';

  static get(): SpotifyAuthStore {
    if (SpotifyAuthStore.instance === null) SpotifyAuthStore.instance = new SpotifyAuthStore();
    return SpotifyAuthStore.instance;
  }

  load(): void {
    this.loaded = true;
    const root = JsonFile.readObject(SpotifyAuthStore.FILE);
    if (root === null) {
      this.mem = null;
      return;
    }
    const access = root['accessToken'];
    const refresh = root['refreshToken'];
    if (typeof access !== 'string' || access.length === 0 ||
      typeof refresh !== 'string' || refresh.length === 0) {
      this.mem = null;
      return;
    }
    const expiresAt = root['expiresAt'];
    const userId = root['userId'];
    const displayName = root['displayName'];
    const imageUrl = root['imageUrl'];
    const savedAt = root['savedAt'];
    this.mem = new SpotifyAuth(
      access,
      refresh,
      typeof expiresAt === 'number' ? expiresAt : 0,
      typeof userId === 'string' ? userId : '',
      typeof displayName === 'string' ? displayName : '',
      typeof imageUrl === 'string' ? imageUrl : '',
      typeof savedAt === 'number' ? savedAt : 0
    );
  }

  current(): SpotifyAuth | null {
    if (!this.loaded) this.load();
    return this.mem;
  }

  currentClientId(): string {
    const v = Prefs.getString(SpotifyAuthStore.KEY_CLIENT_ID, '').trim();
    return v.length > 0 ? v : SpotifyAuthStore.DEFAULT_CLIENT_ID;
  }

  saveClientId(id: string): void {
    Prefs.put(SpotifyAuthStore.KEY_CLIENT_ID, id.trim());
  }

  savePending(verifier: string, state: string): void {
    Prefs.put(SpotifyAuthStore.KEY_PENDING_VERIFIER, verifier);
    Prefs.put(SpotifyAuthStore.KEY_PENDING_STATE, state);
  }

  pendingVerifier(): string {
    return Prefs.getString(SpotifyAuthStore.KEY_PENDING_VERIFIER, '');
  }

  pendingState(): string {
    return Prefs.getString(SpotifyAuthStore.KEY_PENDING_STATE, '');
  }

  clearPending(): void {
    Prefs.put(SpotifyAuthStore.KEY_PENDING_VERIFIER, '');
    Prefs.put(SpotifyAuthStore.KEY_PENDING_STATE, '');
  }

  onCallbackUrl(url: string): void {
    this.pendingCallback = url;
  }

  /// 取走回调地址;没有时返回空串。
  takeCallback(): string {
    const v = this.pendingCallback;
    this.pendingCallback = '';
    return v;
  }

  saveTokens(access: string, refresh: string, expiresInSec: number,
    userId: string, displayName: string, imageUrl: string): void {
    if (access.length === 0 || refresh.length === 0) return;
    const auth = new SpotifyAuth(
      access.trim(),
      refresh.trim(),
      Date.now() + Math.max(0, expiresInSec) * 1000,
      userId,
      displayName,
      imageUrl,
      Date.now()
    );
    this.mem = auth;
    this.loaded = true;
    JsonFile.writeJson(SpotifyAuthStore.FILE, new StoredSpotifyAuth(auth));
    Log.i('SpotifyAuth', `save userId=${userId} name=${displayName}`);
  }

  updateTokens(access: string, refresh: string, expiresInSec: number): void {
    const cur = this.current();
    if (cur === null || access.length === 0) return;
    const auth = new SpotifyAuth(
      access.trim(),
      refresh.length > 0 ? refresh.trim() : cur.refreshToken,
      Date.now() + Math.max(0, expiresInSec) * 1000,
      cur.userId,
      cur.displayName,
      cur.imageUrl,
      Date.now()
    );
    this.mem = auth;
    this.loaded = true;
    JsonFile.writeJson(SpotifyAuthStore.FILE, new StoredSpotifyAuth(auth));
  }

  clear(): void {
    this.mem = null;
    this.loaded = true;
    JsonFile.writeJson(SpotifyAuthStore.FILE, new StoredSpotifyAuth(
      new SpotifyAuth('', '', 0, '', '', '', 0)));
    Log.i('SpotifyAuth', 'clear');
  }

  /// 可选的构建期内置 Client ID(公开标识)。留空时由用户在面板里填写。
  static readonly DEFAULT_CLIENT_ID: string = '';
}
