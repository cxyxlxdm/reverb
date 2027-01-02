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
settings = host["Preferences"](owner.window, lambda *_: None)
settings.apply({"title": "Settings", "windowLabels": ["Close","Minimize","Zoom","Restore"],
                "dark": False, "accent": "#29776a", "raise": True, "editing": False,
                "groups": [{"label": "Settings", "help": "", "rows": [{"key": "theme", "kind": "choice",
                            "options": ["Light","Dark"], "label": "Theme", "value": 0}]}]})
while Gtk.events_pending():
    Gtk.main_iteration_do(False)
sizes = [(b.get_allocated_width(),b.get_allocated_height()) for b in settings.window_buttons]
assert len(sizes)==3 and all(w>=20 and h>=20 for w,h in sizes), sizes
settings.destroy()
print("GTK unified titlebar passed", origin, sizes)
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
