import type common from '@ohos.app.ability.common';
import util from '@ohos.util';
import { Podcast } from '../model/Models';
import { Codec } from './Codec';
import { J } from '../net/Http';
import { Log } from '../util/Logger';

/// 随包内置的精选清单(`resources/rawfile/seed_podcasts.json`,由 `shared/seed/gen-seed.py` 生成)。
///
/// 解决的问题:首次安装、清过缓存、或全程无网时,「发现」页各分类都是空白,只能干等。
/// 有了这份清单,磁盘缓存为空时先拿它顶上,首屏立刻有内容可看可点。
///
/// 它**只是兜底**:一旦 PopularCacheStore 有真实榜单就再也不用它,且**从不写入缓存**
/// —— 否则真假数据混在一起,之后无法区分"这是快照"还是"这是今天的榜"。
/// 读 rawfile 是同步的(getRawFileContentSync),50KB 量级,放在 boot 里一次读完即可。
export class SeedCatalog {
  private lists: Record<string, Podcast[]> = {};
  /// 主 feedUrl → 备用源数组。来自 rawfile/feed_alternates.json(只有映射、无内容元数据),
  /// 供主源被平台拦截时换源(H311)。与 lists 分开存,当前替代表已全部换成可达源,映射为空。
  private alternates: Record<string, string[]> = {};
  private generated: string = '';
  private loaded: boolean = false;
  private ctx: common.UIAbilityContext | null = null;

  /// boot 里只记下上下文,**不读文件** —— 真正装载推迟到第一次 get()。
  /// 原先在 boot 同步读 50KB + JSON.parse,和其他几个 store 的同步读叠在一起拖慢首帧;
  /// 而这份数据只在"热榜缓存为空"时才用得上,绝大多数启动压根不需要。
  attach(ctx: common.UIAbilityContext): void {
    this.ctx = ctx;
  }

  /// 从 rawfile 装载(惰性,首次 get 时触发)。失败一律退化为空,不影响发现页联网路径。
  private load(): void {
    if (this.loaded) return;
    this.loaded = true;
    const ctx = this.ctx;
    if (ctx === null) return;
    try {
      const bytes = ctx.resourceManager.getRawFileContentSync('seed_podcasts.json');
      const text = new util.TextDecoder('utf-8').decodeToString(bytes);
      const root = JSON.parse(text) as Record<string, Object>;
      this.generated = J.str(root, 'generatedAt');
      const listsObj = J.obj(root, 'lists');
      if (listsObj === null) {
        Log.w('Seed', '内置清单缺少 lists 段');
        return;
      }
      const keys = Object.keys(listsObj);
      let total = 0;
      for (let i = 0; i < keys.length; i++) {
        const raw = listsObj[keys[i]];
        if (!Array.isArray(raw)) continue;
        const a = raw as Object[];
        const list: Podcast[] = [];
        for (let j = 0; j < a.length; j++) {
          const p = Codec.podcastFromJson(J.asObj(a[j]));
          if (p.feedUrl.length > 0) list.push(p);
        }
        if (list.length > 0) {
          this.lists[keys[i]] = list;
          total += list.length;
        }
      }
      Log.i('Seed', `内置清单就绪 ${keys.length} 组 / ${total} 条 生成于 ${this.generated}`);
    } catch (e) {
      // rawfile 缺失或格式变化不该让发现页崩
      Log.w('Seed', `内置清单装载失败 ${(e as Error).message}`);
    }
    // 候选源映射是另一份独立文件 —— 即使完整清单缺失,换源能力仍要在。
    try {
      const bytes = ctx.resourceManager.getRawFileContentSync('feed_alternates.json');
      const text = new util.TextDecoder('utf-8').decodeToString(bytes);
      const root = JSON.parse(text) as Record<string, Object>;
      for (const key of Object.keys(root)) {
        const v = root[key];
        if (Array.isArray(v)) {
          this.alternates[key] = v.filter((s: Object) => typeof s === 'string') as string[];
        }
      }
      Log.i('Seed', `候选源映射就绪 ${Object.keys(this.alternates).length} 条`);
    } catch (e) {
      Log.w('Seed', `候选源映射缺失或装载失败 ${(e as Error).message}`);
    }
  }

  /// 该地区+分类的内置清单;没有则空。genreId 为 0 表示综合推荐(与 repository 一致)。
  get(genreId: number, region: string): Podcast[] {
    this.load();
    const v = this.lists[`${SeedCatalog.seedRegion(region)}:${genreId > 0 ? genreId : 0}`];
    return v === undefined ? [] : v;
  }

  /// 清单生成日期(yyyy-MM-dd)。
  generatedAt(): string {
    this.load();
    return this.generated;
  }

  /// 按地址反查该节目的**可请求**候选源(H311/H318)。榜单/搜索解析出的 Podcast 不带
  /// altFeeds,换源时统一从这份映射查。映射里既有主 feedUrl,也有小宇宙原始地址作别名
  /// —— 后者指向替换源,否则从 Apple 榜单点进去只能报「数据源暂不可用」。
  /// 小宇宙地址本身一律不出现在返回值里:它对非白名单 IP 只返回拦截页,当候选纯属白等。
  altFeeds(forFeed: string): string[] {
    this.load();
    const direct = this.alternates[forFeed];
    if (direct === undefined) return [];
    return direct.filter((u: string) => !SeedCatalog.isLowPriority(u) && u !== forFeed);
  }

  /// 小宇宙主源:有 IP ACL,不在白名单的网络拿到的是 HTML 拦截页(见 H314/H317)。
  private static isLowPriority(raw: string): boolean {
    const i = raw.indexOf('://');
    const rest = i < 0 ? raw : raw.substring(i + 3);
    const host = rest.split('/')[0].split('?')[0].toLowerCase();
    return host === 'feed.xyzfm.space';
  }

  /// 种子只打包 cn / us 两份榜单。只有用户明确选择中国内地才落到 cn,
  /// 香港 / 台湾 / 澳门及其它地区一律落到 us,不再把繁体地区自动当中文内容。
  private static seedRegion(region: string): string {
    const r = region.toLowerCase();
    return r === 'cn' ? 'cn' : 'us';
  }
}
