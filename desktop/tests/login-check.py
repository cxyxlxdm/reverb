"""Local Mac diagnostic. Test the shipped Linux QR client without saving any cookie."""
from pathlib import Path
import json
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "linux"))
from login import Login
from urllib.error import URLError
from provider import catalog


class MemoryOnly:
    def device_id(self):
        import secrets
        return secrets.token_hex(26).upper()

    def save(self, name, value, expires):
        self.value = value

    def read(self, name):
        return self.value


def main(name):
    session = MemoryOnly()
    qr = Login(session)
    command = lambda cmd: qr.run(json.dumps(dict(provider=name, cmd=cmd)))
    # The parent window consumes this private pipe. Never send it to a terminal.
    result = command("begin")
    print(result, flush=True)
    if not result.startswith('https://'):
        return
    for _ in range(82):
        time.sleep(2)
        status = command("poll")
        if status == "saved":
            op = "biliProfile" if name == "bilibili" else "profile"
            try:
                profile = json.loads(catalog(json.dumps(dict(op=op, fields={})), session))
            except Exception:
                print("profile-error", flush=True)
                return
            ok = (profile.get("data", {}).get("isLogin") if name == "bilibili"
                  else bool((profile.get("account") or {}).get("id")))
            print("verified" if ok else "unverified", flush=True)
            return
        print(status, flush=True)
        if status not in ("waiting", "confirm"):
            return
    print("expired", flush=True)


if __name__ == "__main__":
    if sys.stdout.isatty() or sys.argv[1:] not in (["bilibili"], ["netease"]):
        sys.exit("Use the local login window.")
    try:
        main(sys.argv[1])
    except URLError:
        print("network-error", flush=True)
    except Exception:
        print("error", flush=True)
