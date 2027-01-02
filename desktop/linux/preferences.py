"""Native modeless preferences. The library and all mutations stay in the main window."""
import math
import re
from controls import make_window_buttons, font_stack
from gi.repository import Gdk, GLib, Gtk, Pango


class Preferences(Gtk.Window):
    def __init__(self, owner, notify):
        super().__init__(transient_for=owner, destroy_with_parent=True)
        self.set_name("reverb-preferences")
        system = "highcontrast" in Gtk.Settings.get_default().get_property("gtk-theme-name").lower()
        self.header = Gtk.HeaderBar(show_close_button=system)
        self.window_buttons = [] if system else make_window_buttons(self)
        if self.window_buttons:
            lights = Gtk.Box(valign=Gtk.Align.CENTER)
            for button in self.window_buttons:
                lights.pack_start(button,False,False,0)
            self.header.pack_start(lights)
        self.article_back = Gtk.Button.new_from_icon_name("go-previous-symbolic", Gtk.IconSize.MENU)
        self.article_back.set_relief(Gtk.ReliefStyle.NONE)
        self.article_back.set_valign(Gtk.Align.CENTER)
        self.article_back.set_size_request(32, 32)
        self.article_back.set_no_show_all(True)
        self.article_back.connect("clicked", lambda *_: self.notify("cancel", None))
        self.header.pack_start(self.article_back)
        self.return_key = "action.custom"
        self.set_titlebar(self.header)
        self.set_default_size(520, 620)
        self.set_size_request(460, 560)
        self.set_position(Gtk.WindowPosition.CENTER_ON_PARENT)
        self.set_icon(owner.get_icon())
        self.notify = notify
        self.signature = None
        self.editing = False
        self.root_scroll = 0
        self.controls = {}
        self.styles = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_screen(self.get_screen(), self.styles,
                                                 Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.scroll = Gtk.ScrolledWindow()
        self.scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.add(self.scroll)
        self.form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=9, margin=20, margin_top=18)
        self.scroll.add(self.form)
        self.connect("key-press-event", self.key_pressed)
        self.connect("destroy", self.closed)

    def closed(self, *_):
        Gtk.StyleContext.remove_provider_for_screen(self.get_screen(), self.styles)
        self.notify("closed", None)

    def key_pressed(self, _, event):
        if event.keyval == Gdk.KEY_Escape or (event.state & Gdk.ModifierType.CONTROL_MASK
                                             and event.keyval == Gdk.KEY_w):
            if self.editing and event.keyval == Gdk.KEY_Escape:
                self.notify("cancel", None)
            else:
                self.close()
            return True
        return False

    def change(self, widget, key):
        if not self.updating:
            self.notify(key, widget.get_active())

    def scenes(self, spec):
        strip = Gtk.Box(spacing=2, homogeneous=True, margin_start=10, margin_end=10,
                        margin_top=10, margin_bottom=6)
        strip.get_style_context().add_class("scenes")

        def select(button, index):
            if self.updating or not button.get_active():
                return
            dialog = Gtk.MessageDialog(transient_for=self, modal=True, destroy_with_parent=True,
                                       text=spec["confirm"], secondary_text=spec["options"][index])
            dialog.add_button(spec["cancel"], Gtk.ResponseType.CANCEL)
            dialog.add_button(spec["accept"], Gtk.ResponseType.OK)
            accepted = dialog.run() == Gtk.ResponseType.OK
            dialog.destroy()
            if accepted:
                self.notify(spec["key"], index)
            else:
                self.updating = True
                strip.get_children()[strip.selected].set_active(True)
                self.updating = False

        for i, name in enumerate(spec["options"]):
            button = Gtk.RadioButton.new_with_label_from_widget(strip.get_children()[0] if i else None, name)
            button.set_mode(False)
            button.set_size_request(-1, 44)
            button.connect("toggled", select, i)
            strip.add(button)
        return strip

    def route_row(self, row, route):
        # Limit the payload to this app. The main window verifies the draft revision.
        target = Gtk.TargetEntry.new("application/x-reverb-route", Gtk.TargetFlags.SAME_APP, 1)
        grip = Gtk.Button(label="☰", relief=Gtk.ReliefStyle.NONE)
        grip.set_tooltip_text(route["dragLabel"])
        grip.get_accessible().set_name(route["dragLabel"])
        grip.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, [target], Gdk.DragAction.MOVE)
        grip.drag_source_set_icon_name("view-list-symbolic")

        def provide(_, context, data, info, timestamp):
            text = str(route["revision"]) + "/" + route["id"]
            data.set(data.get_target(), 8, text.encode())

        def receive(_, context, x, y, data, info, timestamp):
            revision, _, source = data.get_data().decode().partition("/")
            valid = revision == str(route["revision"]) and source != route["id"]
            Gtk.drag_finish(context, valid, False, timestamp)
            if valid:
                self.notify("moveRoute", dict(revision=route["revision"], **{"from": source, "to": route["id"]}))

        grip.connect("drag-data-get", provide)
        row.drag_dest_set(Gtk.DestDefaults.ALL, [target], Gdk.DragAction.MOVE)
        row.connect("drag-data-received", receive)
        row.pack_start(grip, False, False, 0)
        row.reorder_child(grip, 0)
        home = Gtk.Button.new_from_icon_name("go-home-symbolic", Gtk.IconSize.BUTTON)
        home.set_tooltip_text(route["homeLabel"])
        home.get_accessible().set_name(route["homeLabel"])
        if route["home"]:
            home.get_style_context().add_class("route-home")
        home.connect("clicked", lambda *_: self.notify("home." + route["id"], None))
        row.pack_end(home, False, False, 0)

    def navigation(self, row, spec, label, control, card, index):
        # 和 Mac 一样让图标、文字和空白处都可以打开编辑器或快捷菜单。
        key = spec["key"]
        control.set_relief(Gtk.ReliefStyle.NONE)
        child = control.get_child()
        if child:
            control.remove(child)
        # 系统图标主题对同一个键可能给出扳手或齿轮，按 24 点槽位绘制滑杆和四宫格。
        icon = Gtk.DrawingArea()
        icon.set_size_request(24, 24)
        icon.set_valign(Gtk.Align.CENTER)
        def draw(widget, cr):
            tint = widget.get_style_context().get_color(widget.get_state_flags())
            Gdk.cairo_set_source_rgba(cr, tint)
            cr.set_line_width(1.25)
            if key == "action.aboutApp":
                cr.arc(12, 12, 7, 0, math.tau)
                cr.move_to(12, 10)
                cr.line_to(12, 16)
                cr.move_to(12, 7)
                cr.line_to(12, 8.5)
            elif key == "action.licenseTitle":
                cr.rectangle(5, 4, 11, 15)
                for y in (8, 11):
                    cr.move_to(8, y)
                    cr.line_to(13, y)
                cr.new_sub_path()
                cr.arc(15, 15, 3, 0, math.tau)
                cr.move_to(17, 17)
                cr.line_to(20, 20)
            elif key == "action.privacyTitle":
                cr.move_to(5, 5)
                for point in [(12, 3), (19, 5), (19, 12), (16, 17), (12, 20), (8, 17), (5, 12)]:
                    cr.line_to(*point)
                cr.close_path()
                cr.move_to(8, 11)
                cr.line_to(11, 14)
                cr.line_to(16, 8)
            elif key == "action.custom":
                for x, y in [(9, 8), (15, 12), (9, 16)]:
                    cr.move_to(5, y)
                    cr.line_to(x-1.5, y)
                    cr.move_to(x+1.5, y)
                    cr.line_to(19, y)
                    cr.new_sub_path()
                    cr.arc(x, y, 1.5, 0, math.tau)
            else:
                for x in (6, 13):
                    for y in (6, 13):
                        cr.rectangle(x, y, 5, 5)
            cr.stroke()
            return True
        icon.connect("draw", draw)
        icon.get_style_context().add_class("nav-icon")
        row.pack_start(icon, False, False, 0)
        row.reorder_child(icon, 0)
        if "hint" in spec:
            row.remove(label)
            text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3, valign=Gtk.Align.CENTER)
            text.add(label)
            hint = Gtk.Label(label=spec["hint"], xalign=0, wrap=True, max_width_chars=40)
            hint.get_style_context().add_class("hint")
            text.add(hint)
            row.pack_start(text, True, True, 0)
            control.get_accessible().set_description(spec["hint"])
        arrow = (Gtk.Label(label="↗") if key == "action.privacyTitle" else
                 Gtk.Image.new_from_icon_name("go-next-symbolic", Gtk.IconSize.MENU))
        arrow.get_style_context().add_class("hint")
        row.pack_end(arrow, False, False, 0)
        control.add(row)
        control.get_style_context().add_class("nav-row")
        if index and key != "action.custom":
            card.pack_start(Gtk.Separator(margin_start=46, margin_end=10), False, False, 0)
        if key == "quickAccess":
            control.set_margin_bottom(10)
        card.pack_start(control, False, False, 0)

    def build_article(self, article):
        self.article_back.get_accessible().set_name(article["back"])
        self.article_back.set_tooltip_text(article["back"])
        self.article_back.show()
        # Compensate for the different leading of callout and bold heading
        # fonts without accumulating a pixel at each paragraph.
        previous = 0
        for line in article["lines"]:
            shift = {"body": 1, "heading": -1}.get(line["style"], 0)
            # List sections have a standalone header, unlike a paragraph heading.
            if line["style"] == "heading" and article["key"] == "action.licenseTitle":
                shift = 1
            gap = line["gap"] + shift - previous
            previous = shift
            label = Gtk.Label(label=line["text"], xalign=0, wrap=True, selectable=True,
                              margin_top=gap, max_width_chars=50)
            # Match the title, callout, caption and headline line boxes, keeping
            # native wrapping and selection. Older Pango uses its natural leading.
            if hasattr(Pango, "attr_line_height_new_absolute"):
                height = {"title": 26, "body": 15, "caption": 13}.get(line["style"], 16)
                attrs = Pango.AttrList()
                attrs.insert(Pango.attr_line_height_new_absolute(height * Pango.SCALE))
                if line["style"] == "title" and " · " in line["text"]:
                    # A CJK font gives the middle dot a full ideograph's advance.
                    dot = Pango.attr_letter_spacing_new(-14 * Pango.SCALE)
                    dot.start_index = len(line["text"].split("·")[0].encode())
                    dot.end_index = dot.start_index + len("·".encode())
                    attrs.insert(Pango.attr_letter_spacing_new(-Pango.SCALE // 2))
                    attrs.change(dot)
                if line["text"].startswith("· ") and any("\u4e00" <= c <= "\u9fff" for c in line["text"]):
                    # Reduce the advance of the full-width CJK dot without changing line height.
                    bullet = Pango.attr_font_features_new("halt")
                    bullet.end_index = len("·".encode())
                    attrs.insert(bullet)
                label.set_attributes(attrs)
            label.get_style_context().add_class("article-" + line["style"])
            if line.get("detail"):
                row = Gtk.Box(spacing=16, margin_top=gap)
                label.set_margin_top(0)
                label.set_valign(Gtk.Align.CENTER)
                row.pack_start(label, True, True, 0)
                detail = Gtk.Label(label=line["detail"], xalign=1, selectable=True,
                                   valign=Gtk.Align.CENTER, margin_top=1)
                if hasattr(Pango, "attr_line_height_new_absolute"):
                    attrs = Pango.AttrList()
                    attrs.insert(Pango.attr_line_height_new_absolute(13 * Pango.SCALE))
                    detail.set_attributes(attrs)
                detail.get_style_context().add_class("article-caption")
                row.pack_end(detail, False, False, 0)
                self.form.pack_start(row, False, False, 0)
            else:
                self.form.pack_start(label, False, False, 0)
        self.show_all()

    def build(self, groups, article):
        for child in self.form.get_children():
            child.destroy()
        self.controls.clear()
        # Let GTK reserve the scrollbar gutter when the article overflows.
        self.scroll.set_overlay_scrolling(not article)
        self.form.set_spacing(0 if article else 9)
        self.form.set_margin_top(24 if article else 18)
        self.form.set_margin_start(24 if article else 20)
        self.form.set_margin_end(24 if article else 20)
        if article:
            return self.build_article(article)
        self.article_back.hide()
        for index, group in enumerate(groups):
            title = Gtk.Label(label=group["label"], xalign=0, margin_start=10, margin_top=18 if index else 0)
            title.set_size_request(-1, 17)
            title.get_style_context().add_class("heading")
            self.form.pack_start(title, False, False, 0)
            card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            card.get_style_context().add_class("card")
            self.form.pack_start(card, False, False, 0)
            for i, spec in enumerate(group["rows"]):
                key, kind = spec["key"], spec["kind"]
                if kind == "segments":
                    self.controls[key] = self.scenes(spec)
                    card.pack_start(self.controls[key], False, False, 0)
                    continue
                row = Gtk.Box(spacing=12, margin_start=10, margin_end=10)
                navigation = key in ("action.custom", "quickAccess", "action.aboutApp",
                                     "action.privacyTitle", "action.licenseTitle")
                row.set_size_request(-1, 48 if navigation else 46 if self.editing else 37)
                label = Gtk.Label(label=spec["label"], xalign=0, wrap=True, max_width_chars=26)
                row.pack_start(label, True, True, 0)
                if kind == "choice":
                    control = Gtk.ComboBoxText()
                    for text in spec["options"]:
                        control.append_text(text)
                    control.connect("changed", self.change, key)
                elif kind == "slider":
                    control = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, len(spec["options"])-1, 1)
                    control.set_draw_value(False)
                    for tick in range(len(spec["options"])):
                        control.add_mark(tick, Gtk.PositionType.BOTTOM, None)
                    control.set_size_request(252, -1)
                    control.percent = Gtk.Label(xalign=1)
                    control.percent.get_style_context().add_class("hint")
                    row.pack_end(control.percent, False, False, 0)
                    control.connect("value-changed", lambda w, k=key: None if self.updating else self.notify(k, round(w.get_value())))
                elif kind == "routes":
                    control = Gtk.MenuButton()
                    control.set_relief(Gtk.ReliefStyle.NONE)
                    menu = Gtk.Menu()
                    for index, text in enumerate(spec["options"]):
                        item = Gtk.MenuItem(label=text)
                        item.connect("activate", lambda _, j=index, k=key: self.notify(k, j))
                        menu.append(item)
                    menu.show_all()
                    control.set_popup(menu)
                elif kind == "toggle":
                    control = Gtk.Switch()
                    control.connect("notify::active", lambda w, _, k=key: self.change(w, k))
                elif kind == "action":
                    control = Gtk.Button.new_from_icon_name("go-next-symbolic", Gtk.IconSize.BUTTON)
                    control.set_relief(Gtk.ReliefStyle.NONE)
                    control.connect("clicked", lambda _, k=key: self.notify(k, None))
                else:
                    control = Gtk.Label()
                control.set_valign(Gtk.Align.CENTER)
                control.get_accessible().set_name(spec["label"])
                label.set_mnemonic_widget(control)
                self.controls[key] = control
                if navigation:
                    self.navigation(row, spec, label, control, card, i)
                    continue
                if i:
                    card.pack_start(Gtk.Separator(margin_start=10, margin_end=10), False, False, 0)
                if kind == "slider":
                    row.set_size_request(-1, 31)
                    card.pack_start(row, False, False, 0)
                    control.set_halign(Gtk.Align.END)
                    control.set_margin_end(10)
                    control.set_margin_bottom(10)
                    card.pack_start(control, False, False, 0)
                    continue
                row.pack_end(control, False, False, 0)
                if "route" in spec:
                    self.route_row(row, spec["route"])
                card.pack_start(row, False, False, 0)
            if group["help"]:
                self.form.pack_start(Gtk.Label(label=group["help"], wrap=True, xalign=0,
                                               max_width_chars=46), False, False, 0)
        self.show_all()

    def apply(self, spec):
        self.set_title(spec["title"])
        self.header.set_title(spec["title"])
        for i,button in enumerate(self.window_buttons):
            key=3 if i==2 and self.is_maximized() else i
            button.get_accessible().set_name(spec["windowLabels"][key])
        groups = spec["groups"]
        self.updating = True
        try:
            accent = spec["accent"] if re.fullmatch("#[0-9a-fA-F]{6}", spec["accent"]) else "#29776a"
            bg, panel, ink, edge = ("#232323", "#313131", "#f4f4f4", "#464646") if spec["dark"] else (
                "#ffffff", "#f7f7f7", "#242424", "#eaeaea")
            # 填充色用于浅色背景，深色窗口的文字与线条另取主窗口同款浅色。
            tint = accent
            if spec["dark"]:
                tint = "#" + "".join(f"{round(int(accent[i:i+2], 16)*.48+132.6):02x}" for i in (1, 3, 5))
            css = f"""
            #reverb-preferences {{background-color:{bg};}}
            #reverb-preferences headerbar {{background:{bg};color:{ink};border-bottom:1px solid {edge};
                box-shadow:none;text-shadow:none;min-height:51px;padding:0 16px;}}
            #reverb-preferences headerbar .title {{color:{ink};font-weight:600;font-size:15px;}}
            #reverb-preferences decoration {{border:1px solid {edge};background:{bg};}}
            #reverb-preferences label {{color:{ink};font-family:{font_stack()};font-size:13px;}}
            #reverb-preferences .heading, #reverb-preferences .article-heading {{font-weight:600;}}
            #reverb-preferences .article-title {{font-size:22px;font-weight:600;}}
            #reverb-preferences .article-body {{font-size:12px;color:alpha({ink},.62);}}
            #reverb-preferences .article-caption {{font-size:10px;color:alpha({ink},.62);}}
            #reverb-preferences .card {{background-color:{panel};border-radius:12px;}}
            #reverb-preferences .hint {{color:alpha({ink},.62);font-size:10px;}}
            #reverb-preferences .nav-icon {{color:{tint};}}
            #reverb-preferences button.nav-row {{padding:0;border:0;border-radius:10px;}}
            #reverb-preferences .scenes {{background:alpha({ink},.06);border-radius:13px;padding:3px;}}
            #reverb-preferences .scenes button {{border:0;padding:0;background:transparent;border-radius:10px;}}
            #reverb-preferences .scenes button label {{color:alpha({ink},.68);font-size:12px;}}
            #reverb-preferences .scenes button:checked {{background:alpha({accent},.15);}}
            #reverb-preferences .scenes button:checked label {{color:{tint};font-weight:600;}}
            #reverb-preferences .scenes button:hover {{background:alpha({accent},.09);}}
            #reverb-preferences combobox button {{border-color:transparent;padding:0 2px;}}
            #reverb-preferences scale {{padding:1px 8px 6px;}}
            #reverb-preferences separator {{background:{edge};min-height:1px;}}
            #reverb-preferences button {{background:{panel};border-color:{edge};color:{ink};box-shadow:none;text-shadow:none;}}
            #reverb-preferences headerbar button {{min-height:20px;min-width:20px;margin:0;padding:0;border:0;}}
            #reverb-preferences button:hover {{background:{edge};}}
            #reverb-preferences button.radio:checked {{background:alpha({accent},.16);border-color:transparent;}}
            #reverb-preferences scale highlight {{background:alpha({ink},.18);border:0;}}
            #reverb-preferences scale trough {{background:alpha({ink},.1);border:0;min-height:6px;}}
            #reverb-preferences scale slider {{background:#ffffff;border:1px solid {edge};border-radius:10px;}}
            #reverb-preferences scale mark indicator {{min-height:2px;}}
            #reverb-preferences button.route-home, #reverb-preferences box:drop(active) {{
                background:alpha({accent},.20);border-radius:8px;}}
            #reverb-preferences switch:checked {{background:{accent};}}
            """
            self.styles.load_from_data(css.encode())
            signature = [(r["key"], r["label"], r.get("options"), r.get("route")) for g in groups for r in g["rows"]]
            article = spec.get("article")
            if article:
                signature = article
            if signature != self.signature:
                focus = self.get_focus()
                key = next((k for k, w in self.controls.items() if w == focus), "theme")
                scroll = self.scroll.get_vadjustment()
                top = scroll.get_value()
                if self.editing != spec["editing"]:
                    self.editing = spec["editing"]
                    if self.editing:
                        self.root_scroll = top
                        self.return_key = article["key"] if article else "action.custom"
                    top = 0 if self.editing else self.root_scroll
                    key = "templates" if self.editing else self.return_key
                self.signature = signature
                self.build(groups, article)
                if article:
                    self.article_back.grab_focus()
                else:
                    self.controls.get(key, next(iter(self.controls.values()))).grab_focus()
                GLib.idle_add(scroll.set_value, top)
            for group in groups:
                for row in group["rows"]:
                    w = self.controls[row["key"]]
                    if row["kind"] in ("choice", "toggle"):
                        w.set_active(row["value"])
                    elif row["kind"] == "segments":
                        w.selected = row["value"]
                        w.get_children()[w.selected].set_active(True)
                    elif row["kind"] == "slider":
                        w.set_value(row["value"])
                        w.percent.set_text(row["options"][row["value"]])
                    elif row["kind"] == "text":
                        w.set_text(row["value"])
        finally:
            self.updating = False
        if spec["raise"]:
            self.present()
