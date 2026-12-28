"""在镜像目录内先校验两份新清单，再逐份原子替换，最后才回收旧版本。"""

import re
from shlex import quote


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
