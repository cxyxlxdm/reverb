"""不用签名材料和设备，验证鸿蒙 ZIP 内外的字节、命令参数、退出码和临时文件。"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import zipfile


def main():
    tools = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory(prefix="release test ") as folder:
        root = Path(folder)
        dist = root / "dist"
        dist.mkdir()
        (root / "tools").mkdir()
        for name in ["with-release-app.sh", "install-device.sh"]:
            shutil.copy2(tools / name, root / "tools")
        payload = b"test\x00\xff"
        raw = dist / "reverb.app"
        package = dist / "reverb.app.zip"
        script = (tools.parent / "build-release.sh").read_text()
        pack = script[script.index("# H363：ZIP"):script.index('rm -rf "$BUILD_TMP"')]
        work = root / "work"
        work.mkdir()
        env = dict(os.environ, ROOT=folder, DIST=str(work), TMPDIR=folder,
                   HDC=str(root / "hdc"), RECORD=str(root / "path"))

        def build(archive):
            (work / raw.name).write_bytes(payload)
            subprocess.run(["bash", "-euo", "pipefail", "-c", pack],
                           env=dict(env, ARCHIVE_APPS=str(archive)), check=True)

        build(1)
        assert not raw.exists()
        with zipfile.ZipFile(package) as z:
            assert z.namelist() == [raw.name] and z.read(raw.name) == payload
        hdc = root / "hdc"
        hdc.write_text("""#!/bin/bash
case "$1" in
  list) echo test-device ;;
  install) echo "$3" > "$RECORD"; [ "$2" = -r ] && cmp "$3" expected || echo 'error: wrong payload' ;;
  *) echo 'error: unexpected operation'; exit 1 ;;
esac
""")
        hdc.chmod(0o700)
        (root / "expected").write_bytes(payload)
        install = ["tools/install-device.sh", "--app"]
        subprocess.run(install, cwd=root, env=env, check=True)
        path = Path((root / "path").read_text().strip())
        assert path.name == raw.name and not path.exists()
        wrapper = ["tools/with-release-app.sh"]
        failure = subprocess.run(wrapper + ["bash", "-c", 'echo "$1" > "$RECORD"; exit 42', "_"],
                                 cwd=root, env=env)
        assert failure.returncode == 42 and not Path((root / "path").read_text().strip()).exists()
        package.write_bytes(b"broken")
        assert subprocess.run(wrapper + ["true"], cwd=root, env=env, stderr=subprocess.PIPE).returncode
        build(0)
        assert raw.read_bytes() == payload and not package.exists()
        subprocess.run(wrapper + ["cmp", "expected"], cwd=root, env=env, check=True)
        print("PASS: release archive, device handoff, failure cleanup and raw compatibility")


if __name__ == "__main__":
    main()
