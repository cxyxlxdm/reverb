#!/usr/bin/env python3
"""
生成内置精选订阅清单(种子清单)。

用途:三端「发现」页在**磁盘缓存为空**时(首次安装、清过缓存、或全程无网)回退展示这份
内置清单,让首屏不是空白。联网后 refreshPopular 拿到真榜单即覆盖,种子不再参与展示。

数据来源与 App 运行时**完全一致** —— Apple 官方榜单 + iTunes lookup 换 feedUrl:
  综合榜  https://rss.marketingtools.apple.com/api/v2/{region}/podcasts/top/{n}/podcasts.json
  分类榜  https://itunes.apple.com/{region}/rss/toppodcasts/limit={n}/genre={id}/json
  换详情  https://itunes.apple.com/lookup?id=...&entity=podcast&country={region}
所以这份清单是「榜单快照」,不是人工挑的私货,重跑脚本即可刷新。

用法:
    python3 gen-seed.py               # 重新抓取,覆盖 seed_podcasts.json
    python3 gen-seed.py --check       # 只校验现有清单的 feedUrl 是否仍可访问,不改文件
    python3 gen-seed.py --opml        # 只从现有清单生成官网用的 recommended.opml,不重新抓取
    python3 gen-seed.py --manual-only # 只把 MANUAL_PODCASTS 合并进现有清单,不重抓榜单

抓完记得跑 ./sync.sh 把清单分发到三端资源目录。
"""

import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

UA = "Reverb/1.0 (podcast client; seed generator)"
TIMEOUT = 20

# 小宇宙的 feed 有 IP ACL:不在白名单的网络会被 302 到 HTML 拦截页,客户端拿不到 RSS。
# 清单里不再出现 feed.xyzfm.space 主源,也不再作为候选垫底(见 H314 / H317)。
LOW_PRIO_FEED_HOSTS = ("feed.xyzfm.space",)

# Apple 中国区榜单里仍有一批节目只在小宇宙发布 feedUrl,直接写进清单就是打不开的地址。
# 2026-12-04 第二轮改为使用第三方转接源:
#   - 有原生公开 RSS 的节目继续用喜马拉雅专辑 XML;
#   - 其余全部用 GetPodcast / Podwise 的标准 RSS 转接 `rssgen.podwise.ai/rss/xyz/<id>`,
#     音频 enclosure 指向 media.xyzcdn.net,普通 UA 可播、支持 Range(逐条实测)。
# 用户口径:不再分发应用商店,能内置就内置,第一优先级是能正常播放。
# 验证口径:feed 200 + XML,<item> 有 enclosure,首条音频 Range 请求返回 206。
XIAOYUZHOU_REPLACEMENTS = {
    "42章经": "https://rssgen.podwise.ai/rss/xyz/648b0b641c48983391a63f98",
    "乱翻书": "https://www.ximalaya.com/album/58236027.xml",
    "出海进行时": "https://www.ximalaya.com/album/49364527.xml",
    "十字路口Crossing": "https://rssgen.podwise.ai/rss/xyz/60502e253c92d4f62c2a9577",
    "商业早8点": "https://rssgen.podwise.ai/rss/xyz/697a0a6f24d11032619793d1",
    "大罗小罗聊热点": "https://rssgen.podwise.ai/rss/xyz/69aa5412681b50260a1bc357",
    "天真不天真": "https://www.ximalaya.com/album/80499437.xml",
    "姜思达": "https://rssgen.podwise.ai/rss/xyz/5fe489dadee9c1e16dbe7524",
    "小小新问 LittleNews": "https://rssgen.podwise.ai/rss/xyz/668181dc0082d528c09016a1",
    "岩中花述": "https://rssgen.podwise.ai/rss/xyz/625635587bfca4e73e990703",
    "张小珺Jùn｜商业访谈录": "https://rssgen.podwise.ai/rss/xyz/626b46ea9cbbf0451cf5a962",
    "忽左忽右": "https://www.ximalaya.com/album/12817863.xml",
    "投资ABC": "https://rssgen.podwise.ai/rss/xyz/64b0bfde585daadfc82f3b12",
    "摸鱼早报": "https://rssgen.podwise.ai/rss/xyz/66dddbf6bfd7110df42ba906",
    "无人知晓": "https://www.ximalaya.com/album/52156660.xml",
    "果壳时间": "https://rssgen.podwise.ai/rss/xyz/663d818aaf6f88d32f7cde07",
    "灰度纪年": "https://rssgen.podwise.ai/rss/xyz/6772652715a5fd520eb5f758",
    "独树不成林": "https://rssgen.podwise.ai/rss/xyz/64acd33c7a3d479103fbd32d",
    "睡前短资讯": "https://rssgen.podwise.ai/rss/xyz/68fc7da329016a657cdb3024",
    "知行小酒馆": "https://www.ximalaya.com/album/46199233.xml",
    "罗永浩的十字路口": "https://rssgen.podwise.ai/rss/xyz/68981df29e7bcd326eb91d88",
    "自我进化论": "https://www.ximalaya.com/album/21056542.xml",
    "西西弗高速": "https://rssgen.podwise.ai/rss/xyz/665c17db078f60650296f455",
    "谭立人": "https://rssgen.podwise.ai/rss/xyz/65a2d0f07242f9fc1c1df60a",
    "资讯早7点": "https://www.ximalaya.com/album/109369793.xml",
    "起朱楼宴宾客": "https://rssgen.podwise.ai/rss/xyz/61dd99a47b29652ff572257b",
    "跨国串门儿计划": "https://rssgen.podwise.ai/rss/xyz/670f3da40d2f24f28978736f",
    "跨海电波": "https://rssgen.podwise.ai/rss/xyz/685e89128d5a9c9c2e692797",
    "难得正经｜商业版今夜不设防": "https://rssgen.podwise.ai/rss/xyz/68c2889c9eff50753c639da0",
    "霓达播客": "https://www.ximalaya.com/album/57123137.xml",
    # 鼓腹而游(JustPod,id 1525513899):Apple feed 是 feed.xyzfm.space/vhe8xbavy8f8,
    # 实测返回 text/html 拦截页;喜马拉雅专辑 47378023 返回 204 空。改走 Podwise
    # 转接源(小宇宙 podcast id),2026-12-11 实测:feed 200 XML、15 条带 enclosure、
    # 首条 media.xyzcdn.net 音频 Range 206。榜单前 40 未收录,另见 MANUAL_PODCASTS。
    "鼓腹而游": "https://rssgen.podwise.ai/rss/xyz/5f2162169504bbdb772facc3",
    # 2026-12-14 补另三个通类换址例外。小宇宙 podcast id 从 Apple 节目页的音频直链
    # (dts-api.xiaoyuzhoufm.com/track/<id>/...) 反查得到 —— Podwise 的 RSS 路径用的
    # 就是同一组 id。三个源实测:feed 200 XML、各 15 条 enclosure、首条音频 Range 206。
    "科技早8点": "https://rssgen.podwise.ai/rss/xyz/6974dcfecc1b94e8e864d34c",
    "NoteBookLM的自我思考": "https://rssgen.podwise.ai/rss/xyz/6811f40a6b45dee62db6b477",
    "TIANYU2FM — 对谈未知领域": "https://rssgen.podwise.ai/rss/xyz/5f22729f9504bbdb77253e46",
}

# 只种子化「发现」页前几个分类 —— 首屏能横滑到的那几屏。genreId 0 = 综合推荐。
# 与 Android DISCOVER_CATEGORIES / 鸿蒙 Genres 的 genreId 保持一致。
LISTS = [
    (0, "recommend"),
    (1489, "news"),
    (1321, "business"),
    (1318, "tech"),
    (1324, "culture"),
    (1533, "knowledge"),
]

# 种子只覆盖两个区:中文区用 cn,其余一律用 us(见各端 SeedCatalog 的 region 回退规则)。
# 12 个区全打进包里没必要 —— 它只是"没网时别白屏"的兜底。
REGIONS = ["cn", "us"]

PER_LIST = 12          # 每个榜单取前 N 条(过滤掉付费/无 feedUrl 之后)
FETCH_LIMIT = 40       # 榜单多取一些,给过滤留余量

# 与 Android Genres.kt / 鸿蒙 Genres.ets 同一套归一化,保证种子里的 genre 值和线上数据同构
GENRE_GROUPS = {
    "arts": ["arts", "design", "fashion & beauty", "food", "performing arts", "visual arts", "books"],
    "business": ["business", "careers", "entrepreneurship", "investing", "management", "marketing",
                 "non-profit", "business news"],
    "comedy": ["comedy", "comedy interviews", "improv", "stand-up", "comedy fiction"],
    "education": ["education", "courses", "how to", "language learning", "self-improvement"],
    "fiction": ["fiction", "drama", "science fiction"],
    "government": ["government"],
    "health": ["health & fitness", "health", "fitness", "medicine", "mental health", "nutrition",
               "alternative health", "sexuality"],
    "history": ["history"],
    "kids": ["kids & family", "parenting", "pets & animals", "stories for kids", "education for kids"],
    "leisure": ["leisure", "animation & manga", "automotive", "aviation", "crafts", "games", "hobbies",
                "home & garden", "video games"],
    "music": ["music", "music commentary", "music history", "music interviews"],
    "news": ["news", "daily news", "entertainment news", "news commentary", "politics", "sports news",
             "tech news"],
    "religion": ["religion & spirituality", "buddhism", "christianity", "hinduism", "islam", "judaism",
                 "religion", "spirituality"],
    "science": ["science", "astronomy", "chemistry", "earth sciences", "life sciences", "mathematics",
                "natural sciences", "nature", "physics", "social sciences"],
    "society": ["society & culture", "culture", "documentary", "personal journals", "philosophy",
                "places & travel", "relationships"],
    "sports": ["sports", "baseball", "basketball", "cricket", "fantasy sports", "football", "golf",
               "hockey", "rugby", "running", "soccer", "swimming", "tennis", "volleyball", "wilderness",
               "wrestling"],
    "tech": ["technology"],
    "truecrime": ["true crime"],
    "tv": ["tv & film", "after shows", "film history", "film interviews", "film reviews", "tv reviews"],
}
GENRE_KEY = {raw: key for key, raws in GENRE_GROUPS.items() for raw in raws}

# cn 区 lookup 回来的 primaryGenreName 是**中文**("艺术"/"喜剧"/"创业"…),不在上面的英文表里。
# 各端 Genres 都带一份中文兼容表,这里必须同步 —— 否则种子里存 "艺术"、联网刷新后存 "arts",
# 同一个频道在种子态和刷新态显示的分类不一样。表外的词各端都原样保留,此处行为一致。
GENRE_KEY.update({
    "艺术": "arts", "商业": "business", "喜剧": "comedy", "教育": "education",
    "小说": "fiction", "时政": "government", "历史": "history", "健康": "health",
    "亲子": "kids", "休闲": "leisure", "音乐": "music", "新闻": "news",
    "宗教": "religion", "知识": "science", "文化": "society", "体育": "sports",
    "科技": "tech", "犯罪纪实": "truecrime", "影视": "tv",
})

# 手工精选条目:人工决策收录,不靠榜单位次。放在脚本里而不是直接改 seed_podcasts.json,
# 因为那份文件是生成物 —— 直接改,下次重抓榜单时会被静默冲掉;这里才是唯一事实源。
# 字段与榜单条目完全同构(两端 SeedCatalog 按字段名读取,不多不少)。
#
# 《八分》(2026-09 收录,只落在社会与文化榜 cn:1324):第一季**免费**全开放 ——
# 359 集实测全部带 enclosure、无试听截断、音频直链可下(HTTP 206),通过下方 lookup
# 的同一条付费排除线(collectionPrice=0);feed 托管在 vistopia(看理想自有域名,大陆可达),
# 且仍在 Apple 中国区目录在线。其续作《八分半》因内容原因已从 Apple 全球目录下架、
# feed 大陆不可达,**不收录**(排查与决策记录见 docs/ROADMAP.md 三-C)。
MANUAL_PODCASTS = {
    "cn:1324": [
        {
            "id": "1492414487",
            "title": "梁文道·八分",
            "author": "梁文道",
            "artworkUrl": "https://is1-ssl.mzstatic.com/image/thumb/Podcasts113/v4/42/49/57/424957e1-4063-2049-b319-ce161e503474/mza_15175642067007032999.jpg/600x600bb.jpg",
            "feedUrl": "https://api.vistopia.com.cn/rss/program/11.xml",
            # cn 区 lookup 回来的 primaryGenreName 是"社会与文化",不在中文兼容表里,
            # 榜单路径同样原样保留(与清单里既有 cn:1324 条目一致),故此处照抄
            "genre": "社会与文化",
        },
        {
            # 鼓腹而游(JustPod,id 1525513899):Apple 榜单前 40 未收录,但它就在
            # 「社会与文化」分类里,用户从 iTunes 搜索点进去拿到的是小宇宙拦截地址,
            # 报"数据源暂不可用"。feedUrl 用实测可播的 Podwise 转接源;aliases
            # 记下原始 xyzfm 地址,sync.sh 会把它写进 feed_alternates.json,
            # 让榜单入口按别名反查换源(H318)。另见 XIAOYUZHOU_REPLACEMENTS。
            "id": "1525513899",
            "title": "鼓腹而游",
            "author": "鼓腹而游播客",
            "artworkUrl": "https://is1-ssl.mzstatic.com/image/thumb/Podcasts221/v4/f3/b5/49/f3b54996-3a8b-ce46-3477-6ced3cad39ba/mza_1362176372699595436.jpg/600x600bb.jpg",
            "feedUrl": "https://rssgen.podwise.ai/rss/xyz/5f2162169504bbdb772facc3",
            "genre": "社会与文化",
            "aliases": ["https://feed.xyzfm.space/vhe8xbavy8f8"],
        },
        {
            # TIANYU2FM(id 1525369049):Apple feed 是 feed.xyzfm.space/m3rxnd7cqa86,
            # 通类换址接口 code:-1。喜马拉雅 album/40320716.xml 虽是合法 RSS,
            # 但 enclosure 指向 jt.ximalaya.com,实测带 Range/UA/Referer 均 403;
            # 改用 Apple 页反查到的小宇宙 id 走 Podwise,音频 206 可播。
            "id": "1525369049",
            "title": "TIANYU2FM — 对谈未知领域",
            "author": "TIANYU2FM",
            "artworkUrl": "https://is1-ssl.mzstatic.com/image/thumb/Podcasts125/v4/40/44/1d/40441d44-21e1-ebcd-b56a-9a35ac393530/mza_3574455763269208570.jpeg/600x600bb.jpg",
            "feedUrl": "https://rssgen.podwise.ai/rss/xyz/5f22729f9504bbdb77253e46",
            "genre": "社会与文化",
            "aliases": ["https://feed.xyzfm.space/m3rxnd7cqa86"],
        },
    ],
    "cn:1318": [
        {
            # 科技早8点(id 1872051855)/ NoteBookLM的自我思考(id 1811972474):
            # Apple feed 均为 feed.xyzfm.space,通类换址接口查不到;
            # 小宇宙 id 同样从 Apple 页音频直链反查,Podwise RSS 实测可播。
            "id": "1872051855",
            "title": "科技早8点",
            "author": "之远不知远",
            "artworkUrl": "https://is1-ssl.mzstatic.com/image/thumb/Podcasts221/v4/2d/0d/2c/2d0d2c87-2ef2-d037-a895-b5e0371f7a3e/mza_5343840853894442505.jpg/600x600bb.jpg",
            "feedUrl": "https://rssgen.podwise.ai/rss/xyz/6974dcfecc1b94e8e864d34c",
            "genre": "科技",
            "aliases": ["https://feed.xyzfm.space/3kwtwbl9bjpm"],
        },
        {
            "id": "1811972474",
            "title": "NoteBookLM的自我思考",
            "author": "谢可新",
            "artworkUrl": "https://is1-ssl.mzstatic.com/image/thumb/Podcasts221/v4/f6/c3/47/f6c3472d-477d-3dc6-7bb3-e6ed019950a1/mza_17556004959904771042.jpg/600x600bb.jpg",
            "feedUrl": "https://rssgen.podwise.ai/rss/xyz/6811f40a6b45dee62db6b477",
            "genre": "科技",
            "aliases": ["https://feed.xyzfm.space/n4axfbahfq84"],
        },
    ],
}
MANUAL_FEEDURLS = {p["feedUrl"] for entries in MANUAL_PODCASTS.values() for p in entries}


def merge_manual(catalog):
    """把手工条目合并进榜单目录:按 feedUrl 去重,追加在该榜单条目之后。返回合并明细。"""
    added = []
    for key, entries in MANUAL_PODCASTS.items():
        known = {e["feedUrl"] for e in catalog.get(key, [])}
        for p in entries:
            if p["feedUrl"] not in known:
                catalog.setdefault(key, []).append(p)
                added.append(f"{key}/{p['title']}")
    return added


HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "seed_podcasts.json")


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
            return r.read().decode("utf-8", "replace")
    except Exception as e:
        print(f"    ! 请求失败 {e} <- {url}", file=sys.stderr)
        return None


def chart_ids(region, genre_id):
    """取榜单里的节目 id。综合榜与分类榜是两套不同的 JSON 结构。"""
    if genre_id == 0:
        url = f"https://rss.marketingtools.apple.com/api/v2/{region}/podcasts/top/{FETCH_LIMIT}/podcasts.json"
        body = get(url)
        if not body:
            return []
        try:
            results = json.loads(body)["feed"]["results"]
            return [r["id"] for r in results if r.get("id")]
        except Exception:
            return []
    url = f"https://itunes.apple.com/{region}/rss/toppodcasts/limit={FETCH_LIMIT}/genre={genre_id}/json"
    body = get(url)
    if not body:
        return []
    try:
        entries = json.loads(body)["feed"]["entry"]
        return [e["id"]["attributes"]["im:id"] for e in entries
                if e.get("id", {}).get("attributes", {}).get("im:id")]
    except Exception:
        return []


def host_of(url):
    """取 URL 的 host(小写,去掉端口),用于来源优先级判定。"""
    return (urllib.parse.urlsplit(url).hostname or "").lower()


def is_low_priority_feed(url):
    """小宇宙源:候选排序里永远垫底。"""
    return host_of(url) in LOW_PRIO_FEED_HOSTS


def same_show(title, author):
    """归一化节目名/作者名,用于判断两个 Apple 条目是不是同一档节目。"""
    return re.sub(r"[\s　]+", "", (title or "")).lower(), re.sub(r"[\s　]+", "", (author or "")).lower()


def collect_candidates(entry, region="cn"):
    """
    给一个节目收集**同一档节目的所有 Apple 目录条目 feedUrl**作为候选。

    为什么需要:Apple 目录里同一个中文节目常有多个条目,各自的 feedUrl 由作者/平台提交,
    可能一个在小宇宙(有 IP ACL)、一个在喜马拉雅(可访问)。用户要的是"小宇宙垫底、
    其他源优先",所以要在**构建期**把候选找齐,运行时按序尝试 —— 单看第一枪命中哪个源
    是靠运气(实测"忽左忽右"全名搜 Apple 会漏,缩写/作者名才出现两条)。

    只接受**标题严格一致**的条目,作者名只做搜索词 —— 同一个词搜出来的同名节目可能是
    不同语言/不同地区的另一档,作者名一致才敢认。付费条目排除,口径与 lookup() 一致。
    """
    title = (entry.get("title") or "").strip()
    author = (entry.get("author") or "").strip()
    if not title:
        return []
    terms = []
    for t in (author, title):
        t = t.strip()
        if len(t) >= 2 and t not in terms:
            terms.append(t)
    want_title, want_author = same_show(title, author)
    found = {}
    for term in terms:
        url = ("https://itunes.apple.com/search?media=podcast&term="
               + urllib.parse.quote(term) + "&limit=50")
        # iTunes Search 对短时间密集请求会回 429/403(实测连续跑 32 个节目时大面积触发),
        # 而且 403 重试只会让限流更严重 —— 所以这里**不重试**,只做 1 秒节流。
        # 漏掉的候选在下一次 enrich 时还能补上,不该把限流误判成"这个节目没有替代源"。
        body = get(url)
        time.sleep(1.0)
        if not body:
            continue
        try:
            results = json.loads(body).get("results", [])
        except Exception:
            continue
        for o in results:
            feed = (o.get("feedUrl") or "").strip()
            if not feed:
                continue
            # 与 lookup() 同一口径:Apple 少量条目回明文 feedUrl,这里升 https,
            # 免得内置清单成为 App 需要全局明文流量的理由(见 H120)。
            if feed.startswith("http://"):
                probe = "https://" + feed[len("http://"):]
                if _probe_looks_rss(probe):
                    feed = probe
            got_title, got_author = same_show(o.get("collectionName"), o.get("artistName"))
            if got_title != want_title:
                continue
            # 作者名不一致时只在同一作者缺失(空)时放行:避免把"同名不同节目"并进来
            if want_author and got_author and got_author != want_author:
                continue
            if (o.get("collectionPrice") or 0) > 0 or (o.get("trackPrice") or 0) > 0:
                continue
            # 主条目自己就是小宇宙:仍保留它垫底,别丢
            found.setdefault(feed, o)
        if len(found) >= 4:
            break
    return list(found.keys())


def selftest():
    """纯逻辑自检,不打网络(CI/提交前用)。验证小宇宙彻底排除的核心不变量。"""
    assert is_low_priority_feed("https://feed.xyzfm.space/cv4bkgpuglwp")
    assert is_low_priority_feed("http://FEED.XYZFM.SPACE/x")
    assert not is_low_priority_feed("https://www.ximalaya.com/album/12817863.xml")
    assert not is_low_priority_feed("https://feed.xyzfm.space.evil.com/x")
    # 小宇宙源一律不进候选(不是垫底,是移除)
    feeds = ["https://feed.xyzfm.space/a", "https://www.ximalaya.com/b",
             "https://bojilab.com/c", "https://feed.xyzfm.space/d"]
    ranked = rank_candidates(feeds)
    assert all(not is_low_priority_feed(u) for u in ranked), ranked
    assert set(ranked) == {"https://www.ximalaya.com/b", "https://bojilab.com/c"}, ranked
    # 替换表本身也不能含小宇宙源,且要覆盖此前被剔除的那批节目
    assert all(not is_low_priority_feed(u) for u in XIAOYUZHOU_REPLACEMENTS.values())
    assert len(XIAOYUZHOU_REPLACEMENTS) >= 30, len(XIAOYUZHOU_REPLACEMENTS)
    assert XIAOYUZHOU_REPLACEMENTS["岩中花述"].startswith("https://rssgen.podwise.ai/rss/xyz/")
    assert same_show("忽左忽右", "JustPod") == ("忽左忽右", "justpod")
    assert same_show(" 忽左 忽右 ", "JustPod")[0] == "忽左忽右"
    # H318:清单里的别名必须指向"可请求"的替换源,且不能是它自己
    with open(OUT, encoding="utf-8") as f:
        catalog = json.load(f)
    aliased = 0
    for entries in catalog.get("lists", {}).values():
        for e in entries:
            feed = e.get("feedUrl") or ""
            assert not is_low_priority_feed(feed), f"主源不得是小宇宙: {feed}"
            for a in e.get("aliases") or []:
                aliased += 1
                assert a != feed, f"别名不能等于主源: {a}"
                assert is_low_priority_feed(a), f"别名只记小宇宙历史地址: {a}"
    assert aliased >= 30, f"别名太少({aliased}),--aliases 没跑过?"
    print(f"✓ 候选源自检通过(小宇宙源排除 / 替代表覆盖完整 / host 精确匹配 / 别名 {aliased} 条)")


def rank_candidates(feeds):
    """
    候选排序:剔除小宇宙源,其余按可达性排序。

    2026-12-04 起小宇宙不再"垫底保留"而是直接移除 —— 用户要求彻底停用,留着就还有
    被用到的路径。可达性用 `_probe_looks_rss` 判正文是否像 RSS,不像的排后面但保留。
    """
    cleaned = [url for url in feeds if not is_low_priority_feed(url)]
    def key(item):
        i, url = item
        return (0 if _probe_looks_rss(url) else 1, i)
    return [url for _, url in sorted(enumerate(cleaned), key=key)]


def _probe_looks_rss(url):
    """GET 取头部,判断响应正文开头是否是 XML/RSS 或 Content-Type 是 XML。"""
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
            ctype = (r.headers.get("Content-Type") or "").lower()
            head = r.read(512).lstrip().lower()
            if "xml" in ctype:
                return True
            return head.startswith(b"<?xml") or head.startswith(b"<rss") or head.startswith(b"<feed")
    except Exception:
        return False


def lookup(ids, region):
    """批量换 feedUrl / 高清封面 / 作者 / 分类,字段映射与 ITunesSource.parsePodcasts 一致。"""
    if not ids:
        return []
    url = f"https://itunes.apple.com/lookup?id={','.join(ids)}&entity=podcast&country={region}"
    body = get(url)
    if not body:
        return []
    try:
        results = json.loads(body).get("results", [])
    except Exception:
        return []
    out = []
    for o in results:
        feed = (o.get("feedUrl") or "").strip()
        if not feed:
            continue
        # Apple 的 lookup 里有少量条目回的是明文 feedUrl(2026-08-19 那份清单里 9 条:
        # ximalaya 7 + lizhi 2)。这里一次性升 https,是为了让「内置清单」不再成为
        # App 需要全局明文流量的理由 —— 清单只进 default 渠道与 macOS,商店渠道压根没这个文件,
        # 但 manifest 上那条全局明文开关是三端共用的(见 H120 后续第 3 条)。
        # 升级前逐个探过:9/9 https 可访问,且拿到的 enclosure 全是 https。
        # 万一某个源哪天不支持 https,`--check` 会把它判成失效源并从清单里剔掉,不会静默留下坏链。
        if feed.startswith("http://"):
            feed = "https://" + feed[len("http://"):]
        # 付费节目分集多为会员专享、拉不到直链,种子清单里直接排除:
        # 兜底内容点开就播不了,比空白更糟
        if (o.get("collectionPrice") or 0) > 0 or (o.get("trackPrice") or 0) > 0:
            continue
        raw_genre = (o.get("primaryGenreName") or "").strip()
        out.append({
            "id": str(o.get("collectionId") or feed),
            "title": (o.get("collectionName") or o.get("trackName") or "").strip(),
            "author": (o.get("artistName") or "").strip(),
            "artworkUrl": (o.get("artworkUrl600") or o.get("artworkUrl100") or "").strip(),
            "feedUrl": feed,
            "genre": GENRE_KEY.get(raw_genre.lower(), raw_genre),
        })
    return out


def build(previous):
    """
    抓取全部榜单。**某个榜单抓空时保留 previous 里的旧数据** ——
    Apple 的榜单接口偶发返回空(实测 us 综合榜就空过一次),
    若直接覆盖,产出的清单会静默少一整个分类,而脚本照样打印成功。
    """
    catalog = {}
    for region in REGIONS:
        for genre_id, name in LISTS:
            ids = chart_ids(region, genre_id)
            print(f"  {region}/{name}(genre={genre_id}): 榜单 {len(ids)} 条", end="")
            # lookup 一次最多接受的 id 数有限,分批;顺序即榜单排名,保持不变
            picked = []
            for i in range(0, len(ids), 20):
                picked.extend(lookup(ids[i:i + 20], region))
                if len(picked) >= PER_LIST:
                    break
                time.sleep(0.2)
            # lookup 返回顺序不保证与请求顺序一致,按榜单排名重排
            rank = {v: i for i, v in enumerate(ids)}
            picked.sort(key=lambda p: rank.get(p["id"], 9999))
            picked = picked[:PER_LIST]
            key = f"{region}:{genre_id}"
            if picked:
                print(f" → 可用 {len(picked)} 条")
                catalog[key] = picked
            elif previous.get(key):
                print(f" → 抓空,保留上一版 {len(previous[key])} 条")
                catalog[key] = previous[key]
            else:
                print(" → 抓空,且无旧数据可留")
            time.sleep(0.3)
    merged = merge_manual(catalog)
    if merged:
        print(f"  手工条目合并 {len(merged)} 条:{', '.join(merged)}")
    return catalog


# 受限网络(公司代理/沙箱出网白名单)拦下来时的响应特征。
# 这类结果**不能判成源失效** —— 踩过一次:13 个 feedUrl 被代理挡了 403,
# 差点当成死链把节目从清单里删掉。
BLOCK_MARKERS = ("不在安全策略", "not allowed by", "blocked by", "proxy")


def enrich(path):
    """
    把 Apple 榜单里的小宇宙主源换成实测可播的替代 feed,一条都不丢。

    2026-12-04 第二轮口径:能内置就内置、先保证能播。有原生公开 RSS 的用喜马拉雅,
    其余用 Podwise 第三方转接。替换表 XIAOYUZHOU_REPLACEMENTS 的每一项都经过实测
    (feed 200 + XML,首条 enclosure Range 206)。表里没有的才剔除,作为安全兜底。
    返回 (处理的条数, 成功替换的条数)。
    """
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    touched = replaced = dropped = 0
    for key in list(data["lists"].keys()):
        kept = []
        for e in data["lists"][key]:
            feed = (e.get("feedUrl") or "")
            if not is_low_priority_feed(feed):
                # 非小宇宙主源也把 altFeeds 里的小宇宙残留清掉
                alts = [u for u in (e.get("altFeeds") or []) if not is_low_priority_feed(u)]
                if alts != e.get("altFeeds"):
                    if alts: e["altFeeds"] = alts
                    else: e.pop("altFeeds", None)
                kept.append(e)
                continue
            touched += 1
            replacement = XIAOYUZHOU_REPLACEMENTS.get(e.get("title", ""))
            if replacement:
                e["feedUrl"] = replacement
                # 原始小宇宙地址留作「别名」(不是候选):Apple 榜单/搜索结果拿到的是它,
                # 客户端靠别名反查出替换源(见 H318)。它与 altFeeds 分开存,是因为
                # altFeeds 表示「可请求的备用源」,而这里记的地址恰好不可请求。
                e["aliases"] = [feed]
                e.pop("altFeeds", None)   # 替换源已可达,无需候选
                kept.append(e)
                replaced += 1
                print(f"  {key}/{e['title']} → {replacement}")
            else:
                dropped += 1
                print(f"  ✗ 剔除 {key}/{e['title']}(无公开替代源)")
        if kept:
            data["lists"][key] = kept
        else:
            del data["lists"][key]
    if touched:
        data["note"] = ("Apple 榜单快照 + 实测可播的替代源(喜马拉雅公开 RSS / Podwise 转接);"
                        "feed.xyzfm.space 不再直接进清单。由 shared/seed/gen-seed.py 生成。")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1, sort_keys=True)
            f.write("\n")
    return touched, replaced


def backfill_aliases(path):
    """
    给「已被替换成转接源」的条目补回原始小宇宙地址,记为 `aliases`(H318)。

    为什么需要:Apple 榜单 / iTunes 搜索返回的 feedUrl 仍是 `feed.xyzfm.space/...`,
    客户端从榜单点进去时拿到的就是这个地址,它被 IP ACL 拦成 HTML 拦截页。种子里
    同一个节目的 feedUrl 已经换成转接源,但两边地址不同 —— 没有别名就关联不起来,
    换源逻辑查不到替代源,只能报「数据源暂不可用」。

    别名**不是候选源**:读取侧一律不请求它,只用来把「榜单地址」映射到「替换源」。
    幂等:已有 aliases 的条目跳过,重复执行不会改出第二份。
    """
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    targets = []
    for entries in data["lists"].values():
        for e in entries:
            if e.get("aliases"):
                continue
            if any(v == e.get("feedUrl") for v in XIAOYUZHOU_REPLACEMENTS.values()):
                targets.append(e)
    if not targets:
        print("别名已齐,无需补。")
        return 0

    by_id = {}
    ids = [e["id"] for e in targets if e.get("id")]
    for i in range(0, len(ids), 25):
        url = ("https://itunes.apple.com/lookup?"
               + urllib.parse.urlencode({"id": ",".join(ids[i:i + 25]),
                                         "entity": "podcast", "country": "cn"}))
        try:
            payload = json.loads(get(url))
        except Exception as ex:
            print(f"  lookup 失败({ex}),这一批跳过")
            continue
        for x in payload.get("results", []):
            by_id[str(x.get("collectionId"))] = x.get("feedUrl") or ""

    filled = 0
    for e in targets:
        original = by_id.get(str(e.get("id")), "")
        if not is_low_priority_feed(original) or original == e.get("feedUrl"):
            continue
        e["aliases"] = [original]
        filled += 1
        print(f"  {e['title']} ← 别名 {original}")

    if filled:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1, sort_keys=True)
            f.write("\n")
    print(f"补别名 {filled}/{len(targets)} 条")
    return filled


def check(path, prune=False):
    """
    校验清单里的 feedUrl。结果分三类,不把「查不到」当成「失效」:
      ok       2xx/3xx,确认活着
      limited  连不上或被代理拦(无法判定)—— 换一个没有出网限制的网络再跑
      dead     明确 404/410,基本可以认定失效,该重抓了
    prune=True 时把 dead 的条目从文件里删掉(limited 的一律保留)。
    """
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    seen = {}
    for key, entries in data["lists"].items():
        for e in entries:
            seen.setdefault(e["feedUrl"], []).append(f"{key}/{e['title']}")

    ok, limited, dead = [], [], []
    print(f"共 {len(seen)} 个去重后的 feedUrl,开始校验…")
    for i, (url, where) in enumerate(sorted(seen.items()), 1):
        verdict = _probe(url)
        {"ok": ok, "limited": limited, "dead": dead}[verdict].append((url, where[0]))
        print(f"\r  {i}/{len(seen)}  可访问 {len(ok)} / 受限 {len(limited)} / 失效 {len(dead)}",
              end="", flush=True)
    print()

    if limited:
        print(f"\n⚠ {len(limited)} 个无法判定(网络受限,非源失效):")
        for url, where in limited:
            print(f"    {where}\n      {url}")
    if dead:
        print(f"\n✗ {len(dead)} 个确认失效(404/410),建议重跑生成:")
        for url, where in dead:
            print(f"    {where}\n      {url}")
    if not dead:
        print(f"\n✓ 无确认失效项(可访问 {len(ok)},受限 {len(limited)})")

    if prune and dead:
        bad = {url for url, _ in dead}
        removed = 0
        for key in list(data["lists"].keys()):
            kept = [e for e in data["lists"][key] if e["feedUrl"] not in bad]
            removed += len(data["lists"][key]) - len(kept)
            if kept:
                data["lists"][key] = kept
            else:
                del data["lists"][key]
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1, sort_keys=True)
            f.write("\n")
        print(f"\n✓ 已剔除 {removed} 条确认失效项,剩 {sum(len(v) for v in data['lists'].values())} 条")

    return 1 if dead else 0


def _probe(url):
    """HEAD 优先,不支持 HEAD 的源退回 GET 只读一小段。返回 ok / limited / dead。"""
    for method in ("HEAD", "GET"):
        req = urllib.request.Request(url, headers={"User-Agent": UA}, method=method)
        try:
            with urllib.request.urlopen(req, timeout=15) as r:
                r.read(512)
                return "ok" if 200 <= r.status < 400 else "limited"
        except urllib.error.HTTPError as e:
            if e.code in (404, 410):
                return "dead"
            body = ""
            try:
                body = e.read(512).decode("utf-8", "replace")
            except Exception:
                pass
            if any(m in body for m in BLOCK_MARKERS):
                return "limited"
            if method == "GET":            # 405/403 等,HEAD 不行就试 GET,都不行算受限
                return "limited"
        except Exception:
            if method == "GET":            # 超时 / DNS / 连接被拒,一律算受限
                return "limited"
    return "limited"


# 推荐订阅 OPML 的产出位置与规模。
# 为什么是 OPML 而不是打进安装包:应用市场的合规口径把「内置内容目录 / 分类浏览 / 内容推荐」
# 判定为提供视听节目服务(需前置审批),而「用户自行添加 RSS 源」的纯工具不需要。
# 因此清单**移出安装包、挂到官网**,App 内只保留一个「导入推荐订阅」的动作,
# 不在应用内渲染任何可浏览的节目目录。
OPML_OUT = os.path.join(HERE, "..", "..", "site", "reverb", "recommended.opml")
OPML_COUNT = 15          # 一次性导入的订阅数。太多会让用户的订阅页一上来就爆
OPML_PER_GENRE = 2       # 每个分类最多取几条,保证口味有跨度


def build_opml(path_out, catalog):
    """从种子清单挑一批跨分类的节目,生成 OPML 2.0。"""
    picked, seen = [], set()
    # 先按分类各取 OPML_PER_GENRE 条,再用综合榜补足到 OPML_COUNT
    order = [f"cn:{g}" for g, _ in LISTS if g != 0] + ["cn:0"]
    for key in order:
        entries = catalog.get(key, [])
        quota = OPML_PER_GENRE if key != "cn:0" else OPML_COUNT
        taken = 0
        for e in entries:
            if len(picked) >= OPML_COUNT or taken >= quota:
                break
            # 小宇宙源 2026-12-04 起已从清单彻底剔除(enrich),这里再做一道防御:
            # 即便有人手工把小宇宙地址塞回清单,也绝不写进官网 OPML。
            alts = [u for u in (e.get("altFeeds") or []) if not is_low_priority_feed(u)]
            out_feed = alts[0] if is_low_priority_feed(e["feedUrl"]) and alts else e["feedUrl"]
            if is_low_priority_feed(out_feed) or out_feed in seen or not e["title"]:
                continue
            # 手工精选条目**不**流入 OPML:种子清单是自分发渠道/离线兜底的面,
            # OPML 是大陆商店渠道「导入推荐订阅」的功能面,两者收录口径从此分离,
            # 商店渠道要不要收某档节目是单独的决策,不随种子清单自动带过去
            if e["feedUrl"] in MANUAL_FEEDURLS:
                continue
            seen.add(out_feed)
            picked.append(dict(e, feedUrl=out_feed))
            taken += 1
        if len(picked) >= OPML_COUNT:
            break

    def esc(s):
        return (s.replace("&", "&amp;").replace("<", "&lt;")
                 .replace(">", "&gt;").replace('"', "&quot;"))

    lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<opml version="2.0">', "  <head>",
             "    <title>余音 Reverb 推荐订阅</title>",
             f"    <dateCreated>{time.strftime('%Y-%m-%d')}</dateCreated>", "  </head>", "  <body>"]
    for e in picked:
        t = esc(e["title"])
        lines.append(f'    <outline type="rss" text="{t}" title="{t}" xmlUrl="{esc(e["feedUrl"])}"/>')
    lines += ["  </body>", "</opml>", ""]

    path_out = os.path.abspath(path_out)
    os.makedirs(os.path.dirname(path_out), exist_ok=True)
    with open(path_out, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"\n✓ {path_out}")
    print(f"  {len(picked)} 条订阅:{'、'.join(e['title'] for e in picked)}")
    print("  这份文件要上传到官网,URL 与 App 内的 recommended_opml_url 必须一致")
    return len(picked)


# 清单自述。UI 据此知道这是「内置精选」快照而不是实时榜;加入手工条目后如实标注,不能只说榜单
NOTE = ("Apple Podcasts 榜单快照 + 少量手工精选条目,作为无网络时的兜底清单。"
        "由 shared/seed/gen-seed.py 生成。")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="只校验现有清单的 feedUrl,不重新抓取")
    ap.add_argument("--opml", action="store_true",
                    help="只从现有清单生成官网用的 recommended.opml,不重新抓取")
    ap.add_argument("--prune", action="store_true",
                    help="校验后剔除**确认失效**(404/410)的条目;受限/无法判定的一律保留")
    ap.add_argument("--manual-only", action="store_true",
                    help="不重抓榜单,只把 MANUAL_PODCASTS 合并进现有清单(generatedAt 原样保留)")
    ap.add_argument("--enrich", "--drop-xyzfm", action="store_true",
                    help="把小宇宙主源换成实测可播的公开 RSS / 第三方转接源(2026-12-04 口径)")
    ap.add_argument("--aliases", action="store_true",
                    help="给已替换成转接源的条目补回原始小宇宙地址(别名),供客户端换源反查")
    ap.add_argument("--selftest", action="store_true", help="纯逻辑自检,不打网络")
    args = ap.parse_args()

    if args.selftest:
        selftest()
        sys.exit(0)

    if args.enrich:
        touched, replaced = enrich(OUT)
        print(f"\n✓ {touched} 条小宇宙源已处理,其中 {replaced} 条换成公开源、其余剔除")
        print("  接着跑 --aliases 补别名,再 ./sync.sh 分发到各端")
        sys.exit(0)

    if args.aliases:
        backfill_aliases(OUT)
        print("  接着跑 ./sync.sh 分发到各端")
        sys.exit(0)

    if args.manual_only:
        # 重抓榜单会刷新整份快照(榜单位次、generatedAt 全变),只想动手工条目时用这个,
        # 避免一次小改动带出一份面目全非的 diff
        with open(OUT, encoding="utf-8") as f:
            doc = json.load(f)
        added = merge_manual(doc["lists"])
        if not added:
            print("手工条目已全部在清单里,无事可做")
            sys.exit(0)
        doc["note"] = NOTE
        with open(OUT, "w", encoding="utf-8") as f:
            json.dump(doc, f, ensure_ascii=False, indent=1, sort_keys=True)
            f.write("\n")
        print(f"✓ 合并 {len(added)} 条手工条目:{', '.join(added)}")
        print("  接着跑 ./sync.sh 分发到各端")
        sys.exit(0)

    if args.check or args.prune:
        code = check(OUT, prune=args.prune)
        sys.exit(0 if args.prune else code)

    if args.opml:
        with open(OUT, encoding="utf-8") as f:
            build_opml(OPML_OUT, json.load(f)["lists"])
        sys.exit(0)

    print("▸ 抓取 Apple 榜单快照")
    previous = {}
    if os.path.exists(OUT):
        try:
            with open(OUT, encoding="utf-8") as f:
                previous = json.load(f).get("lists", {})
        except Exception:
            pass
    catalog = build(previous)
    total = sum(len(v) for v in catalog.values())
    if total == 0:
        print("✗ 一条都没抓到,不覆盖现有文件", file=sys.stderr)
        sys.exit(1)

    # 榜单数少于预期即提示 —— 静默产出一份不全的清单比报错更糟
    expected = len(REGIONS) * len(LISTS)
    if len(catalog) < expected:
        missing = sorted({f"{r}:{g}" for r in REGIONS for g, _ in LISTS} - set(catalog))
        print(f"\n⚠ 只有 {len(catalog)}/{expected} 个榜单,缺:{', '.join(missing)}", file=sys.stderr)

    doc = {
        # 明确标注这是快照 —— UI 上也据此显示「内置精选」而不是「每日热门」
        "note": NOTE,
        "generatedAt": time.strftime("%Y-%m-%d"),
        "lists": catalog,
    }
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, indent=1, sort_keys=True)
        f.write("\n")
    size = os.path.getsize(OUT)
    print(f"\n✓ {OUT}")
    print(f"  {len(catalog)} 个榜单 / {total} 条 / {size // 1024} KB")
    print("  接着跑 ./sync.sh 分发到三端")


if __name__ == "__main__":
    main()
