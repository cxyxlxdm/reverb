"""Exercise GTK's real application chooser. Never select or start a target."""
from pathlib import Path
import runpy
import sys
from types import SimpleNamespace

root = Path(__file__).resolve().parents[2] / "build/Reverb"
sys.path.insert(0, str(root))
host = runpy.run_path(str(root / "reverb"))
Gtk, GLib = host["Gtk"], host["GLib"]
owner = SimpleNamespace(window=Gtk.Window(), consent=True)
# Check the allocation after GTK applies theme minima. Extra window
# decoration must not push the navigation or the search field down.
view = host["MainControls"](lambda *_: None, lambda *_: None)
owner.window.add(view)
view.attach_titlebar(owner.window)
owner.window.set_default_size(900, 600)
owner.window.show_all()
while Gtk.events_pending():
    Gtk.main_iteration_do(False)
origin = view.translate_coordinates(owner.window, 0, 0)
assert origin and origin[1] <= 10, origin
assert len(view.window_buttons)==3
print("GTK unified titlebar passed", origin)
seen = []
folder = Path(GLib.get_user_runtime_dir()) / "reverb-share"
before = set(folder.glob("*"))


def cancel():
    for window in Gtk.Window.list_toplevels():
        if isinstance(window, Gtk.AppChooserDialog):
            seen.append(window.get_title())
            window.response(Gtk.ResponseType.CANCEL)
            return False
    return True


for item in ({"title": "Share text", "text": "Reverb"}, {"title": "Share image", "poster": {}}):
    GLib.timeout_add(100, cancel)
    assert host["Reverb"].share(owner, item) == "cancel"
assert len(seen) == 2
assert set(folder.glob("*")) == before
owner.window.destroy()
print("GTK text and image chooser cancellation passed")
