"""A profile-specific reference points to a secret in the desktop keyring."""
import json
import subprocess
import time
import uuid
import re
import secrets

SCOPES = {
    "bilibili": ("SESSDATA", ".bilibili.com", "https://api.bilibili.com/"),
    "netease": ("MUSIC_U", ".music.163.com", "https://music.163.com/"),
}


class Sessions:
    def __init__(self, home):
        self.home = home

    def device_id(self):
        # Per-profile random installation ID, never a hardware or OS identifier.
        path = self.home / "netease-device"
        if path.exists():
            value = path.read_text()
            if re.fullmatch('[0-9A-F]{52}', value):
                return value
        value = secrets.token_hex(26).upper()
        path.write_text(value)
        return value

    def path(self, name):
        return self.home / (SCOPES[name][0] + ".reference")

    def tool(self, name, action, value=None):
        ref = self.path(name).read_text()
        args = ["/usr/bin/secret-tool", action]
        if action == "store":
            args.append("--label=Reverb · " + name)
        args.extend(["application", "reverb-desktop", "provider", name, "profile", ref])
        try:
            return subprocess.run(args, input=value or b"", stdout=subprocess.PIPE,
                                  stderr=subprocess.DEVNULL, check=True, timeout=15).stdout
        except subprocess.SubprocessError:
            raise OSError("keyring unavailable") from None

    @staticmethod
    def valid(value, expires):
        return (0 < len(value) < 8192 and all(32 < ord(c) < 127 and c != ";" for c in value)
                and expires > time.time())

    def save(self, name, value, expires):
        if not self.valid(value, expires):
            raise ValueError()
        path = self.path(name)
        new = not path.exists()
        if new:
            path.write_text(uuid.uuid4().hex)
        try:
            self.tool(name, "store", json.dumps([value, expires]).encode())
        except OSError:
            if new:
                path.unlink(missing_ok=True)
            raise

    def read(self, name):
        if not self.path(name).exists():
            return None
        value, expires = json.loads(self.tool(name, "lookup"))
        if self.valid(value, expires):
            return value
        self.forget(name)
        return None

    def forget(self, name):
        if name == 'netease':
            (self.home / "netease-device").unlink(missing_ok=True)
        path = self.path(name)
        if path.exists():
            self.tool(name, "clear")
            path.unlink(missing_ok=True)
