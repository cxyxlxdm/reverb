"""在镜像目录内先校验两份新清单，再逐份原子替换，最后才回收旧版本。"""

import re
from shlex import quote


# 官网 APK 独立发布。新包先验签、上传到 downloads/android/，再更新这里。
ANDROID_VERSION = "1.2.4"
ANDROID_SIZE = 33005098
ANDROID_SHA256 = "769daee6460b085dd425649b78e21676a746787dc2b7859530197215fe1f6f20"


def include_android(remote, root, versions):
    """镜像重建时保留官网更新源，绝不把旧 APK 挂到其他平台的新版本上。"""
    path = f"android/reverb-{ANDROID_VERSION}.apk"
    apk = quote(f"{root}/{path}")
    if (remote(f"wc -c {apk}").split()[0] != str(ANDROID_SIZE)
            or remote(f"sha256sum {apk}").split()[0] != ANDROID_SHA256):
        raise ValueError("官网 APK 大小或摘要不符")
    entry = next((v for v in versions if v["tag"] == ANDROID_VERSION), None)
    if entry is None:
        # 其他平台更新超过五版后，Android 独立目录仍存在。
        entry = {"tag": ANDROID_VERSION, "published_at": None, "assets": []}
        versions.append(entry)
    entry["assets"] = [a for a in entry["assets"] if not a["name"].lower().endswith(".apk")]
    entry["assets"].append({
        "name": "reverb.apk", "size": ANDROID_SIZE, "sha256": ANDROID_SHA256,
        "url": f"https://cxyxl.cn/reverb/downloads/{path}",
    })


def publish(remote, root, indexes, keep_tags):
    if not keep_tags or set(indexes) != {"manifest.json", "releases.json"}:
        raise ValueError("镜像需要有效版本和两份清单")
    staged = {}
    for name, (source, digest) in indexes.items():
        target = quote(f"{root}/.{name}.new")
        staged[name] = target
        remote(f"sudo install -m 644 {quote(source)} {target}")
        result = remote(f"sha256sum {target}").split()
        if not result or result[0] != digest:
            raise ValueError(f"服务器清单校验失败 {name}")

    for name, temp in staged.items():
        remote(f"sudo mv -f {temp} {quote(f'{root}/{name}')}")

    # 只清理一级版本目录，保留清单、普通文件、链接和其他目录。
    dirs = remote(f"sudo find {quote(root)} -mindepth 1 -maxdepth 1 -type d -print")
    for path in dirs.splitlines():
        version = path.rsplit("/", 1)[-1]
        if (path == f"{root}/{version}" and re.fullmatch(r"[0-9]+(?:[.][0-9]+){2,3}", version)
                and version not in keep_tags):
            remote(f"sudo rm -rf -- {quote(path)}")
            print(f"  - 删除旧版本目录 {version}", flush=True)
