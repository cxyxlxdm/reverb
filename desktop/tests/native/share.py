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
# This is a synthetic label in an isolated Xvfb session. Exercise the
# selection across a partial scroll without reading any system clipboard.
from controls import PolicyParagraph
reader=PolicyParagraph()
item=dict(text="隐私与数据 Privacy and permissions. Choisissez une langue.",w=182,full=100,offset=0,size=13)
reader.set_content(item,view.paragraph_attributes(item))
reader.bounds=(18,74,182,48)
view.add_overlay(reader)
reader.show_all()
owner.window.check_resize()
while Gtk.events_pending():
    Gtk.main_iteration_do(False)
reader.label.select_region(0,5)
item["offset"]=29
reader.set_content(item,view.paragraph_attributes(item))
assert reader.label.get_selection_bounds()==(True,0,5)
assert reader.get_vadjustment().get_value()==29
reader.destroy()
print("GTK privacy clip and selection passed")
changes = []
settings = host["Preferences"](owner.window, lambda key,value: changes.append((key,value)))
rows = [
    dict(key="scene", kind="segments", label="Scenes", options=["Daily","Commute","Sleep"],
         confirm="Change scene?", cancel="Cancel", accept="Switch", value=0),
    dict(key="action.custom", kind="action", label="Customize navigation"),
    dict(key="quickAccess", kind="routes", label="Quick access", options=["Discover","Library"], hint="Temporary"),
    dict(key="theme", kind="choice", options=["Light","Dark"], label="Theme", value=0),
    dict(key="fontScale", kind="slider", label="Scale", options=[str(i)+"%" for i in range(85,131,5)], value=3),
    dict(key="contextualRadio", kind="choice", label="Mix", options=["Random","Contextual"], value=0)
]
spec = {"title":"Settings", "windowLabels":["Close","Minimize","Zoom","Restore"],
        "dark":True, "accent":"#29776a", "raise":True, "editing":False,
        "groups":[{"label":"Settings", "help":"", "rows":rows}]}
settings.apply(spec)
while Gtk.events_pending():
    Gtk.main_iteration_do(False)
sizes = [(b.get_allocated_width(),b.get_allocated_height()) for b in settings.window_buttons]
assert len(sizes)==3 and all(w>=20 and h>=20 for w,h in sizes), sizes
controls = settings.controls
assert not changes
assert all(controls[key].get_allocated_width() > 400 for key in ("quickAccess","action.custom"))
assert controls["quickAccess"].get_accessible().get_description()=="Temporary"
controls["action.custom"].clicked()
controls["quickAccess"].get_popup().get_children()[1].activate()
controls["fontScale"].set_value(9)
controls["contextualRadio"].set_active(1)
assert changes == [("action.custom",None), ("quickAccess",1), ("fontScale",9), ("contextualRadio",1)]
changes.clear()
settings.apply(spec)
assert not changes and controls["fontScale"].percent.get_text()=="100%"
settings.destroy()
print("GTK preferences full rows, menu, slider and mix passed")
print("GTK unified titlebar passed", origin, sizes)
assert view.tab_marker([20,60,120],1,70)==90 and view.tab_marker([20,60,120],0,-90)==20
view.items=[]
view.vy,view.vh,view.top=52,400,10
chips=[dict(text=str(i)*60,size=13,strong=False,selected=i==4) for i in range(5)]
view.playlist_strip(chips,20,60,400,32)
assert all(y==60 and w==208 for _,x,y,w,h in view.items)
assert view.chip_offset==view.chip_limit==672
assert not view.scroll_chips(24,98,-52) and view.scroll_chips(24,108,-52)
assert view.chip_offset==620 and view.scroll_chips(24,108,-2000) and view.chip_offset==0
view.items=[]
view.playlist_strip(chips[:1],20,60,400,32)
assert not view.scroll_chips(24,108,52)
view.top=0
print("GTK horizontal playlist strip passed")
view.spec={"pager":1, "pagerCount":3}
assert view.drag_offset(52)==-26 and view.within_pages(-104)
view.spec["pager"]=2
assert view.drag_offset(52)==-8 and not view.within_pages(104)
view.spec=None
print("GTK tab interpolation and edge resistance passed")

from gi.repository import Gdk
replies=[]
view.send=replies.append
for editing in (True, False):
    key=1 if editing else 2
    prompt={"id":key, "title":"重命名" if editing else "清空音乐播放历史？",
            "cancel":"取消","ok":"重命名" if editing else "清空播放历史"}
    if editing:
        prompt.update(value="清晨散步",limit=500)
    else:
        prompt["message"]="此操作无法撤销。"
    frame={"scale":1,"prompt":prompt}
    view.frame(frame)
    dialog=view.prompt
    assert dialog.get_transient_for()==owner.window and dialog.get_modal()
    view.frame(frame)
    assert view.prompt is dialog
    loop=GLib.MainLoop()
    GLib.timeout_add(150,loop.quit)
    loop.run()
    assert dialog.get_titlebar().get_custom_title().get_text()==prompt["title"]
    window=dialog.get_window()
    capture=Gdk.pixbuf_get_from_window(window,0,0,window.get_width(),window.get_height())
    capture.savev(str(root.parent/("prompt-rename.png" if editing else "prompt-clear.png")),"png",[],[])
    if editing:
        entry=next(c for c in dialog.get_content_area().get_children() if isinstance(c,Gtk.Entry))
        assert entry.get_selection_bounds()==(0,4)
        entry.set_text("  ")
        assert not dialog.get_widget_for_response(Gtk.ResponseType.OK).get_sensitive()
        entry.set_text("午后书房")
        dialog.response(Gtk.ResponseType.OK)
    else:
        assert dialog.get_default_widget()==dialog.get_widget_for_response(Gtk.ResponseType.CANCEL)
        dialog.response(Gtk.ResponseType.CANCEL)
    assert replies[-1]==dict(id=key,event="prompt",value="午后书房" if editing else None)
    assert view.prompt is None
print("GTK native prompt focus, submit and safe cancellation passed")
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
