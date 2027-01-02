"""Native Mac-style page metrics, GTK scrolling and frame-clock transitions."""
import base64
import io
import math
import random
import time
import cairo
import gi
gi.require_version("PangoCairo", "1.0")
from gi.repository import Gtk, Gdk, Pango, PangoCairo, GLib
from media_controls import Artwork, MediaCell, rounded, channel_shadow, typeface, select_script, font_stack


def window_motion(window):
    # A compositor is required for top-level opacity. Never hide an X11 window
    # on a non-composited desktop or defer session shutdown.
    if not window.is_composited() or not Gtk.Settings.get_default().get_property("gtk-enable-animations"):
        return
    window.set_opacity(.02)
    start = None
    closing = False
    running = True

    def tick(widget, clock):
        nonlocal start, running
        start = start or clock.get_frame_time()
        progress = min(1, (clock.get_frame_time() - start) / (110000 if closing else 180000))
        widget.set_opacity(1-progress**2 if closing else 1-(1-progress)**3)
        if progress < 1:
            return True
        running = False
        if closing:
            GLib.idle_add(widget.destroy)
        return False

    def close(widget, _event):
        nonlocal closing, start
        if not closing:
            closing, start = True, None
            if not running:
                widget.add_tick_callback(tick)
        return True

    window.add_tick_callback(tick)
    window.connect("delete-event", close)


def color(ctx, value, alpha=1):
    rgba = Gdk.RGBA()
    rgba.parse(value)
    ctx.set_source_rgba(rgba.red, rgba.green, rgba.blue, alpha)


def draw_minutes(scale, cr):
    # GtkScale still handles the grab, keyboard, RTL and accessible range.
    if 'highcontrast' in scale.get_settings().get_property('gtk-theme-name').lower():
        return False
    width, cy = scale.get_allocated_width(), scale.get_allocated_height()/2
    adjustment = scale.get_adjustment()
    steps = max(1, round(adjustment.get_upper()-adjustment.get_lower()))
    value = (scale.get_value()-adjustment.get_lower())/steps
    rtl = scale.get_flippable() and scale.get_direction() == Gtk.TextDirection.RTL
    cr.save()
    if rtl ^ scale.get_inverted():
        cr.translate(width, 0)
        cr.scale(-1, 1)
    span = max(1, width-20)
    cx = 10+round(span*value)
    ink = scale.get_style_context().get_color(Gtk.StateFlags.NORMAL)
    dark = ink.red > .5
    def shade(light, night):
        level = (night if dark else light)/255
        cr.set_source_rgb(level, level, level)
    for length, light, night in ((width, 230, 78), (cx, 197, 133)):
        shade(light, night)
        rounded(cr, 0, cy-3, length, 6, 3)
        cr.fill()
    shade(204, 115)
    for i in range(steps+1):
        cr.rectangle(9+round(i*span/steps), cy+6, 2, 2)
    cr.fill()
    for r, opacity in ((11, .045), (10, .07)):
        cr.set_source_rgba(0, 0, 0, opacity)
        cr.arc(cx, cy+1, r, 0, math.tau)
        cr.fill()
    shade(248 if scale.dragging else 255, 225)
    cr.arc(cx, cy, 10, 0, math.tau)
    cr.fill()
    if scale.has_visible_focus():
        color(cr, '#007aff', .7)
        cr.arc(cx, cy, 11, 0, math.tau)
        cr.set_line_width(2)
        cr.stroke()
    cr.restore()
    return True


def paint_picture(ctx, item, w, h, artwork):
    if 'qr' in item:
        rows = item['qr']
        # Render directly at display size. Keep four quiet modules and
        # round shared edges only once, also for a partially scrolled QR.
        h = item.get('full', h)
        ctx.translate(0, -item.get('offset', 0))
        border = 1 if item.get('qrInset') else 4
        modules = len(rows)+2*border
        size = min(w, h)-2*item.get('qrInset', 0)
        if 'kind' not in item:  # printed poster
            size = max(1, size//modules)*modules
        edges = [(i*size+modules//2)//modules for i in range(border, modules-border+1)]
        color(ctx, 'white')
        ctx.paint()
        color(ctx, 'black')
        ctx.translate((w-size)//2, (h-size)//2)
        for y, row in enumerate(rows):
            for x, bit in enumerate(row):
                if bit == '1':
                    ctx.rectangle(edges[x], edges[y], edges[x+1]-edges[x], edges[y+1]-edges[y])
        ctx.fill()
        return
    data = item['poster']
    ctx.scale(w/360, h/480)
    song, lyrics = data['layout'] == 'song', data['layout'] == 'lyrics'
    stamps=data['layout'] in ('seals','month')
    ink, sub, gold = ('#ffffff', '#a6d6cc', '#e9c779') if song or lyrics or stamps else ('#183f41', '#55706a', '#e9c779')
    color(ctx, '#0e1416' if song or lyrics or stamps else '#faf6eb')
    ctx.paint()

    def picture(key, x, y, width, height, radius=0):
        pix = artwork.image(key)
        iw, ih = pix.get_width(), pix.get_height()
        scale = max(width/iw, height/ih)
        ctx.save()
        if radius:
            rounded(ctx, x, y, width, height, radius)
        else:
            ctx.rectangle(x, y, width, height)
        ctx.clip()
        ctx.translate(x+(width-iw*scale)/2, y+(height-ih*scale)/2)
        ctx.scale(scale, scale)
        Gdk.cairo_set_source_pixbuf(ctx, pix, 0, 0)
        ctx.paint()
        ctx.restore()

    def text(value, x, y, width, height, size, tone, bold=False, center=False, minimum=0):
        if not value:
            return
        layout = PangoCairo.create_layout(ctx)
        layout.set_width(width*Pango.SCALE)
        layout.set_wrap(Pango.WrapMode.WORD_CHAR)
        layout.set_text(value, -1)
        if center:
            layout.set_alignment(Pango.Alignment.CENTER)
        for pt in range(size, (minimum or size)-1, -1):
            layout.set_font_description(typeface(pt, bold))
            if layout.get_pixel_size()[1] <= height:
                break
        layout.set_height(height*Pango.SCALE)
        layout.set_ellipsize(Pango.EllipsizeMode.END)
        color(ctx, tone)
        ctx.save()
        ctx.rectangle(x, y, width, height)
        ctx.clip()
        ctx.move_to(x, y+max(0, (height-layout.get_pixel_size()[1])/2))
        PangoCairo.show_layout(ctx, layout)
        ctx.restore()

    if stamps:
        month=data['layout']=='month'
        text(data['title'],16,19,328,36,23,ink,True,True)
        text(data['author'],16,55,328,23,13,sub,False,True)
        for i,(title,value) in enumerate(data['cells']):
            if month:
                x,y=19+i%7*46,85+i//7*45
                text(title,x,y,46,20,12,sub,False,True)
                text(value,x,y+18,46,24,14,gold,True,True,10)
            else:
                x,y=18+i%3*108,88+i//3*80
                color(ctx,'#183f41')
                rounded(ctx,x+34,y,40,40,10)
                ctx.fill()
                text(title,x,y,108,40,22,sub,True,True)
                text(value,x+3,y+42,102,32,10,ink,False,True)
    elif song:
        bg = cairo.LinearGradient(0, 0, 360, 480)
        bg.add_color_stop_rgb(0, .10, .22, .22)
        bg.add_color_stop_rgb(1, .05, .08, .09)
        ctx.set_source(bg)
        ctx.paint()
        for r, tone in ((109, '#000000'), (39, gold), (4, '#000000')):
            color(ctx, tone)
            ctx.arc(218, 164, r, 0, math.tau)
            ctx.fill()
        color(ctx, '#242628')
        ctx.set_line_width(.7)
        for r in range(47, 108, 3):
            ctx.arc(218, 164, r, 0, math.tau)
            ctx.stroke()
        picture(data['cover'], 34, 64, 200, 200, 14)
        text(data['title'], 20, 287, 320, 57, 20, ink, True, True)
        text(data['author'], 20, 348, 320, 44, 15, sub, center=True)
    elif lyrics:
        picture(data['cover'], 0, 0, 360, 160)
        fade = cairo.LinearGradient(0, 65, 0, 160)
        fade.add_color_stop_rgba(0, .055, .078, .086, 0)
        fade.add_color_stop_rgba(1, .055, .078, .086, 1)
        ctx.set_source(fade)
        ctx.rectangle(0, 65, 360, 96)
        ctx.fill()
        text('“', 22, 120, 65, 74, 56, gold, True)
        text(data['quote'], 30, 181, 300, 148, 21, ink, minimum=10)
        color(ctx, gold)
        ctx.rectangle(30, 339, 28, 1.5)
        ctx.fill()
        text(data['title'], 30, 349, 300, 39, 15, sub, True)
        text(data['author'], 30, 390, 300, 20, 13, ink)
    else:
        picture(data['cover'], 0, 0, 360, 195)
        if data['time']:
            color(ctx, '#0a2628', .61)
            rounded(ctx, 20, 18, 90, 28, 14)
            ctx.fill()
            text(data['time'], 20, 18, 90, 28, 14, 'white', center=True)
        quote = data['quote']
        text(quote, 30, 209, 300, 109, 17, ink, minimum=10)
        text(data['title'], 30, 322 if quote else 228, 300, 54 if quote else 88, 17 if quote else 22, ink, True)
        text(data['author'], 30, 378 if quote else 322, 300, 29, 14, sub)
    if data['credit']:
        picture('guide', 20, 428, 36, 36, 8)
        text('余音 · Reverb', 64, 426, 210, 21, 13, ink, True)
        text(data['scan'], 64, 447, 210, 18, 11, sub)
        ctx.save()
        ctx.translate(280, 416)
        ctx.scale(1/3, 1/3)
        ctx.rectangle(0, 0, 180, 180)
        ctx.clip()
        paint_picture(ctx, {'qr': data['code']}, 180, 180, artwork)
        ctx.restore()


def poster(data, artwork, copy=False):
    image = cairo.ImageSurface(cairo.FORMAT_ARGB32, 1080, 1440)
    paint_picture(cairo.Context(image), {'poster': data}, 1080, 1440, artwork)
    if copy:
        clipboard = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
        clipboard.set_image(Gdk.pixbuf_get_from_surface(image, 0, 0, 1080, 1440))
        clipboard.store()
        return 'ok'
    stream = io.BytesIO()
    image.write_to_png(stream)
    return base64.b64encode(stream.getvalue()).decode()



def zoom_window(window):
    if window.is_maximized():
        window.unmaximize()
    else:
        window.maximize()


def make_window_buttons(window):
    buttons = []
    hovered = False
    dim = False

    def activation(*_):
        nonlocal dim
        dim = not window.is_active()
        for button in buttons:
            button.queue_draw()
    window.connect("notify::is-active",activation)

    def hover(_, event):
        nonlocal hovered
        hovered = event.type == Gdk.EventType.ENTER_NOTIFY
        for button in buttons:
            button.queue_draw()

    def paint(button, cr, index):
        rgb = [(255,95,87),(255,189,46),(40,200,64)][index]
        if dim and not hovered:
            level=92 if button.get_style_context().get_color(Gtk.StateFlags.NORMAL).red>.6 else 202
            rgb=(level,level,level)
        cr.translate(button.get_allocated_width()/2-10, button.get_allocated_height()/2-10)
        cr.new_path()
        cr.arc(10,10,6,0,math.tau)
        cr.set_source_rgb(*(c/255 for c in rgb))
        cr.fill_preserve()
        cr.set_line_width(.75)
        cr.set_source_rgba(0,0,0,.14)
        cr.stroke()
        if hovered or button.has_visible_focus():
            cr.set_source_rgba(0,0,0,.65)
            cr.set_line_width(1.3)
            if index == 0:
                cr.move_to(7,7); cr.line_to(13,13)
                cr.move_to(13,7); cr.line_to(7,13)
            elif index == 1:
                cr.move_to(6,10); cr.line_to(14,10)
            else:
                a,b=(9,5) if window.is_maximized() else (7,12)
                cr.move_to(a,a); cr.line_to(a,b); cr.line_to(b,a); cr.close_path()
                cr.move_to(20-a,20-a); cr.line_to(20-a,20-b); cr.line_to(20-b,20-a); cr.close_path()
                cr.fill()
            cr.stroke()
        return True

    css = Gtk.CssProvider()
    css.load_from_data(b"button { min-width:20px; min-height:20px; margin:0; padding:0; border:0; }")
    for i, action in enumerate((window.close, window.iconify, lambda: zoom_window(window))):
        button = Gtk.Button(valign=Gtk.Align.CENTER)
        button.set_size_request(20,20)
        button.bounds = (16+i*20,16,20,20)
        button.get_style_context().add_provider(css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        button.connect("draw", paint, i)
        button.connect("enter-notify-event", hover)
        button.connect("leave-notify-event", hover)
        button.connect("clicked", lambda _, fn=action: fn())
        buttons.append(button)
    return buttons


def list_divider(cell):
    return 'order' in cell or cell.get('manualHeading') or cell.get('queueStop') or cell.get('queueLines')==2


class PolicyParagraph(Gtk.Viewport):
    """Clip a full-height native label without reflowing or losing selection."""
    def __init__(self):
        super().__init__(shadow_type=Gtk.ShadowType.NONE)
        self.offset=0
        self.label=Gtk.Label(xalign=0,selectable=True,wrap=True,wrap_mode=Pango.WrapMode.WORD_CHAR)
        self.add(self.label)
        self.connect_after("size-allocate",lambda *_: self.get_vadjustment().set_value(self.offset))

    def set_content(self, item, attrs):
        self.offset=item["offset"]
        self.label.set_size_request(item["w"],item["full"])
        self.label.set_attributes(attrs)
        if item.get("channelDescription") or item.get("strong"):
            self.label.set_ellipsize(Pango.EllipsizeMode.END)
            self.label.set_lines(5 if item.get("channelDescription") else 3)
        if self.label.get_text()!=item["text"]:
            self.label.set_text(item["text"])
        self.get_vadjustment().set_value(self.offset)


class MainControls(Gtk.Overlay):
    def __init__(self, send, post):
        super().__init__()
        self.view = Gtk.DrawingArea(can_focus=True)
        self.add(self.view)
        self.send, self.post = send, post
        self.artwork = Artwork()
        self.fields, self.requested = {}, set()
        self.updating = False
        self.spec = None
        self.prompt = None
        self.chip_box = None
        self.chip_selection = None
        self.chip_offset = self.chip_limit = 0
        self.prompt_id = 0
        self.return_focus = None
        self.width = self.height = 0
        self.wave = self.underline = None
        self.sheet_start = self.sheet_offset = 0
        self.wave_time = self.wave_tick = self.fade = self.appear = 0
        self.bar_height = 84
        self.shards = []
        self.top = self.lyric_top = self.manual = self.start = 0
        self.destination = None
        self.adjust = Gtk.Adjustment()
        self.bar = Gtk.Scrollbar.new(Gtk.Orientation.VERTICAL, self.adjust)
        self.add_overlay(self.bar)
        self.bar_style=Gtk.CssProvider()
        self.bar_colors=None
        self.bar.get_style_context().add_provider(self.bar_style,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.bar.set_no_show_all(True)
        self.adjust.connect("value-changed", self.scrolled)
        self.connect("get-child-position", self.position)
        self.view.connect("size-allocate", self.resize)
        self.view.connect("draw", self.background)
        self.view.add_events(Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK | Gdk.EventMask.BUTTON_PRESS_MASK)
        self.view.connect("scroll-event", self.wheel, None)
        self.view.connect("button-press-event", self.outside)
        self.travel = self.distance = self.tick = self.settle = 0
        settings = Gtk.Settings.get_default()
        self.reduced = not settings.get_property("gtk-enable-animations")
        signal = settings.connect("notify::gtk-enable-animations", self.motion_setting)
        self.connect("destroy", lambda *_: settings.disconnect(signal))

    def attach_titlebar(self, window):
        self.window_buttons = []
        if "highcontrast" in Gtk.Settings.get_default().get_property("gtk-theme-name").lower():
            return
        # Client-side decorations keep the compositor's resize handles and
        # shadow. The actual title and navigation live in the same 52 px.
        header = Gtk.Box()
        header.set_no_show_all(True)
        style = Gtk.CssProvider()
        style.load_from_data(b"* { min-height:0; padding:0; border:0; margin:0; }")
        header.get_style_context().add_provider(style, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        window.set_titlebar(header)
        header.hide()
        self.window_buttons = make_window_buttons(window)
        for button in self.window_buttons:
            self.add_overlay(button)

    def motion_setting(self, settings, _):
        self.reduced = not settings.get_property("gtk-enable-animations")
        if self.reduced:
            self.shards.clear()
            self.start = self.appear = self.sheet_start = self.distance = 0
            if self.destination is not None:
                self.lyric_top, self.destination = self.destination, None
        if self.spec:
            self.layout()

    def outside(self, _, e):
        if self.spec and not self.spec['modal'] and e.y<52 and self.window_buttons:
            window = self.get_toplevel()
            if e.button==1 and e.type==Gdk.EventType.DOUBLE_BUTTON_PRESS:
                zoom_window(window)
            elif e.button==1:
                window.begin_move_drag(1,int(e.x_root),int(e.y_root),e.time)
            elif e.button==3:
                window.get_window().show_window_menu(e)
            return True
        if self.spec and self.spec['modal'] and not self.inside(e.x, e.y, self.box):
            self.send(dict(id=0, event="escape"))

    @staticmethod
    def inside(x, y, box):
        a,b,w,h = box
        return a <= x < a+w and b <= y < b+h

    def resize(self, view, r):
        if (r.width,r.height)==(self.width,self.height):
            return
        self.width,self.height=r.width,r.height
        style = view.get_style_context().get_color(Gtk.StateFlags.NORMAL)
        self.post(dict(viewport=dict(width=r.width,height=r.height,reduced=self.reduced,dark=style.red>.6)))
        if self.spec:
            self.layout()

    def update_prompt(self, spec):
        request=spec.get("prompt")
        key=request["id"] if request else 0
        if key==self.prompt_id:
            return bool(key)
        self.prompt_id=key
        if self.prompt:
            self.prompt.destroy()
            self.prompt=None
        if not request:
            return False
        dialog=Gtk.Dialog(title=request["title"], transient_for=self.get_toplevel(),
                          modal=True, destroy_with_parent=True)
        self.prompt=dialog
        dialog.set_resizable(False)
        dialog.set_position(Gtk.WindowPosition.CENTER_ON_PARENT)
        dialog.set_border_width(12)
        system='highcontrast' in Gtk.Settings.get_default().get_property('gtk-theme-name').lower()
        if not system:
            # A real GTK titlebar keeps the alert movable and visible without
            # relying on a separate window manager to paint the caption.
            titlebar=Gtk.HeaderBar(title=request["title"],show_close_button=False)
            titlebar.set_has_subtitle(False)
            titlebar.set_size_request(-1,44)
            dialog.set_titlebar(titlebar)
            titlebar.show()
            theme=Gtk.CssProvider()
            panel=spec.get('panel','#ffffff')
            ink=spec.get('ink','#292929')
            theme.load_from_data(f"""
                headerbar {{background:{panel};border:none;box-shadow:none;padding:0 12px;
                    min-height:44px;color:{ink};text-shadow:none;}}
                window {{background:{panel};color:{ink};border:none;box-shadow:none;}}
                """.encode())
            for w in (dialog,titlebar,dialog.get_content_area()):
                w.get_style_context().add_provider(theme,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
            heading=Gtk.Label(label=request["title"])
            heading.set_line_wrap(True)
            heading.set_max_width_chars(38)
            heading.set_justify(Gtk.Justification.CENTER)
            attributes=Pango.AttrList()
            attributes.insert(Pango.attr_font_desc_new(typeface(round(15*spec["scale"]),True)))
            heading.set_attributes(attributes)
            titlebar.set_custom_title(heading)
            heading.show()
        content=dialog.get_content_area()
        content.set_spacing(16)
        content.set_size_request(320,-1)
        cancel=dialog.add_button(request["cancel"],Gtk.ResponseType.CANCEL)
        ok=dialog.add_button(request["ok"],Gtk.ResponseType.OK)
        for button in (cancel,ok):
            button.set_use_underline(False)
            button.set_size_request(104,32)
        entry=None
        if "value" in request:
            entry=Gtk.Entry()
            entry.set_max_length(request["limit"])
            entry.set_text(request["value"])
            entry.get_accessible().set_name(request["title"])
            entry.connect("changed",lambda field:ok.set_sensitive(bool(field.get_text().strip())))
            ok.set_sensitive(bool(entry.get_text().strip()))
            entry.set_activates_default(True)
            content.pack_start(entry,False,False,10)
            dialog.set_default_response(Gtk.ResponseType.OK)
            ok.get_style_context().add_class("suggested-action")
        else:
            label=Gtk.Label(label=request["message"],xalign=0)
            label.set_line_wrap(True)
            label.set_line_wrap_mode(Pango.WrapMode.WORD_CHAR)
            label.set_max_width_chars(42)
            content.pack_start(label,False,False,10)
            ok.get_style_context().add_class("destructive-action")
            dialog.set_default_response(Gtk.ResponseType.CANCEL)
        css=Gtk.CssProvider()
        css.load_from_data(("* {font-family:"+font_stack()+";"
                            "font-size:%dpx;}" % round(13*spec["scale"])).encode())
        for w in (cancel.get_child(),ok.get_child(),entry or label):
            w.get_style_context().add_provider(css,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        def respond(widget,response):
            if self.prompt is not widget:
                return
            self.prompt=None
            value=None
            if response==Gtk.ResponseType.OK and ok.get_sensitive():
                value=entry.get_text() if entry else ""
            widget.destroy()
            self.send(dict(id=key,event="prompt",value=value))
        dialog.connect("response",respond)
        dialog.show_all()
        if entry:
            entry.grab_focus()
            entry.select_region(0,-1)
        else:
            cancel.grab_focus()
        return True

    def frame(self, spec):
        select_script(spec.get("traditional",False),spec.get("latin",False))
        if self.update_prompt(spec):
            return
        prev = self.spec
        for row in spec['body']:
            if row['type']=='lyrics' and row['cells'] is None:
                old=next(r for r in prev['body'] if r.get('token')==row['token'])
                row['cells']=old['cells']
                if old['active']>=0:row['cells'][old['active']]['current']=False
                if row['active']>=0:row['cells'][row['active']]['current']=True
        returning = prev and prev['modal'] and not spec['modal']
        if prev and not prev['modal'] and spec['modal']:
            self.return_focus = next((k for k,w in self.fields.items() if w.has_focus()), None)
        changed = not prev or prev['page'] != spec['page']
        if not prev or not prev['modal']:
            self.saved_top=self.top
        if not self.reduced and prev and not spec['modal'] and not prev['modal']:
            if prev['footer'] and not spec['footer']:
                self.dissolve()
            if spec['footer'] and not prev['footer']:
                self.shards=[]
                self.appear=time.monotonic()
                self.animate()
        if changed:
            self.old_line=self.underline
            self.start=0
            if self.settle:
                GLib.source_remove(self.settle)
                self.settle=0
            self.manual = self.lyric_top = self.distance = 0
            self.destination = None
            self.top = self.saved_top if prev and prev["modal"] and not spec["modal"] else 0
            if prev and prev['modal'] != spec['modal']:
                self.start = self.sheet_start = 0
                if spec['modal'] and not self.reduced:
                    self.sheet_start = time.monotonic()
                    self.animate()
            elif prev and not self.reduced and (spec['pager'] < 0 or abs(spec['pager'] - prev['pager']) == 1):
                self.start = time.monotonic()
                self.travel = -76 if spec['pager']<prev['pager'] else 76
                self.animate()
        elif prev and spec['search'] and not self.reduced and min(prev['pager'],spec['pager'])>=0 and abs(prev['pager']-spec['pager'])==1:
            self.start=time.monotonic()
            self.travel=76 if spec['pager']>prev['pager'] else -76
            self.animate()
        if not prev or not spec['modal'] or spec['modal']=='privacy':
            self.behind=None
        elif not prev['modal']:
            self.behind=cairo.ImageSurface(cairo.FORMAT_ARGB32,self.width,self.height)
            self.check_resize()
            self.draw(cairo.Context(self.behind))
        self.spec = spec
        if 'restore' in spec:
            self.top = spec['restore']
        if self.width:
            self.layout()
        if returning and self.return_focus in self.fields:
            self.fields[self.return_focus].grab_focus()

    def scrolled(self, adjustment):
        if self.updating or not self.spec:
            return
        self.top = round(adjustment.get_value())
        self.report_scroll()
        self.display()

    def report_scroll(self):
        anchor=next((c['id'] for c,_,y,_,height in self.items if c.get('readingRow')
                     and y+height>self.top+1 and y<self.top+self.vh),0)
        self.send(dict(id=anchor,event="scroll",value=self.top))

    def hotkey(self, window, e):
        key = Gdk.keyval_name(e.keyval)
        if key == "Escape":
            if any(isinstance(cell,MediaCell) and cell.cancel_scrub() for cell in self.fields.values()):return True
            self.send(dict(id=0,event="escape"))
            return True
        if key in ("Home","End") and isinstance(window.get_focus(),MediaCell) and window.get_focus().item['role']=='timeline':
            return False
        if key in ("Home","End") and not isinstance(window.get_focus(), (Gtk.Entry,Gtk.TextView,Gtk.Range)):
            self.adjust.set_value(0 if key=="Home" else self.adjust.get_upper()-self.vh)
            return True
        if key in ("Page_Down","Page_Up"):
            self.adjust.set_value(self.top + self.vh * (.9 if key=="Page_Down" else -.9))
            return True
        if e.state & Gdk.ModifierType.CONTROL_MASK:
            c = chr(Gdk.keyval_to_unicode(e.keyval)).lower()
            if c=='f' and self.spec and self.spec.get('radioSearch'):
                # Focus the already mounted entry before the next GDK key.
                # A round trip through the model can lose rapid keystrokes.
                field=self.spec['radioSearch'][1]
                entry=self.fields.get(field['id'])
                if isinstance(entry,Gtk.Entry):
                    entry.grab_focus()
                    if window.get_focus() is entry:
                        entry.select_region(0,-1)
                        self.send(dict(id=field['id'],event='focus'))
                        return True
            if c in ",12345f":
                self.send(dict(id=0,event="shortcut",value=c))
                return True
        if key == "space" and self.view.is_focus():
            self.send(dict(id=0,event="shortcut",value=" "))
            return True
        return False

    def wheel(self, widget, event, send):
        if not self.spec:
            return False
        smooth, dx, dy = event.get_scroll_deltas()
        if not smooth:
            dx = {Gdk.ScrollDirection.LEFT:-1,Gdk.ScrollDirection.RIGHT:1}.get(event.direction,0)
            dy = {Gdk.ScrollDirection.UP:-1,Gdk.ScrollDirection.DOWN:1}.get(event.direction,0)
        if event.state & Gdk.ModifierType.SHIFT_MASK:
            dx,dy=dy,0
        x,y = widget.translate_coordinates(self.view,int(event.x),int(event.y)) or (0,0)
        if self.scroll_chips(x,y,round((dx if abs(dx)>abs(dy) else dy)*52)):
            self.display()
            return True
        if abs(dx)>abs(dy) and self.spec['pager']>=0:
            self.start=0
            self.distance=max(-140,min(140,self.distance+dx*52))
            if self.settle:
                GLib.source_remove(self.settle)
            self.settle=GLib.timeout_add(160,self.finish_swipe)
            self.display()
            return True
        if self.lyrics and self.inside(x,y,self.lyric_box):
            self.manual = time.monotonic()+3.5
            self.destination = None
            self.lyric_top = max(0,min(self.lyric_max,self.lyric_top+round(dy*48)))
            self.display()
        else:
            self.adjust.set_value(self.top+dy*52)
        return True

    def scroll_chips(self,x,y,delta):
        if not self.chip_box or not self.chip_limit or not self.vy<=y<self.vy+self.vh:
            return False
        if not self.inside(x,y-self.vy+self.top,self.chip_box):
            return False
        self.chip_offset=max(0,min(self.chip_limit,self.chip_offset+delta))
        return True

    def playlist_strip(self,cells,x,y,width,height):
        self.chip_box=(x,y,width,height)
        end=0
        for cell in cells:
            cw=min(width,208,self.measure(dict(cell,selected=False))[0]+28)
            self.items.append((cell,x+end,y,cw,height))
            if cell['selected']:
                key=(cell['text'],end,width,cw)
                if key!=self.chip_selection:
                    self.chip_selection=key
                    self.chip_offset=max(end+cw-width,min(end,self.chip_offset))
            end+=cw+8
        self.chip_limit=max(0,end-8-width)
        self.chip_offset=min(self.chip_offset,self.chip_limit)

    def within_pages(self, delta):
        return 0 <= self.spec['pager']+(1 if delta>0 else -1) < self.spec['pagerCount']

    def drag_offset(self, delta):
        return -int(delta/(2 if self.within_pages(delta) else 6))

    @staticmethod
    def tab_marker(centers, page, delta):
        neighbor=max(0,min(len(centers)-1,page+(1 if delta>0 else -1)))
        return centers[page]+round((centers[neighbor]-centers[page])*min(1,abs(delta)/140))

    def finish_swipe(self):
        self.settle=0
        delta,self.distance=self.distance,0
        if abs(delta)>=70 and self.within_pages(delta):
            self.send(dict(id=0,event="page",value=1 if delta>0 else -1))
        if not self.reduced:
            self.start=time.monotonic()
            self.old_line=self.underline
            self.travel=self.drag_offset(delta)
            self.animate()
        self.display()
        return False

    def dissolve(self):
        self.fade=time.monotonic()
        self.shards=[]
        for x in range(4,self.width,8):
            for y in range(4,self.bar_height,8):
                up=random.random()<.7
                angle=random.uniform(-2.094,-1.047) if up else random.random()*math.tau
                speed=random.uniform(200,560) if up else random.uniform(100,320)
                paint=self.spec['accent'] if y==4 or x>self.width*.76 and random.random()<.3 else (
                    '#363943' if x<self.width*.3 else '#8c8c8c')
                self.shards.append((x,y,math.cos(angle)*speed,math.sin(angle)*speed,paint,
                    random.uniform(3,7),random.uniform(.6,1),random.uniform(0,.06)))
        self.animate()

    def paint_shards(self,widget,ctx):
        if not self.shards:return False
        elapsed=time.monotonic()-self.fade
        for x,y,vx,vy,paint,size,life,delay in self.shards:
            t=elapsed-delay
            if t<0 or t>=life:continue
            p=t/life
            shift=(1-math.exp(-2.4*t))/2.4
            color(ctx,paint,(1-p)**2.5)
            side=size*(1-.35*p)
            ctx.rectangle(x+vx*shift,self.height-self.bar_height+y+vy*shift,side,side)
            ctx.fill()
        return False

    def ripple(self):
        if not self.spec['playing'] or not self.wave or self.reduced:
            self.wave_tick=0
            return False
        self.wave_time+=1/24
        self.view.queue_draw()
        return True

    def animate(self):
        if not self.tick:
            self.tick=self.add_tick_callback(self.step)

    def step(self, *_):
        if self.destination is not None:
            delta=self.destination-self.lyric_top
            self.lyric_top+=round(delta*.3)
            if abs(delta)<3:
                self.lyric_top,self.destination=self.destination,None
        now=time.monotonic()
        if self.shards:
            self.view.queue_draw_area(0,max(0,self.height-320),self.width,320)
            if now-self.fade>=1.06:self.shards=[]
            if now-self.fade>=.65 and self.reserve:self.layout()
        self.display()
        if self.shards or now-self.appear<.32 or now-self.start<.22 or now-self.sheet_start<.18 or self.destination is not None:
            return True
        self.tick=0
        return False

    def background(self, view, ctx):
        s=self.spec
        if not s:return
        color(ctx,s['paper'])
        ctx.paint()
        if s['modal']:
            if self.behind:
                ctx.set_source_surface(self.behind,0,0)
                ctx.paint()
            reveal = 1 - self.sheet_offset / 14
            color(ctx,'#000000',.24*reveal)
            ctx.paint()
            x,y,w,h = self.box
            y += self.sheet_offset
            for radius in range(18,0,-2):
                color(ctx,'#000000',.027*reveal*(1-radius/21))
                rounded(ctx,x-radius,y+6-radius,w+2*radius,h+2*radius,18+radius)
                ctx.fill()
            color(ctx,s['panel'])
            rounded(ctx,x,y,w,h,18)
            ctx.fill()
            if s.get('stationEditor'):
                color(ctx,s['ink'],.04)
                rounded(ctx,x+20,y+52-self.top,w-40,149,12)
                ctx.fill()
                color(ctx,s['ink'],.06)
                for i in (1,2,3):ctx.rectangle(x+30,y+51+37*i-self.top,w-60,1)
                ctx.fill()
        else:
            color(ctx,s['toolbar'])
            ctx.rectangle(0,0,self.width,52)
            ctx.fill()
            if s.get('radioSearch'):
                color(ctx,s['ink'],.12)
                for cell,x,y,w,h in self.items:
                    line=self.vy+y+h-1-self.top
                    if not self.vy<=line<self.vy+self.vh:continue
                    if cell.get('sectionHeading'):ctx.rectangle(x,line,w,1)
                    if cell.get('stationEpisode'):ctx.rectangle(x+52,line,w-20,1)
                ctx.fill()
            if s.get('consentGate'):
                color(ctx,s['accent'])
                rounded(ctx,28,113,40,3,1.5)
                ctx.fill()
            if self.left:
                height=self.height-52-(self.bar_height if s['footer'] else 0)
                color(ctx,s['sidebar'])
                ctx.rectangle(0,52,self.left-1,height)
                ctx.fill()
                color(ctx,s['ink'],.10)
                ctx.rectangle(self.left-1,52,1,height)
                ctx.fill()
            if self.search_box:
                if s['video'] or s['search'] or s.get('radioSearch'):
                    if s['search'] or s.get('radioSearch'):
                        color(ctx,s['panel'])
                        rounded(ctx,*self.search_box,8)
                        ctx.fill()
                    color(ctx,s['muted'],.35)
                    rounded(ctx,*self.search_box,8)
                    ctx.set_line_width(1)
                    ctx.stroke()
                else:
                    color(ctx,s['searchFill'])
                    rounded(ctx,*self.search_box,14)
                    ctx.fill()
            if s['footer']:
                color(ctx,s['ink'],.10)
                ctx.rectangle(0,self.height-self.bar_height-1,self.width,1)
                ctx.fill()
        if self.items and self.items[0][0].get('channelCover'):
            _,x,y,w,h=self.items[0]
            y+=self.vy-self.top
            ctx.save()
            ctx.rectangle(0,self.vy,self.width,self.vh)
            ctx.clip()
            channel_shadow(ctx,x,y,w,h)
            ctx.restore()
        if s.get('manualQueue') or s.get('notePicker'):
            color(ctx,s['ink'],.12)
            for cell,x,y,w,h in self.items:
                line=self.vy+y+h-self.top
                if self.vy<=line<self.vy+self.vh and list_divider(cell):
                    ctx.rectangle(x,line+self.sheet_offset,w,1)
            ctx.fill()
        self.paint_shards(view,ctx)
        if self.wave:
            x,y,w,h=self.wave
            ctx.save()
            ctx.rectangle(*self.box)
            ctx.clip()
            for r in range(3):
                color(ctx,s['accent'],.18-.04*r)
                ctx.set_line_width(2+r)
                ctx.move_to(x,y+h*(.4+.12*r))
                for i in range(0,w+1,6):
                    phase=i/w*(1.2+.4*r)*math.tau+self.wave_time*(.6+.25*r)+r
                    ctx.line_to(x+i,y+h*(.4+.12*r+.06*(r+1)*math.sin(phase)))
                ctx.stroke()
            ctx.restore()
        if self.underline:
            color(ctx,s['accent'])
            rounded(ctx,*self.underline,1.5)
            ctx.fill()

    @staticmethod
    def paragraph_attributes(item):
        attrs=Pango.AttrList()
        if hasattr(Pango, 'attr_line_height_new_absolute'):
            attrs.insert(Pango.attr_line_height_new_absolute((item["size"]+3)*Pango.SCALE))
        return attrs

    def measure(self, c, width=0):
        layout=self.create_pango_layout(c['text'])
        if c.get('selectable'):layout.set_attributes(self.paragraph_attributes(c))
        layout.set_font_description(typeface(c['size'], c['strong'] or c['selected']))
        if width:
            layout.set_width(width*Pango.SCALE)
            layout.set_wrap(Pango.WrapMode.WORD_CHAR)
        return layout.get_pixel_size()

    def natural(self, c):
        k=c['kind']
        if c.get('categoryMenu'):return self.measure(c)[0]+28
        if c.get('previewToggle'):return 44
        if c.get('episodeFile'):return 28
        if c.get('episodeCheck'):return 42
        if c.get('queueCover'):return 44
        if c.get('roomyCover'):return 54
        if c.get('big'):return 54
        if c.get('action') in ('smsSubmit','smsResend'):return max(50,self.measure(c)[0]+24)
        if c.get('role')=='art':return 52
        if c.get('role') in ('source','scan'):return self.measure(c)[0]+24
        if k=='media':return 36 if c['role']=='symbol' else 160
        if k in ('range','search'):return 152
        return max(32,min(230,self.measure(c)[0]+(40 if k=='choice' else 20)))

    def picker_widths(self,cells,width):
        # Equal, intrinsic segments. Longer translations share the available width.
        slot=max(73,max(self.measure(dict(i,selected=False))[0] for i in cells)+20)
        return [min(slot,width//len(cells))]*len(cells)

    def layout(self):
        s=self.spec
        w,h=self.width,self.height
        surface=s['panel'] if s['modal'] else s['paper']
        high_contrast='highcontrast' in Gtk.Settings.get_default().get_property('gtk-theme-name').lower()
        colors=(surface,s['ink'],high_contrast)
        if self.bar_colors!=colors:
            self.bar_colors=colors
            # Keep the native scrollbar's hit area. A system-light GTK theme
            # must not put a white trough inside a dark sheet.
            self.bar_style.load_from_data(b'' if high_contrast else f'''
                scrollbar, scrollbar trough {{background:{surface}; border:none; box-shadow:none;}}
                scrollbar slider {{min-width:7px; margin:2px 3px; border-radius:5px;
                    border:none; box-shadow:none; background:alpha({s['ink']},.32);}}
                scrollbar slider:hover {{background:alpha({s['ink']},.48);}}
                scrollbar slider:active {{background:alpha({s['ink']},.60);}}
            '''.encode())
        self.fixed,self.items,self.lyrics=[],[],[]
        self.chip_box=None
        self.left=209 if s['side'] else 0  # LibraryView.Directory.width plus Divider
        short=h<640
        if s['footer']:self.bar_height=(66 if short else 84)+(4 if s['footer'][0].get('marks') else 0)
        self.reserve=round(self.bar_height*max(0,1-max(0,time.monotonic()-self.fade-.65)/.32)**3) if self.shards else 0
        self.search_box=None
        top,bottom=52,h-(self.bar_height if s['footer'] else self.reserve)
        x=self.left+32
        width=max(1,min(800 if s["music"] else 1080,w-x-32))
        if s.get('musicDestination'):width=min(w-40,800)
        if s['video']:width=w-self.left-32
        x=(w+self.left-width)//2
        if s.get('stats'):x,width=24,w-48
        pad=12 if s.get('musicDestination') else 0 if s['music'] else 8 if s.get('roomyList') else 24
        if s.get('manualQueue'):x,width,pad=self.left+16,w-self.left-32,0
        if s.get('pinnedPlaylist'):x,width,pad=0,w,1
        if s.get('creatorDestination'):
            x,width,pad=16,w-32,0
            top+=16
            bottom-=16
        for i,button in enumerate(self.window_buttons):
            button.set_visible(not s['modal'])
            key=3 if i==2 and self.get_toplevel().is_maximized() else i
            button.get_accessible().set_name(s['windowLabels'][key])
        sharing=s['posterSheet']
        assigning=s['trackLists']
        login=s.get('login')
        player=s['modal']=='playerWindow'
        if s['modal']:
            width=min(w-32,420 if s.get('marksSheet') else 340 if s.get('volumeSheet') else 360 if login=='netease' else 420 if login else 470 if s.get('fitSheet') else 460 if s.get('replaySheet') else 380 if s.get('categoryEditor') else 460 if s.get("stationEditor") else 410 if assigning else 450 if sharing else 440 if player else 480 if s['queue'] else 610)
            height=min(h-24,330 if s.get('marksSheet') else 120 if s.get('volumeSheet') else s['loginHeight'] if login else 570 if s.get('fitSheet') else 500 if s.get('replaySheet') else 480 if s.get('categoryEditor') else 344 if s.get("stationEditor") else 420 if assigning else 480 if sharing else 700 if player else 540 if s['queue'] else 720)
            top=(h-height)//2
            x=(w-width)//2
            self.box=x,top,width,height
            inset=20 if s.get('fitSheet') or s.get('replaySheet') else s.get('loginInset',12)
            top+=inset
            bottom=top+height-2*inset
            horizontal=inset if login or s.get('fitSheet') or s.get('replaySheet') else 16 if s.get('manualQueue') else 18
            x+=horizontal
            width-=2*horizontal
            pad=0
        else:
            heading,nav,tools=s['header']
            n=min(100, max(76,(w-440)//max(1,len(nav))))
            if len(nav)==1 and nav[0]['kind']=='choice':
                n=max(100,min(220,self.natural(nav[0])))
            # Keep navigation centered unless a translated heading needs the unused space on the right.
            lead=90 if self.window_buttons else 14
            heading_end=lead+10+sum(36 if c['kind']=='media' else self.measure(c)[0]+6 for c in heading)
            reserved=max(110,len(tools)*30+6)
            if nav and nav[0]['kind']=='segment' and s['scale']>1:
                preferred=max(self.measure(c)[0]+18 for c in nav)
                n=max(n,min(preferred,(w-heading_end-reserved)//len(nav)))
            room=w-len(nav)*n
            a=max(room//2,min(heading_end,room-reserved))
            # SwiftUI .searchable lives alongside the tools. Slide the tabs
            # left when required, falling back below the toolbar if it is full.
            radio=s.get('radioSearch')
            if radio:
                available=room-max(lead+48,heading_end)-reserved-22
                cw=min(212,available)
                if cw>=136:
                    a=min(a,room-reserved-cw-22)
                    sx,sy=w-cw-14,12
                else:
                    sx,sy,cw=x,top+8,width
                    top+=44
                self.search_box=(sx,sy,cw,28)
                self.fixed.extend([(radio[0],sx+2,sy+2,24,24),
                                   (radio[1],sx+27,sy+2,cw-(54 if len(radio)>2 else 34),24)])
                if len(radio)>2:self.fixed.append((radio[2],sx+cw-26,sy+2,24,24))
            for i,c in enumerate(nav):self.fixed.append((c,a+i*n,12,n,28))
            left=lead
            for c in heading:
                size=36 if c["kind"]=="media" else max(24,a-left-10)
                self.fixed.append((c,left,7,size,36))
                left+=size
            if any(c.get('pickCount') or c['action']=='historyRange' for c in tools):
                widths=[28 if c.get('role')=='symbol' else self.natural(c) for c in tools]
                factor=min(1,(room-a-6)/sum(widths))
                offset=a+len(nav)*n+2
                for c,size in zip(tools,widths):
                    cw=int(size*factor)
                    self.fixed.append((c,offset,11,cw,30))
                    offset+=cw
            else:
                stride=min(30,(room-a-6)//max(1,len(tools)))
                for i,c in enumerate(tools):self.fixed.append((c,a+len(nav)*n+2+i*stride,11,stride,30))
            for i,c in enumerate(s['side']):self.fixed.append((c,10,64+round(35.5*i),188,35))
            if s['search']:
                self.search_box=(w//2-260,60,520,34)
                self.fixed.extend([(s['search'][1],w//2-254,62,28,30),(s['search'][0],w//2-222,62,444,30)])
                if len(s['search'])>2:self.fixed.append((s['search'][2],w//2+226,62,28,30))
                top+=50
            if s['footer']:
                seek,cover,track,*actions=s['footer']
                art_size,mid=(40,h-26) if short else (46,h-35)
                self.fixed.extend([(seek,0,bottom,w,18 if seek.get('marks') else 14),(cover,20,mid-art_size//2,art_size,art_size),
                                   (track,art_size+32,mid-23,w-art_size-264,46)])
                for c,offset in zip(actions,(200,156,110,66,27)):
                    self.fixed.append((c,w-offset-19,mid-18,38,38))
        gate=s.get('consentGate')
        if gate:
            # PrivacyConsentView keeps the policy actions outside the scroll view.
            x,width,pad=28,w-56,11  # Pango includes a pixel of leading above the first baseline.
            self.fixed.extend([(gate['title'],x,top+27,width-172,21),
                               (gate['language'],w-188,top+26,160,25)])
            top+=72
            bottom-=52
            right=w-x
            for button in (gate['agree'],gate['decline']):
                cw=self.natural(button)
                self.fixed.append((button,right-cw,bottom,cw,24))
                right-=cw+16
            link=gate['policy']
            cw=self.measure(link)[0]+4
            if right-x<cw:bottom-=32
            self.fixed.append((link,x,bottom-1,cw,24))
            if gate['error']:
                rh=self.measure(gate['error'],width)[1]+8
                bottom-=rh
                self.fixed.append((gate['error'],x,bottom,width,rh))
        if assigning or s.get('categoryEditor'):bottom-=48
        if s.get('replaySheet'):bottom-=40
        self.vy,self.vh=top,max(1,bottom-top)
        if s.get('radioSearch'):
            pad=0
            x=self.left+16
            gutter=17 if sum(row.get('height',36) for row in s['body'])>self.vh else 0
            width=w-x-16-gutter
        y=pad
        stack_share=sharing and any(row['type']=='center' and
            sum(self.natural(c)+9 for c in row['cells'])-9>width for row in s['body'])
        login_start=None
        for row in s['body']:
            cells,t=row['cells'],row['type']
            if not cells:continue
            if t=='stationHeading':
                self.items.append((cells[0],x,y+row['headingOffset']+2,width,26))
                y+=row['height']
                continue
            if t=='station':
                rh=row['height']
                self.items.append((cells[0],x,y,width-32,rh))
                self.items.append((cells[1],x+width-22,y,28,rh))
                y+=rh
                continue
            if t=='stationTitle':
                self.items.append((cells[0],x,0,width,22))
                y=40
                continue
            if t=='stationField':
                caption=min(width//2,max(100,self.measure(cells[0])[0]+6))
                self.items.append((cells[0],x+12,y,caption,34))
                self.items.append((cells[1],x+12+caption,y+2,width-24-caption,30))
                y+=37
                continue
            if t=='stationButtons':
                right=x+width+2
                for button in reversed(cells):
                    cw=min(width//2-4,max(50,self.measure(button)[0]+20))
                    self.fixed.append((button,right-cw,bottom-29,cw,24))
                    right-=cw+8
                self.vh-=44
                continue
            if gate:
                cell=cells[0]
                rh=26 if cell['kind']=='check' else self.measure(cell,width)[1]
                self.items.append((cell,x,y,width,rh))
                y+=rh+14
                continue
            if t=='playerBand':
                name=row['name']
                rh=row['height']
                if name=='song':
                    # Native CJK and Latin glyph advances differ. Reserve up
                    # to three actual lines without moving the other page.
                    title=cells[0]
                    line=self.measure(dict(title,text='音Ag'))[1]
                    rh+=min(2*line,max(0,self.measure(title,title['playerWidth'])[1]-line))
                if name=='header':
                    for item in cells:
                        self.fixed.append((item,self.box[0]+item['playerX'],top+1,item['playerWidth'],rh))
                    top+=rh
                    self.vy,self.vh=top,max(1,bottom-top)
                    y+=row['after']
                    continue
                for item in cells:
                    cw=item['playerWidth']
                    ch=cw if name=='art' else rh
                    self.items.append((item,self.box[0]+item['playerX'],y+(rh-ch)//2+int(name=='artist'),cw,ch))
                y+=rh+row['after']
                continue
            if t=='channelBlank':
                # SwiftUI reserves 280 points below the header. The retry
                # action follows the flexible StateView with a 14 point gap.
                label,button=cells[-2:]
                bh=max(24,button['size']+11)
                bw=min(width,max(50,self.measure(button)[0]+24))
                mid=y+(280-bh-14)//2
                if len(cells)==3:self.items.append((cells[0],x,mid-35,width,46))
                cy=mid+(25 if len(cells)==3 else 0)
                self.items.append((label,x,cy-5,width,24))
                self.items.append((button,x+(width-bw)//2,y+279-bh,bw,bh))
                y+=280
                continue
            if t=='channelHeading':
                rh=max(19,cells[0]['size']+4)
                self.items.append((cells[0],x,y-1,width-34,rh))
                self.items.append((cells[1],x+width-32,y,32,rh))
                y+=rh+8
                continue
            if t=='libraryBlank':
                heights=[i['symbolHeight'] if i.get('blankSymbol') else 30 if i['kind']=='button' else
                         max(16,self.measure(i,width)[1]+2) for i in cells]
                y=max(0,(self.vh-sum(heights)-12*(len(cells)-1))//2)
                # SwiftUI centers the tray with a headline and an optional
                # callout. Keep Pango's measured extra lines at larger scales.
                tray=cells[0].get('blankIcon')=='tray'
                hint=tray and len(cells)==4
                if tray and not hint:y=max(0,y-3)
                for index,(cell,rh) in enumerate(zip(cells,heights)):
                    cw,ch=width,rh
                    offset=(3 if len(cells)==2 else 6) if cell.get('blankSymbol') else 0
                    if hint and index==2:offset-=4
                    if cell['kind']=='button':
                        cw=min(width,self.measure(cell)[0]+28)
                        ch=max(28,cell['size']+10)
                        offset-=7 if hint else 2
                    self.items.append((cell,x+(width-cw+1)//2,y+offset,cw,ch))
                    y+=rh+12
                continue
            if cells[0].get('fitEntry'):
                fit=cells[0]
                cw=min(width,max(138,self.measure(fit)[0]+46))
                ch=max(24,fit['size']+9)
                self.fixed.append((fit,x+(width-cw)//2,top+5,cw,ch))
                top+=ch+10
                self.vy,self.vh=top,max(1,bottom-top)
                # The clock stays centered above the scroll view. Reserve the
                # scroller only if even single-line episodes overflow.
                count=sum(any(i.get('channelEpisode') for i in r['cells']) for r in s['body'])
                if count*86+2*pad>self.vh:
                    width=max(1,min(1080,w-self.left-64-16))
                    x=(w+self.left-16-width)//2
                continue
            if t=='fitControls':
                rh=24 if cells[0]['kind']=='range' else max(24,cells[0]['size']+10)
                group=row['group']
                if group in ('stepper','summary'):
                    step=group=='stepper'
                    if step:rh=max(26,rh)
                    # Leave the count and speed visible even in long translations.
                    sizes=[self.measure(c)[0] for c in cells[:3]]
                    spare=width-sizes[1]-8-(36 if step else 8)
                    sizes[2]=min(sizes[2],max(1,spare//2))
                    sizes[0]=max(1,min(sizes[0],spare-sizes[2]))
                    pos=x
                    for i,cw in enumerate(sizes):
                        if i==2 and not step:pos=x+width-cw
                        self.fixed.append((cells[i],pos,top-int(step),cw,rh))
                        pos+=cw+8
                    if step:
                        self.fixed.append((cells[3],pos,top,20,rh//2))
                        self.fixed.append((cells[4],pos,top+rh//2,20,rh-rh//2))
                else:
                    right=x+width
                    for control in reversed(cells[1:]):
                        cw=self.natural(control)
                        self.fixed.append((control,right-cw,top,cw,rh))
                        right-=cw+6
                    self.fixed.append((cells[0],x,top,max(1,right-x),rh))
                top+=rh+row['gap']
                if group=='summary':width-=17
                self.vy,self.vh=top,max(1,bottom-top)
                continue
            if s.get('categoryEditor') and cells[-1].get('action')=='done':
                right=x+width
                for button in reversed(cells[1:]):
                    bw=max(70,self.natural(button))
                    self.fixed.append((button,right-bw,bottom+8,bw,34))
                    right-=bw+12
                continue
            if s.get('replaySheet'):
                action=cells[0].get('action')
                if action=='startNotes':
                    cw=min(width,max(76,self.natural(cells[0])))
                    self.fixed.append((cells[0],x+(width-cw)//2,bottom+16,cw,24))
                    continue
                if len(cells)==2 and cells[1].get('action')=='close':
                    cw=min(width//2,max(50,self.natural(cells[1])))
                    self.fixed.extend([(cells[0],x,top,width-cw-8,24),(cells[1],x+width-cw,top,cw,24)])
                    top+=40
                    self.vy,self.vh=top,max(1,bottom-top)
                    continue
                if s.get('notePicker') and cells[0]['kind'] in ('label','check'):
                    c=cells[0]
                    cw=min(width,self.natural(c)+12) if c['kind']=='check' else width
                    check=c['kind']=='check'
                    rh=max(24,c['size']+10) if check else max(16,self.measure(c,width)[1])
                    self.items.append((c,x+(width-cw)//2,y,cw,rh))
                    y+=rh+(3 if check else 10)
                    continue
            if (assigning and cells[0].get('action')=='done') or (s.get('replaySheet') and cells[0].get('action') in ('endNotes','restoreNotes')):
                self.fixed.append((cells[0],x,bottom+10,width,34))
                continue
            if assigning and len(cells)==2 and cells[1].get('action') in ('close','moreActions'):
                self.fixed.extend([(cells[0],x,top,width-36,34),(cells[1],x+width-32,top,32,34)])
                top+=36
                self.vy,self.vh=top,max(1,bottom-top)
                continue
            if stack_share and t=='center':
                action_width=min(width,max(self.natural(c) for c in cells))
                for button in cells:
                    self.items.append((button,x+(width-action_width)//2,y,action_width,30))
                    y+=36
                continue
            if t=='vinyl':
                heights,gaps=row['heights'][:],row['gaps']
                for i in (1,2,4):
                    heights[i]+=max(0,self.measure(cells[i],width)[1]-self.measure(cells[i])[1])
                y+=max(16,(self.vh-60-sum(heights)-sum(gaps))//2)
                for i,(cell,rh,gap) in enumerate(zip(cells,heights,gaps)):
                    cw=150 if i==0 else min(width,max(122,self.natural(cell)+24)) if i==3 else width
                    self.items.append((cell,x+(width-cw)//2,y,cw,rh))
                    y+=rh+gap
                continue
            if t=='channel':
                count=sum(any(cell.get("channelEpisode") for cell in r["cells"]) for r in s["body"])
                if 259+86*count+28>self.vh:
                    width=max(1,min(1080,w-self.left-64-16))
                    x=(w+self.left-width-16)//2
                cover,title,author,follow,*extra=cells
                side=min(180,width//3)
                left=x+side+28
                available=width-side-28
                self.items.append((cover,x,y,side,side))
                cover_top=y
                for cell in (title,author):
                    if cell is author and not cell['text']:continue
                    pitch=cell['size']+(5 if cell is title else 4)
                    height=min(max(pitch,self.measure(cell,available)[1] if self.measure(cell)[0]>available else pitch),
                               pitch*(3 if cell is title else 2))
                    self.items.append((cell,left,y-int(cell is author),available,height))
                    y+=height+12
                y+=4
                button_width=min(available-36,max(112,self.natural(follow)))
                self.items.append((follow,left,y,button_width,28))
                if extra and extra[0].get('action') in ('pin','removeRoute'):
                    self.items.append((extra.pop(0),left+button_width+8,y,28,28))
                y+=40
                for cell in extra:
                    span=available
                    if cell.get("channelDescription"):
                        y+=6
                        span=min(640,available)
                    elif cell.get('listeningIcon'):
                        y+=2
                        self.items.append((cell,left,y,15,16))
                        continue
                    else:
                        span-=23
                    height=min(self.measure(cell,span)[1],(cell['size']+3)*5) if cell.get('channelDescription') else cell['size']+2
                    self.items.append((cell,left+available-span if not cell.get('channelDescription') else left,y,span,height))
                    y+=height+12
                y=max(cover_top+side,y-12)+28+int(any(e.get("channelDescription") for e in extra))
                continue
            # Keep module tabs outside the scroll viewport, including in compact mode.
            if t in ('tabs','videoTabs','sectionMenu'):
                music=t=='tabs'
                height=44 if music else 34
                widths=[self.natural(c) for c in cells]
                if music:
                    # The 12 pt gap is clickable, six points on each side.
                    widths=[self.measure(c)[0]+12 if c['kind']=='music' else cw for c,cw in zip(cells,widths)]
                if t=='sectionMenu':widths=[width]
                if t=='videoTabs':
                    widths=self.picker_widths(cells,width)
                    height=max(24,cells[0]['size']+9)
                left=x+(width-sum(widths))//2 if t=='videoTabs' else x
                if music:left-=6
                else:top+=16 if t=='videoTabs' else 12
                for cell,cw in zip(cells,widths):
                    if music and (cell['kind']=='choice' or cell.get('role')=='source'):left=x+width-cw
                    if cell['kind']=='music':self.fixed.append((cell,left,top+4,cw,height-8))
                    else:self.fixed.append((cell,left,top,cw,height))
                    left+=cw
                top+=height+12
                self.vy,self.vh=top,max(1,bottom-top)
                y=pad=0
                continue
            if t=='siteSearch':
                # The search field belongs to the fixed header, not the results viewport.
                clear=len(cells)>2 and cells[2].get('inSearch')
                extra=cells[3:] if clear else cells[2:]
                trailing=[22 if c.get('signedIn') else 44 if c.get('role')=='symbol' else self.natural(c) for c in extra]
                field_width=max(110,width-sum(trailing)-10*len(trailing))
                inset=3 if s['video'] else 8
                self.search_box=(x,top,field_width,28+2*inset)
                self.fixed.extend([(cells[0],x+inset,top+inset,28,28),(cells[1],x+34+inset,top+inset,field_width-(80 if clear else 54),28)])
                if clear:self.fixed.append((cells[2],x+field_width-28-inset,top+inset,28,28))
                pos=x+field_width
                for cell,cw in zip(extra,trailing):
                    self.fixed.append((cell,pos+10,top,cw,44))
                    pos+=cw+10
                top+=38 if s.get('videoResults') else 46 if s['video'] else 52 if s.get('musicResults') else 64
                self.vy,self.vh=top,max(1,bottom-top)
                continue
            if t=='musicResults':
                rh=max(22,cells[0]['size']+10)
                self.items.append((cells[0],x,y+1,width,rh))
                y+=rh+5
                continue
            if t=='manualHeader':
                right=x+width
                for button in reversed(cells[1:]):
                    cw=min(width//3,self.natural(button))
                    right-=cw
                    self.fixed.append((button,right,top,cw,32))
                    right-=8
                self.fixed.append((cells[0],x,top,right-x,32))
                top+=44
                self.vy,self.vh=top,max(1,bottom-top)
                continue
            if t=='musicQueueHeader':
                x=self.box[0]+16
                width=self.box[2]-32
                right=x+width
                for action in reversed(cells[1:]):
                    cw=min(width//3,self.natural(action))
                    right-=cw
                    self.fixed.append((action,right,top+14,cw,24))
                    right-=8
                self.fixed.append((cells[0],x,top+13,right-x,24))
                top+=57
                self.vy,self.vh=top,max(1,bottom-top)
                continue
            if t=='musicActions':
                rh=max(24,cells[0]['size']+10)
                end=x+width+(self.width+self.left-width)%2
                for cell in reversed(cells):
                    cw=min(end-x,self.natural(cell) if cell['kind']=='button' else 63 if cell.get('playlistMenu') else 30)
                    if cell['kind']=='label':cw=end-x
                    end-=cw
                    self.items.append((cell,end,y if cell.get('playlistMenu') else y-1,cw,rh))
                y+=rh+13
                continue
            if t in ('genres','genreGrid'):
                # HStack fills the row. LazyVGrid retains empty columns even
                # when a category contains fewer tags than fit across.
                count=max(1,(width+12)//147) if t=='genreGrid' else len(cells)
                if t=='genres' and s.get('musicHome'):
                    x=(w+self.left-width+1)//2
                for i,cell in enumerate(cells):
                    col=i%count
                    left=(col*(width+12)+count//2)//count
                    right=((col+1)*(width+12)+count//2)//count-12
                    self.items.append((cell,x+left,y+i//count*92,right-left,80))
                y+=math.ceil(len(cells)/count)*92
                continue
            if t=='chips':
                pos=0
                if s.get('musicMine'):
                    self.playlist_strip(cells,x+(w+self.left-width)%2,y,width,32)
                    y+=44
                    continue
                chip=34 if s.get("musicHome") else 36
                for cell in cells:
                    cw=min(width,self.measure(cell)[0]+28)
                    if pos+cw>width:
                        pos=0
                        y+=chip+8
                    self.items.append((cell,x+pos,y,cw,chip))
                    pos+=cw+8
                y+=chip+(10 if s['music'] and not s.get('musicMine') and not s.get('musicHome') else 12)
                continue
            if t=='resumeDeck':
                for cell in cells:
                    rx,ry,rw,rh=cell['deckRect']
                    self.items.append((cell,x+rx,y+ry,rw,rh))
                y+=row['height']+28
                continue
            if t in ('stampGrid','stampWeek'):
                week=t=='stampWeek'
                columns=7 if week else max(1,(width+16)//136)
                spacing=2 if week else 16
                cw=min(1000 if week else 160,(width+spacing)//columns-spacing)
                left=x+(width-columns*(cw+spacing)+spacing)//2
                ht=26 if week and cells[0].get('weekday') else 54 if week else 160
                for i,cell in enumerate(cells):
                    self.items.append((cell,left+i%columns*(cw+spacing),y+i//columns*(ht+spacing),cw,ht))
                y+=math.ceil(len(cells)/columns)*(ht+(4 if week else spacing))
                continue
            if t=='grid':
                count=max(1,(width+24)//234)
                size=min(260,(width+24)//count-24)
                for i,c in enumerate(cells):
                    self.items.append((c,x+i%count*(size+24),y+i//count*(size+84),size,size+60))
                y+=math.ceil(len(cells)/count)*(size+84)
                continue
            if t=='lyrics':
                height=row.get('height',max(128,min(292,self.vh-355)))
                self.lyrics=cells
                cw=row.get('playerWidth',width)
                self.lyric_box=self.box[0]+row['playerX'] if 'playerX' in row else x+(width-cw)//2,top+y,cw,height
                self.lyric_pitch=48 if 'playerWidth' in row else 52
                self.lyric_max=(len(cells)-1)*self.lyric_pitch
                if s['center'] and row['active']>=0 and time.monotonic()>=self.manual:
                    dest=row['active']*self.lyric_pitch
                    if self.reduced or abs(dest-self.lyric_top)>height*2:self.lyric_top=dest
                    else:self.destination=dest;self.animate()
                y+=height+row.get('after',0)
                continue
            c=cells[0]
            y+=c.get('topInset',0)
            rh=64 if t=='line' or c.get('role')=='row' else 34
            if c.get('large'):rh=max(164,min(310,self.vh-330))
            elif c['kind']=='picture':rh=240 if 'qr' in c else 240 if stack_share else 304
            elif c['kind']=='label' and len(cells)==1:rh=max(24,self.measure(c,width)[1]+4)
            elif c.get('multi'):rh=110
            elif any(i.get('big') for i in cells):rh=54
            elif c.get('marks'):rh=44
            elif t=='single' and c['kind']=='range':rh=23
            elif c.get('role')=='art':rh=144
            widths=[self.natural(i) for i in cells]
            if c.get('cloudTitle') and len(widths)==2:widths[1]=max(50,widths[1])
            manual=any(i.get('queueEpisode') for i in cells)
            if c.get('manualHeading'):
                if y:y+=20
                rh=max(28,c['size']+12)
            if c.get('queueLines'):
                if c['queueLines']==2:y+=10
                rh=min(rh,c['queueLines']*(c['size']+5)+4)
            if c.get('queueStop'):rh=max(32,c['size']+10)
            if manual:
                episode=cells[-1]
                title=episode['lines'][0]
                long=self.measure(dict(title,strong=True))[0]>width-72
                episode['titleHeight']=2*(title['size']+3) if long else title['size']+4
                sub=episode['lines'][1]['size']+7 if len(episode['lines'])>1 else 0
                rh=max(60,episode['titleHeight']+sub+15)
            if any(i.get('channelEpisode') for i in cells):rh=max(86,c['size']*2+60)
            note=next((v for v in cells if v.get('note')),None)
            if note and len(cells)>=3:
                widths[-2:]=[28,16]
            if note:rh=note['noteHeight']
            if 'listenRatio' in c:
                rh=58
                c['durationWidth']=self.measure(dict(c['lines'][1],strong=False,selected=False))[0]+3
            if c.get('fitChoice'):
                title,show,estimate=c['lines']
                # Unlike playlist names, the SwiftUI time filter does not
                # limit episode titles to two lines. Measure at the actual width.
                headline=dict(title,strong=True)
                c['titleHeight']=title['size']+6
                if self.measure(headline)[0]>width or '\n' in title['text']:
                    c['titleHeight']=max(c['titleHeight'],self.measure(headline,width)[1]+1)
                rh=c['titleHeight']+show['size']+estimate['size']+26
            if c.get('replayEntry'):rh=44
            if c.get('categoryItem'):rh=36
            if c.get('searchAgain'):rh=40
            if c.get('guideCard'):rh=62
            if c.get('recentHeading'):rh=c['size']+2
            if 'number' in c:
                rh=max(53,2*c['size']+27)
                widths=[width]+[38 if i.get('trackAction') and i['action']!='moreActions' else 40 for i in cells[1:]]
            if c.get('video'):
                widths=[width]
                title,author=c['lines'][:2]
                c['authorWidth']=min(widths[0]//3,self.measure(dict(author,strong=False,selected=False))[0]+2)
                title_width=self.measure(dict(title,strong=False,selected=False))[0]
                lines=2 if title_width>widths[0]-c['authorWidth']-10 else 1
                # SwiftUI has 8 points of space on both sides of each divider.
                if y==0:y=-8
                rh=16+(title['size']+4)*lines
            if c.get('destination'):
                rh={'playlist':76,'personal':60}.get(c['destination'],44)
                if c['destination']=='personal':
                    title=c['lines'][0]
                    wraps=self.measure(dict(title,strong=False,selected=False))[0]>width-68
                    c['titleHeight']=(title['size']+6)*(2 if wraps else 1)
                    rh=max(rh,c['titleHeight']+c['lines'][1]['size']+9)
            if assigning and c['kind']=='check':rh=38
            if c.get('role')=='disclosure':rh=44
            if login:
                if login_start is None and row['loginContent']:login_start=len(self.items)
                rh=row['loginHeight']
                if c['kind']=='label' and len(cells)==1:rh=max(rh,self.measure(c,width)[1])
                elif 'qr' not in c:rh=max(rh,c['size']+9)
            gap=0 if c.get("episodeCheck") or 'number' in c or c.get('video') or login and c['kind']=='segment' else 12 if manual or note or cells[-1].get('episodeFile') else 5 if player else 16 if c.get('roomyCover') else 9
            avail=width-gap*(len(cells)-1)
            if c.get("video") and s.get("videoResults"):avail-=1
            if login and c['kind']=='segment':widths=self.picker_widths(cells,avail)
            if t=='single':
                widths=[rh if c.get('role')=='art' else (rh*3//4 if sharing else 300) if c['kind']=='picture' else width]
                if c.get('centered') and c['kind']=='button':
                    widths=[min(width,max(64,self.natural(c)+5) if c['action'] in ('smsNext','qrRefresh') else max(120,self.natural(c)+20))]
                if 'qr' in c:widths=[rh]
                if sharing and c['kind']=='check':widths=[min(width,self.measure(c)[0]+78)]
            elif t!='center':
                flex=next((i for i,v in enumerate(cells) if v['kind']=='search' or v.get('role')=='row'),0)
                if c.get('role')=='symbol' and len(cells)>1 and cells[1]['kind']!='media':flex=1
                widths[flex]=max(30,widths[flex]+avail-sum(widths))
            if c.get('secret'):widths=[max(1,width-32)]
            if c.get('cloudTitle'):rh=max(rh,self.measure(c,widths[0])[1]+2)
            if row.get('phone'):
                prefix=self.measure(c)[0]+2
                widths=[prefix,max(1,avail-prefix-32)]
            episode=next((i for i in cells if i.get('channelEpisode') and not i.get('note')),None)
            if episode:
                space=widths[cells.index(episode)]-(70 if 'art' in episode else 0)-(24 if episode['current'] else 0)
                title,meta=episode['lines'][:2]
                double=self.measure(dict(title,strong=True))[0]>space
                episode['titleHeight']=(title['size']+6)*(2 if double else 1)
                rh=max(rh,episode['titleHeight']+meta['size']+39)
            if note:
                title=note['lines'][0]
                picker='order' in note
                space=widths[cells.index(note)]-(34 if picker else 0)
                long=self.measure(dict(title,strong=not picker,selected=False))[0]>space
                note['titleHeight']=(title['size']+3)*(2 if long else 1)
                if picker:
                    rh=note['titleHeight']+(len(note['lines'])-1)*(note['lines'][1]['size']+8)+29
            if sum(widths)>avail:
                widths=[max(1,int(val*avail/sum(widths))) for val in widths]
            left=x+((avail-sum(widths))//2 if t in ('center','single') or row.get('phone') else 0)
            if login and c['kind']=='segment':left+=min(4,(avail-sum(widths))//2)
            for i,(cell,cw) in enumerate(zip(cells,widths)):
                ch=min(rh,44 if 'number' in c else 34) if cell.get('role')=='symbol' and not cell.get('big') else rh
                if c.get('cloudTitle') and i>0:ch=min(ch,max(24,cell['size']+9))
                rule=list_divider(cell)
                cy=y+(rh-ch)//2-(7 if cell.get("loginTitle") else 1 if cell.get("cloudTitle") else 0)
                self.items.append((cell,left,cy,cw,ch-int(rule)))
                if cell['id']==s['center']:self.top=y-(self.vh-rh)//2
                left+=cw+gap
            y+=rh+(row['loginGap'] if login else 10 if c.get('fitChoice') else 18 if 'listenRatio' in c else 0 if s.get('manualQueue') or c.get('replayEntry') or 'number' in c or c.get('video') or c.get('destination') or note or episode else 3 if player else 1 if t=='line' else 14 if c.get('recentHeading') else 12)
        if login_start is not None and y<self.vh:
            shift=(self.vh-y)//2
            if s.get('phoneEntry'):shift+=min(14,shift)
            self.items[login_start:]=[(c,x,cy+shift,cw,ch) for c,x,cy,cw,ch in self.items[login_start:]]
        self.requested.intersection_update(c['id'] for c,*_ in self.fixed+self.items)
        self.updating=True
        anchor=s.pop('readingTarget',None)
        if anchor:
            self.top=next((cy for cell,_,cy,_,_ in self.items if cell['id']==anchor),0)
        # Omit the final divider and gap from the scroll extent.
        if s.get('fitSheet') and any(c.get('fitChoice') for c,*_ in self.items):y-=11
        if s.get('musicHome'):y+=78  # 12 point row gap plus 78 = SwiftUI bottom padding
        if gate:y-=6  # Replace the final 14-point paragraph gap with 8 points above the footer.
        if s.get("pinnedPlaylist"):pad=90
        self.top=max(0,min(self.top,y+pad-self.vh))
        if anchor:self.report_scroll()
        self.adjust.configure(self.top,0,max(self.vh,y+pad),46,self.vh*.9,self.vh)
        self.bar.bounds=(x+width+2 if s['modal'] else w-15,top,13,self.vh)
        self.bar.set_visible(y+pad>self.vh)
        self.updating=False
        s['center']=0
        self.display()
        self.post(dict(mounted=[[k,w.kind] for k,w in self.fields.items()]))

    def display(self):
        s=self.spec
        if not s:return
        self.sheet_offset = round(14 * max(0, 1-(time.monotonic()-self.sheet_start)/.18)**3)
        phase=max(0,1-(time.monotonic()-self.start)/(.22 if self.spec['search'] else .16))
        dx=0 if self.reduced else round(phase**3*self.travel)+self.drag_offset(self.distance)
        centers=[]
        self.underline=self.wave=None
        visible=[]
        def place(c,x,y,w,h,lo=0,hi=None):
            if hi is None:hi=self.height
            offset=max(0,lo-y)
            shown=min(hi,y+h)-y-offset
            if shown<4 or w<1 or c['kind']=='check' and (shown<24 or w<24):return
            d=dict(c,x=x,y=y+offset+self.sheet_offset,w=w,h=shown,offset=offset,full=h)
            if c['kind']=='music':
                centers.append(x+w//2)
                if c['selected']:self.underline=(centers[-1]-14,y+h+1,28,3)
            if c.get('large'):
                wave_width=c.get('waveWidth',w+w*2//7)
                wave_height=c.get('waveHeight',h)
                self.wave=(x-(wave_width-w)//2,y-(wave_height-h)//2,wave_width,wave_height)
                if not self.wave_tick and s['playing'] and not self.reduced:
                    self.wave_tick=GLib.timeout_add(42,self.ripple)
            if c['kind'] in ('media','side'):media_rects(d,w,h)
            if s.get('pinnedPlaylist') and 'number' in c:
                for line in d['lines']:line['rect'][0]-=1
            if (c.get('needsArt') or c.get('onAppear')) and c['id'] not in self.requested:
                self.requested.add(c['id'])
                self.send(dict(id=c['id'],event='appeared' if c.get('onAppear') else 'art'))
            visible.append(d)
        t=min(1,(time.monotonic()-self.appear)/.32)
        lift=round(self.bar_height*math.exp(-6*t)*math.cos(5*t)) if t<1 else 0
        for c,x,y,w,h in self.fixed:
            if c.get('action')=='titlePlayback' and s['queue'] and any(
                row.get('current') and 'number' in row and ry+rh>self.top and ry<self.top+self.vh
                for row,_,ry,_,rh in self.items):continue
            place(c,x,y+lift if c.get('bar') else y,w,h)
        for c,x,y,w,h in self.items:
            shift=0 if s['search'] and s['pager']>=0 and not c.get('cardSection') else dx
            if self.chip_box and c.get('role')=='chip':
                left,_,width,_=self.chip_box
                x-=self.chip_offset
                start=max(x,left)
                visible_width=min(x+w,left+width)-start
                if visible_width<1:continue
                c=dict(c,clipLeft=start-x,fullWidth=w)
                x,w=start,visible_width
            place(c,x+shift,self.vy+y-self.top,w,h,self.vy,self.vy+self.vh)
        if self.lyrics:
            x,y,w,h=self.lyric_box
            y-=self.top
            pitch=self.lyric_pitch
            first=max(0,(self.lyric_top-h//2)//pitch)
            for i in range(first,min(len(self.lyrics),first+h//pitch+3)):
                place(self.lyrics[i],x+dx,y+(h-pitch)//2+i*pitch-self.lyric_top,w,pitch,max(y,self.vy),min(y+h,self.vy+self.vh))
        if self.underline:
            a,b,w,h=self.underline
            if not self.reduced and 0<=s['pager']<len(centers):
                a=self.tab_marker(centers,s['pager'],self.distance)-14
                if phase and self.old_line:a+=round((self.old_line[0]-a)*phase**3)
            self.underline=(a,b+self.sheet_offset,w,h)
        self.apply(dict(s,fields=visible,paper=s['panel'] if s['modal'] else s['paper']))
        self.view.queue_draw()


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
            if event in ("click", "context"):
                widget.popup_event = Gtk.get_current_event()
            if not self.updating and ident in self.fields:
                self.send(dict(id=ident, event=event, value=value, revision=widget.revision))

        if kind in ("media","side"):
            widget = MediaCell(item, send)
        elif kind=="label" and item.get("selectable"):
            widget=PolicyParagraph()
        elif kind == "label":
            widget = Gtk.Label(xalign=.5 if self.spec['modal']=='playerWindow' else 0)
            widget.set_line_wrap(True)
            widget.set_line_wrap_mode(Pango.WrapMode.WORD_CHAR)
            widget.set_ellipsize(Pango.EllipsizeMode.END)
        elif kind == "picture":
            widget = Gtk.DrawingArea()
            widget.connect("draw",lambda w,cr:paint_picture(cr,w.item,w.get_allocated_width(),w.get_allocated_height(),self.artwork))
        elif kind == "check" and item.get("toggleSwitch"):
            widget = Gtk.Box(spacing=8)
            widget.caption = Gtk.Button(relief=Gtk.ReliefStyle.NONE, can_focus=False)
            widget.toggle = Gtk.Switch(valign=Gtk.Align.CENTER)
            widget.pack_start(widget.caption,True,True,0)
            widget.pack_end(widget.toggle,False,False,0)
            widget.caption.connect("clicked", lambda *_: send("click"))
            widget.toggle.connect("notify::active", lambda *_: send("click"))
            widget.toggle.connect("key-press-event",self.key,send)
        elif kind == "check":
            if item.get("episodeCheck"):
                widget = Gtk.CheckButton()
            else:
                widget = Gtk.CheckButton.new_with_label(item["text"])
                widget.get_child().set_ellipsize(Pango.EllipsizeMode.END)
            widget.connect("clicked", lambda *_: send("click"))
        elif kind == "search" and item["multi"]:
            widget = Gtk.TextView(wrap_mode=Gtk.WrapMode.WORD_CHAR)
            def edit_text(buf):
                if not self.updating:
                    widget.revision+=1
                    send("input",buf.get_text(*buf.get_bounds(),False))
            widget.get_buffer().connect("changed",edit_text)
        elif kind == "search":
            widget = Gtk.Entry(placeholder_text=item["placeholder"], max_length=item["limit"])
            if item.get("sms"):
                widget.set_input_purpose(Gtk.InputPurpose.DIGITS)
                widget.set_visibility(not item.get("secret"))
                if item["placeholder"]:
                    # GtkEntry suppresses its own cue on focus, including the initial focus.
                    def login_hint(entry,cr):
                        if not entry.has_focus() or entry.get_text() or entry.get_layout().get_text():
                            return False
                        layout=entry.create_pango_layout(entry.get_placeholder_text())
                        x,y=entry.get_layout_offsets()
                        tint=entry.get_style_context().get_color(entry.get_state_flags())
                        cr.set_source_rgba(tint.red,tint.green,tint.blue,.48)
                        cr.move_to(x+2,y)
                        PangoCairo.show_layout(cr,layout)
                        return False
                    widget.connect_after("draw",login_hint)
            widget.set_width_chars(1)
            if item.get('stationField'):widget.set_alignment(1)
            elif not item.get('inSearch'):
                widget.set_icon_from_icon_name(Gtk.EntryIconPosition.SECONDARY, 'edit-clear-symbolic' if item['value'] else None)
            widget.connect("icon-release", lambda w, *_: w.set_text(""))
            widget.connect("activate", lambda w: send("enter", w.get_text()))
            widget.connect("focus-in-event", lambda *_: send("focus"))

            def edit(entry):
                if not item.get('inSearch') and not item.get('stationField'):
                    entry.set_icon_from_icon_name(Gtk.EntryIconPosition.SECONDARY, 'edit-clear-symbolic' if entry.get_text() else None)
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
                if not item.get('liveRange'):send("choose", round(widget.get_value()))
            widget.connect("button-press-event", begin)
            widget.connect("button-release-event", end)
            if item.get('liveRange'):
                widget.connect("draw", draw_minutes)
                # A fast exit can deliver GDK_LEAVE_NOTIFY with no last motion
                # event. Update the boundary while the pointer is still down.
                def edge(scale,event):
                    if not scale.dragging or not event.state & Gdk.ModifierType.BUTTON1_MASK:
                        return False
                    if 0 <= event.x < scale.get_allocated_width():
                        return False
                    rtl=scale.get_flippable() and scale.get_direction()==Gtk.TextDirection.RTL
                    upper=(event.x>=scale.get_allocated_width()) ^ rtl ^ scale.get_inverted()
                    adjust=scale.get_adjustment()
                    scale.set_value(adjust.get_upper() if upper else adjust.get_lower())
                    return False
                widget.connect("leave-notify-event",edge)
                widget.connect("value-changed",lambda w:send("choose",round(w.get_value())))
            else:
                widget.connect("value-changed",lambda w:None if w.dragging else send("choose",round(w.get_value())))
        else:
            widget = Gtk.Button.new_with_label(item["label"])
            widget.set_relief(Gtk.ReliefStyle.NONE)
            label = widget.get_child()
            if item.get('markChoice'):
                label.set_xalign(0)
                widget.set_tooltip_text(item['label'])
            label.set_ellipsize(Pango.EllipsizeMode.END)
            widget.connect("clicked", lambda *_: send("click"))
        widget.kind = kind
        widget.revision = 0
        widget.style_key = None
        widget.css = Gtk.CssProvider()
        if kind=="check" and item.get("toggleSwitch"):
            for child in (widget.caption,widget.toggle):
                child.get_style_context().add_provider(widget.css,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        if kind in ("media","side"):
            widget.css.load_from_data(b"button { padding:0; border:0; min-width:0; min-height:0; }")
        if item.get('selectable'):
            widget.get_child().get_style_context().add_provider(widget.css,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        widget.get_style_context().add_provider(widget.css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        widget.connect("key-press-event", self.key, send)
        # GtkButton owns a separate event window. Forward wheel events even
        # when the pointer is resting on playback mode or the page picker.
        if kind in ('button','segment') and 'playerWidth' in item:
            widget.add_events(Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK)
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

    def update(self, w, item, spec):
        kind = item["kind"]
        w.bounds = tuple(item[k] for k in ("x", "y", "w", "h"))
        w.set_sensitive(not item["disabled"])
        w.get_accessible().set_name(item["label"])
        if kind in ("media","side"):
            w.update_cell(item, spec, self.artwork)
            return
        if kind == "picture":
            w.item=item
            w.queue_draw()
            return
        if kind == "label":
            if item.get("selectable"):
                w.set_content(item,self.paragraph_attributes(item))
            else:
                w.set_xalign({'left':0,'right':1}.get(item.get('align'),.5 if item.get('centered') or self.spec['modal']=='playerWindow' else 0))
                w.set_justify(Gtk.Justification.CENTER if item.get('centered') else Gtk.Justification.LEFT)
                w.set_ellipsize(Pango.EllipsizeMode.NONE if item["wrap"] else Pango.EllipsizeMode.END)
                w.set_text(item["text"])
        if kind=="check" and item.get("toggleSwitch"):
            w.caption.set_label(item["text"])
            label=w.caption.get_child()
            label.set_xalign(.5 if item.get('sharing') else 0)
            label.set_ellipsize(Pango.EllipsizeMode.END)
            attrs=Pango.AttrList()
            attrs.insert(Pango.attr_font_desc_new(typeface(item["size"])))
            label.set_attributes(attrs)
            w.toggle.set_active(item["checked"])
            w.toggle.get_accessible().set_name(item["text"])
            w.caption.set_tooltip_text(item["text"])
        elif kind in ("segment","music","button","check"):
            if not item.get("episodeCheck") and w.get_label()!=item["text"]:w.set_label(item["text"])
            if kind=="check":
                w.set_active(item["checked"])
                if item.get("episodeCheck"):w.get_accessible().set_name(item["label"])
        if kind=="search" and item["multi"]:
            buf=w.get_buffer()
            if w.revision<=item["revision"] and buf.get_text(*buf.get_bounds(),False)!=item["value"]:
                buf.set_text(item["value"])
        elif kind == "search":
            w.set_placeholder_text(item["placeholder"])
            if w.revision <= item["revision"] and w.get_text() != item["value"]:
                w.revision = item["revision"]
                w.set_text(item["value"])
                w.set_position(-1)
        elif kind == "choice":
            if w.options != item["options"] or getattr(w,"chosen",None) != item["value"]:
                w.chosen = item["value"]
                menu = Gtk.Menu()
                w.options = item["options"]
                for i, text in enumerate(w.options):
                    option = Gtk.CheckMenuItem(label=text)
                    option.set_active(i == w.chosen)
                    option.connect("activate", lambda _, index=i: w.pick(index))
                    menu.append(option)
                menu.show_all()
                w.set_popup(menu)
            if item.get('stationField'):w.caption.set_xalign(1)
            w.caption.set_text(w.options[item["value"]] if item["value"] >= 0 else "")
        elif kind == "range" and not w.dragging:
            w.set_range(0, max(1, item["max"]))
            w.set_value(item["value"])
        selected = item["selected"]
        bg = spec["toolbar"] if item.get("header") else spec["paper"]
        fg = spec["ink"]
        if kind == "segment":
            bg = spec["panel"] if selected else f'mix({spec["toolbar"]},{fg},0.05)'
            if item["header"]:
                bg=f'mix({spec["toolbar"]},{fg},0.06)' if selected else spec["toolbar"]
                if not selected:fg=spec["muted"]
        elif kind == "music":
            fg = spec["accent"] if selected else spec["muted"]
        elif kind == "search":
            bg = spec["searchFill"] if item.get("inSearch") else spec["panel"]
        if item.get("panelTab"):
            bg=f'mix({spec["paper"]},{fg},{.18 if selected else .055})'
        if item["muted"]:fg=spec["muted"]
        if item.get("sectionHeading") and spec["paper"]=="#ffffff":fg="#808080"
        if kind=="button" and not item.get("transportMode"):fg=spec["accent"]
        if item.get('markChoice'):fg=spec['ink']
        if item.get("action")=="readPolicy":fg=spec.get("link",fg)
        if item.get("queueButton"):bg,fg=f'mix({spec["paper"]},{spec["ink"]},0.085)',spec["ink"]
        if item["primary"]:bg,fg=spec["fill"],"white"
        if item.get("loginButton") and (item["primary"] or item.get("queueButton")) and item["disabled"]:
            bg,fg=f'mix({spec["paper"]},{spec["ink"]},0.05)',spec["muted"]
        weight = 600 if selected and kind!="segment" or item["strong"] else 400
        css = f"""* {{font-family:{font_stack()};font-size:{item["size"]}px;font-weight:{weight};padding:0;margin:0;
          min-height:0;min-width:0;background:{bg};color:{fg};box-shadow:none;border:0;
          border-radius:6px;text-shadow:none;}}
          button:hover {{background:mix({bg},{fg},0.06);}}
          entry {{padding:0 5px;}} entry:focus {{box-shadow:inset 0 -2px {spec["accent"]};}}"""
        if item.get('channelButton'):css+='button {border-radius:14px;}'
        if item.get('selectable'):
            css+=f"label selection {{background:{spec['accent']};color:white;}}"
        if item.get('stationField'):
            css+='* {background:transparent;} entry {padding:0;}'
        if item.get('stationError'):css+='* {color:#dc3838;}'
        if item.get("sms"):
            css+=f"entry {{border:1px solid alpha({fg},.12);padding:0 6px;}} entry:focus {{box-shadow:inset 0 0 0 1px alpha({spec["accent"]},.45);}}"
        if kind=="segment" and (item["header"] or item.get("panelTab")):
            left=selected or item.get("firstTab")
            right=selected or item.get("lastTab")
            l,r=('6px' if left else '0'),('6px' if right else '0')
            css+=f"""button {{border:1px solid alpha({fg},0.08);
                border-left-width:{int(left)}px;border-right-width:{int(right)}px;
                border-radius:{l} {r} {r} {l};}}
                button label {{background:transparent;}}"""
            if item.get("tabDivider"):
                css+=f"button {{box-shadow:inset -1px 0 alpha({fg},.10);}}"
        if kind=="button" and item.get("sharing") and not item["primary"]:
            css+=f"button {{color:{spec['ink']};background:mix({bg},{spec['ink']},.04);border:1px solid alpha({spec['ink']},.15);}}"
        if kind=="check" and item.get("toggleSwitch"):
            css=f"""button {{min-height:0; padding:0; background:none; border:0; color:{fg}; font-size:{item['size']}px;}}
                    switch {{min-width:34px; min-height:18px; border-radius:12px;}}
                    switch slider {{min-width:14px;min-height:14px;padding:0;margin:1px;}}
                    switch:checked {{background:{spec['fill']};}}"""
            if item.get('queueStop'):
                css+=f"""switch {{min-width:54px;min-height:24px;border:0;background:alpha({fg},.11);box-shadow:none;}}
                    switch slider {{min-width:23px;min-height:20px;margin:2px;border:0;border-radius:10px;}}
                    switch:checked {{background:{spec['fill']};}}"""
        elif kind == 'check':
            css = f"checkbutton {{color:{fg};font-size:{item['size']}px;padding:0;}}"
            if item.get("episodeCheck"):
                css+=f"""checkbutton {{margin:2px 0;padding-left:10px;border-radius:10px 0 0 10px;}}
                  checkbutton:checked {{background:alpha({spec['accent']},.11);}}"""
        if kind == "range":
            css = f"""scale {{padding:0 8px;background:{bg};min-height:16px;}}
              trough {{min-height:4px;}} highlight {{background:{spec["accent"]};}}
              slider {{min-width:14px;min-height:14px;margin:-6px;}}"""
            if item.get("liveRange"):
                css+=f"scale {{color:{fg};padding:0 10px;}}"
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
                if ident in self.fields and self.fields[ident].kind!=item['kind']:
                    self.fields.pop(ident).destroy()
                if ident not in self.fields:
                    self.fields[ident] = self.make(item)
                widget = self.fields[ident]
                self.update(widget, item, spec)
                widget.show_all()
                if item["focus"]:
                    widget.grab_focus()
                    item["focus"]=False
            self.queue_resize()
            return str(len(self.fields))
        except Exception:
            self.clear()
            raise
        finally:
            self.updating = False


def media_rects(d,w,h):
    if d.get('cardSection'):return
    tile=d["role"]=="tile"
    lead=0
    if "strokes" in d:
        side=15 if d.get('listeningIcon') else 46 if d.get("blankSymbol") else 32 if d.get("big") else 15 if d.get("trackAction") else 19
        x=4 if d["role"]=="row" or "count" in d else (w-side)//2
        if d['role']=='genre':x,side=w-39,22
        if d['role']=='disclosure':x,side=w-16,16
        if d['role']=='sidebar':x,side=6,19
        if d['role'] in ('source','scan'):x,side=1,16
        if 'number' in d:x,side=0,16
        # The 30 point SwiftUI frame centres a body-size symbol.
        if d.get('destination')=='personal':
            side=min(30,d['size']+1)
            x=(30-side)//2
        if d.get('fitStep'):x,side=(w-12)//2,12
        if d.get('guideCard'):x,side=14,22
        if d.get('fitEntry'):x,side=11,16
        if d.get('episodeFile'):x,side=(w-20)//2,20
        if d.get('stationAction'):x,side=6,16
        if d.get('replayEntry'):x,side=0,16
        if d.get('noteJump'):x,side=(w-15)//2,15
        if d.get('playlistMenu'):x,side=12,15 if d['selected'] else 14
        dy=1 if d.get('playlistMenu') and not d['selected'] else 0
        if d.get("loginClose"):x,side,dy=w-16,16,-2
        d["symbol"]=[x,(h-side)//2+dy,side,side]
        lead=42 if d.get("destination")=="personal" else side+12 if d.get("destination") else 30
    if d.get('fitEntry'):
        d['lines'][0]['rect']=[33,0,w-38,h]
        return
    if d.get('replayEntry'):lead=24
    if d.get('guideCard'):lead=48
    if "art" in d:
        side=w if tile else min(w,h) if d["role"]=="art" else min(60 if d.get("destination")=="playlist" else 54 if d.get('channelEpisode') else 44 if d.get('queueEpisode') else 40 if d.get('stationEpisode') else 46,h)
        d["image"]=[lead,0 if tile else (h-side)//2,side,side]
        d["radius"]=min(d["radius"],side//2)
        lead+=side+(16 if d.get('channelEpisode') else 12)
    if d.get('stationEpisode'):
        for line,dy in zip(d['lines'],(-9,10)):
            line['rect']=[lead,(h-20)//2+dy,max(1,w-lead),20]
        return
    if 'listenRatio' in d:
        if 'art' in d:d['image']=[0,0,40,40]
        lead=52 if 'art' in d else 0
        duration=d['durationWidth']
        d['lines'][0]['rect']=[lead,8,max(1,w-lead-duration-8),24]
        d['lines'][1]['rect']=[w-duration,9,duration,22]
        return
    if d.get('fitChoice'):
        y=0
        for i,line in enumerate(d['lines']):
            height=d['titleHeight'] if not i else line['size']+5
            line['rect']=[0,y,w,height-(1 if i==0 else 0)]
            y+=height+2
        return
    if d.get('channelEpisode') and not d.get('note'):
        title=d['lines'][0]
        full=d.get('titleHeight',title['size']+6)
        small=d['lines'][1]['size']+5
        start=(h-full-small-5)//2
        if d.get('current'):
            if 'art' in d:
                d['image'][0]=0
                lead-=30
            d['symbol']=[lead,start,18,18]
        indent=24 if d.get('current') else 0
        title['rect']=[lead+indent,start,max(1,w-lead-indent),full]
        d['lines'][1]['rect']=[lead,start+full+5,max(1,w-lead),small]
        return
    if d.get('note'):
        left=34 if 'order' in d else 0
        title=d['titleHeight']
        small=d['lines'][1]['size']+8
        start=(h-title-small*(len(d['lines'])-1))//2
        for i,line in enumerate(d['lines']):
            lh=small if i else title
            line['rect']=[left,start,max(1,w-left),lh]
            start+=lh+(2 if left and i==0 else 0)
        return
    if d.get('replayEntry') or d.get('categoryItem') or d.get('searchAgain'):
        d['lines'][0]['rect']=[lead,(h-20)//2,max(1,w-lead),20]
        return
    if d.get('queueEpisode'):
        title=d['titleHeight']
        sub=d['lines'][1]['size']+7 if len(d['lines'])>1 else 0
        start=(h-title-sub)//2
        d['lines'][0]['rect']=[lead,start,max(1,w-lead-16),title]
        if sub:d['lines'][1]['rect']=[lead,start+title+3,max(1,w-lead),sub-3]
        return
    if d.get('destination')=='playlist':
        count=64 if len(d['lines'])>1 else 0
        d['lines'][0]['rect']=[lead,(h-44)//2,max(1,w-lead-26-count),44]
        if count:d['lines'][1]['rect']=[w-26-count,(h-20)//2,count,20]
        return
    if d.get('destination')=='personal':
        title,subtitle=d['lines']
        full=d['titleHeight']
        small=subtitle['size']+9
        start=(h-full-small)//2
        wrapped=full>title['size']+6
        title['rect']=[lead,start+int(wrapped),max(1,w-lead-26),full]
        subtitle['rect']=[lead,start+full+int(not wrapped),max(1,w-lead-26),small]
        return
    if d.get('destination'):
        step=max(19,d['size']+5)
        start=(h-step*len(d['lines']))//2
        d['lines']=[dict(line,rect=[lead,start+i*(step+1),max(1,w-lead-26),step]) for i,line in enumerate(d['lines'])]
        return
    if d.get('video'):
        author_width=d['authorWidth']
        d['lines']=[dict(d['lines'][0],rect=[0,1,w-author_width-10,h-3]),
                    dict(d['lines'][1],rect=[w-author_width,(h-20)//2+1,author_width,20])]
        return
    if 'number' in d:
        step=max(17,d['size']+4)
        # The full-page playlist has a different text origin from the queue.
        offset=1 if d.get('discovery') else 0
        inset,top=38-offset,h//2-step+offset
        d['lines']=[dict(line,rect=[inset,top+(step+2)*i,max(1,w-98),step]) for i,line in enumerate(d['lines'])]
        return
    if d.get('bar') and d['role']=='row':
        step=max(16,d['size']+3)
        d['lines']=[dict(line,rect=[0,h//2-step+i*step+1,w,step]) for i,line in enumerate(d['lines'])]
        return
    d["lines"]=[dict(line,rect=[0,w+5+24*i,w,23] if tile else
        [lead,(h-44)//2+22*i,max(1,w-lead-4),22]) for i,line in enumerate(d["lines"])]
