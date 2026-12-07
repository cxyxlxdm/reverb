#!/usr/bin/env python3
"""GitHub Actions 上跑:把 reverb 最近 5 个 release 的资产镜像到阿里云服务器。
- 只保留最近 5 个 tag(按数字版本排序),服务器上更旧的目录删除
- 每个资产校验 GitHub 给的 digest
- 生成 manifest.json 供页面/客户端读取
"""
import json, subprocess, hashlib, os, tempfile, re

REPO = "cxyxlxdm/reverb"
KEEP = 5
WEBROOT = "/var/www/cxyxl.cn/html/reverb/downloads"

# GitHub 的 tag → 写进 releases.json 的 tag_name。
#
# 为什么需要这一层:客户端 `SelfUpdate.isNewer` 只逐段比**数字**,缺段补 0。同版本重发时
# GitHub tag 仍是 `1.1.1`(资产同名替换),客户端拿到的远端 tag 与本地 `1.1.1` 逐段相等,
# 恒判"已是最新"——用户永远收不到重发包(H321)。把 tag 写成四段 `1.1.1.1`,比较到第四段
# 就是 `1 > 0`,旧客户端也能识别,而 `CFBundleShortVersionString` 一个字都不用改。
#
# 只作用于 releases.json(客户端读的那份);manifest.json 保留 GitHub 原 tag,
# 免得官网下载页的版本号显示成 `1.1.1.1`。
TAG_OVERRIDES = {"1.1.1": "1.1.1.1"}

def run(cmd, **kw):
    return subprocess.run(cmd, check=True, **kw)

def api(path, *args):
    r = subprocess.run(["gh", "api", path, *args], capture_output=True, text=True, check=True)
    return json.loads(r.stdout) if r.stdout.strip() else None

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for c in iter(lambda: f.read(1 << 20), b""):
            h.update(c)
    return h.hexdigest()

def vkey(tag):
    return tuple(int(x) for x in re.findall(r"\d+", tag))

releases = [r for r in api(f"repos/{REPO}/releases", "--paginate") if not r["draft"] and not r["prerelease"]]
releases.sort(key=lambda r: vkey(r["tag_name"]), reverse=True)
keep = releases[:KEEP]
keep_tags = {r["tag_name"] for r in keep}
print(f"最近 {len(keep)} 个版本: {sorted(keep_tags, key=vkey, reverse=True)}", flush=True)

# 准备 SSH 密钥
key = os.path.expanduser("~/.ssh/deploy_key")
os.makedirs(os.path.dirname(key), exist_ok=True)
with open(key, "w") as f:
    f.write(os.environ["SERVER_DEPLOY_KEY"] + "\n")
os.chmod(key, 0o600)
host = os.environ["SERVER_HOST"]
user = os.environ["SERVER_USER"]
ssh = ["ssh", "-i", key, "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=no", f"{user}@{host}"]

def remote(cmd):
    return subprocess.run(ssh + [cmd], check=True, capture_output=True, text=True).stdout

# 服务器免密登录靠 secret 里的私钥;StrictHostKeyChecking=no 用于一次性 runner
remote(f"sudo install -d -m 755 {WEBROOT}")
print("服务器目录就绪", flush=True)

manifest = {"updated_at": subprocess.run(["date","-u","+%Y-%m-%dT%H:%M:%SZ"],capture_output=True,text=True).stdout.strip(),
            "source": f"https://github.com/{REPO}/releases", "versions": []}

tmp = tempfile.mkdtemp(prefix="mirror-")
for rel in keep:
    tag = rel["tag_name"]
    rdir = f"{WEBROOT}/{tag}"
    remote(f"sudo install -d -m 755 {rdir}")
    print(f"\n=== {tag} ===", flush=True)
    entry = {"tag": tag, "published_at": rel.get("published_at"), "assets": []}
    for a in rel["assets"]:
        name = a["name"]
        exp = (a.get("digest") or "").removeprefix("sha256:")
        local = os.path.join(tmp, tag, name)
        os.makedirs(os.path.dirname(local), exist_ok=True)
        if not (os.path.exists(local) and sha256(local) == exp):
            print(f"  ↓ {name} ({a['size']} B)", flush=True)
            with open(local, "wb") as f:
                run(["gh", "api", f"repos/{REPO}/releases/assets/{a['id']}",
                     "-H", "Accept: application/octet-stream"], stdout=f)
        act = sha256(local)
        if exp and act != exp:
            print(f"  !! digest 不符 {name}", flush=True); raise SystemExit(1)
        # 用 scp 传到服务器临时名,再 sudo install 到位(避免权限问题)
        remote_tmp = f"/tmp/mirror-{tag}-{name}"
        run(["scp", "-i", key, "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=no",
             local, f"{user}@{host}:{remote_tmp}"])
        remote(f"sudo install -m 644 {remote_tmp} {rdir}/{name} && rm -f {remote_tmp}")
        # 服务器侧校验 sha256
        remote_sha = remote(f"sha256sum {rdir}/{name} | cut -d' ' -f1").strip()
        if remote_sha != act:
            print(f"  !! 服务器 digest 不符 {name}: {remote_sha} != {act}", flush=True); raise SystemExit(1)
        print(f"  ✓ {name} {a['size']} B sha256={act[:16]}", flush=True)
        entry["assets"].append({"name": name, "size": a["size"], "sha256": act,
                                "url": f"https://cxyxl.cn/reverb/downloads/{tag}/{name}"})
    manifest["versions"].append(entry)

# 删除服务器上不在最近 5 个之列的旧版本目录
existing = remote(f"sudo ls -1 {WEBROOT}").split()
for old in existing:
    if old not in keep_tags:
        remote(f"sudo rm -rf {WEBROOT}/{old}")
        print(f"  - 删除旧版本目录 {old}", flush=True)

# 写 manifest 到服务器
mp = os.path.join(tmp, "manifest.json")
with open(mp, "w") as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2)
remote_tmp = "/tmp/mirror-manifest.json"
run(["scp", "-i", key, "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=no",
     mp, f"{user}@{host}:{remote_tmp}"])
remote(f"sudo install -m 644 {remote_tmp} {WEBROOT}/manifest.json && rm -f {remote_tmp}")

# 生成与 GitHub Releases API 同构的 releases.json,供客户端更新检测直接读取。
# asset 不带 id —— 客户端见到 id>0 会去拼 api.github.com/assets/<id>,阿里云没有那个端点。
compat = []
for v in manifest["versions"]:
    # 见 TAG_OVERRIDES:只改客户端读的这份,manifest 保持原 tag 供页面显示。
    ctag = TAG_OVERRIDES.get(v["tag"], v["tag"])
    compat.append({
        "tag_name": ctag, "name": ctag, "draft": False, "prerelease": False,
        "published_at": v.get("published_at"),
        "assets": [{"name": a["name"], "size": a["size"],
                    "digest": "sha256:" + a["sha256"],
                    "browser_download_url": a["url"]} for a in v["assets"]],
    })
cp = os.path.join(tmp, "releases.json")
with open(cp, "w") as f:
    json.dump(compat, f, ensure_ascii=False, indent=1)
remote_tmp2 = "/tmp/mirror-releases.json"
run(["scp", "-i", key, "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=no",
     cp, f"{user}@{host}:{remote_tmp2}"])
remote(f"sudo install -m 644 {remote_tmp2} {WEBROOT}/releases.json && rm -f {remote_tmp2}")
print(f"\n✓ 镜像完成: {len(keep)} 个版本,manifest 与 releases.json 已更新", flush=True)
