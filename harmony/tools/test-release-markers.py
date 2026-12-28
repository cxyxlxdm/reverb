"""Exercise the release script's binary guards without access to signing keys."""
from pathlib import Path
import subprocess
import tempfile
import zipfile


def main():
    script = (Path(__file__).resolve().parents[1] / 'build-release.sh').read_text()
    guard = script[script.index('if LC_ALL=C grep -aFq debugKey'):script.index('# 硬规矩 1:包里有')]
    guard += script[script.index('# H336:'):script.index('rm -rf "$BUILD_TMP"')]
    with tempfile.TemporaryDirectory() as folder:
        for name, abc, result, diagnostic in [
            ('valid', b'\xff\x80\x00ModelStore\xfe', 0, '下载器在包内'),
            ('missing', b'\xff\x00Other', 1, '缺少 ModelStore'),
            ('no-code', None, 1, '不能从最终 HAP 提取'),
            ('empty', b'', 1, '不能从最终 HAP 提取'),
            ('debug', b'ModelStore\xfedebugKey', 1, '调试签名'),
        ]:
            with zipfile.ZipFile(Path(folder) / 'sample.hap', 'w') as archive:
                archive.writestr('resources/banner.txt', 'ModelStore')
                if abc is not None:
                    archive.writestr('ets/modules.abc', abc)
            run = subprocess.run(['bash', '-ec', 'BUILD_TMP=.; HAP=sample.hap\n' + guard],
                                 cwd=folder, capture_output=True, text=True)
            if run.returncode != result or diagnostic not in run.stdout:
                raise RuntimeError((name, run.returncode, run.stdout, run.stderr))
            print('PASS', name)


if __name__ == '__main__':
    main()
