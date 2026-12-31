"""用临时站点执行实际文件操作，不需要网络或管理员权限。"""
import hashlib
import json
import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path

from mirror_publish import ANDROID_VERSION, include_android, publish
from unittest.mock import patch


class MirrorTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.web = root / "test site"
        self.web.mkdir()
        for version in ("1.2.0", "1.1.8.1", "notes"):
            (self.web / version).mkdir()
        (self.web / "1.1.2").symlink_to(self.web / "notes")
        (self.web / "1.1.3").touch()
        self.indexes = {}
        for name in ("manifest.json", "releases.json"):
            (self.web / name).write_text('["old"]')
            source = root / name
            source.write_text('["new"]')
            self.indexes[name] = str(source), hashlib.sha256(source.read_bytes()).hexdigest()

    def local(self, command):
        args = shlex.split(command)
        if args[0] == "sudo":
            args.pop(0)
        if args[0] == "rm":
            self.assertEqual(args[1:], ["-rf", "--", str(self.web / "1.1.8.1")])
            self.check_versions("new")
        result = subprocess.check_output(args, text=True)
        for name in self.indexes:
            self.assertIn(json.loads((self.web / name).read_text()), (["old"], ["new"]))
        return result

    def check_versions(self, version):
        for name in self.indexes:
            self.assertEqual(json.loads((self.web / name).read_text()), [version])

    def test_android_is_independent_of_github(self):
        folder = self.web / "android"
        folder.mkdir()
        apk = folder / f"reverb-{ANDROID_VERSION}.apk"
        apk.write_bytes(b"apk")
        versions = [{"tag": "9.9.9", "assets": [{"name": "Reverb.dmg"}]}]
        with patch("mirror_publish.ANDROID_SIZE", 3), patch(
                "mirror_publish.ANDROID_SHA256", hashlib.sha256(b"apk").hexdigest()):
            include_android(self.local, self.web, versions)
            include_android(self.local, self.web, versions)
            self.assertEqual(len(versions), 2)
            self.assertEqual(versions[0]["assets"], [{"name": "Reverb.dmg"}])
            self.assertEqual(versions[1]["tag"], ANDROID_VERSION)
            self.assertEqual([a["name"] for a in versions[1]["assets"]], ["reverb.apk"])
            for bad in (b"bad", b"short"):
                apk.write_bytes(bad)
                with self.assertRaises(ValueError):
                    include_android(self.local, self.web, versions)
        publish(self.local, str(self.web), self.indexes, {"1.2.0"})
        self.assertTrue(apk.exists())

    def test_switch(self):
        publish(self.local, str(self.web), self.indexes, {"1.2.0"})
        self.check_versions("new")
        self.assertEqual({p.name for p in self.web.iterdir()},
                         {*self.indexes, "1.2.0", "notes", "1.1.2", "1.1.3"})

    def test_bad_second_index(self):
        Path(self.indexes["releases.json"][0]).write_text("partial")
        with self.assertRaisesRegex(ValueError, "releases.json"):
            publish(self.local, str(self.web), self.indexes, {"1.2.0"})
        self.check_versions("old")
        self.assertTrue((self.web / "1.1.8.1").exists())

    def test_no_releases(self):
        with self.assertRaises(ValueError):
            publish(self.local, str(self.web), self.indexes, set())
        self.check_versions("old")


if __name__ == "__main__":
    unittest.main()
