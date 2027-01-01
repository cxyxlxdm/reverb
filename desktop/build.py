"""在目标系统制作可搬移目录。测试工具和本机数据不进包。"""
import json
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
        width, height = struct.unpack(">II", icon[16:24])
        (OUT.parent / "Reverb.ico").write_bytes(
            struct.pack("<HHHBBBBHHII", 0, 1, 1, width, height, 0, 0, 1, 32, len(icon), 22) + icon)
        subprocess.run(["dotnet", "publish", BASE / "windows/Reverb.csproj", "-c", "Release",
                        "-r", "win-x64", "--self-contained", "true", "-o", OUT,
                        "-p:DebugType=None", "-p:DebugSymbols=false"], check=True)
        assert (OUT / "Reverb.exe").is_file()
        assert any(OUT.rglob("WebView2Loader.dll"))
    elif sys.platform == "linux":
        shutil.copy2(BASE / "linux/reverb", OUT)
    else:
        return
    dist = BASE / "dist"
    dist.mkdir(exist_ok=True)
    windows = sys.platform == "win32"
    name = "Reverb-Windows-x64" if windows else "Reverb-Linux"
    archive = shutil.make_archive(str(dist / name), "zip" if windows else "gztar", OUT.parent, OUT.name)
    with tempfile.TemporaryDirectory() as tmp:
        shutil.unpack_archive(archive, tmp)
        for path in OUT.rglob("*"):
            if path.is_file():
                assert (Path(tmp) / path.relative_to(OUT.parent)).read_bytes() == path.read_bytes()
        assert not list(Path(tmp).rglob("library-v1.json"))
        assert not list(Path(tmp).rglob("*.pdb"))


if __name__ == "__main__":
    main()
