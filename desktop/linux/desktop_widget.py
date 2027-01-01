"""Independent player card. Only its placement is stored outside the library."""
import json
from math import hypot, pi

from gi.repository import Gtk, Gdk, Pango, PangoCairo
from controls import color
from media_controls import UI, rounded


class DesktopWidget(Gtk.Window):
    def __init__(self, host, home):
        super().__init__(title="Reverb Widget")
        self.host = host
        self.placement = home / "widget-placement.json"
        self.set_decorated(False)
        self.set_resizable(False)
        self.set_skip_taskbar_hint(True)
        self.set_icon(host.window.get_icon())
        self.layouts = json.loads((UI / "widget-layout.json").read_text())
        self.card = None
        self.press = None
        self.top = False
        self.fixed = Gtk.Fixed()
        self.add(self.fixed)
        self.canvas = Gtk.DrawingArea()
        self.fixed.put(self.canvas, 0, 0)
        self.canvas.connect("draw", self.draw_card)
        self.canvas.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK |
                               Gdk.EventMask.BUTTON1_MOTION_MASK)
        self.canvas.connect("button-press-event", self.begin)
        self.canvas.connect("motion-notify-event", self.move_card)
        self.canvas.connect("button-release-event", self.release)
        style = Gtk.CssProvider()
        style.load_from_data(b"button { min-width: 0; min-height: 0; padding: 0; border: none; }")
        self.buttons = {}
        for name in ("back", "play", "next"):
            button = Gtk.Button()
            button.get_style_context().add_provider(style, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
            button.set_relief(Gtk.ReliefStyle.NONE)
            button.connect("clicked", lambda _, key=name: self.action(key))
            button.connect("draw", self.draw_button, name)
            self.fixed.put(button, 0, 0)
            self.buttons[name] = button
        self.connect("delete-event", lambda *_: self.action("off") or True)
        self.connect("configure-event", self.remember)
        self.connect("key-press-event", self.key)
        self.fixed.show()
        self.canvas.show()

    def action(self, name):
        if name == "quit":
            self.host.window.destroy()
            return
        if name == "open":
            self.host.window.present()
        self.host.control_event(dict(id=0, event="widget", value=name))

    def key(self, _, event):
        if event.keyval == Gdk.KEY_Menu:
            self.menu(event)
        elif event.keyval == Gdk.KEY_Escape:
            self.action("open")
        else:
            return False
        return True

    def menu(self, event):
        menu = Gtk.Menu()
        def add(key, label):
            item = Gtk.MenuItem.new_with_label(label)
            item.connect("activate", lambda _: self.action(key))
            menu.append(item)
        add("open", self.card["open"])
        pin = Gtk.CheckMenuItem.new_with_label(self.card["top"])
        pin.set_active(self.top)
        def toggle(item):
            self.top = item.get_active()
            self.set_keep_above(self.top)
            self.remember()
        pin.connect("toggled", toggle)
        menu.append(pin)
        menu.append(Gtk.SeparatorMenuItem())
        for key, title in self.card["sizes"].items():
            if key != "off":
                add(key, ("✓  " if key == self.card["size"] else "     ") + title)
        menu.append(Gtk.SeparatorMenuItem())
        add("off", self.card["sizes"]["off"])
        add("quit", self.card["quit"])
        menu.attach_to_widget(self, None)
        menu.connect("selection-done", lambda m: m.destroy())
        menu.show_all()
        menu.popup_at_pointer(event)

    def begin(self, _, event):
        if event.button == 3:
            self.menu(event)
        elif event.button == 1:
            self.press = event.x_root, event.y_root, event.time

    def move_card(self, _, event):
        if self.press:
            x, y, when = self.press
            if hypot(x-event.x_root, y-event.y_root) > 5:
                self.press = None
                self.begin_move_drag(1, int(x), int(y), when)

    def release(self, _, event):
        if self.press and event.button == 1:
            self.press = None
            self.action("open")

    def remember(self, *_):
        if not self.get_visible():
            return
        try:
            self.placement.write_text(json.dumps([*self.get_position(), self.top]))
        except OSError:
            pass

    def place(self, width, height):
        display = self.get_display()
        area = display.get_monitor_at_window(self.host.window.get_window()).get_workarea()
        x, y = area.x + area.width-width-24, area.y + 24
        if self.get_visible():
            x, y = self.get_position()
        else:
            try:
                left, top, pinned = json.loads(self.placement.read_text())
                x, y = int(left), int(top)
                self.top = pinned is True
            except (OSError, TypeError, ValueError):
                pass
            self.set_keep_above(self.top)
        area = display.get_monitor_at_point(max(-32768, min(32767, x)), max(-32768, min(32767, y))).get_workarea()
        self.move(max(area.x, min(x, area.x+area.width-width)), max(area.y, min(y, area.y+area.height-height)))

    def update_card(self, frame):
        card = frame["widget"]
        colors = {k: frame[k] for k in ("ink", "panel", "muted", "fill", "accent", "searchFill")}
        if card == self.card and colors == self.colors:
            return
        resized = not self.card or self.card["size"] != card["size"]
        self.card, self.colors = card, colors
        self.layout = self.layouts[card["size"]]
        self.canvas.get_accessible().set_name(card["title"] + " " + card["show"] + " " + card["time"])
        for key, button in self.buttons.items():
            visible = key in self.layout and bool(card[key])
            button.set_visible(visible)
            if visible:
                x, y, w, h = self.layout[key]
                self.fixed.move(button, x, y)
                button.set_size_request(w, h)
                button.get_accessible().set_name(card[key])
                button.set_tooltip_text(card[key])
        if resized:
            w, h = self.layout["size"]
            self.canvas.set_size_request(w, h)
            self.resize(w, h)
            self.place(w, h)
            self.show()
        self.queue_draw()

    def draw_card(self, _, cr):
        data, theme = self.card, self.colors
        color(cr, theme["panel"])
        cr.paint()
        x, y, w, h = self.layout["art"]
        image = self.host.main_controls.artwork.image(data["art"])
        iw, ih = image.get_width(), image.get_height()
        scale = max(w/iw, h/ih)
        cr.save()
        rounded(cr, x, y, w, h, 10)
        cr.clip()
        cr.translate(x+(w-iw*scale)/2, y+(h-ih*scale)/2)
        cr.scale(scale, scale)
        Gdk.cairo_set_source_pixbuf(cr, image, 0, 0)
        cr.paint()
        cr.restore()
        for name in ("title", "show", "time"):
            x, y, w, h, size = self.layout[name]
            text = self.create_pango_layout(data[name])
            font = Pango.FontDescription("sans bold" if name == "title" else "sans")
            font.set_absolute_size(size*Pango.SCALE)
            text.set_font_description(font)
            text.set_width(w*Pango.SCALE)
            text.set_height(-2 if name == "title" and data["size"] != "strip" else -1)
            text.set_ellipsize(Pango.EllipsizeMode.END)
            text.set_wrap(Pango.WrapMode.WORD_CHAR)
            color(cr, theme["ink" if name == "title" else "muted"])
            cr.save()
            cr.rectangle(x, y, w, h)
            cr.clip()
            cr.move_to(x, y+max(0, (h-text.get_pixel_size()[1])//2))
            PangoCairo.show_layout(cr, text)
            cr.restore()
        if data["progress"] >= 0:
            x, y, w, h = self.layout["progress"]
            for key, length in (("searchFill", w), ("accent", w*data["progress"]/1000)):
                if length > 0:
                    color(cr, theme[key])
                    rounded(cr, x, y, length, h, h/2)
                    cr.fill()
        return True

    def draw_button(self, button, cr, key):
        w, h = button.get_allocated_width(), button.get_allocated_height()
        cr.translate(w/2, h/2)
        r = min(w, h)/2
        state = button.get_state_flags()
        if state & Gtk.StateFlags.ACTIVE:
            r *= .92
        color(cr, self.colors["fill"], .83 if state & Gtk.StateFlags.PRELIGHT else 1)
        cr.arc(0, 0, r-1, 0, 2*pi)
        cr.fill()
        color(cr, "white")
        cr.scale(r/16, r/16)
        if key == "play" and self.card["playing"]:
            for x in (-5, 1):
                cr.rectangle(x, -6, 4, 12)
        else:
            if key != "play":
                if key == "back":
                    cr.scale(-1, 1)
                cr.rectangle(4, -6, 2, 12)
                cr.translate(-2, 0)
            cr.move_to(-4, -6)
            cr.line_to(6, 0)
            cr.line_to(-4, 6)
            cr.close_path()
        cr.fill()
        if button.has_visible_focus():
            cr.arc(0, 0, 12, 0, 2*pi)
            cr.set_line_width(1)
            cr.stroke()
        return True
