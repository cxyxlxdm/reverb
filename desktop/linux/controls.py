"""Native controls for the local library. Never mount them over provider pages."""
from gi.repository import Gtk, Gdk, Pango
from media_controls import Artwork, MediaCell


class MainControls(Gtk.Overlay):
    def __init__(self, view, send):
        super().__init__()
        self.add(view)
        self.view = view
        self.artwork = Artwork()
        self.send = send
        self.fields = {}
        self.updating = False
        self.connect("get-child-position", self.position)

    def position(self, overlay, widget, rect):
        if not hasattr(widget, "bounds"):
            return False
        rect.x, rect.y, rect.width, rect.height = widget.bounds
        return True

    def clear(self):
        for widget in self.fields.values():
            widget.destroy()
        self.fields.clear()
        self.artwork.cache.clear()

    def make(self, item):
        kind, ident = item["kind"], item["id"]

        def send(event, value=None):
            if not self.updating and ident in self.fields:
                self.send(dict(id=ident, event=event, value=value, revision=widget.revision))

        if kind == "media":
            widget = MediaCell(item, send)
        elif kind == "search":
            widget = Gtk.Entry(placeholder_text=item["placeholder"], max_length=item["limit"])
            widget.set_width_chars(1)
            widget.set_icon_from_icon_name(Gtk.EntryIconPosition.SECONDARY, "edit-clear-symbolic")
            widget.connect("icon-release", lambda w, *_: w.set_text(""))
            widget.connect("activate", lambda w: send("enter", w.get_text()))
            widget.connect("focus-in-event", lambda *_: send("focus"))

            def edit(entry):
                if not self.updating:
                    entry.revision += 1
                    send("input", entry.get_text())
            widget.connect("changed", edit)
        elif kind == "choice":
            widget = Gtk.MenuButton()
            widget.set_relief(Gtk.ReliefStyle.NONE)
            widget.options = None
            widget.box = Gtk.Box(spacing=3)
            widget.caption = Gtk.Label(ellipsize=Pango.EllipsizeMode.END)
            widget.box.pack_start(widget.caption, True, True, 0)
            widget.box.add(Gtk.Image.new_from_icon_name("pan-down-symbolic", Gtk.IconSize.MENU))
            widget.add(widget.box)
            widget.pick = lambda i: send("choose", i)
        elif kind == "range":
            widget = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 1, 1)
            widget.set_draw_value(False)
            widget.set_digits(0)
            widget.dragging = False

            def begin(*_):
                widget.dragging = True

            def end(*_):
                widget.dragging = False
                send("choose", round(widget.get_value()))
            widget.connect("button-press-event", begin)
            widget.connect("button-release-event", end)
            widget.connect("value-changed", lambda w: None if w.dragging else send("choose", round(w.get_value())))
        else:
            widget = Gtk.Button.new_with_label(item["label"])
            widget.set_relief(Gtk.ReliefStyle.NONE)
            label = widget.get_child()
            label.set_ellipsize(Pango.EllipsizeMode.END)
            if kind == "side":
                label.set_xalign(0)
            widget.connect("clicked", lambda *_: send("click"))
        widget.kind = kind
        widget.revision = 0
        widget.style_key = None
        widget.css = Gtk.CssProvider()
        if kind == "media":
            widget.css.load_from_data(b"button { padding:0; border:0; min-width:0; min-height:0; }")
        widget.get_style_context().add_provider(widget.css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        widget.connect("key-press-event", self.key, send)
        widget.connect("scroll-event", self.wheel, send)
        self.add_overlay(widget)
        return widget

    def key(self, widget, event, send):
        if event.state & Gdk.ModifierType.CONTROL_MASK:
            code = Gdk.keyval_to_unicode(event.keyval)
            if code and chr(code).lower() in ",12345f":
                send("shortcut", chr(code).lower())
                return True
        if widget.kind in ("segment", "music", "side"):
            step = {Gdk.KEY_Left: -1, Gdk.KEY_Up: -1, Gdk.KEY_Right: 1, Gdk.KEY_Down: 1}.get(event.keyval)
            if step:
                send("arrow", step)
                return True
        if event.keyval == Gdk.KEY_Escape:
            self.view.grab_focus()
            send("escape")
            return True
        return False

    def wheel(self, widget, event, send):
        if widget.kind == "range":
            return False
        smooth, dx, dy = event.get_scroll_deltas()
        if abs(dx) > abs(dy):
            send("horizontal", round(dx * 42))
            return True
        send("scroll", round(42 * dy) if smooth else (-52 if event.direction == Gdk.ScrollDirection.UP else 52))
        return True

    def update(self, w, item, spec):
        kind = item["kind"]
        w.bounds = tuple(item[k] for k in ("x", "y", "w", "h"))
        w.set_sensitive(not item["disabled"])
        w.get_accessible().set_name(item["label"])
        if kind == "media":
            w.update_cell(item, spec, self.artwork)
            return
        if kind in ("segment", "music", "side") and w.get_label() != item["label"]:
            w.set_label(item["label"])
        if kind == "search":
            w.set_placeholder_text(item["placeholder"])
            if w.revision <= item["revision"] and w.get_text() != item["value"]:
                w.revision = item["revision"]
                w.set_text(item["value"])
                w.set_position(-1)
        elif kind == "choice":
            if w.options != item["options"]:
                menu = Gtk.Menu()
                w.options = item["options"]
                for i, text in enumerate(w.options):
                    option = Gtk.MenuItem(label=text)
                    option.connect("activate", lambda _, index=i: w.pick(index))
                    menu.append(option)
                menu.show_all()
                w.set_popup(menu)
            w.caption.set_text(w.options[item["value"]] if item["value"] >= 0 else "")
        elif kind == "range" and not w.dragging:
            w.set_range(0, max(1, item["max"]))
            w.set_value(item["value"])
        selected = item["selected"]
        bg = spec["paper"]
        fg = spec["ink"]
        if kind == "segment":
            bg = spec["panel"] if selected else f'mix({spec["toolbar"]},{fg},0.05)'
        elif kind == "side":
            bg = f'mix({spec["toolbar"]},{fg},0.1)' if selected else spec["toolbar"]
        elif kind == "music":
            fg = spec["accent"] if selected else spec["muted"]
        elif kind == "search":
            bg = spec["panel"]
        weight = 600 if selected else 400
        css = f"""* {{font-size:{item["size"]}px;font-weight:{weight};padding:0;margin:0;
          min-height:0;min-width:0;background:{bg};color:{fg};box-shadow:none;border:0;
          border-radius:6px;text-shadow:none;}}
          button:hover {{background:mix({bg},{fg},0.06);}}
          entry {{padding:0 5px;}} entry:focus {{box-shadow:inset 0 -2px {spec["accent"]};}}"""
        if kind == "range":
            css = f"""scale {{padding:0 8px;background:{bg};min-height:16px;}}
              trough {{min-height:4px;}} highlight {{background:{spec["accent"]};}}
              slider {{min-width:14px;min-height:14px;margin:-6px;}}"""
        if kind == "side":
            css += f"button:hover {{background:{bg};}}"
        if css != w.style_key:
            w.css.load_from_data(css.encode())
            w.style_key = css

    def apply(self, spec):
        items = spec["fields"]
        if not spec["art"]:
            self.artwork.cache.clear()
        self.updating = True
        try:
            wanted = {item["id"] for item in items}
            for ident in list(self.fields.keys() - wanted):
                old = self.fields.pop(ident)
                # A clicked native button can open a page dialog. Keep Esc,
                # Return and keyboard focus in that dialog when its invoker goes.
                if old.is_focus():
                    self.view.grab_focus()
                old.destroy()
            for item in items:
                ident = item["id"]
                if ident not in self.fields:
                    self.fields[ident] = self.make(item)
                widget = self.fields[ident]
                self.update(widget, item, spec)
                widget.show_all()
                if item["focus"]:
                    widget.grab_focus()
            self.queue_resize()
            return str(len(self.fields))
        except Exception:
            self.clear()
            raise
        finally:
            self.updating = False
