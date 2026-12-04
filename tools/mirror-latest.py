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
print(f"\n✓ 镜像完成: {len(keep)} 个版本,manifest 已更新", flush=True)
