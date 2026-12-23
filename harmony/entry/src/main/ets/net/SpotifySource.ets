import { Http, HttpResult, J } from './Http';
import { Log } from '../util/Logger';
import { SpotifyAuthStore, SpotifyAuth } from '../store/SpotifyAuthStore';

export class SpotifyShow {
  readonly id: string;
  readonly name: string;
  readonly publisher: string;
  readonly description: string;
  readonly imageUrl: string;
  readonly externalUrl: string;

  constructor(id: string, name: string, publisher: string, description: string,
    imageUrl: string, externalUrl: string) {
    this.id = id;
    this.name = name;
    this.publisher = publisher;
    this.description = description;
    this.imageUrl = imageUrl;
    this.externalUrl = externalUrl;
  }
}

export class SpotifyEpisode {
  readonly id: string;
  readonly showId: string;
  readonly showName: string;
  readonly title: string;
  readonly description: string;
  readonly releaseDate: string;
  readonly durationSec: number;
  readonly imageUrl: string;
  readonly externalUrl: string;

  constructor(id: string, showId: string, showName: string, title: string, description: string,
    releaseDate: string, durationSec: number, imageUrl: string, externalUrl: string) {
    this.id = id;
    this.showId = showId;
    this.showName = showName;
    this.title = title;
    this.description = description;
    this.releaseDate = releaseDate;
    this.durationSec = durationSec;
    this.imageUrl = imageUrl;
    this.externalUrl = externalUrl;
  }
}

export class SpotifyShowPage {
  readonly shows: SpotifyShow[];
  readonly total: number;
  readonly hasMore: boolean;
  readonly nextOffset: number;

  constructor(shows: SpotifyShow[], total: number, hasMore: boolean, nextOffset: number) {
    this.shows = shows;
    this.total = total;
    this.hasMore = hasMore;
    this.nextOffset = nextOffset;
  }
}

export class SpotifyEpisodePage {
  readonly episodes: SpotifyEpisode[];
  readonly total: number;
  readonly hasMore: boolean;
  readonly nextOffset: number;

  constructor(episodes: SpotifyEpisode[], total: number, hasMore: boolean, nextOffset: number) {
    this.episodes = episodes;
    this.total = total;
    this.hasMore = hasMore;
    this.nextOffset = nextOffset;
  }
}

export class SpotifySearchResult {
  readonly shows: SpotifyShow[];
  readonly episodes: SpotifyEpisode[];
  readonly hasMore: boolean;
  readonly nextOffset: number;

  constructor(shows: SpotifyShow[], episodes: SpotifyEpisode[], hasMore: boolean, nextOffset: number) {
    this.shows = shows;
    this.episodes = episodes;
    this.hasMore = hasMore;
    this.nextOffset = nextOffset;
  }
}

export class SpotifyAuthRequest {
  readonly url: string;
  readonly verifier: string;
  readonly state: string;

  constructor(url: string, verifier: string, state: string) {
    this.url = url;
    this.verifier = verifier;
    this.state = state;
  }
}

export class SpotifyCallback {
  readonly code: string;
  readonly state: string;
  readonly error: string;

  constructor(code: string, state: string, error: string) {
    this.code = code;
    this.state = state;
    this.error = error;
  }
}

/**
 * Spotify Web API 客户端(1.1.9)。与 Android `SpotifySource.kt` 同一口径。
 *
 * 授权走 OAuth 2.0 授权码 + PKCE(公开客户端,无 client secret),回调地址
 * `reverb-spotify://callback`。token 只存本机 `spotify_auth.json`,只发给
 * `accounts.spotify.com` 与 `api.spotify.com`。
 *
 * 平台边界(不是没做完):
 *  1. Client ID 需要每个应用自己的;仓库不内置,未登录时面板里让用户填。
 *  2. Spotify Web API 不提供完整单集音频流,单集点击交给系统在 Spotify 打开。
 */
export class SpotifySource {
  private static readonly API: string = 'https://api.spotify.com/v1';
  private static readonly AUTH: string = 'https://accounts.spotify.com';
  private static readonly UA: string = 'Reverb/1.1.9';
  static readonly REDIRECT_URI: string = 'reverb-spotify://callback';
  static readonly SCOPES: string = 'user-library-read user-read-private';

  // ---------------------------------------------------------------- PKCE 纯函数

  static newVerifier(): string {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    let out = '';
    for (let i = 0; i < 64; i++) {
      out += alphabet.charAt(Math.floor(Math.random() * alphabet.length));
    }
    return out;
  }

  static newState(): string {
    let out = '';
    for (let i = 0; i < 32; i++) {
      out += '0123456789abcdef'.charAt(Math.floor(Math.random() * 16));
    }
    return out;
  }

  /// S256: BASE64URL(SHA-256(verifier)) 无填充。纯函数,单测可直接跑。
  static challenge(verifier: string): string {
    return SpotifySource.base64Url(SpotifySource.sha256(SpotifySource.utf8(verifier)));
  }

  static buildAuthUrl(clientId: string, redirectUri: string = SpotifySource.REDIRECT_URI): SpotifyAuthRequest {
    const verifier = SpotifySource.newVerifier();
    const state = SpotifySource.newState();
    const url = `${SpotifySource.AUTH}/authorize?response_type=code` +
      `&client_id=${Http.encode(clientId)}` +
      `&redirect_uri=${Http.encode(redirectUri)}` +
      `&scope=${Http.encode(SpotifySource.SCOPES)}` +
      `&state=${Http.encode(state)}` +
      `&code_challenge_method=S256` +
      `&code_challenge=${Http.encode(SpotifySource.challenge(verifier))}`;
    return new SpotifyAuthRequest(url, verifier, state);
  }

  /// 回调地址里取 code / state / error。
  static parseCallback(url: string): SpotifyCallback {
    const qIdx = url.indexOf('?');
    const query = qIdx >= 0 ? url.substring(qIdx + 1) : '';
    let code = '';
    let state = '';
    let error = '';
    const parts = query.split('&');
    for (let i = 0; i < parts.length; i++) {
      const p = parts[i];
      const eq = p.indexOf('=');
      const k = eq >= 0 ? p.substring(0, eq) : p;
      const v = eq >= 0 ? p.substring(eq + 1) : '';
      let decoded = v;
      try {
        decoded = decodeURIComponent(v);
      } catch (e) {
        decoded = v;
      }
      if (k === 'code') code = decoded;
      else if (k === 'state') state = decoded;
      else if (k === 'error') error = decoded;
    }
    return new SpotifyCallback(code, state, error);
  }

  private static utf8(s: string): number[] {
    const out: number[] = [];
    for (let i = 0; i < s.length; i++) {
      let c = s.charCodeAt(i);
      if (c < 0x80) {
        out.push(c);
      } else if (c < 0x800) {
        out.push(0xc0 | (c >> 6), 0x80 | (c & 0x3f));
      } else {
        out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f));
      }
    }
    return out;
  }

  /// 标准 SHA-256(手写同步版,理由同 BilibiliWbi 的 MD5:单测要能脱离系统能力跑)。
  static sha256(msg: number[]): number[] {
    const K: number[] = [
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ];
    const H: number[] = [
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
      0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    ];
    const bitLen = msg.length * 8;
    const data = msg.slice();
    data.push(0x80);
    while (data.length % 64 !== 56) data.push(0);
    // 长度用 64 位大端写入(高 32 位在前;字符串长度远小于 2^32 位,高位为 0)
    const hi = Math.floor(bitLen / 0x100000000);
    data.push((hi >>> 24) & 0xff, (hi >>> 16) & 0xff, (hi >>> 8) & 0xff, hi & 0xff);
    data.push((bitLen >>> 24) & 0xff, (bitLen >>> 16) & 0xff, (bitLen >>> 8) & 0xff, bitLen & 0xff);

    const rotr = (x: number, n: number): number => ((x >>> n) | (x << (32 - n))) >>> 0;
    for (let off = 0; off < data.length; off += 64) {
      const w: number[] = [];
      for (let i = 0; i < 64; i++) w.push(0);
      for (let i = 0; i < 16; i++) {
        const j = off + i * 4;
        w[i] = ((data[j] << 24) | (data[j + 1] << 16) | (data[j + 2] << 8) | data[j + 3]) >>> 0;
      }
      for (let i = 16; i < 64; i++) {
        const s0 = (rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3)) >>> 0;
        const s1 = (rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10)) >>> 0;
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
      }
      let a = H[0];
      let b = H[1];
      let c = H[2];
      let d = H[3];
      let e = H[4];
      let f = H[5];
      let g = H[6];
      let h = H[7];
      for (let i = 0; i < 64; i++) {
        const S1 = (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) >>> 0;
        const ch = ((e & f) ^ ((~e) & g)) >>> 0;
        const t1 = (h + S1 + ch + K[i] + w[i]) >>> 0;
        const S0 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) >>> 0;
        const maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
        const t2 = (S0 + maj) >>> 0;
        h = g;
        g = f;
        f = e;
        e = (d + t1) >>> 0;
        d = c;
        c = b;
        b = a;
        a = (t1 + t2) >>> 0;
      }
      H[0] = (H[0] + a) >>> 0;
      H[1] = (H[1] + b) >>> 0;
      H[2] = (H[2] + c) >>> 0;
      H[3] = (H[3] + d) >>> 0;
      H[4] = (H[4] + e) >>> 0;
      H[5] = (H[5] + f) >>> 0;
      H[6] = (H[6] + g) >>> 0;
      H[7] = (H[7] + h) >>> 0;
    }
    const out: number[] = [];
    for (let i = 0; i < 8; i++) {
      out.push((H[i] >>> 24) & 0xff, (H[i] >>> 16) & 0xff, (H[i] >>> 8) & 0xff, H[i] & 0xff);
    }
    return out;
  }

  /// URL 安全的 Base64(无填充)。
  static base64Url(bytes: number[]): string {
    const table = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    let out = '';
    for (let i = 0; i < bytes.length; i += 3) {
      const b0 = bytes[i];
      const has1 = i + 1 < bytes.length;
      const has2 = i + 2 < bytes.length;
      const b1 = has1 ? bytes[i + 1] : 0;
      const b2 = has2 ? bytes[i + 2] : 0;
      out += table.charAt(b0 >> 2);
      out += table.charAt(((b0 & 3) << 4) | (b1 >> 4));
      if (has1) out += table.charAt(((b1 & 15) << 2) | (b2 >> 6));
      if (has2) out += table.charAt(b2 & 63);
    }
    return out;
  }

  // ---------------------------------------------------------------- 实例

  private store: SpotifyAuthStore;

  constructor(store: SpotifyAuthStore = SpotifyAuthStore.get()) {
    this.store = store;
  }

  beginAuth(): SpotifyAuthRequest | null {
    const clientId = this.store.currentClientId();
    if (clientId.length === 0) return null;
    return SpotifySource.buildAuthUrl(clientId);
  }

  async exchangeCode(code: string, verifier: string): Promise<boolean> {
    const clientId = this.store.currentClientId();
    if (clientId.length === 0 || code.length === 0 || verifier.length === 0) return false;
    const json = await this.postToken({
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': SpotifySource.REDIRECT_URI,
      'client_id': clientId,
      'code_verifier': verifier
    });
    if (json === null) return false;
    const access = J.str(json, 'access_token');
    const refresh = J.str(json, 'refresh_token');
    const expires = J.num(json, 'expires_in');
    if (access.length === 0 || refresh.length === 0) return false;
    const profile = await this.fetchProfileWithToken(access);
    this.store.saveTokens(
      access,
      refresh,
      expires > 0 ? expires : 3600,
      profile === null ? '' : profile.userId,
      profile === null ? '' : profile.displayName,
      profile === null ? '' : profile.imageUrl
    );
    Log.i('Spotify', `login ok userId=${profile === null ? '' : profile.userId}`);
    return true;
  }

  private async postToken(form: Record<string, string>): Promise<Record<string, Object> | null> {
    const res = await Http.postForm(`${SpotifySource.AUTH}/api/token`, form,
      { 'User-Agent': SpotifySource.UA });
    if (res === null || res.code < 200 || res.code > 299 || res.body.length === 0) {
      Log.w('Spotify', `token http ${res === null ? 0 : res.code}`);
      return null;
    }
    try {
      return JSON.parse(res.body) as Record<string, Object>;
    } catch (e) {
      return null;
    }
  }

  private async fetchProfileWithToken(access: string): Promise<SpotifyProfile | null> {
    const r = await this.getJsonWithToken(`${SpotifySource.API}/me`, access);
    if (r === null) return null;
    return SpotifySource.parseProfile(r);
  }

  private static parseProfile(o: Record<string, Object>): SpotifyProfile {
    const id = J.str(o, 'id');
    const dn = J.str(o, 'display_name');
    const imgs = J.arr(o, 'images');
    let img = '';
    if (imgs.length > 0) {
      const first = J.asObj(imgs[0]);
      img = J.str(first, 'url');
    }
    return new SpotifyProfile(id, dn.length > 0 ? dn : id, img);
  }

  async fetchProfile(): Promise<SpotifyProfile | null> {
    const data = await this.getJson(`${SpotifySource.API}/me`);
    return data === null ? null : SpotifySource.parseProfile(data);
  }

  /// 刷新或返回可用的 access token。失败清空登录态。
  private async ensureAccessToken(force: boolean = false): Promise<string | null> {
    const auth: SpotifyAuth | null = this.store.current();
    if (auth === null) return null;
    const now = Date.now();
    if (!force && auth.accessToken.length > 0 && auth.expiresAt - now > 60000) {
      return auth.accessToken;
    }
    const clientId = this.store.currentClientId();
    if (clientId.length === 0 || auth.refreshToken.length === 0) return null;
    const json = await this.postToken({
      'grant_type': 'refresh_token',
      'refresh_token': auth.refreshToken,
      'client_id': clientId
    });
    const access = json === null ? '' : J.str(json, 'access_token');
    if (access.length === 0) {
      Log.w('Spotify', 'refresh failed');
      this.store.clear();
      return null;
    }
    this.store.updateTokens(access, json === null ? '' : J.str(json, 'refresh_token'),
      json === null ? 3600 : J.num(json, 'expires_in'));
    return access;
  }

  private async getJsonWithToken(url: string, token: string): Promise<Record<string, Object> | null> {
    const res: HttpResult = await Http.fetchText(url, {
      'User-Agent': SpotifySource.UA,
      'Authorization': `Bearer ${token}`
    });
    if (!res.ok || res.body.length === 0) return null;
    try {
      return JSON.parse(res.body) as Record<string, Object>;
    } catch (e) {
      return null;
    }
  }

  private async getJson(url: string): Promise<Record<string, Object> | null> {
    for (let attempt = 0; attempt < 2; attempt++) {
      const token = await this.ensureAccessToken(attempt > 0);
      if (token === null) return null;
      const res = await Http.fetchText(url, {
        'User-Agent': SpotifySource.UA,
        'Authorization': `Bearer ${token}`
      });
      if (res.code === 401 && attempt === 0) continue;
      if (!res.ok || res.body.length === 0) {
        Log.w('Spotify', `http ${res.code} endpoint=${Log.endpoint(url)}`);
        return null;
      }
      try {
        return JSON.parse(res.body) as Record<string, Object>;
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- 接口

  async fetchSavedShows(offset: number = 0, limit: number = 50): Promise<SpotifyShowPage | null> {
    const root = await this.getJson(`${SpotifySource.API}/me/shows?limit=${limit}&offset=${offset}`);
    if (root === null) return null;
    const arr = J.arr(root, 'items');
    const shows: SpotifyShow[] = [];
    for (let i = 0; i < arr.length; i++) {
      const item = J.asObj(arr[i]);
      const show = J.obj(item, 'show');
      const parsed = SpotifySource.parseShow(show);
      if (parsed !== null) shows.push(parsed);
    }
    const total = J.num(root, 'total');
    const next = J.str(root, 'next');
    const hasMore = next.length > 0 && shows.length > 0;
    Log.i('Spotify', `saved shows offset=${offset} count=${shows.length} total=${total}`);
    return new SpotifyShowPage(shows, total > 0 ? total : shows.length, hasMore,
      hasMore ? offset + shows.length : -1);
  }

  async fetchShowEpisodes(showId: string, showName: string = '', offset: number = 0,
    limit: number = 20): Promise<SpotifyEpisodePage | null> {
    if (showId.length === 0) return null;
    const root = await this.getJson(
      `${SpotifySource.API}/shows/${showId}/episodes?limit=${limit}&offset=${offset}&market=from_token`);
    if (root === null) return null;
    const arr = J.arr(root, 'items');
    const fallback = new SpotifyShow(showId, showName, '', '', '',
      `https://open.spotify.com/show/${showId}`);
    const out: SpotifyEpisode[] = [];
    for (let i = 0; i < arr.length; i++) {
      const parsed = SpotifySource.parseEpisode(J.asObj(arr[i]), fallback);
      if (parsed !== null) out.push(parsed);
    }
    const total = J.num(root, 'total');
    const next = J.str(root, 'next');
    const hasMore = next.length > 0 && out.length > 0;
    return new SpotifyEpisodePage(out, total > 0 ? total : out.length, hasMore,
      hasMore ? offset + out.length : -1);
  }

  /// 最新动态:收藏节目各取最近两集,按发布日期倒序合并。
  /// Spotify 没有关注动态流接口,这是最接近的合成方式;最多取 limitShows 档节目。
  async fetchLatestFeed(limitShows: number = 60): Promise<SpotifyEpisode[]> {
    const shows: SpotifyShow[] = [];
    let offset = 0;
    while (shows.length < limitShows) {
      const page = await this.fetchSavedShows(offset, 50);
      if (page === null) break;
      for (let i = 0; i < page.shows.length; i++) shows.push(page.shows[i]);
      if (!page.hasMore || page.shows.length === 0) break;
      offset = page.nextOffset;
    }
    if (shows.length === 0) return [];
    const picked = shows.slice(0, limitShows);
    const lists: SpotifyEpisode[][] = [];
    // 4 路一批并发,避免一次把接口打爆;单档失败跳过。
    for (let i = 0; i < picked.length; i += 4) {
      const batch = picked.slice(i, i + 4);
      const jobs: Promise<SpotifyEpisode[]>[] = [];
      for (let j = 0; j < batch.length; j++) {
        const show = batch[j];
        jobs.push(this.latestOfShow(show));
      }
      const results = await Promise.all(jobs);
      for (let j = 0; j < results.length; j++) lists.push(results[j]);
    }
    const merged: SpotifyEpisode[] = [];
    const seen = new Set<string>();
    for (let i = 0; i < lists.length; i++) {
      for (let j = 0; j < lists[i].length; j++) {
        const ep = lists[i][j];
        if (!seen.has(ep.id)) {
          seen.add(ep.id);
          merged.push(ep);
        }
      }
    }
    merged.sort((a: SpotifyEpisode, b: SpotifyEpisode): number =>
      a.releaseDate < b.releaseDate ? 1 : (a.releaseDate > b.releaseDate ? -1 : 0));
    Log.i('Spotify', `latest feed shows=${picked.length} episodes=${merged.length}`);
    return merged;
  }

  private async latestOfShow(show: SpotifyShow): Promise<SpotifyEpisode[]> {
    try {
      const p = await this.fetchShowEpisodes(show.id, show.name, 0, 2);
      if (p === null) return [];
      return p.episodes;
    } catch (e) {
      return [];
    }
  }

  async search(query: string, offset: number = 0): Promise<SpotifySearchResult | null> {
    const q = query.trim();
    if (q.length === 0) return new SpotifySearchResult([], [], false, -1);
    const root = await this.getJson(
      `${SpotifySource.API}/search?q=${Http.encode(q)}&type=show,episode&limit=20&offset=${offset}`);
    if (root === null) return null;
    const showsObj = J.obj(root, 'shows');
    const epsObj = J.obj(root, 'episodes');
    const shows: SpotifyShow[] = [];
    const sItems = J.arr(showsObj, 'items');
    for (let i = 0; i < sItems.length; i++) {
      const parsed = SpotifySource.parseShow(J.asObj(sItems[i]));
      if (parsed !== null) shows.push(parsed);
    }
    const episodes: SpotifyEpisode[] = [];
    const eItems = J.arr(epsObj, 'items');
    for (let i = 0; i < eItems.length; i++) {
      const parsed = SpotifySource.parseEpisode(J.asObj(eItems[i]), null);
      if (parsed !== null) episodes.push(parsed);
    }
    const hasMore = J.str(showsObj, 'next').length > 0 || J.str(epsObj, 'next').length > 0;
    const any = shows.length > 0 || episodes.length > 0;
    Log.i('Spotify', `search shows=${shows.length} episodes=${episodes.length} hasMore=${hasMore}`);
    return new SpotifySearchResult(shows, episodes, hasMore && any, hasMore ? offset + 20 : -1);
  }

  // ---------------------------------------------------------------- 解析

  static parseShow(o: Record<string, Object> | null): SpotifyShow | null {
    if (o === null) return null;
    const id = J.str(o, 'id');
    if (id.length === 0) return null;
    const imgs = J.arr(o, 'images');
    const img = imgs.length > 0 ? J.str(J.asObj(imgs[0]), 'url') : '';
    const extObj = J.obj(o, 'external_urls');
    let ext = J.str(extObj, 'spotify');
    if (ext.length === 0) ext = `https://open.spotify.com/show/${id}`;
    return new SpotifyShow(id, J.str(o, 'name'), J.str(o, 'publisher'), J.str(o, 'description'),
      img, ext);
  }

  static parseEpisode(o: Record<string, Object> | null, fallbackShow: SpotifyShow | null): SpotifyEpisode | null {
    if (o === null) return null;
    const id = J.str(o, 'id');
    if (id.length === 0) return null;
    const show = J.obj(o, 'show');
    let showId = J.str(show, 'id');
    if (showId.length === 0 && fallbackShow !== null) showId = fallbackShow.id;
    let showName = J.str(show, 'name');
    if (showName.length === 0 && fallbackShow !== null) showName = fallbackShow.name;
    let img = '';
    const imgs = J.arr(o, 'images');
    if (imgs.length > 0) img = J.str(J.asObj(imgs[0]), 'url');
    if (img.length === 0) {
      const sImgs = J.arr(show, 'images');
      if (sImgs.length > 0) img = J.str(J.asObj(sImgs[0]), 'url');
    }
    if (img.length === 0 && fallbackShow !== null) img = fallbackShow.imageUrl;
    const extObj = J.obj(o, 'external_urls');
    let ext = J.str(extObj, 'spotify');
    if (ext.length === 0) ext = `https://open.spotify.com/episode/${id}`;
    return new SpotifyEpisode(id, showId, showName, J.str(o, 'name'), J.str(o, 'description'),
      J.str(o, 'release_date'), Math.floor(J.num(o, 'duration_ms') / 1000), img, ext);
  }
}

export class SpotifyProfile {
  readonly userId: string;
  readonly displayName: string;
  readonly imageUrl: string;

  constructor(userId: string, displayName: string, imageUrl: string) {
    this.userId = userId;
    this.displayName = displayName;
    this.imageUrl = imageUrl;
  }
}
