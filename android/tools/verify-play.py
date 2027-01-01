"""Check the signed Google Play bundle before archiving it separately from the APK."""
import hashlib
import json
import re
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

PACKAGE = "com.yuyin.reverb.android"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def require(ok, message):
    if not ok:
        raise SystemExit("Play 验收失败：" + message)


def check_manifest(root):
    require(root.get("package") == PACKAGE, "包名不符")
    app = root.find("application")
    require(app is not None and app.get(ANDROID + "debuggable", "false") == "false", "调试包")
    authorities = {p.get(ANDROID + "authorities") for p in app.findall("provider")}
    require({PACKAGE + ".fileprovider", PACKAGE + ".androidx-startup"} <= authorities, "Provider authority 与正式包名不符")
    services = {s.get(ANDROID + "name") for s in app.findall("service")}
    require("com.yuyin.reverb.playback.PlaybackService" in services, "缺少播放服务")
    version = root.get(ANDROID + "versionName", "")
    code = root.get(ANDROID + "versionCode", "")
    require(re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", version) and code.isdigit(), "版本格式错误")
    require(int(code) > 31, "构建号必须高于历史 APK 1.2.4 (31)")
    return f"{version}-{code}"


def check_elf(name, data):
    # arm64-v8a ELF64，小端。所有 PT_LOAD 均需兼容 16 KiB 内存页。
    require(data[:6] == b"\x7fELF\x02\x01", name)
    offset = struct.unpack_from("<Q", data, 32)[0]
    size, count = struct.unpack_from("<HH", data, 54)
    headers = [offset + i * size for i in range(count)]
    loads = [p for p in headers if struct.unpack_from("<I", data, p)[0] == 1]
    require(loads and all(struct.unpack_from("<Q", data, p + 48)[0] >= 16384 for p in loads),
            f"{name} 不满足 16 KB 对齐")


def check_bundle(path, mapping, stage):
    manifest = (stage / "manifest.xml").read_bytes()
    version = check_manifest(ET.fromstring(manifest))
    options = json.loads((stage / "config.json").read_text())["optimizations"]
    require(options["uncompressNativeLibraries"]["alignment"] == "PAGE_ALIGNMENT_16K", "原生库 ZIP 对齐")
    require(any(d["value"] == "LANGUAGE" and d.get("negate") is True
                for d in options["splitsConfig"]["splitDimension"]), "内置语言被拆包")
    with ZipFile(path) as z:
        files = z.namelist()
        require(z.read("BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map")
                == mapping.read_bytes(), "混淆映射与 AAB 不一致")
        for asset in ("guide_intro.m4a", "seed_podcasts.json", "radio_stations.json"):
            require(z.getinfo("base/assets/" + asset).file_size > 0, "缺少 " + asset)
        require(not any("/assets/sensevoice/" in f or "/assets/translate/" in f for f in files),
                "不应内置离线模型")
        libs = [f for f in files if f.endswith(".so") and "/lib/arm64-v8a/" in f]
        require({"libonnxruntime.so", "libsherpa-onnx-jni.so", "libreverb_translate.so"}
                <= {Path(f).name for f in libs}, "缺少本地引擎")
        for lib in libs:
            check_elf(lib, z.read(lib))
        dex = b"".join(z.read(f) for f in files if f.endswith(".dex"))
        resources = z.read("base/resources.pb")
        require(b"ModelStore" in dex and b"Google Play" in resources, "缺少模型下载器或渠道说明")
        require(b"update/" not in z.read("base/res/xml/file_paths.xml"), "仍向安装器授权更新目录")
        payload = manifest + dex + resources
        for forbidden in (b"REQUEST_INSTALL_PACKAGES", b"FOREGROUND_SERVICE_DATA_SYNC",
                          b"UpdateDownloadService", b"MANAGE_UNKNOWN_APP_SOURCES",
                          b"application/vnd.android.package-archive", b"reverb.apk",
                          b"cxyxl.cn/reverb/downloads/releases.json", b"api.github.com/repos/cxyxlxdm/reverb",
                          b"update_action_install", b"set_check_update", b"play_launcher_name"):
            require(forbidden not in payload, "残留站外更新：" + forbidden.decode())
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    (stage / "name").write_text(f"{version}-{digest[:12]}\n")
    (stage / "SHA256SUMS").write_text(f"{digest}  reverb-play.aab\n"
                                       f"{hashlib.sha256(mapping.read_bytes()).hexdigest()}  mapping.txt\n")
    print(f"{PACKAGE} {version} · {path.stat().st_size:,} B · SHA-256 {digest}")


if __name__ == "__main__":
    check_bundle(*map(Path, sys.argv[1:]))
