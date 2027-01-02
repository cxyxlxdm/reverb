using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Text.Json;

sealed partial class Reverb
{
    // Only the local page can request HTTPS artwork, after both consent and
    // the separate cover preference. Keep resized copies in memory only.
    bool allowArt;
    readonly Dictionary<string, byte[]> thumbnails = new();
    readonly SemaphoreSlim coverSlots = new(3);

    static bool ArtworkEnabled(JsonElement state) =>
        state.TryGetProperty("prefs", out var prefs) && prefs.ValueKind == JsonValueKind.Object && prefs.TryGetProperty("art", out var flag) &&
        flag.ValueKind == JsonValueKind.True;

    async Task<string> LoadArtwork(string source)
    {
        var uri = new Uri(source);
        if (uri.Scheme != "https" || uri.UserInfo.Length != 0) throw new ArgumentException();
        await coverSlots.WaitAsync();
        try {
            if (!allowArt || !consent) return "";
            if (!thumbnails.TryGetValue(source, out var bytes)) {
                using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(10));
                using var response = await client.GetAsync(uri, HttpCompletionOption.ResponseHeadersRead, timeout.Token);
                response.EnsureSuccessStatusCode();
                await response.Content.LoadIntoBufferAsync(5 << 20, timeout.Token);
                var raw = await response.Content.ReadAsByteArrayAsync(timeout.Token);
                bytes = await Task.Run(() => ScaleCover(raw));
                if (!allowArt || !consent || IsDisposed) return "";
                if (thumbnails.Count >= 48) thumbnails.Remove(thumbnails.Keys.First());
                thumbnails[source] = bytes;
            }
            return Convert.ToBase64String(bytes);
        } finally { coverSlots.Release(); }
    }

    static byte[] ScaleCover(byte[] raw)
    {
        if (raw.Length < 8 || !(raw[0] == 255 && raw[1] == 216 || raw[0] == 137 && raw[1] == 80))
            throw new ArgumentException();
        using var input = new MemoryStream(raw);
        using var source = Image.FromStream(input, false, false);
        if ((long)source.Width * source.Height > 32000000) throw new ArgumentException();
        double scale = Math.Min(1, 512.0 / Math.Max(source.Width, source.Height));
        using var result = new Bitmap(Math.Max(1,(int)(source.Width*scale)), Math.Max(1,(int)(source.Height*scale)));
        using (var g = Graphics.FromImage(result)) {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.DrawImage(source, 0, 0, result.Width, result.Height);
        }
        using var output = new MemoryStream();
        result.Save(output, ImageFormat.Jpeg);
        return output.ToArray();
    }

    // Owner-drawn WinForms buttons retain keyboard activation, focus, mouse
    // capture and accessibility. Only visible cells have native window handles.
    sealed class MediaCell : Button
    {
        readonly TitleMetrics titleMetrics=new();
        JsonElement item;
        Color ink, accent, solid, muted, selection;
        string role = "", imageKey = "";
        // Decode bundled images only once. Each new visible cell owns a
        // clone so disposing a scrolled-out row cannot invalidate its siblings.
        static Bitmap Bundled(string name) {
            using var original = Image.FromFile(Path.Combine(AppContext.BaseDirectory,"ui",name));
            return new Bitmap(original, new Size(512,512));
        }
        static readonly Lazy<Bitmap> guide = new(() => Bundled("icon.png"));
        static readonly Lazy<Bitmap> mountain = new(() => Bundled("mountain_echo.jpg"));
        internal static Bitmap? Cover(string key, Dictionary<string,byte[]> cache) {
            if (cache.TryGetValue(key, out var bytes)) {
                using var ms = new MemoryStream(bytes);
                using var decoded = Image.FromStream(ms);
                return new Bitmap(decoded);
            }
            return key=="record"?null:(Bitmap)(key=="guide"?guide:mountain).Value.Clone();
        }
        Bitmap? picture, filteredCover;

        // TextureBrush applies point sampling on some GDI+ hosts. Filter at
        // device resolution before masking, once per visible cell and size.
        Bitmap ChannelThumbnail(Bitmap source, RectangleF bounds)
        {
            int width=Math.Max(1,LogicalToDeviceUnits((int)bounds.Width));
            int height=Math.Max(1,LogicalToDeviceUnits((int)bounds.Height));
            if(filteredCover?.Width==width && filteredCover.Height==height)return filteredCover;
            var result=new Bitmap(width,height,PixelFormat.Format32bppPArgb);
            using var canvas=Graphics.FromImage(result);
            canvas.InterpolationMode=InterpolationMode.HighQualityBicubic;
            canvas.PixelOffsetMode=PixelOffsetMode.Half;
            using var edges=new ImageAttributes();
            edges.SetWrapMode(WrapMode.TileFlipXY);
            float scale=Math.Max((float)width/source.Width,(float)height/source.Height);
            float sw=width/scale,sh=height/scale;
            canvas.DrawImage(source,new Rectangle(0,0,width,height),
                (source.Width-sw)/2,(source.Height-sh)/2,sw,sh,GraphicsUnit.Pixel,edges);
            filteredCover?.Dispose();
            return filteredCover=result;
        }
        readonly Action<string,object?> send;
        readonly System.Windows.Forms.Timer hold = new() { Interval = 500 };
        bool held, hover;
        Point queueOrigin;
        static int? draggingQueueId;
        readonly System.Windows.Forms.Timer hoverTimer = new() { Interval = 16 };
        long hoverStart;
        float highlight, highlightFrom;
        float? preview;
        int N(string name) => item.GetProperty(name).GetInt32();
        bool Flag(string name) => item.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.True;
        string S(string name) => item.GetProperty(name).GetString()!;

        public MediaCell(Action<string,object?> notify)
        {
            send = notify;
            hoverTimer.Tick += (_,_) => {
                float t=Math.Min(1,(Environment.TickCount64-hoverStart)/180f);
                float target=hover ? 1 : 0;
                highlight=target+(highlightFrom-target)*MathF.Pow(1-t,3);
                if (t>=1 && !Flag("spinning")) hoverTimer.Stop();
                Invalidate();
            };
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            DoubleBuffered = true;
            hold.Tick += (_,_) => {
                hold.Stop();
                if(markDrag){fineScrub=true;ScrubMark(queueOrigin);}
                else {held=true;send("context",null);}
            };
        }

        public void UpdateCell(JsonElement data, Color foreground, Color tint, Color fill, Color secondary, Color selectedBackground,
                               Color background, Dictionary<string,byte[]> cache)
        {
            if(markDrag && (!data.TryGetProperty("markToken",out var token) || token.GetInt32()!=N("markToken")))CancelScrub();
            if(role=="timeline" && item.TryGetProperty("scrubToken",out var previous) &&
               (!data.TryGetProperty("scrubToken",out var next) || previous.GetInt32()!=next.GetInt32())){
                CancelScrub();
                pointer=null;
                markTip?.SetToolTip(this,null);
                markTip?.Hide(this);
            }
            item = data.Clone();
            role = S("role");
            if(Flag("spinning"))hoverTimer.Start();
            if(Flag("episodeFile")){
                markTip??=new ToolTip();
                if(markTip.GetToolTip(this)!=S("label"))markTip.SetToolTip(this,S("label"));
            }
            AllowDrop=Flag("queueEpisode")||Flag("categoryItem");
            ink = foreground; accent = tint; solid = fill; muted = secondary; selection=selectedBackground;
            BackColor = background;
            TabStop = !Flag("passive");
            AccessibleRole = role == "timeline" ? AccessibleRole.Slider :
                TabStop ? AccessibleRole.PushButton : AccessibleRole.Graphic;
            if (item.TryGetProperty("art", out var art)) {
                string key = art.GetString()!;
                if (key != imageKey) {
                    filteredCover?.Dispose();
                    filteredCover=null;
                    picture?.Dispose();
                    picture = null;
                    picture = Cover(key,cache);
                    imageKey = key;
                }
            }
            Invalidate();
        }
        protected override void Dispose(bool disposing)
        {
            if (disposing) { markTip?.Dispose(); hold.Dispose(); hoverTimer.Dispose(); picture?.Dispose(); filteredCover?.Dispose(); }
            base.Dispose(disposing);
        }
        void HoverChanged(bool value)
        {
            hover=value;
            if (!SystemInformation.IsMenuAnimationEnabled || SystemInformation.HighContrast) {
                hoverTimer.Stop();
                highlight=hover?1:0;
                Invalidate();
                return;
            }
            highlightFrom=highlight;
            hoverStart=Environment.TickCount64;
            hoverTimer.Start();
        }
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); HoverChanged(true); }
        protected override void OnMouseLeave(EventArgs e) {
            base.OnMouseLeave(e);
            pointer=null;
            if(!preview.HasValue)markTip?.Hide(this);
            HoverChanged(false);
        }
        float? pointer;
        float scrubOrigin;
        bool dragging;
        void TrackPointer(int x){
            if(preview.HasValue){
                dragging |= Math.Abs(x-queueOrigin.X)*96 >= 3*DeviceDpi;
                preview=Fraction(dragging?x:queueOrigin.X);
            }else pointer=Fraction(x);
            int seconds=(int)((preview??pointer??0)*N("max"));
            string hint=seconds<3600?$"{seconds/60:00}:{seconds%60:00}":$"{seconds/3600}:{seconds/60%60:00}:{seconds%60:00}";
            if(dragging)hint+="   "+S("scrubCancel");
            markTip??=new ToolTip();
            int margin=Math.Min(Width/2,LogicalToDeviceUnits(160));
            int center=Math.Clamp(x,margin,Width-margin);
            var size=TextRenderer.MeasureText(hint,SystemFonts.MessageBoxFont);
            markTip.Show(hint,this,center-size.Width/2,-size.Height-LogicalToDeviceUnits(16));
            Invalidate();
        }
        bool markDrag, fineScrub, markMoved;
        ToolTip? markTip;
        float TrackWidth => Math.Max(1,N("w")-N("markButton")-4);
        float MarkFraction(int x) => x*N("w")/(Math.Max(1,Width)*TrackWidth);
        JsonElement NearestMark(float fraction) => item.GetProperty("marks").EnumerateArray()
            .MinBy(mark=>Math.Abs(mark[0].GetSingle()-fraction));
        public bool CancelScrub(){
            if(!markDrag && !preview.HasValue)return false;
            markDrag=dragging=false;
            preview=pointer=null;
            markTip?.Hide(this);
            hold.Stop();
            Invalidate();
            return true;
        }
        protected override void OnLostFocus(EventArgs e){
            CancelScrub();
            base.OnLostFocus(e);
        }
        void ScrubMark(Point point){
            if(point.Y-queueOrigin.Y>42*DeviceDpi/96){CancelScrub();return;}
            if(Math.Abs(point.X-queueOrigin.X)>6*DeviceDpi/96){markMoved=true;hold.Stop();}
            float pos=MarkFraction(point.X);
            if(fineScrub){
                float start=MarkFraction(queueOrigin.X);
                float anchor=NearestMark(start)[0].GetSingle();
                if(Math.Abs(start-anchor)*TrackWidth>10)anchor=start;
                pos=anchor+(pos-start)*60/N("max");
            }
            preview=Math.Clamp(pos,0,1);
            Invalidate();
        }
        void DrawMarks(Graphics g,int w,int h,float fraction){
            var offset=g.PixelOffsetMode;
            g.PixelOffsetMode=PixelOffsetMode.Half;
            float span=TrackWidth, cy=h/2f;
            using var tint=new SolidBrush(accent);
            using var text=new SolidBrush(ink);
            using var surface=new SolidBrush(BackColor.GetBrightness()<.5f?BackColor:Color.White);
            using var line=new SolidBrush(Color.FromArgb(46,accent));
            using var rail=Round(0,cy-2,span,4,2);
            g.FillPath(line,rail);
            if(span*fraction>=1){
                using var progress=Round(0,cy-2,span*fraction,4,2);
                g.FillPath(tint,progress);
            }
            foreach(var mark in item.GetProperty("marks").EnumerateArray()){
                float raw=6+mark[0].GetSingle()*(span-12);
                float x=mark[1].GetBoolean()?MathF.Floor(raw)+.5f:MathF.Round(raw);
                if(mark[1].GetBoolean()){
                    var state=g.Save();
                    g.TranslateTransform(x,cy);
                    g.RotateTransform(45);
                    using var diamond=Round(-4.5f,-4.5f,9,9,1);
                    g.FillPath(tint,diamond);
                    g.Restore(state);
                }else g.FillRectangle(text,x-1,cy-7,2,14);
                if(mark[2].GetBoolean())g.FillEllipse(surface,x-2,cy-2,4,4);
            }
            float radius=Flag("bar")?5:8, pos=(span-radius*2)*fraction;
            g.FillEllipse(surface,pos,cy-radius,2*radius,2*radius);
            g.FillEllipse(tint,pos+2,cy-radius+2,2*radius-4,2*radius-4);
            using var glyph=new SolidBrush(Color.FromArgb(204,ink));
            float center=w-N("markButton")/2f;
            for(int i=0;i<3;i++){
                g.FillRectangle(glyph,center-8+i,cy+4*i-4,1.5f,1.5f);
                g.FillRectangle(glyph,center-5+i,cy+4*i-4,11-i,1.2f);
            }
            g.PixelOffsetMode=offset;
        }
        float Fraction(int x) {
            float inset=Flag("expanded")?10*Width/(float)Math.Max(1,N("w")):0;
            return Math.Clamp((x-inset)/Math.Max(1,Width-2*inset),0,1);
        }
        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if(role=="timeline" && item.TryGetProperty("marks",out _) && e.Button is MouseButtons.Left or MouseButtons.Right){
                if(e.Button==MouseButtons.Right || MarkFraction(e.X)>1){
                    send("markedSeek",new[]{N("markToken"),0});
                    return;
                }
                Focus();
                queueOrigin=e.Location;
                markDrag=true;fineScrub=markMoved=false;
                Capture=true;
                hold.Interval=380;hold.Start();
                ScrubMark(e.Location);
                return;
            }
            if (e.Button == MouseButtons.Right) {
                var point = PointToScreen(e.Location);
                send("context",new[]{point.X,point.Y});
                return;
            }
            if (e.Button != MouseButtons.Left) return;
            held=false;
            queueOrigin=e.Location;
            if (role=="lyric" || Flag("video")) hold.Start();
            if (role=="timeline") {
                Focus();
                Capture=true;
                preview=Fraction(e.X);
                if(item.TryGetProperty("scrubToken",out _)){
                    scrubOrigin=(float)N("value")/N("max");
                    dragging=false;
                    TrackPointer(e.X);
                }
                Invalidate();
            }
        }
        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if (AllowDrop && Capture && !held && e.Button==MouseButtons.Left &&
                (Math.Abs(e.X-queueOrigin.X)>=SystemInformation.DragSize.Width ||
                 Math.Abs(e.Y-queueOrigin.Y)>=SystemInformation.DragSize.Height)) {
                held=true;
                draggingQueueId=N("id");
                try { DoDragDrop("Reverb queue",DragDropEffects.Move); }
                finally { draggingQueueId=null; }
            }
            if(markDrag){ScrubMark(e.Location);return;}
            if(role=="timeline" && item.TryGetProperty("marks",out _)){
                float at=MarkFraction(e.X);
                var closest=NearestMark(at);
                string? hint=at>1?AccessibleName:Math.Abs(at-closest[0].GetSingle())*TrackWidth<=10?closest[3].GetString():null;
                markTip??=new ToolTip();
                if(markTip.GetToolTip(this)!=hint)markTip.SetToolTip(this,hint);
            }
            if(role=="timeline" && item.TryGetProperty("scrubToken",out _)){
                if(preview.HasValue || e.Button==MouseButtons.None)TrackPointer(e.X);
            }else if (preview.HasValue) { preview=Fraction(e.X); Invalidate(); }
        }
        protected override void OnDragEnter(DragEventArgs e)
        {
            if (draggingQueueId is int source && source!=N("id")) {
                e.Effect=DragDropEffects.Move;
                HoverChanged(true);
            }
        }
        protected override void OnDragLeave(EventArgs e) => HoverChanged(false);
        protected override void OnDragDrop(DragEventArgs e)
        {
            HoverChanged(false);
            if (draggingQueueId is int source && source!=N("id")) send("queueDrop",source);
        }
        protected override void OnMouseUp(MouseEventArgs e)
        {
            hold.Stop();
            if(markDrag){
                ScrubMark(e.Location);
                if(markDrag && e.Button==MouseButtons.Left)
                    send("markedSeek",new object[]{N("markToken"),TrackWidth,MarkFraction(queueOrigin.X),MarkFraction(e.X),fineScrub,markMoved});
                CancelScrub();
            }else if (preview.HasValue) {
                if(item.TryGetProperty("scrubToken",out var token)){
                    TrackPointer(e.X);
                    if(e.Button==MouseButtons.Left)
                        send("scrubSeek",new object[]{token.GetInt32(),preview.GetValueOrDefault()});
                }else send("choose",Math.Round(Fraction(e.X)*N("max")));
                CancelScrub();
            }
            base.OnMouseUp(e);
            held=false;
        }
        protected override void OnMouseCaptureChanged(EventArgs e)
        {
            base.OnMouseCaptureChanged(e);
            if (!Capture){hold.Stop();CancelScrub();}
        }
        protected override void OnClick(EventArgs e)
        {
            if (!held && role!="timeline" && !Flag("passive")) send("click",null);
            base.OnClick(e);
        }
        protected override bool ProcessCmdKey(ref Message msg, Keys key)
        {
            if(key==Keys.Escape && CancelScrub())return true;
            if(role=="timeline" && item.TryGetProperty("marks",out _) && key is Keys.Enter or Keys.Space or Keys.Apps){
                send("markedSeek",new[]{N("markToken"),0});return true;
            }
            if (AllowDrop && key==Keys.Delete) { send("queueRemove",null); return true; }
            if (key == Keys.Apps || key == (Keys.Shift|Keys.F10)) { send("context",null); return true; }
            if (role=="chip" && key is Keys.Left or Keys.Right) {
                send("arrow", key==Keys.Left?-1:1);
                return true;
            }
            if (role=="timeline" && key is Keys.Left or Keys.Right or Keys.Home or Keys.End) {
                int step=item.TryGetProperty("marks",out _)?15:5;
                int n = key switch {Keys.Home => 0, Keys.End => N("max"), Keys.Left => N("value")-step, _ => N("value")+step};
                send("choose", Math.Clamp(n,0,N("max")));
                return true;
            }
            return base.ProcessCmdKey(ref msg,key);
        }

        internal static GraphicsPath Round(float x,float y,float w,float h,float radius)
        {
            var path = new GraphicsPath();
            float d = Math.Max(1, Math.Min(radius*2,Math.Min(w,h)));
            path.AddArc(x+w-d,y,d,d,270,90);
            path.AddArc(x+w-d,y+h-d,d,d,0,90);
            path.AddArc(x,y+h-d,d,d,90,90);
            path.AddArc(x,y,d,d,180,90);
            path.CloseFigure();
            return path;
        }
        static Rectangle BoundsOf(JsonElement a) => new(a[0].GetInt32(),a[1].GetInt32(),a[2].GetInt32(),a[3].GetInt32());

        internal static void ChannelShadow(Graphics g,Rectangle cover)
        {
            for(int r=28;r>0;r-=2){
                using var shade=new SolidBrush(Color.FromArgb((int)Math.Round(3*(1-r/30.0)),Color.Black));
                using var shape=Round(cover.X-r,cover.Y+6-r,cover.Width+2*r,cover.Height+2*r,18+r);
                g.FillPath(shade,shape);
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (role.Length==0) return;
            var g=e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode=SmoothingMode.AntiAlias;
            g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            if(item.TryGetProperty("playerWidth",out _))g.PixelOffsetMode=PixelOffsetMode.Half;
            int w=N("w"), h=N("full");
            g.ScaleTransform((float)Width/w,(float)Height/N("h"));
            int clipLeft=0;
            if(item.TryGetProperty("fullWidth",out var fullWidth)){
                w=fullWidth.GetInt32();
                clipLeft=N("clipLeft");
            }
            g.TranslateTransform(-clipLeft,-N("offset"));
            if(Flag("channelCover"))ChannelShadow(g,new(0,0,w,h));
            bool titleFocus=role=="row" && Flag("bar") && Focused && ShowFocusCues;
            void Caption(string text,Rectangle rect,int size,Color color,bool bold=false,bool center=false,bool underline=false,bool right=false,bool alignTitle=false)
            {
                if(rect.Width<=0 || rect.Height<=0 || text.Length==0)return;
                // Single-line captions use the same GDI rasterizer as native controls.
                // Convert logical bounds (including clipped rows) to device pixels once.
                if(right || rect.Height<size*2 || role=="sidebar" || role=="source" || role=="chip") {
                    Point[] corners=[rect.Location,new Point(rect.Right,rect.Bottom)];
                    using(var transform=g.Transform)transform.TransformPoints(corners);
                    var bounds=Rectangle.FromLTRB(corners[0].X,corners[0].Y,corners[1].X,corners[1].Y);
                    using var face=Typeface(text,LogicalToDeviceUnits(size),bold,underline);
                    var flags=TextFormatFlags.SingleLine|TextFormatFlags.NoPrefix|TextFormatFlags.NoPadding|
                        TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis;
                    if(alignTitle)bounds.Y+=titleMetrics.Offset(text,face,bounds.Size);
                    if(center)flags|=TextFormatFlags.HorizontalCenter;
                    if(right)flags|=TextFormatFlags.Right;
                    var saved=g.Save();
                    g.ResetTransform();
                    TextRenderer.DrawText(g,text,face,bounds,color,flags);
                    g.Restore(saved);
                    return;
                }
                using var font=Typeface(text,size,bold,underline);
                using var brush=new SolidBrush(color);
                using var format=new StringFormat {
                    LineAlignment=StringAlignment.Center,
                    Alignment=center?StringAlignment.Center:StringAlignment.Near,
                    Trimming=StringTrimming.EllipsisCharacter,
                    FormatFlags=rect.Height<size*2 ? StringFormatFlags.NoWrap : 0
                };
                g.DrawString(text,font,brush,rect,format);
            }
            if(item.TryGetProperty("order",out var order)){
                int i=order.GetInt32();
                var selectionInk=BackColor.GetBrightness()<.5f?Color.FromArgb(10,132,255):Color.FromArgb(0,122,255);
                Caption(i==0?"○":i.ToString(),new(0,0,26,h-2),item.GetProperty("lines")[0].GetProperty("size").GetInt32(),i==0?muted:selectionInk,i>0,true);
            }
            if(item.TryGetProperty("stamp",out var stamp)){
                using var wash=new SolidBrush(Color.FromArgb(41,accent));
                if(stamp.GetString()=="seal"){
                    using var card=Round(0,0,w,h,16);
                    using var shade=new SolidBrush(Color.FromArgb(13,ink));
                    g.FillPath(shade,card);
                    using var seal=Round(w/2-32,12,64,64,14);
                    g.FillPath(wash,seal);
                    Caption(S("seal"),new(0,12,w,64),34,accent,true,true);
                    int i=0;
                    foreach(var partLine in item.GetProperty("lines").EnumerateArray()){
                        bool title=i++==0;
                        Caption(partLine.GetProperty("text").GetString()!,new(6,title?86:128,w-12,title?38:20),
                            partLine.GetProperty("size").GetInt32(),title?ink:muted,false,true);
                    }
                }else{
                    if(Flag("selected")){
                        using var tileShape=Round(0,0,w,h,8);
                        g.FillPath(wash,tileShape);
                    }
                    Caption(S("day"),new(0,0,w,24),12,muted,false,true);
                    Caption(S("seal"),new(0,22,w,28),16,accent,true,true);
                }
                return;
            }
            var part=item.TryGetProperty("cardSection",out var section)?section.GetString():null;
            if(part!=null || Flag("guideCard")){
                using var tintBrush=new SolidBrush(Color.FromArgb(part==null?20:18,accent));
                using var shape=part==null?Round(0,0,w,h,12):Round(part=="rewind"?-108:0,part=="cover"?0:-16,270,h+16,16);
                g.FillPath(tintBrush,shape);
                if(part=="cover"){
                    using var track=new SolidBrush(Color.FromArgb(31,ink));
                    using var played=new SolidBrush(accent);
                    g.FillRectangle(track,14,h-3,242,3);
                    g.FillRectangle(played,14,h-3,242*item.GetProperty("ratio").GetSingle(),3);
                }
            }
            if(Flag("searchAgain")){
                using var border=new SolidBrush(Color.FromArgb(31,ink));
                g.FillRectangle(border,0,h-1,w,1);
            }
            if (role=="timeline" && Enabled && N("max")>0) {
                bool expanded=Flag("expanded");
                float fraction=preview??(float)N("value")/N("max");
                float position=expanded?10+fraction*(w-20):fraction*w;
                using var line=new SolidBrush(Color.FromArgb(28,ink));
                using var progress=new SolidBrush(expanded?Color.FromArgb(41,ink):accent);
                if(item.TryGetProperty("marks",out _))DrawMarks(g,w,h,fraction);
                else if (expanded) {
                    using var track=Round(0,h/2-3,w,6,3);
                    using var played=Round(0,h/2-3,position,6,3);
                    g.FillPath(line,track);
                    g.FillPath(progress,played);
                    int left=Math.Clamp((int)position-10,0,Math.Max(w-20,0));
                    using var thumb=Round(left,h/2-8,20,16,8);
                    g.FillPath(Brushes.White,thumb);
                    g.DrawPath(Pens.Gainsboro,thumb);
                } else {
                    var target=preview??pointer;
                    int thickness=target.HasValue?5:2;
                    var offset=g.PixelOffsetMode;
                    g.PixelOffsetMode=PixelOffsetMode.Half;
                    g.FillRectangle(line,0,(h-thickness)/2,w,thickness);
                    g.FillRectangle(progress,0,(h-thickness)/2,position,thickness);
                    g.PixelOffsetMode=offset;
                    if(dragging){
                        using var outline=new Pen(ink,1.5f);
                        using var paper=new SolidBrush(BackColor);
                        var origin=new RectangleF((w-9)*scrubOrigin+.75f,h/2f-3.75f,7.5f,7.5f);
                        g.FillEllipse(paper,origin);
                        g.DrawEllipse(outline,origin);
                    }
                    if(target.HasValue)g.FillEllipse(progress,(w-11)*target.Value,h/2f-5.5f,11,11);
                }
            }
            if (Flag("big")) {
                using var circle=new SolidBrush(item.TryGetProperty("playerWidth",out _)?accent:solid);
                int side=Math.Min(w,h)-2;
                g.FillEllipse(circle,(w-side)/2,(h-side)/2,side,side);
            }
            if(Flag("fitEntry")){
                using var capsuleFit=Round(0,0,w,h,7);
                using var fillFit=new SolidBrush(Flag("selected")?Color.FromArgb(33,accent):Color.FromArgb(18,ink));
                g.FillPath(fillFit,capsuleFit);
            }
            if (!Flag("note") && !Flag("queueEpisode") && (highlight>0 && !Flag("detailEpisode") && !Flag("episodePick") && role!="tile" && !Flag("passive") && !Flag("fitChoice") || Flag("picked") || role=="action")) {
                using var path=Flag("episodePick")?Round(-10,2,w+10,h-4,10):Round(0,1,w,h-2,10);
                using var bg=new SolidBrush(Color.FromArgb(Flag("primary")?255:Flag("episodePick")?28:Flag("picked")?30:role=="action"?15:(int)(15*highlight),
                    Flag("primary") ? solid : Flag("picked") || role=="action" ? accent : ink));
                g.FillPath(bg,path);
            }
            if (role=="sidebar") {
                if(Flag("selected")){
                    using var row=Round(0,0,w,h,6);
                    using var blue=new SolidBrush(selection);
                    g.FillPath(blue,row);
                }
                Caption(S("text"),new(30,0,w-35,h),N("size"),Flag("selected")?Color.White:ink,Flag("selected"));
            } else if(role=="genre") {
                var colors=item.GetProperty("gradient");
                using var card=Round(0,0,w,h,16);
                var state=g.Save();
                g.SetClip(card,CombineMode.Intersect);
                using var gradient=new LinearGradientBrush(new Point(0,0),new Point(w,h),
                    ColorTranslator.FromHtml(colors[0].GetString()!),ColorTranslator.FromHtml(colors[1].GetString()!));
                g.FillPath(gradient,card);
                using var sheen=new SolidBrush(Color.FromArgb((int)(18*highlight),Color.White));
                g.FillPath(sheen,card);
                using var disc=new SolidBrush(Color.FromArgb(41,Color.White));
                g.FillEllipse(disc,w-46,h/2-18,36,36);
                using var ring=new Pen(Color.FromArgb(33,Color.White));
                for(int r=20;r<=56;r+=6)g.DrawEllipse(ring,w-28-r,h/2-r,2*r,2*r);
                Caption(S("text"),new(14,(h-48)/2,w-64,48),N("size"),Color.White,true);
                g.Restore(state);
            } else if(role is "source" or "scan") {
                Caption(S("text"),new(20,0,w-20,h),N("size"),accent);
            } else if(role=="disclosure") {
                Caption(S("text"),new(0,0,w-22,h),N("size"),Flag("categoryMenu")?accent:ink,!Flag("categoryMenu"));
            } else if(role=="chip") {
                var tint=Flag("selected")?accent:ink;
                using var capsule=Round(0,0,w,h,h/2);
                using var bg=new SolidBrush(Color.FromArgb(Flag("selected")?31:17,tint));
                var chipOffsetMode=g.PixelOffsetMode;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                g.FillPath(bg,capsule);
                g.PixelOffsetMode=chipOffsetMode;
                Caption(S("text"),new(6,0,w-12,h),N("size"),tint,false,true);
            }
            bool numbered=item.TryGetProperty("number",out var number);
            if(numbered){
                int small=N("captionSize");
                if(!Flag("current"))Caption(number.GetString()!,new(0,0,34,h),small,muted);
                Caption(S("duration"),new(w-55,0,55,h),small,muted,right:true);
            }
            if (item.TryGetProperty("image",out var image)) {
                RectangleF rect=BoundsOf(image);
                if(role=="tile") {
                    float inset=3-highlight*.005f*(rect.Width-6);
                    rect.Inflate(-inset,-inset);
                    for(int i=7;i>0;i--) {
                        float r=i*(1+highlight);
                        using var layer=Round(rect.X-r,rect.Y+3+3*highlight-r,rect.Width+2*r,rect.Height+2*r,N("radius")+r);
                        using var shadow=new SolidBrush(Color.FromArgb((int)((26+30*highlight)*(8-i)/28),Color.Black));
                        g.FillPath(shadow,layer);
                    }
                }
                if (imageKey=="record") {
                    // MusicRecord 的六段角向渐变，描边和标签随直径缩放。
                    RectangleF Disc(float ratio){
                        float side=rect.Width*ratio;
                        return new(rect.X+(rect.Width-side)/2,rect.Y+(rect.Height-side)/2,side,side);
                    }
                    using var halo=new SolidBrush(Color.FromArgb(20,accent));
                    g.FillEllipse(halo,Disc(1));
                    int[] shades={23,69,23,23,69,23,23};
                    var vinyl=Disc(Flag("large") ? .866f : .87f);
                    using var surface=new SolidBrush(Color.Black);
                    g.FillEllipse(surface,vinyl);
                    for(int i=0;i<180;i++){
                        int k=i/30,level=shades[k]+(shades[k+1]-shades[k])*(i%30)/30;
                        surface.Color=Color.FromArgb(level,level,level);
                        g.FillPie(surface,vinyl.X,vinyl.Y,vinyl.Width,vinyl.Height,2*i,4);
                    }
                    using var groove=new Pen(Color.FromArgb(31,Color.White));
                    for(int i=4;i<=9;i++)g.DrawEllipse(groove,Disc(.12f+.075f*i));
                    surface.Color=Flag("large")?Color.FromArgb(219,accent):accent;
                    g.FillEllipse(surface,Disc(.35f));
                    surface.Color=Color.FromArgb(23,23,23);
                    g.FillEllipse(surface,Disc(.075f));
                } else if (picture!=null) {
                    using var mask=Round(rect.X,rect.Y,rect.Width,rect.Height,N("radius"));
                    var saved=g.Save();
                    g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                    if(Flag("channelCover") || Flag("detailEpisode")){
                        // A GDI+ clip region has binary edges even in antialias mode.
                        // Fill the rounded path with the same centre-cropped image.
                        g.PixelOffsetMode=PixelOffsetMode.Half;
                        var thumbnail=ChannelThumbnail(picture,rect);
                        using var texture=new TextureBrush(thumbnail,WrapMode.TileFlipXY);
                        texture.TranslateTransform(rect.X,rect.Y);
                        texture.ScaleTransform(rect.Width/thumbnail.Width,rect.Height/thumbnail.Height);
                        g.FillPath(texture,mask);
                    }else{
                        if(Flag("stationEpisode"))g.PixelOffsetMode=PixelOffsetMode.Half;
                        g.SetClip(mask);
                        float scale=Math.Max(rect.Width/picture.Width,rect.Height/picture.Height);
                        float pw=picture.Width*scale, ph=picture.Height*scale;
                        g.DrawImage(picture,rect.X+(rect.Width-pw)/2,rect.Y+(rect.Height-ph)/2,pw,ph);
                    }
                    g.Restore(saved);
                }
                if (Flag("stationLive")) {
                    using var liveDot=new SolidBrush(accent);
                    using var ring=new Pen(BackColor,2);
                    g.FillEllipse(liveDot,rect.Right-9.5f,rect.Bottom-9.5f,9,9);
                    g.DrawEllipse(ring,rect.Right-9.5f,rect.Bottom-9.5f,9,9);
                }
                if (item.TryGetProperty("badge",out var badge)) {
                    float length=2*(rect.Width+rect.Height-8)+(2*MathF.PI-8)*N("radius");
                    using var arc=Round(rect.X+2,rect.Y+2,rect.Width-4,rect.Height-4,N("radius"));
                    using var pen=new Pen(accent,4);
                    pen.DashPattern=[Math.Max(.01f,item.GetProperty("ratio").GetSingle()*length/4),length/4];
                    g.DrawPath(pen,arc);
                    int bh=8+17*badge.GetArrayLength(),bw=Math.Min(w-16,156);
                    using var box=Round((w-bw)/2,h-bh-8,bw,bh,9);
                    using var shade=new SolidBrush(Color.FromArgb(190,Color.Black));
                    g.FillPath(shade,box);
                    for(int i=0;i<badge.GetArrayLength();i++)
                        Caption(badge[i].GetString()!,new((w-bw)/2+4,h-bh-4+i*17,bw-8,17),12,Color.White,false,true);
                }
            }
            bool destination=item.TryGetProperty("destination",out _);
            if(destination){
                int inset=Flag("discovery")?8:12;
                using var arrow=new Pen(Color.FromArgb(191,muted),Flag("discovery")?1.2f:1.6f);
                g.DrawLines(arrow,new Point[]{new(w-inset,h/2-5),new(w-inset+5,h/2),new(w-inset,h/2+5)});
            }
            if(item.TryGetProperty("listenRatio",out var listenRatio)){
                float filledWidth=Math.Max(6,MathF.Round(w*listenRatio.GetSingle(),MidpointRounding.AwayFromZero));
                var barOffsetMode=g.PixelOffsetMode;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                using var rail=Round(0,h-10,w,10,5);
                using var durationBar=Round(0,h-10,filledWidth,10,Math.Min(5,filledWidth/2));
                using var railBrush=new SolidBrush(Color.FromArgb(20,ink));
                using var timeBrush=new SolidBrush(accent);
                g.FillPath(railBrush,rail);
                g.FillPath(timeBrush,durationBar);
                g.PixelOffsetMode=barOffsetMode;
            }
            if(Flag("queueEpisode") || Flag("fitChoice") || Flag("video") || destination && !Flag("discovery")){
                var previous=g.PixelOffsetMode;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                int inset=Flag("queueEpisode") && item.TryGetProperty("art",out _)?56:0;
                using var divider=new SolidBrush(Color.FromArgb(29,ink));
                g.FillRectangle(divider,inset,h-1,Math.Max(0,w-inset),1);
                g.PixelOffsetMode=previous;
            }
            var link=(Flag("fitChoice")||Flag("replayEntry")) && !SystemInformation.HighContrast?
                (BackColor.GetBrightness()<.5f?Color.FromArgb(10,132,255):Color.FromArgb(0,122,255)):accent;
            foreach (var line in item.GetProperty("lines").EnumerateArray()) {
                bool sub=line.GetProperty("sub").GetBoolean();
                Caption(line.GetProperty("text").GetString()!,BoundsOf(line.GetProperty("rect")),line.GetProperty("size").GetInt32(),
                    Flag("replayEntry")||line.TryGetProperty("accent",out _)?link:sub||line.TryGetProperty("muted",out _)?muted:Flag("current")||part=="time"?accent:ink,!sub&&!item.TryGetProperty("order",out _)&&!Flag("fitEntry")&&part!="time"&&part!="rewind"&&!Flag("categoryItem")&&!Flag("searchAgain")&&!numbered&&!Flag("video")&&!Flag("stationEpisode")&&!destination,underline:titleFocus&&!sub,right:Flag("video")&&sub,
                    alignTitle:!sub && (Flag("video") || Flag("fitChoice") || Flag("channelEpisode") && !Flag("note") ||
                        destination && S("destination")=="personal"));
            }
            if (role is "lyric" or "action") {
                bool active=Flag("picking")?Flag("picked"):Flag("current");
                int pad=Flag("picking")?27:role=="action"?1:8;
                var color=Flag("primary")?Color.White:active || role=="action"?accent:muted;
                if (role=="lyric" && active && !Flag("picking"))
                    color=BackColor.GetBrightness()<.5f?Color.FromArgb(10,132,255):Color.FromArgb(0,122,255);
                int baseline=role=="lyric" && h==48?1:0;
                Caption(S("label"),new(pad,baseline,w-pad-(role=="action"?1:8),h),N("size"),color,active,true);
                if (Flag("picking")) Caption(Flag("picked")?"●":"○",new(4,0,24,h),17,color,false,true);
            }
            if (item.TryGetProperty("symbol",out var symbol)) {
                var rect=BoundsOf(symbol);
                // GDI+ 默认把整数坐标放在像素中心，空状态的图标和 Cairo 相差半点。
                var oldOffset = g.PixelOffsetMode;
                if (destination && S("destination")=="personal"){
                    g.PixelOffsetMode=PixelOffsetMode.Half;
                    if(!Flag("filled"))rect.Height++;
                }
                if (Flag("blankSymbol")) {
                    g.PixelOffsetMode = PixelOffsetMode.Half;
                    // GDI+ clips the outer antialiased edge on these outlines.
                    // Expand the drawing box only, leaving the caption baseline intact.
                    string icon=S("blankIcon");
                    if(icon is "books" or "clock" or "seal")rect.Width++;
                    if(icon=="tray")rect.Y--;
                    if(icon is "books" or "clock" or "seal" or "download" or "note"){
                        rect.Y--;
                        rect.Height++;
                    }
                }
                if(item.TryGetProperty("fitStep",out _)){
                    using var surface=new SolidBrush(Color.FromArgb(20,ink));
                    using var shape=Round(0,0,w,h,4);
                    g.FillPath(surface,shape);
                }
                if(Flag("playlistMenu")){
                    using var background=new SolidBrush(Color.FromArgb(19,ink));
                    using var shape=Round(0,0,w,h,5);
                    using var chevron=new Pen(ink,1.3f);
                    g.FillPath(background,shape);
                    g.DrawLines(chevron,new Point[]{new(w-16,h/2-1),new(w-13,h/2+2),new(w-10,h/2-1)});
                }
                if(item.TryGetProperty("transfer",out var transfer)){
                    int percent=transfer.GetInt32();
                    float start=Flag("spinning")?Environment.TickCount64%1000*.36f:-90;
                    using var rail=new Pen(Color.FromArgb(64,muted),2);
                    using var arc=new Pen(accent,2);
                    var circle=new RectangleF(w/2f-8,h/2f-8,16,16);
                    g.DrawEllipse(rail,circle);
                    g.DrawArc(arc,circle,start,percent<0?108:percent*3.6f);
                    return;
                }
                if(Flag("episodeFile") || Flag("channelPlay"))g.PixelOffsetMode=PixelOffsetMode.Half;
                if(Flag("episodePlay")) {
                    using var disk=new SolidBrush(Color.FromArgb(26,ink));
                    int diameter=Flag("noteJump")?28:30;
                    g.FillEllipse(disk,(w-diameter)/2,(h-diameter)/2,diameter,diameter);
                }
                var color=Flag("big") || role=="genre" || role=="sidebar" && Flag("selected") ? Color.White :
                    part=="time" || Flag("guideCard") || role=="source" || role=="scan" || role=="sidebar" || destination && S("destination")=="personal" || Flag("selected") || Flag("current") ? accent :
                    Flag("muted") || role=="disclosure" || Flag("inSearch") || Flag("context") || !Enabled ? muted : ink;
                if(Flag("episodeFile") && !Enabled)color=Color.FromArgb(102,muted);
                if(Flag("savedEpisode")){
                    using var disk=new SolidBrush(accent);
                    g.FillEllipse(disk,w/2f-9,h/2f-9,18,18);
                    color=BackColor;
                }
                if(item.TryGetProperty("symbolColor",out var stroke))color=ColorTranslator.FromHtml(stroke.GetString()!);
                using var pen=new Pen(color,item.GetProperty("weight").GetSingle()*rect.Width/24) {
                    StartCap=LineCap.Round,EndCap=LineCap.Round,LineJoin=LineJoin.Round };
                using var fill=new SolidBrush(color);
                if(Flag("loginClose")){
                    g.PixelOffsetMode=PixelOffsetMode.Half;
                    fill.Color=Color.FromArgb(128,accent);
                }
                if(Flag("savedStation") || Flag("loginClose")){
                    float inset=rect.Width/12f;
                    g.FillEllipse(fill,rect.X+inset,rect.Y+inset,rect.Width-2*inset,rect.Height-2*inset);
                    pen.Color=BackColor;
                }
                if (Flag("signedIn")) {
                    float scale=rect.Width/24f;
                    using var circle=new SolidBrush(accent);
                    using var face=new SolidBrush(BackColor);
                    g.FillEllipse(circle,rect.X+4*scale,rect.Y+4*scale,16*scale,16*scale);
                    g.FillEllipse(face,rect.X+9*scale,rect.Y+6*scale,6*scale,6*scale);
                    g.FillEllipse(face,rect.X+7*scale,rect.Y+13*scale,10*scale,5*scale);
                } else foreach (var points in item.GetProperty("strokes").EnumerateArray()) {
                    var line=new PointF[points.GetArrayLength()/2];
                    for (int i=0;i<line.Length;i++)
                        line[i]=new PointF(rect.X+points[2*i].GetSingle()*rect.Width/24,rect.Y+points[2*i+1].GetSingle()*rect.Height/24);
                    if (Flag("filled")) g.FillPolygon(fill,line);
                    g.DrawLines(pen,line);
                }
                g.PixelOffsetMode = oldOffset;
                if (item.TryGetProperty("count",out var count))
                    Caption(count.GetString()!,new(rect.Right+3,0,w-rect.Right-3,h),11,count.GetString()=="0"?muted:accent,false,true);
            }
            if (Focused && ShowFocusCues && !titleFocus) {
                using var outline=role=="timeline" && item.TryGetProperty("marks",out _)?
                    Round(w-N("markButton")/2f-11.5f,h/2f-8.5f,23,17,4):Round(1,1,w-2,h-2,6);
                using var border=new Pen(accent);
                g.DrawPath(border,outline);
            }
        }
    }
}
