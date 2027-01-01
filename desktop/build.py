"""在目标系统制作可搬移目录。测试工具和本机数据不进包。"""
import json
import os
import platform
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

BASE = Path(__file__).resolve().parent
ROOT = BASE.parent
OUT = BASE / "build" / "Reverb"
UI = OUT / "ui"


def deb(dist):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        control = root / "DEBIAN/control"
        control.parent.mkdir()
        control.write_text("""Package: reverb-desktop
Version: 0.1.0~preview1
Architecture: all
Maintainer: Reverb <noreply@github.com>
Depends: python3 (>= 3.10), python3-gi, gir1.2-webkit2-4.1, gir1.2-gtk-3.0, gstreamer1.0-plugins-good, gstreamer1.0-libav, ca-certificates
Description: Reverb desktop podcast player (preview)
""", encoding="utf8")
        shutil.copytree(OUT, root / "usr/lib/reverb-desktop")
        entry = root / "usr/share/applications/reverb-desktop.desktop"
        entry.parent.mkdir(parents=True)
        entry.write_text("""[Desktop Entry]
Type=Application
Name=Reverb
Name[zh_CN]=余音
Name[zh_TW]=餘音
Exec=/usr/lib/reverb-desktop/reverb
Icon=/usr/lib/reverb-desktop/ui/reverb.svg
Categories=AudioVideo;Audio;Player;
Terminal=false
""", encoding="utf8")
        path = dist / "reverb-desktop_0.1.0~preview1_all.deb"
        subprocess.run(["dpkg-deb", "--root-owner-group", "--build", root, path], check=True)
        with tempfile.TemporaryDirectory() as check:
            subprocess.run(["dpkg-deb", "--extract", path, check], check=True)
            compare(Path(check) / "usr/lib/reverb-desktop")


def compare(extracted):
    for path in OUT.rglob("*"):
        if path.is_file():
            assert (extracted / path.relative_to(OUT)).read_bytes() == path.read_bytes()
    assert not list(extracted.rglob("library-v1.json"))
    assert not list(extracted.rglob("*.pdb"))


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    shutil.copytree(BASE / "ui", UI)
    icon = (ROOT / "site/reverb/icon.png").read_bytes()
    (UI / "icon.png").write_bytes(icon)
    shutil.copyfile(ROOT / "shared/brand/reverb.svg", UI / "reverb.svg")
    lists = json.loads((ROOT / "shared/seed/seed_podcasts.json").read_text(encoding="utf8"))["lists"]
    # 只打包标题、作者、订阅地址，浏览本地清单不访问封面 CDN。
    seeds = {region: list({p["feedUrl"]: [p["title"], p.get("author", ""), p["feedUrl"]]
             for key, entries in lists.items() if key.startswith(region + ":")
             for p in entries}.values()) for region in ("cn", "us")}
    (UI / "seeds.js").write_text("const seeds = " + json.dumps(seeds) + ";\n", encoding="utf8")
    if sys.platform == "win32":
        arch = os.getenv("RUNNER_ARCH", platform.machine()).lower()
        rid = "win-arm64" if arch == "arm64" else "win-x64"
        width, height = struct.unpack(">II", icon[16:24])
        (OUT.parent / "Reverb.ico").write_bytes(
            struct.pack("<HHHBBBBHHII", 0, 1, 1, width, height, 0, 0, 1, 32, len(icon), 22) + icon)
        subprocess.run(["dotnet", "publish", BASE / "windows/Reverb.csproj", "-c", "Release",
                        "-r", rid, "--self-contained", "true", "-o", OUT,
                        "-p:DebugType=None", "-p:DebugSymbols=false"], check=True)
        # 本机可通过仿真启动 x64，启动成功并不能证明包是 ARM64。
        for name in ("Reverb.exe", "WebView2Loader.dll", "coreclr.dll"):
            binary = (OUT / name).read_bytes()
            pe = struct.unpack_from("<I", binary, 0x3c)[0]
            assert binary[pe:pe+4] == b"PE\0\0"
            machine = struct.unpack_from("<H", binary, pe + 4)[0]
            assert machine == (0xaa64 if rid == "win-arm64" else 0x8664), (name, rid, machine)
    elif sys.platform == "linux":
        shutil.copy2(BASE / "linux/reverb", OUT)
    else:
        return
    dist = BASE / "dist"
    dist.mkdir(exist_ok=True)
    windows = sys.platform == "win32"
    name = "Reverb-Windows-" + rid[4:] if windows else "Reverb-Linux"
    archive = shutil.make_archive(str(dist / name), "zip" if windows else "gztar", OUT.parent, OUT.name)
    with tempfile.TemporaryDirectory() as tmp:
        shutil.unpack_archive(archive, tmp)
        compare(Path(tmp) / OUT.name)
    if not windows and shutil.which("dpkg-deb"):
        deb(dist)


if __name__ == "__main__":
    main()
