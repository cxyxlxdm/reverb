"""在目标系统制作可搬移目录。测试工具和本机数据不进包。"""
import json
import os
import re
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
Version: 0.7.0~preview2
Architecture: all
Maintainer: Reverb <noreply@github.com>
Depends: python3 (>= 3.10), python3-gi, python3-gi-cairo, nodejs (>= 18), gir1.2-gtk-3.0, librsvg2-common, libsecret-tools, gir1.2-gstreamer-1.0, gstreamer1.0-plugins-base, gstreamer1.0-plugins-good, gstreamer1.0-libav, ca-certificates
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
        path = dist / "reverb-desktop_0.7.0~preview2_all.deb"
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


def prepare_ui():
    if UI.exists():
        shutil.rmtree(UI)
    shutil.copytree(BASE / "ui", UI)
    # The repository's QR encoder is plain ECMAScript apart from these ArkTS
    # annotations. Keep one implementation and check the shared matrix in CI.
    qr = (ROOT / "harmony/entry/src/main/ets/util/QrCode.ets").read_text(encoding="utf8")
    qr = qr.replace("export class ", "class ").replace("private static readonly ", "static ")
    qr = qr.replace("private static ", "static ").replace("readonly ", "")
    qr = re.sub(r"(: | as )(?:boolean|number|string|void|QrMatrix)(?:\[\])*(?: \| null)?", "", qr)
    (UI / "qr.js").write_text(qr, encoding="utf8")
    icon = (ROOT / "site/reverb/icon.png").read_bytes()
    (UI / "icon.png").write_bytes(icon)
    shutil.copyfile(ROOT / "macos/Resources/mountain_echo.jpg", UI / "mountain_echo.jpg")
    shutil.copyfile(ROOT / "shared/brand/reverb.svg", UI / "reverb.svg")
    lists = json.loads((ROOT / "shared/seed/seed_podcasts.json").read_text(encoding="utf8"))["lists"]
    shutil.copyfile(ROOT / "shared/guide/guide_intro.m4a", UI / "guide.m4a")
    seeds = {key: [dict(title=p["title"], author=p.get("author", ""), source=p["feedUrl"],
                         art=p.get("artworkUrl", "")) for p in entries] for key, entries in lists.items()}
    stations = json.loads((ROOT / "shared/radio/stations.json").read_text(encoding="utf8"))["stations"]
    # 逐键复用 Mac 端的翻译。限定打包键集，遗漏时直接让构建失败。
    translations = {}
    for language in ("zh-Hant", "en", "fr", "es"):
        source = ROOT / f"macos/Localization/{language}.lproj/Localizable.strings"
        # Preserve escaped quotes and line breaks in destructive confirmation prompts.
        pairs = re.findall(r'^("(?:\\.|[^"\\])*")\s*=\s*("(?:\\.|[^"\\])*");', source.read_text(encoding="utf8"), re.M)
        translations[language] = {json.loads(k): json.loads(v) for k,v in pairs}
    keys = json.loads((BASE / "labels.json").read_text(encoding="utf8"))
    labels = {key: [text] + [table[text] for table in translations.values()] for key, text in keys.items()}
    catalog = dict(seeds=seeds, stations=stations, labels=labels)
    (UI / "seeds.js").write_text("const catalog = " + json.dumps(catalog) + ";\n", encoding="utf8")


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    prepare_ui()
    scripts = ["widgets", "seeds", "strings", "feed", "core", "online", "radio", "qr", "login", "sms", "providers",
               "library", "timebudget", "poster", "listening", "reading", "native", "player", "settings", "renderer",
               "updates", "sync", "presentation", "discovery", "notes", "app"]
    def module(name):
        source = BASE / "model" / (name + ".js")
        return (source if source.exists() else UI / (name + ".js")).read_text(encoding="utf8")
    (UI / "model.cjs").write_text("\n".join(map(module, scripts)), encoding="utf8")
    for path in UI.iterdir():
        if path.suffix in (".js", ".html", ".css"):
            path.unlink()
    subprocess.run(["node", "--check", UI / "model.cjs"], check=True)
    icon = (UI / "icon.png").read_bytes()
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
        runtime = Path(shutil.which("node")).resolve()
        shutil.copyfile(runtime, OUT / "node.exe")
        shutil.copyfile(runtime.parent / "LICENSE", OUT / "Node-LICENSE.txt")
        for name in ("Reverb.exe", "node.exe", "coreclr.dll"):
            binary = (OUT / name).read_bytes()
            pe = struct.unpack_from("<I", binary, 0x3c)[0]
            assert binary[pe:pe+4] == b"PE\0\0"
            machine = struct.unpack_from("<H", binary, pe + 4)[0]
            assert machine == (0xaa64 if rid == "win-arm64" else 0x8664), (name, rid, machine)
    elif sys.platform == "linux":
        for script in [BASE / "linux/reverb", *(BASE / "linux").glob("*.py")]:
            compile(script.read_bytes(), str(script), "exec")
        shutil.copy2(BASE / "linux/reverb", OUT)
        shutil.copy2(BASE / "linux/preferences.py", OUT)
        shutil.copy2(BASE / "linux/controls.py", OUT)
        shutil.copy2(BASE / "linux/desktop_widget.py", OUT)
        shutil.copy2(BASE / "linux/media_controls.py", OUT)
        shutil.copy2(BASE / "linux/peer.py", OUT)
        shutil.copy2(BASE / "linux/renderer.py", OUT)
        shutil.copy2(BASE / "linux/offline.py", OUT)
        shutil.copy2(BASE / "linux/provider.py", OUT)
        shutil.copy2(BASE / "linux/playback.py", OUT)
        shutil.copy2(BASE / "linux/sessions.py", OUT)
        shutil.copy2(BASE / "linux/login.py", OUT)
    else:
        return
    assert not any("webview" in p.name.lower() or "webkit" in p.name.lower()
                   or p.suffix in (".html", ".css") for p in OUT.rglob("*"))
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
