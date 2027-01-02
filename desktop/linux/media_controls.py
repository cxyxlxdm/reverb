"""Native media cells. GTK owns hit testing, focus, Pango text and Cairo drawing."""
import base64
import cairo
from collections import OrderedDict
from math import pi
from pathlib import Path
import gi
gi.require_version("PangoCairo", "1.0")
gi.require_foreign("cairo")
from gi.repository import Gdk, GdkPixbuf, GLib, Gtk, Pango, PangoCairo, Atk

UI = Path(__file__).resolve().parent / 'ui'


_cjk = 'Noto Sans CJK SC'
_latin = False


def select_script(traditional, latin=False):
    global _cjk, _latin
    _latin = latin
    _cjk = 'Noto Sans CJK TC' if traditional else 'Noto Sans CJK SC'


def font_stack():
    # Minimal Ubuntu often only has Noto CJK. Keep curly apostrophes and
    # accented Latin letters in one face for English, French and Spanish.
    fallback = '"DejaVu Sans",' if _latin else ''
    return f'Inter,"Noto Sans",{fallback}"{_cjk}",sans-serif'


def typeface(size, bold=False):
    # One fallback order and weight for measurement, lists and poster exports.
    fallback = "DejaVu Sans, " if _latin else ""
    font = Pango.FontDescription.from_string(f"Inter, Noto Sans, {fallback}{_cjk}, Sans")
    font.set_absolute_size(size*Pango.SCALE)
    font.set_weight(Pango.Weight.SEMIBOLD if bold else Pango.Weight.NORMAL)
    return font


class Artwork:
    def __init__(self):
        self.local = {key: GdkPixbuf.Pixbuf.new_from_file_at_scale(str(UI / name), 640, 640, True)
                      for key, name in [('guide', 'icon.png'), ('fallback', 'mountain_echo.jpg')]}
        self.cache = OrderedDict()

    def image(self, key):
        if key in self.cache:
            return self.cache[key][0]
        return self.local.get(key, self.local['fallback'])

    @staticmethod
    def decode(data):
        # Decode raster formats only, downsample at load, never pass a URL to a loader.
        fmt = 'png' if data.startswith(b'\x89PNG\r\n\x1a\n') else 'jpeg' if data.startswith(b'\xff\xd8') else None
        if not fmt:
            raise ValueError("unsupported cover")
        loader = GdkPixbuf.PixbufLoader.new_with_type(fmt)
        def resize(source, w, h):
            factor = min(1, 512 / max(w, h, 1))
            source.set_size(max(1, round(factor*w)), max(1, round(factor*h)))
        loader.connect("size-prepared", resize)
        loader.write(data)
        loader.close()
        pix = loader.get_pixbuf()
        _, jpg = pix.save_to_bufferv('jpeg', ['quality'], ['85'])
        return pix, base64.b64encode(jpg).decode('ascii')


def channel_shadow(ctx, x, y, w, h):
    # Paint both the exposed edge and the opaque art control's four corners.
    for radius in range(28,0,-2):
        ctx.set_source_rgba(0,0,0,.011*(1-radius/30))
        rounded(ctx,x-radius,y+6-radius,w+2*radius,h+2*radius,18+radius)
        ctx.fill()


def rounded(ctx, x, y, w, h, r):
    r = min(r, w/2, h/2)
    ctx.new_sub_path()
    for i, (cx, cy) in enumerate([(x+w-r, y+r), (x+w-r, y+h-r), (x+r, y+h-r), (x+r, y+r)]):
        ctx.arc(cx, cy, r, (i-1)*pi/2, i*pi/2)
    ctx.close_path()


class MediaCell(Gtk.Button):
    def __init__(self, item, send):
        super().__init__()
        # Keep glyph coverage independent of LCD stripe order on composited
        # surfaces. Fractional advances avoid accumulating per-glyph rounding.
        if 'highcontrast' not in Gtk.Settings.get_default().get_property('gtk-theme-name').lower():
            ctx=self.get_pango_context()
            options=cairo.FontOptions()
            options.set_antialias(cairo.ANTIALIAS_GRAY)
            options.set_hint_style(cairo.HINT_STYLE_SLIGHT)
            PangoCairo.context_set_font_options(ctx,options)
            if hasattr(ctx,'set_round_glyph_positions'):
                ctx.set_round_glyph_positions(False)
        self.item, self.send = item, send
        self.held = False
        self.hover = self.hover_start = self.hover_from = self.hover_goal = 0
        self.hover_tick = 0
        self.connect('state-flags-changed', self.hover_changed)
        self.press_timer = 0
        self.preview = None
        self.set_relief(Gtk.ReliefStyle.NONE)
        self.set_can_focus(not item['passive'])
        self.add_events(Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK |
                        Gdk.EventMask.POINTER_MOTION_MASK)
        self.connect('button-press-event', self.press)
        self.connect('button-release-event', self.release)
        self.connect('motion-notify-event', self.motion)
        self.connect('clicked', self.activate_cell)
        self.connect('key-press-event', self.key)
        self.connect('destroy', self.cancel_timer)
        if item.get('queueEpisode') or item.get('categoryItem'):
            target=Gtk.TargetEntry.new('application/x-reverb-queue',Gtk.TargetFlags.SAME_APP,1)
            self.drag_source_set(Gdk.ModifierType.BUTTON1_MASK,[target],Gdk.DragAction.MOVE)
            self.drag_source_set_icon_name('view-list-symbolic')
            self.drag_dest_set(Gtk.DestDefaults.ALL,[target],Gdk.DragAction.MOVE)
            self.connect('drag-begin',self.queue_drag)
            self.connect('drag-data-get',self.queue_data)
            self.connect('drag-data-received',self.queue_drop)
        self.mark_drag=None
        self.scrub_start=self.pointer=self.bubble=None
        if item['role'] == 'timeline':
            self.connect('leave-notify-event',self.leave_track)
            self.connect('focus-out-event',self.cancel_scrub)
            self.connect('grab-broken-event',self.cancel_scrub)
            self.get_accessible().set_role(Atk.Role.SLIDER)
        if item['passive']:
            self.get_accessible().set_role(Atk.Role.IMAGE)

    def queue_drag(self, *_):
        self.held=True

    def queue_data(self, widget, context, data, info, timestamp):
        data.set(data.get_target(),8,str(self.item['id']).encode())

    def queue_drop(self, widget, context, x, y, data, info, timestamp):
        source=int(data.get_data())
        valid=source!=self.item['id']
        Gtk.drag_finish(context,valid,False,timestamp)
        if valid:
            self.send('queueDrop',source)

    def hover_changed(self, widget, previous):
        target = int(bool(widget.get_state_flags() & Gtk.StateFlags.PRELIGHT))
        if target == self.hover_goal:
            return
        self.hover_from, self.hover_goal = self.hover, target
        if not widget.get_settings().get_property("gtk-enable-animations"):
            self.hover = target
            widget.queue_draw()
            return
        self.hover_start = GLib.get_monotonic_time()
        if not self.hover_tick:
            self.hover_tick = widget.add_tick_callback(self.hover_frame)

    def hover_frame(self, widget, clock):
        t = min(1, max(0, (clock.get_frame_time()-self.hover_start)/180000))
        self.hover = self.hover_goal + (self.hover_from-self.hover_goal)*(1-t)**3
        widget.queue_draw()
        if t < 1 or self.item.get('spinning'):
            return True
        self.hover_tick = 0
        return False

    def update_cell(self, item, spec, artwork):
        colors = {k: spec[k] for k in ('accent', 'fill', 'muted', 'ink', 'paper', 'toolbar', 'panel', 'sidebar', 'selection', 'searchFill')}
        if self.item == item and getattr(self, 'colors', None) == colors:
            return
        self.pic = artwork.image(item['art']) if 'art' in item else None
        if any(self.item.get(k)!=item.get(k) for k in ('markToken','scrubToken')):
            self.cancel_scrub()
            self.leave_track()
            self.set_tooltip_text(None)
        self.item = item
        if item.get('episodeFile'):self.set_tooltip_text(item['label'])
        if item.get('spinning') and not self.hover_tick:
            self.hover_tick=self.add_tick_callback(self.hover_frame)
        self.colors = colors
        self.queue_draw()

    def leave_track(self,*_):
        self.pointer=None
        if self.scrub_start is None and self.bubble is not None:
            self.bubble.hide()
        self.queue_draw()

    def cancel_scrub(self,*_):
        if self.mark_drag is not None or self.preview is not None:
            self.scrub_start=None
            self.leave_track()
            self.preview=self.mark_drag=None
            self.cancel_timer()
            self.queue_draw()
            return True
        return False

    def key(self, _, e):
        if e.keyval==Gdk.KEY_Escape and self.cancel_scrub():return True
        if self.item.get('marks') and e.keyval in (Gdk.KEY_Return,Gdk.KEY_space,Gdk.KEY_Menu):
            self.send('markedSeek',[self.item['markToken'],0])
            return True
        if self.item.get('queueEpisode') and e.keyval==Gdk.KEY_Delete:
            self.send('queueRemove')
            return True
        if e.keyval == Gdk.KEY_Menu or (e.keyval == Gdk.KEY_F10 and e.state & Gdk.ModifierType.SHIFT_MASK):
            self.send('context')
            return True
        if self.item['role']=='chip' and e.keyval in (Gdk.KEY_Left,Gdk.KEY_Right):
            self.send('arrow',-1 if e.keyval==Gdk.KEY_Left else 1)
            return True
        if self.item['role'] == 'timeline':
            n = self.item['value']
            step = 15 if self.item.get('marks') else 5
            value = {Gdk.KEY_Left:n-step, Gdk.KEY_Right:n+step, Gdk.KEY_Home:0, Gdk.KEY_End:self.item['max']}.get(e.keyval)
            if value is not None:
                self.send('choose', max(0, min(value, self.item['max'])))
                return True
        return False

    def cancel_timer(self, *_):
        if self.press_timer:
            GLib.source_remove(self.press_timer)
            self.press_timer = 0

    def press(self, _, event):
        if self.item.get('marks') and event.button in (1,3):
            width=max(1,self.get_allocated_width()-self.item['markButton']-4)
            if event.button==3 or event.x>width:
                self.send('markedSeek',[self.item['markToken'],0])
                return True
            self.grab_focus()
            self.mark_drag=[event.x,event.y,width,False,False]
            self.preview=event.x/width
            def fine():
                self.press_timer=0
                if self.mark_drag:
                    self.mark_drag[3]=True
                    self.scrub_mark(event.x,event.y)
                return False
            self.press_timer=GLib.timeout_add(380,fine)
            self.queue_draw()
            return False
        if event.button == 3:
            self.send('context', [round(event.x_root), round(event.y_root)])
            return True
        if event.button != 1:
            return False
        self.held = False
        if self.item['role'] == 'lyric' or self.item.get('video'):
            def hold():
                self.press_timer = 0
                self.held = True
                self.send('context')
                return False
            self.cancel_timer()
            self.press_timer = GLib.timeout_add(500, hold)
        if self.item['role'] == 'timeline':
            if self.item.get('scrubToken'):
                self.grab_focus()
                self.scrub_start=event.x
                self.origin=self.item['value']/self.item['max']
                self.dragging=False
            self.scrub(event.x)
        return False

    def activate_cell(self, *_):
        if self.item['role'] != 'timeline' and not self.held and not self.item['passive']:
            self.send('click')
        self.held = False

    def track_hint(self, fraction):
        seconds=int(fraction*self.item['max'])
        minutes,seconds=divmod(seconds,60)
        hint=f"{minutes:02}:{seconds:02}" if minutes<60 else f"{minutes//60}:{minutes%60:02}:{seconds:02}"
        if self.scrub_start is not None and self.dragging:
            hint+='   '+self.item['scrubCancel']
        # A delayed system tooltip disappears while the mouse is pressed.
        # Anchor a non-modal bubble to the track so the drag keeps its grab.
        if self.bubble is None:
            self.bubble=Gtk.Popover.new(self)
            self.bubble.set_modal(False)
            self.bubble.set_position(Gtk.PositionType.TOP)
            self.bubble.add(Gtk.Label(margin_start=10,margin_end=10,margin_top=5,margin_bottom=5))
        self.bubble.get_child().set_text(hint)
        bounds=Gdk.Rectangle()
        width=self.get_allocated_width()
        margin=min(width//2,160)
        bounds.x=max(margin,min(width-margin,round(width*fraction)))
        bounds.width=bounds.height=1
        self.bubble.set_pointing_to(bounds)
        self.bubble.show_all()

    def scrub(self, x):
        if self.scrub_start is not None:
            self.dragging |= abs(x-self.scrub_start)>=3
            if not self.dragging:x=self.scrub_start
        inset=10 if self.item.get('expanded') else 0
        self.preview = max(0, min(1, (x-inset) / max(self.get_allocated_width()-2*inset, 1)))
        if self.scrub_start is not None:self.track_hint(self.preview)
        self.queue_draw()

    def scrub_mark(self,x,y):
        start,sy,width,fine,_=self.mark_drag
        if y-sy>42:
            self.cancel_scrub()
            return
        if abs(x-start)>6:
            self.cancel_timer()
            self.mark_drag[4]=True
        target=x/width
        if fine:
            anchor=min(self.item['marks'],key=lambda m:abs(m[0]*width-start))[0]
            if abs(anchor*width-start)>10:anchor=start/width
            target=anchor+(x-start)*60/(width*self.item['max'])
        self.preview=max(0,min(1,target))
        self.queue_draw()

    def motion(self, _, event):
        if self.item.get('marks'):
            if self.mark_drag:self.scrub_mark(event.x,event.y)
            width=max(1,self.get_allocated_width()-self.item['markButton']-4)
            nearest=min(self.item['marks'],key=lambda m:abs(m[0]*width-event.x))
            hint=self.item['label'] if event.x>width else nearest[3] if abs(nearest[0]*width-event.x)<=10 else None
            if self.get_tooltip_text()!=hint:self.set_tooltip_text(hint)
            return
        if self.preview is not None:
            self.scrub(event.x)
        elif self.item.get('scrubToken') and not event.state & Gdk.ModifierType.BUTTON1_MASK:
            self.pointer=max(0,min(1,event.x/max(1,self.get_allocated_width())))
            self.track_hint(self.pointer)
            self.queue_draw()

    def release(self, _, event):
        self.cancel_timer()
        if self.mark_drag and event.button==1:
            self.scrub_mark(event.x,event.y)
            if self.mark_drag:
                start,_,width,fine,moved=self.mark_drag
                self.send('markedSeek',[self.item['markToken'],width,start/width,event.x/width,fine,moved])
                self.cancel_scrub()
            return False
        if self.preview is not None and event.button == 1:
            self.scrub(event.x)
            if self.scrub_start is not None:
                self.send('scrubSeek',[self.item['scrubToken'],self.preview])
                self.scrub_start=None
                self.leave_track()
            else:self.send('choose', round(self.preview * self.item['max']))
            self.preview = None
            self.queue_draw()

    def do_draw(self, cr):
        if not hasattr(self, 'colors'):
            return False
        d = self.item
        w, h, role = d['w'], d['full'], d['role']
        # GTK may include the hovered button's shadow in the Cairo clip.
        # Keep the background fill inside this cell, clear of adjacent rules.
        cr.rectangle(0,0,w,d['h'])
        cr.clip()
        w=d.get('fullWidth',w)
        cr.translate(-d.get('clipLeft',0), -d['offset'])
        def color(name, opacity=1):
            c = Gdk.RGBA()
            c.parse(self.colors.get(name, name))
            cr.set_source_rgba(c.red, c.green, c.blue, opacity)

        title_focus = role == 'row' and d['bar'] and self.has_visible_focus()

        def text(value, rect, size, ink, bold=False, center=False, underline=False, right=False):
            x,y,width,height = rect
            if width < 1 or height < 1:
                return
            layout = self.create_pango_layout(value)
            layout.set_font_description(typeface(size, bold))
            if underline:
                attrs = Pango.AttrList()
                attrs.insert(Pango.attr_underline_new(Pango.Underline.SINGLE))
                layout.set_attributes(attrs)
            layout.set_width(width*Pango.SCALE)
            layout.set_height(-2 if (d.get("channelEpisode") or d.get("video") or d.get("note") or d.get("stamp") or d.get("queueEpisode") or d.get("destination") in ("personal","playlist") or d.get("cardSection")=="cover") and height>=size*2 else height*Pango.SCALE)
            layout.set_wrap(Pango.WrapMode.WORD_CHAR)
            if d.get('fitChoice') and bold:
                layout.set_ellipsize(Pango.EllipsizeMode.NONE)
            else:
                layout.set_ellipsize(Pango.EllipsizeMode.END)
            if (d.get('destination')=='personal' or d.get('note') or d.get('queueEpisode')) and height>=size*2 and layout.get_line_count()==2:
                # Noto CJK's natural line advance includes generous leading.
                # Keep the 16 point body pitch without changing the font size.
                advance=layout.get_pixel_size()[1]//2
                layout.set_spacing(min(0,size+3-advance)*Pango.SCALE)
            if right:
                layout.set_alignment(Pango.Alignment.RIGHT)
                layout.set_height(-1)
            elif center:
                layout.set_alignment(Pango.Alignment.CENTER)
            color(ink)
            offset=(height-layout.get_pixel_size()[1])/2
            if layout.get_line_count()==1 and (role in ('sidebar','source','scan','chip') or 'number' in d):
                bounds=layout.get_pixel_extents()[0]
                if bounds.height:
                    offset=(height-bounds.height)/2-bounds.y
            cr.move_to(x, y + round(offset))
            PangoCairo.show_layout(cr, layout)
            cr.new_path()

        hover = bool(self.get_state_flags() & Gtk.StateFlags.PRELIGHT)
        color('sidebar' if role=='sidebar' else 'searchFill' if d.get('inSearch') else
              'toolbar' if d['header'] else 'panel' if d.get('resume') else 'paper')
        cr.paint()
        if d.get('channelCover'):channel_shadow(cr,0,0,w,h)
        if 'order' in d:
            link='#0a84ff' if self.colors['paper']=='#2d2f31' else '#007aff'
            text(str(d['order'] or '○'),(0,0,26,h-2),d['lines'][0]['size'],link if d['order'] else 'muted',bool(d['order']),True)
        if d.get('stamp'):
            if d['stamp']=='seal':
                color('ink',.09 if hover else .05)
                rounded(cr,0,0,w,h,16)
                cr.fill()
                color('accent',.16)
                rounded(cr,w//2-32,12,64,64,14)
                cr.fill()
                text(d['seal'],(0,12,w,64),34,'accent',True,True)
                for i,line in enumerate(d['lines'][:2]):
                    text(line['text'],(6,86 if not i else 128,w-12,38 if not i else 20),line['size'],'muted' if i else 'ink',False,True)
            else:
                if d['selected'] or hover and d['seal']:
                    color('accent',.16 if d['selected'] else .08)
                    rounded(cr,0,0,w,h,8)
                    cr.fill()
                text(d['day'],(0,0,w,24),12,'muted',False,True)
                text(d['seal'],(0,22,w,28),16,'accent',True,True)
            return True
        part=d.get('cardSection')
        if part or d.get('guideCard'):
            color('accent',.07 if part else .08)
            if part:
                rounded(cr,-108 if part=='rewind' else 0,0 if part=='cover' else -16,270,h+16,16)
            else:
                rounded(cr,0,0,w,h,12)
            cr.fill()
            if part=='cover':
                for width,ink,alpha in [(242,'ink',.12),(242*d['ratio'],'accent',1)]:
                    color(ink,alpha)
                    cr.rectangle(14,h-3,width,3)
                    cr.fill()
        if d.get('searchAgain'):
            color('ink',.12)
            cr.rectangle(0,h-1,w,1)
            cr.fill()
        if role == 'timeline':
            if d['max'] and not d['disabled']:
                p = self.preview if self.preview is not None else d['value']/d['max']
                if d.get('marks'):
                    span=max(1,w-d['markButton']-4)
                    cy=h/2
                    for length,alpha in ((span,.18),(span*p,1)):
                        color('accent',alpha)
                        if length>0:
                            rounded(cr,0,cy-2,length,4,min(length/2,2))
                            cr.fill()
                    for at,note,multiple,_ in d['marks']:
                        cr.save()
                        # Snap the unrotated 9-point diamond or 2-point tick
                        # to the pixel grid before rotating around its centre.
                        x=6+(span-12)*at
                        cr.translate(int(x)+.5 if note else round(x),cy)
                        color('accent' if note else 'ink')
                        if note:cr.rotate(pi/4)
                        if note:rounded(cr,-4.5,-4.5,9,9,1)
                        else:rounded(cr,-1,-7,2,14,1)
                        cr.fill()
                        if multiple:
                            color('panel')
                            cr.arc(0,0,2,0,2*pi)
                            cr.fill()
                        cr.restore()
                    radius=5 if d['bar'] else 8
                    for r,key in ((radius,'panel'),(radius-2,'accent')):
                        color(key)
                        cr.arc(radius+(span-2*radius)*p,cy,r,0,2*pi)
                        cr.fill()
                    color('ink', .8)
                    x=w-d['markButton']/2
                    for i in range(3):
                        cr.rectangle(x-8+i,cy+4*i-4,1.5,1.5)
                        cr.rectangle(x-5+i,cy+4*i-4,11-i,1.2)
                    cr.fill()
                    if self.has_visible_focus():
                        # Return opens the marks list. Indicate that target
                        # without outlining the entire playback strip.
                        color('accent',.8)
                        cr.set_line_width(1)
                        rounded(cr,x-11.5,cy-8.5,23,17,4)
                        cr.stroke()
                    return False
                target=self.preview if self.preview is not None else self.pointer
                thickness=6 if d.get('expanded') else 5 if target is not None else 2
                expanded=d.get('expanded')
                if expanded:p=(10+max(0,w-20)*p)/w
                for width, ink, a in [(w, 'ink', .11), (w*p, 'ink' if expanded else 'accent', .16 if expanded else 1)]:
                    color(ink,a)
                    if expanded:rounded(cr,0,h/2-thickness/2,width,thickness,3)
                    else:cr.rectangle(0,h/2-thickness/2,width,thickness)
                    cr.fill()
                if d.get('expanded'):
                    left=max(0,min(w-20,w*p-10))
                    color('ink',.09)
                    rounded(cr,left,h/2-7,20,16,8)
                    cr.fill()
                    color('white')
                    rounded(cr,left,h/2-8,20,16,8)
                    cr.fill()
                elif target is not None:
                    if self.scrub_start is not None and self.dragging:
                        cr.arc(4.5+(w-9)*self.origin,h/2,3.75,0,2*pi)
                        color('paper')
                        cr.fill_preserve()
                        color('ink')
                        cr.set_line_width(1.5)
                        cr.stroke()
                    color('accent')
                    cr.arc(5.5+(w-11)*target,h/2,5.5,0,2*pi)
                    cr.fill()
        if d.get('big'):
            color('accent' if d.get('playerWidth') else 'fill')
            cr.arc(w/2,h/2,min(w,h)/2-1,0,2*pi)
            cr.fill()
        if d.get('fitStep'):
            color('ink',.08)
            rounded(cr,0,0,w,h,4)
            cr.fill()
        if d.get('fitEntry'):
            color('accent' if d['selected'] else 'ink',.13 if d['selected'] else .07)
            rounded(cr,0,0,w,h,7)
            cr.fill()
        if 'order' not in d and not d.get('note') and not d.get('queueEpisode') and (d['picked'] or self.hover and not d.get('detailEpisode') and not d.get('episodePick') and role != 'tile' and not d['passive'] and not d.get('fitChoice') or role == 'action'):
            primary = d.get('primary')
            bg = 'fill' if primary else 'accent' if d['picked'] or role == 'action' else 'ink'
            color(bg, 1 if primary else .11 if d.get('episodePick') else .12 if d['picked'] else .06 if role=='action' else .06*self.hover)
            if d.get('episodePick'):rounded(cr,-10,2,w+10,h-4,10)
            else:rounded(cr,0,1,w,h-2,10)
            cr.fill()
        if role=='sidebar':
            if d['selected']:
                color('selection')
                rounded(cr,0,0,w,h,6)
                cr.fill()
            text(d['text'],(30,0,w-35,h),d['size'],'white' if d['selected'] else 'ink',d['selected'])
        elif role=='genre':
            cr.save()
            rounded(cr,0,0,w,h,16)
            cr.clip()
            gradient=cairo.LinearGradient(0,0,w,h)
            for i,value in enumerate(d['gradient']):
                stop=Gdk.RGBA()
                stop.parse(value)
                gradient.add_color_stop_rgb(i,stop.red,stop.green,stop.blue)
            cr.set_source(gradient)
            cr.paint()
            color('white',.07*self.hover)
            cr.paint()
            color('white',.16)
            cr.arc(w-28,h/2,18,0,2*pi)
            cr.fill()
            color('white',.13)
            cr.set_line_width(1)
            for r in range(20,57,6):
                cr.arc(w-28,h/2,r,0,2*pi)
                cr.stroke()
            text(d['text'],(14,(h-48)/2,w-64,48),d['size'],'white',True)
            cr.restore()
        elif role in ('source','scan'):
            text(d['text'],(20,0,w-20,h),d['size'],'accent')
        elif role=='disclosure':
            text(d['text'],(0,0,w-22,h),d['size'],'accent' if d.get('categoryMenu') else 'ink',not d.get('categoryMenu'))
        elif role=='chip':
            tint='accent' if d['selected'] else 'ink'
            color(tint,.12 if d['selected'] else .065)
            rounded(cr,0,0,w,h,h/2)
            cr.fill()
            text(d['text'],(6,0,w-12,h),d['size'],tint,False,True)
        if 'number' in d:
            small=d['captionSize']
            if not d['current']:text(d['number'],(0,0,34,h),small,'muted')
            text(d['duration'],(w-55,0,55,h),small,'muted',right=True)
        if self.pic:
            self.paint_cover(cr, d, color, text)
        if d.get('destination'):
            color('muted',.75)
            cr.save()
            if d.get('discovery'):cr.translate(.5,.5)
            inset=8 if d.get('discovery') else 12
            cr.set_line_width(1.2 if d.get('discovery') else 1.6)
            cr.move_to(w-inset,h/2-5)
            cr.line_to(w-inset+5,h/2)
            cr.line_to(w-inset,h/2+5)
            cr.stroke()
            cr.restore()
        if 'listenRatio' in d:
            fill=max(6,w*d['listenRatio'])
            for length,ink,opacity in [(w,'ink',.08),(fill,'accent',1)]:
                color(ink,opacity)
                rounded(cr,0,h-10,length,10,min(5,length/2))
                cr.fill()
        if d.get('queueEpisode'):
            color('ink',.12)
            offset=56 if 'art' in d else 0
            cr.rectangle(offset,h-1,w-offset,1)
            cr.fill()
        if d.get('fitChoice') or d.get('video') or (d.get('destination') and not d.get('discovery')):
            color('ink',.12)
            cr.rectangle(0,h-1,w,1)
            cr.fill()
        for line in d['lines']:
            link = ('#0a84ff' if self.colors['paper']=='#2d2f31' else '#007aff') if d.get('fitChoice') else 'accent'
            text(line['text'],line['rect'],line['size'],d['symbolColor'] if d.get('replayEntry') else link if line.get('accent') else 'muted' if line['sub'] or line.get('muted') else
                 'accent' if d['current'] or part=='time' else 'ink',not line['sub'] and 'order' not in d and not d.get('fitEntry') and part not in ('time','rewind') and not d.get('categoryItem') and not d.get('searchAgain') and 'number' not in d and not d.get('video') and not d.get('stationEpisode') and not d.get('destination'),underline=title_focus and not line['sub'], right=d.get('video') and line['sub'])
        if role in ('lyric', 'action'):
            active = d['picked'] if d['picking'] else d['current']
            pad = 27 if d['picking'] else 8
            ink = 'white' if d.get('primary') else 'accent' if active or role=='action' else 'muted'
            if role=='lyric' and active and not d['picking']:
                ink='#0a84ff' if self.colors['paper']=='#2d2f31' else '#007aff'
            # Align the 48-point music row's CJK baseline without moving the hit area.
            baseline=-1 if role=='lyric' and h==48 else 0
            text(d['label'],(pad,baseline,w-pad-8,h),d['size'],ink,active,True)
            if d['picking']:
                text('●' if d['picked'] else '○',(4,0,24,h),17,ink,False,True)
        if 'symbol' in d:
            x,y,sw,sh = d['symbol']
            if d.get('playlistMenu'):
                color('ink',.075)
                rounded(cr,0,0,w,h,5)
                cr.fill()
                color('ink')
                cr.set_line_width(1.3)
                cr.move_to(w-16,h/2-1)
                cr.line_to(w-13,h/2+2)
                cr.line_to(w-10,h/2-1)
                cr.stroke()
            if 'transfer' in d:
                percent=d['transfer']
                start=2*pi*(GLib.get_monotonic_time()%1000000)/1000000 if d.get('spinning') else -pi/2
                cr.set_line_width(2)
                color('muted',.25)
                cr.arc(w/2,h/2,8,0,2*pi)
                cr.stroke()
                color('accent')
                cr.arc(w/2,h/2,8,start,start+2*pi*(.3 if percent<0 else percent/100))
                cr.stroke()
                return False
            if d.get('episodePlay'):
                color('ink',.10)
                cr.arc(w/2,h/2,14 if d.get('noteJump') else 15,0,2*pi)
                cr.fill()
            color('white' if d.get('big') or role=='genre' or role=='sidebar' and d['selected'] else
                  'accent' if part=='time' or d.get('guideCard') or role in ('sidebar','source','scan') or d.get('destination')=='personal' or d['selected'] or d['current'] else
                  'muted' if d.get('muted') or role=='disclosure' or d.get('inSearch') or d['context'] or d['disabled'] else 'ink')
            if d.get('episodeFile') and d['disabled']:color('muted',.4)
            if d.get('savedEpisode'):
                color('accent')
                cr.arc(w/2,h/2,9,0,2*pi)
                cr.fill()
                color('paper')
            if d.get('symbolColor'):color(d['symbolColor'])
            cr.save()
            if d.get('fitStep'):
                x+=.5
                y=(h-sh)/2
            elif d.get('destination')=='personal':
                if d['filled']:x+=.5
                else:
                    # Keep the rounded ends of the note's horizontal strokes
                    # inside the same optical column as the filled heart.
                    x+=.25
                    sw-=.25
                    y+=1
            cr.translate(x,y)
            cr.scale(sw/24,sh/24)
            cr.set_line_width(d['weight'])
            cr.set_line_cap(1)
            cr.set_line_join(1)
            if d.get('signedIn'):
                color('accent')
                cr.arc(12,12,8,0,2*pi)
                cr.fill()
                color('toolbar' if d['header'] else 'paper')
                cr.arc(12,9,3,0,2*pi)
                cr.fill()
                cr.translate(12,15.5)
                cr.scale(1,.5)
                cr.arc(0,0,5,0,2*pi)
                cr.fill()
            else:
                if d.get('loginClose'):color('accent',.5)
                if d.get('savedStation') or d.get('loginClose'):
                    cr.arc(12,12,10,0,2*pi)
                    cr.fill()
                    color('paper')
                for path in d['strokes']:
                    cr.move_to(path[0],path[1])
                    for i in range(2,len(path),2):
                        cr.line_to(path[i],path[i+1])
                    if d['filled']:
                        cr.fill_preserve()
                    cr.stroke()
            cr.restore()
            if 'count' in d:
                text(d['count'],(x+sw+3,0,w-x-sw-3,h),11,'accent' if d['count']!='0' else 'muted',False,True)
        if self.has_visible_focus() and not title_focus:
            color('accent')
            rounded(cr,1,1,w-2,h-2,6)
            cr.set_line_width(1)
            cr.stroke()
        return True

    def paint_cover(self, cr, d, color, text):
        x,y,w,h = d['image']
        cr.save()
        if d['role']=='tile':
            # Leave room in the native cell for the 1.01 hover scale and shadow.
            inset = 3 - self.hover * .005 * (w-6)
            x,y,w,h=x+inset,y+inset,w-2*inset,h-2*inset
            for i in range(7,0,-1):
                radius=i*(1+self.hover)
                color('black',(.10+.12*self.hover)*(8-i)/28)
                rounded(cr,x-radius,y+3+3*self.hover-radius,w+2*radius,h+2*radius,d['radius']+radius)
                cr.fill()
        if d['art']=='record':
            cr.translate(x+w/2,y+h/2+(0 if d.get("large") else .5))
            color('accent',.08)
            cr.arc(0,0,w*.5,0,2*pi)
            cr.fill()
            # 与 MusicRecord 使用相同的角向渐变、六条刻纹和唱片标签比例。
            shades=(.09,.27,.09,.09,.27,.09,.09)
            cr.save()
            cr.arc(0,0,w*(.433 if d.get("large") else .435),0,2*pi)
            cr.clip()
            for i in range(180):
                k,n=divmod(i,30)
                level=shades[k]+(shades[k+1]-shades[k])*n/30
                cr.set_source_rgb(level,level,level)
                cr.move_to(0,0)
                cr.arc(0,0,w*.46,i*pi/90,(i+2)*pi/90)
                cr.fill()
            cr.restore()
            cr.set_source_rgba(1,1,1,.12)
            cr.set_line_width(1)
            for i in range(4,10):
                cr.arc(0,0,w*(.06+.0375*i),0,2*pi)
                cr.stroke()
            for factor,ink in [(.175,'accent'),(.0375,'#171717')]:
                color(ink,.86 if d.get('large') and ink=='accent' else 1)
                cr.arc(0,0,w*factor,0,2*pi)
                cr.fill()
        else:
            rounded(cr,x,y,w,h,d['radius'])
            cr.clip()
            pw,ph = self.pic.get_width(),self.pic.get_height()
            scale = max(w/pw,h/ph)
            cr.translate(x+(w-pw*scale)/2,y+(h-ph*scale)/2)
            cr.scale(scale,scale)
            Gdk.cairo_set_source_pixbuf(cr,self.pic,0,0)
            cr.paint()
        cr.restore()
        if d.get('stationLive'):
            color('accent')
            cr.arc(x+w-5,y+h-5,4.5,0,2*pi)
            cr.fill_preserve()
            color('paper')
            cr.set_line_width(2)
            cr.stroke()
        if 'badge' in d:
            color('accent')
            rounded(cr,x+2,y+2,w-4,h-4,d['radius'])
            length = 2*(w+h-8)+(2*pi-8)*d['radius']
            cr.set_dash([length*d['ratio'], length])
            cr.set_line_width(4)
            cr.stroke()
            cr.set_dash([])
            height = 8+len(d['badge'])*17
            width = min(w-16,156)
            color('black',.75)
            rounded(cr,x+(w-width)/2,y+h-height-8,width,height,9)
            cr.fill()
            for i, line in enumerate(d['badge']):
                text(line,(x+(w-width)/2+4,y+h-height-4+17*i,width-8,17),12,'white',False,True)
