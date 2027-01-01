using System.Drawing.Drawing2D;
using System.Text.Json;
using System.Text.Json.Nodes;

sealed partial class Reverb
{
    DesktopWidget? widget;
    bool quitting;

    void QuitDesktop() { quitting=true; Close(); }

    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        if (!quitting && e.CloseReason==CloseReason.UserClosing && widget is {Visible:true} &&
            preferences is not {Visible:true}) {
            e.Cancel=true;
            Hide();
            return;
        }
        base.OnFormClosing(e);
    }

    void UpdateWidget(JsonObject? scene)
    {
        if (consent && scene?["widget"] is JsonObject data) {
            widget ??= new DesktopWidget(this);
            widget.Render(data,scene);
        } else if (widget!=null) {
            widget.Dispose();
            widget=null;
            if (!Visible) Show();
        }
    }

    // Independent top-level window: minimizing the player must not minimize the card.
    sealed class DesktopWidget : Form
    {
        readonly Reverb host;
        readonly string placement;
        readonly ToolTip tip = new();
        readonly ContextMenuStrip menu = new();
        readonly Dictionary<string,PlayerButton> buttons = new();
        readonly Dictionary<string,Dictionary<string,int[]>> layouts =
            JsonSerializer.Deserialize<Dictionary<string,Dictionary<string,int[]>>>(
                File.ReadAllText(Path.Combine(AppContext.BaseDirectory,"ui","widget-layout.json")))!;
        Dictionary<string,int[]> layout = null!;
        JsonObject card = null!;
        Color ink, muted, accent, track, fill;
        Bitmap? art;
        Point? press;
        bool dragged;
        int Px(int n) => (int)Math.Round(n*DeviceDpi/96.0);
        Rectangle Box(string name) {
            var a=layout[name];
            return new(Px(a[0]),Px(a[1]),Px(a[2]),Px(a[3]));
        }

        public DesktopWidget(Reverb host)
        {
            this.host=host;
            Text="Reverb Widget";
            Icon=host.Icon;
            StartPosition=FormStartPosition.Manual;
            FormBorderStyle=FormBorderStyle.None;
            AutoScaleMode=AutoScaleMode.None;
            DoubleBuffered=true;
            ShowInTaskbar=false;
            placement=Path.Combine(host.home,"widget-placement.json");
            var area=Screen.FromControl(host).WorkingArea;
            Location=new Point(area.Right-Px(384),area.Top+Px(24));
            try {
                if (File.Exists(placement) && JsonSerializer.Deserialize<int[]>(File.ReadAllText(placement)) is [var x,var y,var pinned]) {
                    Location=new Point(Math.Clamp(x,-32768,32767),Math.Clamp(y,-32768,32767));
                    TopMost=pinned==1;
                }
            } catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException) { }
            foreach (string key in new[]{"back","play","next"}) {
                var b=buttons[key]=new PlayerButton(this,key);
                b.Click+=(_,_)=>host.ActionEvent("widget", key);
                Controls.Add(b);
            }
            menu.Opening+=(_,_)=>MenuItems();
            ContextMenuStrip=menu;
            DpiChanged+=(_,_)=>BeginInvoke((Action)Arrange);
            FormClosing+=(_,e)=>{
                if (e.CloseReason==CloseReason.UserClosing) { e.Cancel=true; host.ActionEvent("widget","off"); }
            };
        }

        protected override bool ShowWithoutActivation => true;
        protected override void Dispose(bool disposing) {
            if (disposing) { art?.Dispose(); tip.Dispose(); menu.Dispose(); }
            base.Dispose(disposing);
        }

        void Remember() {
            try { File.WriteAllText(placement,JsonSerializer.Serialize(new[]{Left,Top,TopMost?1:0})); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        }
        void OpenPlayer() {
            host.Show();
            if (host.WindowState==FormWindowState.Minimized) host.WindowState=FormWindowState.Normal;
            host.Activate();
            host.ActionEvent("widget","open");
        }
        void MenuItems() {
            while (menu.Items.Count>0) menu.Items[0].Dispose();
            menu.Items.Add(Str(card,"open"),null,(_,_)=>OpenPlayer());
            var pin=new ToolStripMenuItem(Str(card,"top")) { Checked=TopMost };
            pin.Click+=(_,_)=>{ TopMost=!TopMost; Remember(); };
            menu.Items.Add(pin);
            menu.Items.Add(new ToolStripSeparator());
            foreach (var key in layouts.Keys) {
                var item=new ToolStripMenuItem(Str(card["sizes"]!,key)) { Checked=Str(card,"size")==key };
                item.Click+=(_,_)=>host.ActionEvent("widget",key);
                menu.Items.Add(item);
            }
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(Str(card["sizes"]!,"off"),null,(_,_)=>host.ActionEvent("widget","off"));
            menu.Items.Add(Str(card,"quit"),null,(_,_)=>host.QuitDesktop());
        }
        protected override void OnMouseDown(MouseEventArgs e) {
            base.OnMouseDown(e);
            if (e.Button==MouseButtons.Left) { press=e.Location; dragged=false; }
        }
        protected override void OnMouseMove(MouseEventArgs e) {
            base.OnMouseMove(e);
            if (press is not Point p || e.Button!=MouseButtons.Left) return;
            if (!dragged && Math.Abs(p.X-e.X)+Math.Abs(p.Y-e.Y)<Px(5)) return;
            dragged=true;
            Location=new Point(Left+e.X-p.X,Top+e.Y-p.Y);
        }
        protected override void OnMouseUp(MouseEventArgs e) {
            base.OnMouseUp(e);
            if (press==null || e.Button!=MouseButtons.Left) return;
            press=null;
            if (dragged) { Arrange(); Remember(); }
            else OpenPlayer();
        }
        void Arrange() {
            var size=layout["size"];
            ClientSize=new Size(Px(size[0]),Px(size[1]));
            var area=Screen.FromRectangle(Bounds).WorkingArea;
            Location=new Point(Math.Max(area.Left,Math.Min(Left,area.Right-Width)),
                               Math.Max(area.Top,Math.Min(Top,area.Bottom-Height)));
            foreach (var (key,b) in buttons)
                if (layout.ContainsKey(key)) b.Bounds=Box(key);
        }
        public void Render(JsonObject next,JsonObject scene) {
            Color Theme(string key)=>ColorTranslator.FromHtml(Str(scene,key));
            if (card!=null && JsonNode.DeepEquals(card,next) && fill==Theme("fill") &&
                BackColor==Theme("panel") && accent==Theme("accent")) return;
            if (card==null || Str(card,"art")!=Str(next,"art")) {
                art?.Dispose();
                art=MediaCell.Cover(Str(next,"art"),host.thumbnails);
            }
            // Keep only the small card snapshot, never a reference to a stale scene.
            card=(JsonObject)next.DeepClone();
            AccessibleName=Str(card,"title")+" "+Str(card,"show")+" "+Str(card,"time");
            BackColor=Theme("panel"); ink=Theme("ink"); muted=Theme("muted");
            fill=Theme("fill"); accent=Theme("accent"); track=Theme("searchFill");
            var metrics=layouts[Str(card,"size")];
            if (layout!=metrics) { layout=metrics; Arrange(); }
            foreach (var (key,b) in buttons) {
                string label=Str(card,key);
                b.Visible=layout.ContainsKey(key) && label.Length>0;
                if (b.AccessibleName!=label) { b.AccessibleName=label; tip.SetToolTip(b,label); }
            }
            if (!Visible) Show();
            Invalidate(true);
        }
        protected override void OnPaint(PaintEventArgs e) {
            base.OnPaint(e);
            var g=e.Graphics;
            g.SmoothingMode=SmoothingMode.AntiAlias;
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            var rect=Box("art");
            if (art!=null) {
                using var clip=MediaCell.Round(rect.X,rect.Y,rect.Width,rect.Height,Px(10));
                float scale=Math.Max((float)rect.Width/art.Width,(float)rect.Height/art.Height);
                float w=rect.Width/scale,h=rect.Height/scale;
                using var texture=new TextureBrush(art,WrapMode.TileFlipXY);
                texture.TranslateTransform(rect.X-(art.Width-w)*scale/2,rect.Y-(art.Height-h)*scale/2);
                texture.ScaleTransform(scale,scale);
                g.FillPath(texture,clip);
            }
            foreach (string key in new[]{"title","show","time"}) {
                bool title=key=="title";
                using var font=new Font(Font.FontFamily,Px(layout[key][4]),title?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
                var flags=TextFormatFlags.NoPrefix|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPadding;
                flags|=title && Str(card,"size")!="strip"?TextFormatFlags.WordBreak:TextFormatFlags.SingleLine|TextFormatFlags.VerticalCenter;
                var box=Box(key);
                if (flags.HasFlag(TextFormatFlags.WordBreak)) {
                    int height=TextRenderer.MeasureText(g,Str(card,key),font,new Size(box.Width,int.MaxValue),flags).Height;
                    int offset=Math.Max(0,(box.Height-height)/2);
                    box.Y+=offset;
                    box.Height-=offset;
                }
                TextRenderer.DrawText(g,Str(card,key),font,box,title?ink:muted,flags);
            }
            int progress=Num(card,"progress");
            if (progress<0) return;
            rect=Box("progress");
            void Bar(Color color,int w) {
                if (w<1) return;
                using var brush=new SolidBrush(color);
                using var path=MediaCell.Round(rect.X,rect.Y,w,rect.Height,rect.Height/2f);
                g.FillPath(brush,path);
            }
            Bar(track,rect.Width); Bar(accent,rect.Width*progress/1000);
        }

        sealed class PlayerButton : Button
        {
            readonly DesktopWidget owner;
            readonly string key;
            public PlayerButton(DesktopWidget owner,string key) {
                this.owner=owner; this.key=key;
                SetStyle(ControlStyles.SupportsTransparentBackColor,true);
                BackColor=Color.Transparent;
                FlatStyle=FlatStyle.Flat;
                FlatAppearance.BorderSize=0;
            }
            protected override void OnPaint(PaintEventArgs e) {
                var g=e.Graphics;
                g.SmoothingMode=SmoothingMode.AntiAlias;
                g.TranslateTransform(Width/2f,Height/2f);
                float r=Width/2f;
                bool hover=ClientRectangle.Contains(PointToClient(Cursor.Position));
                if (hover && Capture) r*=.92f;
                using var bg=new SolidBrush(hover?ControlPaint.Light(owner.fill,.25f):owner.fill);
                g.FillEllipse(bg,1-r,1-r,2*r-2,2*r-2);
                g.ScaleTransform(r/16,r/16);
                var brush=Brushes.White;
                if (key=="play" && Flag(owner.card,"playing")) {
                    g.FillRectangle(brush,-5,-6,4,12);
                    g.FillRectangle(brush,1,-6,4,12);
                } else {
                    if (key!="play") {
                        if (key=="back") g.ScaleTransform(-1,1);
                        g.FillRectangle(brush,4,-6,2,12);
                        g.TranslateTransform(-2,0);
                    }
                    g.FillPolygon(brush,new PointF[]{new(-4,-6),new(6,0),new(-4,6)});
                }
                if (Focused && ShowFocusCues) g.DrawEllipse(Pens.White,-12,-12,24,24);
            }
        }
    }
}
