"""Synthetic session, separate processes, disposable home. No provider traffic."""
import sys
import time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "linux"))
from sessions import Sessions

vault = Sessions(Path.home())
marker = "test-" + "sample" * 5
if sys.argv[1] == "save":
    vault.save("bilibili", marker, int(time.time()) + 60)
    assert marker not in vault.path("bilibili").read_text()
else:
    assert vault.read("bilibili") == marker
    assert vault.read("netease") is None
    vault.forget("bilibili")
    assert vault.read("bilibili") is None
    print("Linux protected session round trip passed")
