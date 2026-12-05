import { Http } from './Http';
import { Log } from '../util/Logger';

/**
 * 小宇宙源自动换址(H320)。
 *
 * 榜单与搜索拿到的 `feed.xyzfm.space/<短码>` 对非白名单 IP 返回 HTML 拦截页;
 * 逐档往种子里补 aliases 只能覆盖内置精选,覆盖不了榜单/搜索进来的任意节目。
 * 这里把换源做成通类能力:只对小宇宙地址调用公开的
 * `cgi.getpodcast.xyz/cgi/parse?url=...` 换出 `rssgen.podwise.ai` 的公开 RSS。
 *
 * 解析接口对 UA / Referer 敏感,必须带浏览器头。它只收到一个公开 feed 地址,
 * 不带账号、标识符或收听内容(见隐私政策)。返回值必须落在白名单 host 与路径
 * 前缀内,避免把任意地址塞进 feed 抓取链。
 */
const ENDPOINT = 'https://cgi.getpodcast.xyz/cgi/parse';
const BROWSER_UA = 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 ' +
  '(KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36';
const XYZ_RE: RegExp = new RegExp('^https?://feed\\.xyzfm\\.space/.+', 'i');
const TARGET_RE: RegExp = new RegExp('^https://rssgen\\.podwise\\.ai/rss/xyz/.+', 'i');

export class FeedAliasResolver {
  private readonly cache: Map<string, string> = new Map<string, string>();

  /// 只认 `feed.xyzfm.space/<短码>`,其它源一律不碰。
  static isXyzFeed(raw: string): boolean {
    return XYZ_RE.test(raw.trim());
  }

  /// 只允许 podwise 的 xyz 转接路径;接口若哪天返回别的 host,宁可放弃也不跟随。
  static isAllowedTarget(raw: string): boolean {
    return TARGET_RE.test(raw.trim());
  }

  /// 换址失败返回 null,调用方把它当作"没有这个候选",不影响主源/种子备用源的原有链路。
  async resolve(feedUrl: string): Promise<string | null> {
    if (!FeedAliasResolver.isXyzFeed(feedUrl)) return null;
    const cached = this.cache.get(feedUrl);
    if (cached !== undefined) return cached;

    const endpoint = ENDPOINT + '?url=' + encodeURIComponent(feedUrl);
    const headers: Record<string, string> = {
      'User-Agent': BROWSER_UA,
      'Referer': 'https://getpodcast.xyz/',
      'Accept': 'application/json,text/plain,*/*'
    };
    const body = await Http.text(endpoint, 12000, headers);
    if (body === null) return null;

    let root: Record<string, Object>;
    try {
      root = JSON.parse(body) as Record<string, Object>;
    } catch (_e) {
      Log.w('Alias', `xyz 换址响应解析失败 url=${Log.endpoint(feedUrl)}`);
      return null;
    }
    const codeVal = root['code'];
    const rssVal = root['rss'];
    if (typeof codeVal !== 'number' || codeVal !== 0 ||
        typeof rssVal !== 'string' || !FeedAliasResolver.isAllowedTarget(rssVal)) {
      return null;
    }
    const rss = rssVal as string;
    this.cache.set(feedUrl, rss);
    Log.i('Alias', `xyz feed 自动换址 ${Log.endpoint(feedUrl)} → ${Log.endpoint(rss)}`);
    return rss;
  }
}
