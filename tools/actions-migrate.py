#!/usr/bin/env python3
"""在 GitHub Actions runner 上运行:把 reverb-cast 的 release 元数据+资产复制到 reverb。
runner 在 GitHub 内网,下载/上传都走内网,不受本机带宽限制。
"""
import json, subprocess, hashlib, os, sys

SRC = "cxyxlxdm/reverb-cast"
DST = "cxyxlxdm/reverb"
TMP = "/tmp/migrate-assets"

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

os.makedirs(TMP, exist_ok=True)
releases = api(f"repos/{SRC}/releases", "--paginate")
print(f"共 {len(releases)} 个 release 待迁移", flush=True)

for rel in sorted(releases, key=lambda r: r["tag_name"]):
    tag = rel["tag_name"]
    print(f"\n=== {tag}: {len(rel['assets'])} 资产 ===", flush=True)

    # 若目标已有同名 release 且资产齐全、digest 匹配,跳过
    try:
        exist = api(f"repos/{DST}/releases/tags/{tag}")
        ok = len(exist["assets"]) == len(rel["assets"]) and all(
            any(a2["name"] == a1["name"] and a2.get("digest") == a1.get("digest")
                for a2 in exist["assets"]) for a1 in rel["assets"])
        if ok:
            print(f"  ✓ 已迁移且一致,跳过", flush=True)
            continue
        rid = exist["id"]
        for a in exist["assets"]:
            run(["gh", "api", "-X", "DELETE", f"repos/{DST}/releases/assets/{a['id']}"],
                stdout=subprocess.DEVNULL)
        print(f"  - 清理目标仓旧资产", flush=True)
    except subprocess.CalledProcessError:
        cmd = ["gh", "release", "create", tag, "--repo", DST, "--target", "master",
               "--title", rel.get("name") or tag, "--notes", rel.get("body") or ""]
        run(cmd, stdout=subprocess.DEVNULL)
        print(f"  + 创建 release", flush=True)

    d = os.path.join(TMP, tag)
    os.makedirs(d, exist_ok=True)
    paths = []
    for a in rel["assets"]:
        path = os.path.join(d, a["name"])
        exp = (a.get("digest") or "").removeprefix("sha256:")
        if not (os.path.exists(path) and sha256(path) == exp):
            print(f"  ↓ 下载 {a['name']} ({a['size']} B)", flush=True)
            with open(path, "wb") as f:
                run(["gh", "api", f"repos/{SRC}/releases/assets/{a['id']}",
                     "-H", "Accept: application/octet-stream"], stdout=f)
        act = sha256(path)
        if exp and act != exp:
            print(f"  !! digest 不符 {a['name']}", flush=True); sys.exit(1)
        paths.append(path)
        print(f"  ✓ {a['name']} sha256={act[:16]}", flush=True)

    for p in paths:
        print(f"  ↑ 上传 {os.path.basename(p)}", flush=True)
        run(["gh", "release", "upload", tag, p, "--repo", DST, "--clobber"],
            stdout=subprocess.DEVNULL)

    final = api(f"repos/{DST}/releases/tags/{tag}")
    assert len(final["assets"]) == len(rel["assets"])
    for a1 in rel["assets"]:
        a2 = next(x for x in final["assets"] if x["name"] == a1["name"])
        if a1.get("digest") and a2.get("digest") != a1["digest"]:
            print(f"  !! 远端 digest 不符 {a1['name']}", flush=True); sys.exit(1)
    print(f"  ✓ {tag} 完成,digest 全匹配", flush=True)

print("\n全部迁移完成", flush=True)
