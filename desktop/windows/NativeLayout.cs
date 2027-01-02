using System.Text.Json;
using System.Text.Json.Nodes;
using System.Drawing.Drawing2D;

// Native logical units. Keep in sync with Theme.Metrics, RootView and GTK.
sealed partial class Reverb
{
    bool CanDragTitle => unifiedTitle && frame != null && modal.IsEmpty;

    sealed class Scene : Panel
    {
        public Scene() { DoubleBuffered=true; }
        protected override void WndProc(ref Message m)
        {
            // Let the top-level window handle titlebar dragging, the system
            // menu and double-click zoom. Interactive children retain hits.
            if (m.Msg==0x84 && FindForm() is Reverb owner && owner.CanDragTitle &&
                PointToClient(new Point((short)m.LParam.ToInt64(),(short)(m.LParam.ToInt64()>>16))).Y<owner.Px(52)) {
                m.Result=-1;
                return;
            }
            base.WndProc(ref m);
        }
    }

    readonly VScrollBar scrollbar = new();
    readonly System.Windows.Forms.Timer motion = new() { Interval=16 };
    readonly List<(JsonNode Cell,Rectangle Rect,bool Fixed)> cells = new();
    readonly HashSet<int> requested = new();
    JsonObject? frame;
    JsonArray? lyrics;
    Rectangle clip, modal, lyricsBox, underline, chipBox;
    (string Text,int Position,int Width,int Size)? chipSelection;
    int chipOffset,chipLimit;
    Bitmap? behind;
    Rectangle oldLine,wave;
    int reserve, barHeight=84, lyricPitch=48;
    long fade,appear,wavePhase,sheetStart;
    int sheetOffset, returnFocus;
    readonly System.Windows.Forms.Timer ripple=new(){Interval=42};
    readonly List<(float x,float y,float vx,float vy,float size,Color color,int life,int delay)> shards=new();

    void Dissolve(){
        fade=Environment.TickCount64;
        var random=Random.Shared;
        int w=Dp(view.Width);
        var accent=ColorTranslator.FromHtml(Str(frame!,"accent"));
        for(int x=4;x<w;x+=8)for(int y=4;y<barHeight;y+=8){
            bool up=random.NextDouble()<.7;
            double angle=up?random.Next(-120,-60)*Math.PI/180:random.NextDouble()*Math.Tau;
            int speed=up?random.Next(200,560):random.Next(100,320);
            var color=y==4 || x>w*.76 && random.NextDouble()<.3?accent:x<w*.3?Color.FromArgb(54,57,67):Color.Gray;
            shards.Add((x,y,(float)(Math.Cos(angle)*speed),(float)(Math.Sin(angle)*speed),
                random.Next(3,8),color,random.Next(600,1000),random.Next(60)));
        }
        motion.Start();
    }

    void Effects(Graphics g,Color accent){
        g.SmoothingMode=SmoothingMode.AntiAlias;
        if(!wave.IsEmpty){
            for(int r=0;r<3;r++){
                using var pen=new Pen(Color.FromArgb(46-10*r,accent),Px(2+r));
                var points=new List<Point>{new(Px(wave.X),Px(wave.Y+(int)(wave.Height*(.4+.12*r))))};
                for(int x=0;x<=wave.Width;x+=6){
                    double phase=x*(1.2+.4*r)*Math.Tau/wave.Width+wavePhase*.001*(.6+.25*r)+r;
                    int y=(int)(wave.Height*(.4+.12*r+.06*(r+1)*Math.Sin(phase)));
                    points.Add(new(Px(wave.X+x),Px(wave.Y+y)));
                }
                g.DrawLines(pen,points.ToArray());
            }
        }
        var elapsed=Environment.TickCount64-fade;
        foreach(var shard in shards){
            var t=elapsed-shard.delay;
            if(t<0||t>=shard.life)continue;
            double p=(double)t/shard.life;
            double shift=(1-Math.Exp(-.0024*t))/2.4;
            using var brush=new SolidBrush(Color.FromArgb((int)(255*Math.Pow(1-p,2.5)),shard.color));
            int size=Px((int)(shard.size*(1-.35*p)));
            g.FillRectangle(brush,Px((int)(shard.x+shard.vx*shift)),view.Height-Px(barHeight-(int)(shard.y+shard.vy*shift)),size,size);
        }
    }
    int savedTop, leftWidth, top, lyricOffset, distance, travel, destination=-1;
    long started, manual, settle;
    bool isPlayer, layingOut;
    bool Reduced => !SystemInformation.IsMenuAnimationEnabled || SystemInformation.HighContrast;
    int Px(int value) => (int)Math.Round(value*view.DeviceDpi/96.0);
    int Dp(int value) => (int)Math.Round(value*96.0/view.DeviceDpi);
    Rectangle ScaleRect(Rectangle r) => new(Px(r.X),Px(r.Y),Px(r.Width),Px(r.Height));
    static string Str(JsonNode n,string k) => n[k]?.ToString()??"";
    static bool Flag(JsonNode n,string k) => n[k]?.GetValue<bool>()==true;
    static int Num(JsonNode n,string k) => n[k]?.GetValue<int>()??0;
    void ActionEvent(string name,object? value=null) => Post(new{control=new{id=0,@event=name,value}});

    // Secondary windows and system resize borders use DWM. Unsupported attributes
    // retain the system appearance, as do high contrast themes.
    [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr handle, int attribute, ref int value, int size);

    static void CaptionTheme(Form window, bool dark)
    {
        if (SystemInformation.HighContrast || !window.IsHandleCreated) return;
        const int useImmersiveDarkMode = 20;
        // Opt in to compositor corners, preserving the native resize frame.
        if (window is ReverbWindow) {
            int corner=2, border=dark ? 0x494949 : 0xD4D4D4;
            DwmSetWindowAttribute(window.Handle,33,ref corner,sizeof(int));
            DwmSetWindowAttribute(window.Handle,34,ref border,sizeof(int));
        }
        int enabled = dark ? 1 : 0;
        DwmSetWindowAttribute(window.Handle, useImmersiveDarkMode, ref enabled, sizeof(int));
    }

    static void WindowMotion(Form window)
    {
        if (!SystemInformation.IsMenuAnimationEnabled || SystemInformation.HighContrast) return;
        var timer = new System.Windows.Forms.Timer { Interval = 16 };
        long start = 0;
        bool closing = false, finished = false;
        window.Opacity = .02;
        window.Shown += (_,_) => { start = Environment.TickCount64; timer.Start(); };
        window.Disposed += (_,_) => timer.Dispose();
        window.FormClosing += (_,e) => {
            if (finished || e.CloseReason != CloseReason.UserClosing || !window.Visible) return;
            e.Cancel = true;
            if (closing) return;
            closing = true;
            start = Environment.TickCount64;
            timer.Start();
        };
        timer.Tick += (_,_) => {
            double t=Math.Min(1,(Environment.TickCount64-start)/(closing?110.0:180.0));
            window.Opacity = closing ? 1-t*t : 1-Math.Pow(1-t,3);
            if (t<1) return;
            timer.Stop();
            if (closing) { finished=true; window.Close(); }
        };
    }

    void InitLayoutHost()
    {
        view.Controls.Add(scrollbar);
        scrollbar.Visible=false;
        scrollbar.ValueChanged+=(_,_)=>{if(!layingOut)ScrollPage(scrollbar.Value-top);};
        view.Paint+=Background;
        view.MouseClick+=(_,e)=>{if(!modal.IsEmpty && !ScaleRect(modal).Contains(e.Location))ActionEvent("escape");};
        view.Resize+=(_,_)=>ResizeScene();
        view.Disposed+=(_,_)=>{behind?.Dispose();ripple.Dispose();};
        ripple.Tick+=(_,_)=>{wavePhase+=42;view.Invalidate(ScaleRect(wave));};
        motion.Tick+=(_,_)=>{
            long now=Environment.TickCount64;
            if(settle>0 && now>=settle) {
                int step=PageStep(Num(frame!,"pager"),Num(frame!,"pagerCount"),distance);
                if(step!=0)ActionEvent("page",step);
                oldLine=underline;
                travel=DragOffset(distance,Num(frame!,"pager"),Num(frame!,"pagerCount"));
                started=Reduced?0:now;
                distance=0;settle=0;
            }
            if(destination>=0) {
                int diff=destination-lyricOffset;
                lyricOffset+=diff/3;
                if(Math.Abs(diff)<4){lyricOffset=destination;destination=-1;}
            }
            if(now-fade>1060)shards.Clear();
            if(reserve>0 && now-fade>=650)LayoutScene();
            else if(shards.Count>0)view.Invalidate();
            else DisplayScene();
            if(shards.Count==0 && now-appear>=320 && now-started>=220 && now-sheetStart>=180 && destination<0 && settle==0)motion.Stop();
        };
        Application.AddMessageFilter(new WheelFilter(this));
        ResizeScene();
    }
    sealed class WheelFilter(Reverb owner) : IMessageFilter
    {
        public bool PreFilterMessage(ref Message m) {
            if(m.Msg is not (0x20a or 0x20e) || owner.frame==null ||
               Control.FromChildHandle(m.HWnd)?.FindForm()!=owner) return false;
            int delta=(short)(m.WParam.ToInt64()>>16);
            bool horizontal=m.Msg==0x20e;
            if ((ModifierKeys&Keys.Shift)!=0) horizontal=true;
            owner.Wheel(horizontal, (int)Math.Round(delta*(m.Msg==0x20e?1:-1)*52/120.0));
            return true;
        }
    }
    void ResizeScene() {
        if(view.Width<100 || view.Height<100)return;
        Post(new{viewport=new{width=Dp(view.Width),height=Dp(view.Height),dark=SystemColors.Window.GetBrightness()<.5,reduced=Reduced}});
        LayoutScene();
    }
    // Wheel input is normalized to 52 logical pixels per detent. A single
    // detent rebounds, two advance. Never send a page beyond the end.
    static int PageStep(int page,int count,int delta) =>
        Math.Abs(delta)>=70 && page+Math.Sign(delta)>=0 && page+Math.Sign(delta)<count ? Math.Sign(delta) : 0;
    static int DragOffset(int delta,int page,int count) {
        bool edge=page+Math.Sign(delta)<0 || page+Math.Sign(delta)>=count;
        return -Math.Clamp(delta, -140,140)/(edge?6:2);
    }
    static int TabMarker(List<int> centers,int page,int delta) {
        int neighbor=Math.Clamp(page+Math.Sign(delta),0,centers.Count-1);
        return centers[page]+(int)Math.Round((centers[neighbor]-centers[page])*Math.Min(1,Math.Abs(delta)/140.0));
    }
    bool ScrollChips(Point pointer,int delta) {
        if(chipBox.IsEmpty || chipLimit==0 || !clip.Contains(pointer))return false;
        if(!chipBox.Contains(pointer.X,pointer.Y-clip.Y+top))return false;
        chipOffset=Math.Clamp(chipOffset+delta,0,chipLimit);
        return true;
    }
    void PlaylistStrip(JsonArray list,int x,int y,int width,int height) {
        chipBox=new(x,y,width,height);
        int end=0;
        foreach(var element in list){
            var cell=element!;
            int cw=Math.Min(Math.Min(width,208),Measure(cell)+28);
            cells.Add((cell,new(x+end,y,cw,height),false));
            if(Flag(cell,"selected")){
                var key=(Str(cell,"text"),end,width,cw);
                if(chipSelection!=key){
                    chipSelection=key;
                    chipOffset=Math.Clamp(chipOffset,Math.Max(0,end+cw-width),end);
                }
            }
            end+=cw+8;
        }
        chipLimit=Math.Max(0,end-8-width);
        chipOffset=Math.Min(chipOffset,chipLimit);
    }
    void Wheel(bool horizontal,int delta) {
        var point=view.PointToClient(Cursor.Position);
        if(ScrollChips(new(Dp(point.X),Dp(point.Y)),delta)){DisplayScene();return;}
        if(horizontal && Num(frame!,"pager")>=0) {
            distance=Math.Clamp(distance+delta,-140,140);started=0;settle=Environment.TickCount64+160;motion.Start();DisplayScene();
        } else if(lyrics!=null && ScaleRect(lyricsBox).Contains(view.PointToClient(Cursor.Position))) {
            manual=Environment.TickCount64+3500;
            destination=-1;
            lyricOffset=Math.Clamp(lyricOffset+delta,0,(lyrics.Count-1)*lyricPitch);
            DisplayScene();
        } else ScrollPage(delta);
    }
    void ScrollPage(int delta) {
        if(layingOut||frame==null)return;
        top=Math.Clamp(top+delta,0,Math.Max(0,scrollbar.Maximum-scrollbar.LargeChange+1));
        layingOut=true;scrollbar.Value=top;layingOut=false;
        ReportScroll();
        DisplayScene();
    }
    void ReportScroll() {
        int id=0;
        foreach(var (cell,rect,fixedCell) in cells) {
            if(fixedCell || rect.Bottom<=top+1 || rect.Top>=top+clip.Height || !Flag(cell,"readingRow"))continue;
            id=Num(cell,"id");
            break;
        }
        Post(new{control=new{id,@event="scroll",value=top}});
    }
    void Frame(string data) {
        var next=JsonNode.Parse(data)!.AsObject();
        Traditional=Flag(next,"traditional");
        bool returning=frame!=null && Str(frame,"modal")!="" && Str(next,"modal")=="";
        if(frame!=null && Str(frame,"modal")=="" && Str(next,"modal")!="")
            returnFocus=mainFields.FirstOrDefault(pair=>pair.Value.Widget.Focused).Key;
        if (frame == null || Str(frame,"toolbar") != Str(next,"toolbar"))
            CaptionTheme(this, ColorTranslator.FromHtml(Str(next,"toolbar")).GetBrightness() < .5);
        UpdateWidget(next);
        Text=Str(next,"title");
        if(UpdatePrompt(next))return;
        if(frame!=null)foreach(var row in next["body"]!.AsArray()) {
            if(Str(row!,"type")!="lyrics" || row!["cells"]!=null)continue;
            var old=frame["body"]!.AsArray().First(r=>Str(r!,"token")==Str(row,"token"))!;
            var lines=old["cells"]!.AsArray();
            old["cells"]=null;
            row["cells"]=lines;
            if(Num(old,"active")>=0)lines[Num(old,"active")]!["current"]=false;
            if(Num(row,"active")>=0)lines[Num(row,"active")]!["current"]=true;
        }
        if(frame==null||Str(frame,"modal")=="")savedTop=top;
        if(!Reduced && frame!=null && Str(frame,"modal")=="" && Str(next,"modal")==""){
            bool had=frame["footer"]!.AsArray().Count>0,has=next["footer"]!.AsArray().Count>0;
            if(had&&!has)Dissolve();
            if(!had&&has){shards.Clear();appear=Environment.TickCount64;motion.Start();}
        }
        if(frame==null || Str(next,"page")!=Str(frame,"page")) {
            if(frame!=null && Str(next,"modal")!="" && Str(frame,"modal")=="" && view.Width>0 && view.Height>0) {
                behind?.Dispose();
                behind=new Bitmap(view.Width,view.Height);
                view.DrawToBitmap(behind,view.ClientRectangle);
            }
            if(Str(next,"modal")=="" || !consent){behind?.Dispose();behind=null;}
            manual=settle=started=0;lyricOffset=distance=0;destination=-1;
            top=frame!=null && Str(frame,"modal")!="" && Str(next,"modal")=="" ? savedTop:0;
            if(frame!=null && Str(next,"modal")!=Str(frame,"modal")) {
                started=sheetStart=0;
                if(!Reduced && Str(next,"modal")!="") {sheetStart=Environment.TickCount64;motion.Start();}
            } else if(frame!=null && !Reduced && (Num(next,"pager")<0 || Math.Abs(Num(next,"pager")-Num(frame,"pager"))==1)) {
                oldLine=underline;
                travel=Num(next,"pager")<Num(frame,"pager")?-76:76;
                started=Environment.TickCount64;motion.Start();
            }
        } else if(!Reduced && next["search"]!.AsArray().Count>0 && Math.Min(Num(next,"pager"),Num(frame,"pager"))>=0
                  && Math.Abs(Num(next,"pager")-Num(frame,"pager"))==1){
            travel=Num(next,"pager")>Num(frame,"pager")?76:-76;
            started=Environment.TickCount64;motion.Start();
        }
        frame=next;
        if(frame.ContainsKey("restore"))top=Num(frame,"restore");
        LayoutScene();
        if(returning && ContainsFocus && mainFields.TryGetValue(returnFocus,out var target)) target.Widget.Focus();
        Post(new{mounted=mainFields.Select(p=>new object[]{p.Key,p.Value.Kind}).ToArray()});
        if((Text.StartsWith("TEST-PASS") || Text.StartsWith("TEST-FAIL")) && Environment.GetEnvironmentVariable("REVERB_TEST_PROFILE")!=null &&
           Environment.GetEnvironmentVariable("REVERB_TEST_VIEW")=="1") CaptureTest();
    }

    async void CaptureTest(){
        await Task.Delay(420);
        if(IsDisposed || File.Exists(Path.Combine(home,"capture.png")))return;
        Control panel=widget is {Visible:true} && Text.StartsWith("TEST-PASS widget")?widget:
            preferences is {Visible:true}?preferences:view;
        using var bitmap=new Bitmap(panel.Width,panel.Height);
        panel.DrawToBitmap(bitmap,new Rectangle(Point.Empty,panel.Size));
        bitmap.Save(Path.Combine(home,"capture.tmp"),System.Drawing.Imaging.ImageFormat.Png);
        File.Move(Path.Combine(home,"capture.tmp"),Path.Combine(home,"capture.png"),true);
    }

    int Measure(JsonNode c,int width=0) {
        using var f=Typeface(Str(c,"text"),Math.Max(8,Px(Num(c,"size"))),Flag(c,"selected")&&!Flag(c,"panelTab")&&Str(c,"role")!="chip"||Flag(c,"strong"));
        var flags=TextFormatFlags.NoPrefix | (width>0?TextFormatFlags.WordBreak:TextFormatFlags.SingleLine);
        if (width==0 && (Flag(c,"phonePrefix") && !SystemInformation.HighContrast || Str(c,"kind")=="music" || Str(c,"role")=="chip" || Flag(c,"panelTab"))) flags=MusicTabText;
        var result=TextRenderer.MeasureText(Str(c,"text"),f,new Size(width>0?Px(width):int.MaxValue,int.MaxValue),flags);
        return Dp(width>0?result.Height:result.Width);
    }
    void PickerWidths(JsonArray list,int[] widths,int available) {
        int slot=Math.Max(73,list.Max(cell=>Measure(cell!))+20);
        Array.Fill(widths,Math.Min(slot,available/list.Count));
    }
    int Natural(JsonNode c) => Flag(c,"categoryMenu")?Measure(c)+28:Flag(c,"previewToggle")?44:Flag(c,"episodeFile")?28:Flag(c,"episodeCheck")?42:Flag(c,"queueCover")?44:Flag(c,"roomyCover")?54:Str(c,"action") is "smsSubmit" or "smsResend"?Math.Max(50,Measure(c)+18):
        Str(c,"role") is "source" or "scan"?Measure(c)+24:Flag(c,"big")?54:Str(c,"kind") switch {
        "media"=>Str(c,"role")=="symbol"?36:Str(c,"role")=="art"?52:160, "range" or "search"=>152,
        _=>Math.Clamp(Measure(c)+(Str(c,"kind")=="choice"?40:20),32,230)
    };

    Rectangle searchBox;
    void LayoutScene() {
        if(frame==null || layingOut || view.Width<100 || view.Height<100)return;
        layingOut=true;
        try {
            if(!PlaceCells(false))PlaceCells(true);
        } finally {layingOut=false;}
        DisplayScene();

        bool PlaceCells(bool reserveMusicScroll) {
            int w=Dp(view.Width),h=Dp(view.Height);
            cells.Clear();lyrics=null;modal=chipBox=Rectangle.Empty;
            var side=frame["side"]!.AsArray();
            var foot=frame["footer"]!.AsArray();
            leftWidth=side.Count>0?209:0; // LibraryView.Directory.width plus Divider
            bool shortWindow=h<640;
            if(foot.Count>0)barHeight=(shortWindow?66:84)+(foot[0]!["marks"]!=null?4:0);
            reserve=shards.Count==0?0:(int)(barHeight*Math.Pow(Math.Clamp(1-(Environment.TickCount64-fade-650)/320.0,0,1),3));
            searchBox=Rectangle.Empty;
            int y0=52,bottom=h-(foot.Count>0?barHeight:reserve),pad=Flag(frame,"roomyList")?8:24;
            int width=Math.Max(1,Math.Min(Flag(frame,"music")?800:1080,w-leftWidth-64)),x=(w+leftWidth-width)/2;
            if(Flag(frame,"pinnedPlaylist")){x=0;width=w;pad=0;}
            if(Flag(frame,"musicDestination")){width=Math.Min(w-40,800);x=(w-width)/2;pad=12;}
            if(Flag(frame,"stats")){width=w-48;x=24;}
            if(Flag(frame,"manualQueue")){x=leftWidth+16;width=w-x-16;pad=0;}
            if(Flag(frame,"video")){width=w-leftWidth-32;x=leftWidth+16;}
            if(Flag(frame,"creatorDestination")){x=16;width=w-32;y0+=16;bottom-=16;pad=0;}
            isPlayer=Str(frame,"modal")=="playerWindow";
            void Fixed(JsonNode? c,int a,int b,int cw,int ch)=>cells.Add((c!,new(a,b,cw,ch),true));
            bool sharing=Flag(frame,"posterSheet"),assigning=Flag(frame,"trackLists");
            string login=Str(frame,"login");
            if(Str(frame,"modal")!="") {
                width=Math.Min(w-32,Flag(frame,"marksSheet")?420:Flag(frame,"volumeSheet")?340:login=="netease"?360:login!=""?420:Flag(frame,"fitSheet")?470:Flag(frame,"replaySheet")?460:Flag(frame,"categoryEditor")?380:Flag(frame,"stationEditor")?460:assigning?410:sharing?450:isPlayer?440:Flag(frame,"queue")?480:610);
                int height=Math.Min(h-24,Flag(frame,"marksSheet")?330:Flag(frame,"volumeSheet")?120:login!=""?Num(frame,"loginHeight"):Flag(frame,"fitSheet")?570:Flag(frame,"replaySheet")?500:Flag(frame,"categoryEditor")?480:Flag(frame,"stationEditor")?344:assigning?420:sharing?480:isPlayer?700:Flag(frame,"queue")?540:720);
                modal=new((w-width)/2,(h-height)/2,width,height);
                bool roomySheet=Flag(frame,"fitSheet")||Flag(frame,"replaySheet");
                int inset=login!=""?Num(frame,"loginInset"):roomySheet?20:12;
                int horizontal=login!=""||roomySheet?inset:Flag(frame,"manualQueue")?16:18;
                y0=modal.Y+inset;bottom=modal.Bottom-inset;x=modal.X+horizontal;width-=2*horizontal;pad=0;
            } else {
                var header=frame["header"]!.AsArray();
                var nav=header[1]!.AsArray();
                int n=nav.Count==1 && Str(nav[0]!,"kind")=="choice"
                    ? Math.Clamp(Natural(nav[0]!),100,220)
                    : Math.Clamp((w-440)/Math.Max(1,nav.Count),76,100);
                var tools=header[2]!.AsArray();
                int lead=unifiedTitle?90:14;
                int headingEnd=lead+10+header[0]!.AsArray().Sum(c=>Str(c!,"kind")=="media"?36:Measure(c!)+6);
                int reserved=Math.Max(110,tools.Count*30+6);
                if(nav.Count>0 && Str(nav[0]!,"kind")=="segment" && frame["scale"]!.GetValue<double>()>1){
                    int preferred=nav.Max(c=>Measure(c!)+18);
                    n=Math.Max(n,Math.Min(preferred,(w-headingEnd-reserved)/nav.Count));
                }
                int room=w-nav.Count*n;
                int a=Math.Max(room/2,Math.Min(headingEnd,room-reserved));
                // Match .searchable without colliding with translated headings
                // or the window buttons. Compact layouts keep a separate row.
                if(frame["radioSearch"] is JsonArray radio){
                    int cw=Math.Min(212,room-Math.Max(lead+48,headingEnd)-reserved-22);
                    int sx,sy;
                    if(cw>=136){
                        a=Math.Min(a,room-reserved-cw-22);
                        sx=w-cw-14;sy=12;
                    }else{
                        sx=x;sy=y0+8;cw=width;y0+=44;
                    }
                    searchBox=new(sx,sy,cw,28);
                    Fixed(radio[0],sx+2,sy+2,24,24);
                    Fixed(radio[1],sx+27,sy+2,cw-(radio.Count>2?54:34),24);
                    if(radio.Count>2)Fixed(radio[2],sx+cw-26,sy+2,24,24);
                }
                for(int i=0;i<nav.Count;i++)Fixed(nav[i],a+i*n,12,n,28);
                foreach(var c in header[0]!.AsArray()) {
                    // Compensate for the WinForms label's internal text inset only.
                    if (unifiedTitle && Str(c!,"kind")=="label") lead-=2;
                    int size=Str(c!,"kind")=="media"?36:Math.Max(24,a-lead-10);
                    Fixed(c,lead,7,size,36);lead+=size;
                }
                if(tools.Any(tool=>Flag(tool!,"pickCount") || Str(tool!,"action")=="historyRange")){
                    var sizes=tools.Select(tool=>Str(tool!,"role")=="symbol"?28:Natural(tool!)).ToArray();
                    double factor=Math.Min(1,(double)(room-a-6)/sizes.Sum());
                    int offset=a+nav.Count*n+2;
                    for(int i=0;i<tools.Count;i++){
                        int cw=(int)(sizes[i]*factor);
                        Fixed(tools[i],offset,11,cw,30);
                        offset+=cw;
                    }
                }else{
                    int stride=Math.Min(30,(room-a-6)/Math.Max(1,tools.Count));
                    for(int i=0;i<tools.Count;i++)Fixed(tools[i],a+nav.Count*n+2+i*stride,11,stride,30);
                }
                for(int i=0;i<side.Count;i++)Fixed(side[i],10,64+(int)Math.Round(i*35.5),188,35);
                var search=frame["search"]!.AsArray();
                if(search.Count>0){
                    searchBox=new(w/2-260,60,520,34);
                    Fixed(search[1],w/2-254,62,28,30);
                    Fixed(search[0],w/2-222,62,444,30);
                    if(search.Count>2)Fixed(search[2],w/2+226,62,28,30);
                    y0+=50;
                }
                if(foot.Count>0) {
                    int artSize=shortWindow?40:46, mid=h-(shortWindow?26:35);
                    Fixed(foot[0],0,bottom,w,foot[0]!["marks"]!=null?18:14);Fixed(foot[1],20,mid-artSize/2,artSize,artSize);
                    Fixed(foot[2],artSize+32,mid-23,w-artSize-264,46);
                    int[] offsets={201,156,111,66,28};
                    for(int i=3;i<foot.Count;i++)Fixed(foot[i],w-offsets[i-3]-19,mid-19,38,38);
                }
            }
            var gate=frame["consentGate"];
            using var measurePolicy=gate==null?null:new PolicyParagraph();
            if(gate!=null){
                // PrivacyConsentView keeps the policy actions outside the scroll view.
                x=28;width=w-56;pad=13;
                Fixed(gate["title"],x-2,y0+26,width-172,21);
                Fixed(gate["language"],w-188,y0+26,160,25);
                y0+=72;
                bottom-=52;
                int right=w-x;
                foreach(var button in new[]{gate["agree"]!,gate["decline"]!}){
                    int cw=Natural(button);
                    Fixed(button,right-cw,bottom-1,cw,24);
                    right-=cw+16;
                }
                var link=gate["policy"]!;
                int linkWidth=Measure(link)+4;
                if(right-x<linkWidth)bottom-=32;
                Fixed(link,x-4,bottom,linkWidth,24);
                if(gate["error"] is JsonNode error){
                    int rh=Measure(error,width)+8;
                    bottom-=rh;
                    Fixed(error,x,bottom,width,rh);
                }
            }
            if(assigning||Flag(frame,"categoryEditor"))bottom-=48;
            if(Flag(frame,"replaySheet"))bottom-=40;
            var rows=frame["body"]!.AsArray();
            if(frame["radioSearch"]!=null){
                int gutter=rows.Sum(row=>row!["height"]==null?36:Num(row,"height"))>bottom-y0?17:0;
                x=leftWidth+16;width=w-x-16-gutter;pad=0;
            }
            if(Flag(frame,"stationEditor"))bottom-=44;
            clip=new(x,y0,width,Math.Max(1,bottom-y0));
            int y=pad, loginStart=-1;
            bool stackShare=sharing && rows.Any(r=>Str(r!,"type")=="center" &&
                r!["cells"]!.AsArray().Sum(button=>Natural(button!)+9)-9>width);
            foreach(var row in rows) {
                var list=row!["cells"]!.AsArray();
                if(list.Count==0)continue;
                var type=Str(row,"type");
                if(type=="stationHeading"){
                    cells.Add((list[0]!,new(x,y+Num(row,"headingOffset")+1,width,26),false));
                    y+=Num(row,"height");
                    continue;
                }
                if(type=="station"){
                    int slot=Num(row,"height");
                    cells.Add((list[0]!,new(x,y,width-32,slot-1),false));
                    cells.Add((list[1]!,new(x+width-22,y,28,slot-1),false));
                    y+=slot;
                    continue;
                }
                if(type=="stationTitle"){
                    cells.Add((list[0]!,new(x,0,width,22),false));
                    y=40;
                    continue;
                }
                if(type=="stationField"){
                    int caption=Math.Min(width/2,Math.Max(100,Measure(list[0]!)+6));
                    cells.Add((list[0]!,new(x+10,y,caption,34),false));
                    cells.Add((list[1]!,new(x+12+caption,y+2,width-24-caption,30),false));
                    y+=37;
                    continue;
                }
                if(type=="stationButtons"){
                    int right=x+width+2;
                    foreach(var button in list.Reverse()){
                        int cw=Math.Min(width/2-4,Math.Max(50,Measure(button!)+20));
                        Fixed(button,right-cw,modal.Bottom-40,cw,24);
                        right-=cw+8;
                    }
                    continue;
                }
                if(gate!=null){
                    var paragraph=list[0]!;
                    bool check=Str(paragraph,"kind")=="check";
                    int paragraphHeight=26;
                    if(!check){
                        // GDI word breaking differs from Rich Edit on mixed scripts.
                        // Measure with the same width, font and wrapping as the reader.
                        var probe=measurePolicy!;
                        string text=Str(paragraph,"text");
                        int size=Num(paragraph,"size"), pitch=size+3;
                        using var font=Typeface(text,Px(size),false);
                        probe.Font=font;
                        probe.Size=new Size(Px(width),Px(clip.Height));
                        probe.SetContent(text,pitch);
                        paragraphHeight=probe.WrappedLines*pitch+2;
                        probe.ResetFont();
                    }
                    cells.Add((paragraph,new(x,y,width,paragraphHeight),false));
                    // The native control includes two pixels below its final baseline.
                    y+=paragraphHeight+(check?14:12);
                    continue;
                }
                if(type=="playerBand"){
                    string band=Str(row,"name");
                    int bandHeight=Num(row,"height");
                    if(band=="song"){
                        var title=list[0]!;
                        int line=Num(title,"size")+6;
                        bandHeight+=Math.Clamp(Measure(title,Num(title,"playerWidth"))-line,0,2*line);
                    }
                    foreach(var item in list){
                        int cw=Num(item!,"playerWidth"),ch=band=="art"?cw:bandHeight;
                        int start=modal.X+Num(item!,"playerX");
                        // Align GDI line boxes with the optical baseline of SF's
                        // headline, title and callout styles, keeping the stack stride.
                        if(band=="header")Fixed(item,start,y0+1,cw,ch);
                        else {
                            int baseline=band switch {
                                "song" or "actions" => -1,
                                "artist" => 1,
                                _ => 0
                            };
                            cells.Add((item!,new(start,y+(bandHeight-ch)/2+baseline,cw,ch),false));
                        }
                    }
                    if(band=="header"){
                        y0+=bandHeight;
                        clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    }else y+=bandHeight;
                    y+=Num(row,"after");
                    continue;
                }
                if(type=="channelBlank"){
                    var label=list[^2]!;
                    var button=list[^1]!;
                    int bh=Math.Max(24,Num(button,"size")+11), bw=Math.Min(width,Math.Max(50,Measure(button)+17));
                    int mid=y+(280-bh-14)/2;
                    if(list.Count==3)cells.Add((list[0]!,new(x,mid-35,width,46),false));
                    int cy=mid+(list.Count==3?25:0);
                    cells.Add((label,new(x,cy-6,width,24),false));
                    cells.Add((button,new(x+(width-bw)/2,y+280-bh,bw,bh),false));
                    y+=280;
                    continue;
                }
                if(type=="channelHeading"){
                    int headingHeight=Math.Max(19,Num(list[0]!,"size")+4);
                    cells.Add((list[0]!,new(x,y-1,width-34,headingHeight),false));
                    cells.Add((list[1]!,new(x+width-32,y,32,headingHeight),false));
                    y+=headingHeight+8;
                    continue;
                }
                if(type=="libraryBlank"){
                    var heights=list.Select(v=>Flag(v!,"blankSymbol")?Num(v!,"symbolHeight"):Str(v!,"kind")=="button"?30:Math.Max(16,Measure(v!,width)+2)).ToArray();
                    y=Math.Max(0,(clip.Height-heights.Sum()-12*(list.Count-1))/2);
                    // GDI includes horizontal overhang and line leading in
                    // Measure. Keep wrapped lines when the callout is present.
                    bool tray=Str(list[0]!,"blankIcon")=="tray";
                    bool hasHint=tray && list.Count==4;
                    if(tray && !hasHint)y=Math.Max(0,y-2);
                    for(int i=0;i<list.Count;i++){
                        var blank=list[i]!;
                        int cw=width,ch=heights[i];
                        int offset=Flag(blank,"blankSymbol")?(list.Count==2?3:6):0;
                        if(i==1 && Str(list[0]!,"blankIcon") is "heart" or "download")offset++;
                        if(hasHint && i==2)offset-=3;
                        if(Str(blank,"kind")=="button"){
                            cw=Math.Min(width,Measure(blank)+19);
                            ch=Math.Max(28,Num(blank,"size")+10);
                            offset-=hasHint?6:2;
                        }
                        cells.Add((blank,new(x+(width-cw+1)/2,y+offset,cw,ch),false));
                        y+=heights[i]+12;
                    }
                    continue;
                }
                if(Flag(list[0]!,"fitEntry")){
                    var fit=list[0]!;
                    int cw=Math.Min(width,Math.Max(138,Measure(fit)+46));
                    int ch=Math.Max(24,Num(fit,"size")+9);
                    Fixed(fit,x+(width-cw)/2,y0+5,cw,ch);
                    y0+=ch+10;
                    // Only the scrolling list loses the 16-point scroller gutter.
                    int episodes=rows.Count(r=>r!["cells"]!.AsArray().Any(i=>Flag(i!,"channelEpisode")));
                    if(episodes*86+2*pad>bottom-y0){
                        width=Math.Max(1,Math.Min(1080,w-leftWidth-64-16));
                        x=(w+leftWidth-16-width)/2;
                    }
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(type=="fitControls"){
                    int controlHeight=Str(list[0]!,"kind")=="range"?24:Math.Max(24,Num(list[0]!,"size")+10);
                    string group=Str(row,"group");
                    if(group is "stepper" or "summary"){
                        bool step=group=="stepper";
                        if(step)controlHeight=Math.Max(26,controlHeight);
                        int numberWidth=Measure(list[1]!);
                        int spare=width-numberWidth-8-(step?36:8);
                        int unitWidth=Math.Min(Measure(list[2]!),Math.Max(1,spare/2));
                        int captionWidth=Math.Max(1,Math.Min(Measure(list[0]!),spare-unitWidth));
                        // Labels already include GDI overhang space on both sides.
                        int numberX=x+captionWidth-3;
                        int unitX=step?numberX+numberWidth+2:x+width-unitWidth+4;
                        int labelY=step?y0-1:y0;
                        Fixed(list[0],x-4,labelY,captionWidth,controlHeight);
                        Fixed(list[1],numberX,labelY,numberWidth,controlHeight);
                        Fixed(list[2],unitX,y0-1,unitWidth,controlHeight);
                        if(step){
                            int stepX=unitX+unitWidth+3;
                            Fixed(list[3],stepX,y0,20,controlHeight/2);
                            Fixed(list[4],stepX,y0+controlHeight/2,20,controlHeight-controlHeight/2);
                        }
                    }else{
                        int right=x+width;
                        for(int i=list.Count-1;i>0;i--){
                            int cw=Natural(list[i]!);
                            Fixed(list[i],right-cw,y0,cw,controlHeight);
                            right-=cw+6;
                        }
                        Fixed(list[0],x,y0,Math.Max(1,right-x),controlHeight);
                    }
                    y0+=controlHeight+Num(row,"gap");
                    if(group=="summary")width-=17;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(Flag(frame,"categoryEditor") && Str(list[^1]!,"action")=="done"){
                    int right=x+width;
                    for(int i=list.Count-1;i>0;i--){
                        int bw=Math.Max(70,Natural(list[i]!));
                        Fixed(list[i],right-bw,bottom+8,bw,34);
                        right-=bw+12;
                    }
                    continue;
                }
                if(Flag(frame,"replaySheet")){
                    var control=list[0]!;
                    if(Str(control,"action")=="startNotes"){
                        int cw=Math.Min(width,Math.Max(76,Measure(control)+12));
                        Fixed(control,x+(width-cw)/2,bottom+16,cw,24);
                        continue;
                    }
                    if(list.Count==2 && Str(list[1]!,"action")=="close"){
                        int cw=Math.Min(width/2,Math.Max(50,Natural(list[1]!)));
                        Fixed(control,x,y0,width-cw-8,24);
                        Fixed(list[1],x+width-cw,y0,cw,24);
                        y0+=40;
                        clip=new(x,y0,width,Math.Max(1,bottom-y0));
                        continue;
                    }
                    if(Flag(frame,"notePicker") && Str(control,"kind") is "label" or "check"){
                        bool check=Str(control,"kind")=="check";
                        int cw=check?Math.Min(width,Natural(control)+12):width;
                        int ch=check?Math.Max(24,Num(control,"size")+10):Math.Max(16,Measure(control,width));
                        cells.Add((control,new(x+(width-cw)/2,y,cw,ch),false));
                        y+=ch+(check?4:10);
                        continue;
                    }
                }
                if((assigning && Str(list[0]!,"action")=="done") || (Flag(frame,"replaySheet") && Str(list[0]!,"action") is ("endNotes" or "restoreNotes"))){
                    Fixed(list[0],x,bottom+10,width,34);
                    continue;
                }
                if(assigning && list.Count==2 && (Str(list[1]!,"action") is "close" or "moreActions")){
                    Fixed(list[0],x,y0,width-36,34);
                    Fixed(list[1],x+width-32,y0,32,34);
                    y0+=36;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(stackShare && type=="center") {
                    int actionWidth=Math.Min(width,list.Max(button=>Natural(button!)));
                    foreach(var button in list) {
                        cells.Add((button!,new(x+(width-actionWidth)/2,y,actionWidth,30),false));
                        y+=36;
                    }
                    continue;
                }
                if(type=="vinyl"){
                    var heights=row["heights"]!.AsArray().Select(v=>v!.GetValue<int>()).ToArray();
                    var gaps=row["gaps"]!.AsArray().Select(v=>v!.GetValue<int>()).ToArray();
                    foreach(int i in new[]{1,2,4})if(Measure(list[i]!)>width)heights[i]=Math.Max(heights[i],Measure(list[i]!,width));
                    y+=Math.Max(16,(clip.Height-60-heights.Sum()-gaps.Sum())/2);
                    for(int i=0;i<list.Count;i++){
                        int cw=i==0?150:i==3?Math.Min(width,Math.Max(122,Natural(list[i]!)+24)):width;
                        cells.Add((list[i]!,new(x+(width-cw)/2,y-(i==0?0:1),cw,heights[i]),false));
                        y+=heights[i]+gaps[i];
                    }
                    continue;
                }
                if(type=="channel") {
                    int episodes=rows.Count(r=>r!["cells"]!.AsArray().Any(i=>Flag(i!,"channelEpisode")));
                    if(259+86*episodes+28>clip.Height){
                        width=Math.Max(1,Math.Min(1080,w-leftWidth-64-17));
                        x=(w+leftWidth-width-17)/2;
                    }
                    int artSide=Math.Min(180,width/3), startY=y;
                    int infoX=x+artSide+28, infoWidth=width-artSide-28;
                    cells.Add((list[0]!,new(x,y,artSide,artSide),false));
                    for(int index=1;index<=2;index++) {
                        var line=list[index]!;
                        if(index==2 && Str(line,"text")=="")continue;
                        int pitch=Num(line,"size")+(index==1?5:4);
                        int linesHeight=Math.Min(Measure(line)>infoWidth?Math.Max(pitch,Measure(line,infoWidth)):pitch,pitch*(index==1?3:2));
                        // Rich Edit starts at the top inset, while a native Label
                        // vertically centres the author in its line box.
                        cells.Add((line,new(infoX,y+(index==1?4:-1),infoWidth,linesHeight),false));
                        y+=linesHeight+12;
                    }
                    y+=4;
                    int buttonWidth=Math.Min(infoWidth-36,Math.Max(112,Natural(list[3]!)));
                    cells.Add((list[3]!,new(infoX,y,buttonWidth,28),false));
                    int offset=4;
                    if(list.Count>4 && Str(list[4]!,"action") is "pin" or "removeRoute") {
                        cells.Add((list[4]!,new(infoX+buttonWidth+8,y,28,28),false));
                        offset++;
                    }
                    y+=40;
                    for(int index=offset;index<list.Count;index++) {
                        int span=infoWidth;
                        if(Flag(list[index]!,"channelDescription")){
                            y+=6;
                            span=Math.Min(640,infoWidth);
                        }
                        else if(Flag(list[index]!,"listeningIcon")){
                            y+=2;
                            cells.Add((list[index]!,new(infoX,y-1,15,16),false));
                            continue;
                        }
                        else span-=23;
                        int size=Num(list[index]!,"size");
                        bool description=Flag(list[index]!,"channelDescription");
                        int linesHeight=description?Math.Clamp(Measure(list[index]!,span),size+3,(size+3)*5):size+2;
                        cells.Add((list[index]!,new(infoX+(description?0:23),y+(description?3:-1),span,linesHeight),false));
                        y+=linesHeight+12;
                    }
                    y=Math.Max(startY+artSide,y-12)+28+(list.Any(cell=>Flag(cell!,"channelDescription"))?1:0);
                    continue;
                }
                // The module selector and tabs stay above the list's scroll viewport.
                if(type is "tabs" or "videoTabs" or "sectionMenu") {
                    bool music=type=="tabs";
                    int height=music?44:34;
                    var sizes=list.Select(i=>Natural(i!)).ToArray();
                    if(music)for(int i=0;i<list.Count;i++)
                        if(Str(list[i]!,"kind")=="music")sizes[i]=Measure(list[i]!)+12;
                    if(type=="sectionMenu")sizes[0]=width;
                    if(type=="videoTabs"){PickerWidths(list,sizes,width);height=Math.Max(24,Num(list[0]!,"size")+9);}
                    int left=type=="videoTabs"?x+(width-sizes.Sum())/2:x;
                    if(music)left-=6;
                    else y0+=type=="videoTabs"?16:12;
                    for(int i=0;i<list.Count;i++) {
                        if(music&&(Str(list[i]!,"kind")=="choice"||Str(list[i]!,"role")=="source"))left=x+width-sizes[i];
                        if(Str(list[i]!,"kind")=="music")Fixed(list[i],left,y0+4,sizes[i],height-8);
                        else Fixed(list[i],left,y0,sizes[i],height);
                        left+=sizes[i];
                    }
                    y0+=height+12;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    y=pad=0;
                    continue;
                }
                if(type=="siteSearch") {
                    bool clear=list.Count>2 && Flag(list[2]!,"inSearch");
                    int firstAction=clear?3:2;
                    var trailing=list.Skip(firstAction).Select(i=>Flag(i!,"signedIn")?22:Str(i!,"role")=="symbol"?44:Natural(i!)).ToArray();
                    int fieldWidth=Math.Max(110,width-trailing.Sum()-trailing.Length*10);
                    int inset=Flag(frame,"video")?3:8;
                    searchBox=new(x,y0,fieldWidth,28+2*inset);
                    Fixed(list[0],x+inset,y0+inset,28,28);
                    Fixed(list[1],x+34+inset,y0+inset,fieldWidth-(clear?80:54),28);
                    if(clear)Fixed(list[2],x+fieldWidth-28-inset,y0+inset,28,28);
                    int accountX=x+fieldWidth;
                    for(int i=0;i<trailing.Length;i++){
                        Fixed(list[i+firstAction],accountX+10,y0,trailing[i],44);
                        accountX+=trailing[i]+10;
                    }
                    y0+=Flag(frame,"videoResults")?38:Flag(frame,"video")?46:Flag(frame,"musicResults")?52:64;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(type=="musicResults"){
                    int titleHeight=Math.Max(22,Num(list[0]!,"size")+10);
                    cells.Add((list[0]!,new(x,y,width,titleHeight),false));
                    y+=titleHeight+4;
                    continue;
                }
                if(type=="manualHeader"){
                    int right=x+width;
                    for(int i=list.Count-1;i>0;i--){
                        int cw=Math.Min(width/3,Natural(list[i]!));
                        right-=cw;
                        Fixed(list[i],right,y0,cw,32);
                        right-=8;
                    }
                    Fixed(list[0],x,y0,right-x,32);
                    y0+=44;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(type=="musicQueueHeader"){
                    // MusicQueueSheet has a 16 point inset and a fixed header above the viewport.
                    x=modal.Left+16;
                    width=modal.Width-32;
                    int right=x+width;
                    for(int i=list.Count-1;i>0;i--){
                        int cw=Math.Min(width/3,Natural(list[i]!));
                        right-=cw;
                        Fixed(list[i],right,y0+14,cw,24);
                        right-=8;
                    }
                    Fixed(list[0],x,y0+13,right-x,24);
                    y0+=56;
                    clip=new(x,y0,width,Math.Max(1,bottom-y0));
                    continue;
                }
                if(type=="musicActions"){
                    int actionHeight=Math.Max(24,Num(list[0]!,"size")+10),end=x+width;
                    for(int i=list.Count-1;i>=0;i--){
                        var action=list[i]!;
                        int cw=Math.Min(end-x,Str(action,"kind") switch {"button"=>Natural(action),"label"=>width,_=>Flag(action,"playlistMenu")?63:30});
                        end-=cw;
                        bool heading=Str(action,"kind")=="label";
                        if(heading)action["playlistHeading"]=true;
                        cells.Add((action,new(end,heading?y: y+(Str(action,"kind")=="button"?-2:-1),cw,actionHeight),false));
                    }
                    y+=actionHeight+12;
                    continue;
                }
                if(type is "genres" or "genreGrid"){
                    // The header is outside ModuleScrollView. Only its body
                    // gives up the scrollbar gutter, and only on overflow.
                    if(type=="genres" && reserveMusicScroll){
                        width=Math.Max(1,Math.Min(800,w-leftWidth-64-17));
                        x=(w+leftWidth-17-width+1)/2;
                    }
                    int columns=type=="genreGrid"?Math.Max(1,(width+12)/147):list.Count;
                    for(int i=0;i<list.Count;i++){
                        int col=i%columns;
                        int start=(col*(width+12)+columns/2)/columns;
                        int end=((col+1)*(width+12)+columns/2)/columns-12;
                        cells.Add((list[i]!,new(x+start,y+i/columns*92,end-start,80),false));
                    }
                    y+=(list.Count+columns-1)/columns*92;
                    continue;
                }
                if(type=="chips"){
                    if(Flag(frame,"musicMine")){
                        PlaylistStrip(list,x,y,width,32);
                        y+=44;
                        continue;
                    }
                    int chipX=0,chip=Flag(frame,"musicHome")?34:36;
                    foreach(var element in list){
                        int chipWidth=Math.Min(width,Measure(element!)+28);
                        if(chipX+chipWidth>width){chipX=0;y+=chip+8;}
                        cells.Add((element!,new(x+chipX,y,chipWidth,chip),false));
                        chipX+=chipWidth+8;
                    }
                    y+=chip+(Flag(frame,"music") && !Flag(frame,"musicMine") && !Flag(frame,"musicHome")?10:12);
                    continue;
                }
                if(type=="resumeDeck"){
                    foreach(var part in list){
                        var rect=part!["deckRect"]!.AsArray();
                        cells.Add((part,new(x+(int)rect[0]!,y+(int)rect[1]!, (int)rect[2]!, (int)rect[3]!),false));
                    }
                    y+=Num(row,"height")+28;
                    continue;
                }
                if(type is "stampGrid" or "stampWeek"){
                    bool week=type=="stampWeek";
                    int columns=week?7:Math.Max(1,(width+16)/136);
                    int spacing=week?2:16;
                    int cw=Math.Min(week?1000:160,(width+spacing)/columns-spacing);
                    int left=x+(width-columns*(cw+spacing)+spacing)/2;
                    int ht=week?(Flag(list[0]!,"weekday")?26:54):160;
                    for(int i=0;i<list.Count;i++)
                        cells.Add((list[i]!,new(left+i%columns*(cw+spacing),y+i/columns*(ht+spacing),cw,ht),false));
                    y+=((list.Count+columns-1)/columns)*(ht+(week?4:spacing));
                    continue;
                }
                if(type=="grid") {
                    int count=Math.Max(1,(width+24)/234),size=Math.Min(260,(width+24)/count-24);
                    for(int i=0;i<list.Count;i++)cells.Add((list[i]!,new(x+i%count*(size+24),y+i/count*(size+84),size,size+60),false));
                    y+=(list.Count+count-1)/count*(size+84);
                    continue;
                }
                if(type=="lyrics") {
                    lyrics=list;
                    bool musicLyrics=row["playerWidth"]!=null;
                    lyricPitch=musicLyrics?48:52;
                    int height=musicLyrics?Num(row,"height"):Math.Clamp(clip.Height-355,128,292);
                    int cw=musicLyrics?Num(row,"playerWidth"):width;
                    lyricsBox=new(musicLyrics?modal.X+Num(row,"playerX"):x+(width-cw)/2,y0+y,cw,height);
                    int active=Num(row,"active");
                    if(Num(frame,"center")!=0 && active>=0 && Environment.TickCount64>=manual) {
                        int dest=active*lyricPitch;
                        if(Reduced||Math.Abs(dest-lyricOffset)>height*2)lyricOffset=dest;
                        else {destination=dest;motion.Start();}
                    }
                    y+=height+Num(row,"after");
                    continue;
                }
                var c=list[0]!;
                y+=Num(c,"topInset")+(Flag(c,"cloudTip")?1:0);
                int rh=type=="line" || Str(c,"role")=="row"?64:34;
                if(Flag(c,"large"))rh=Math.Clamp(clip.Height-330,164,310);
                else if(Str(c,"kind")=="picture")rh=c["qr"]!=null?240:stackShare?240:304;
                else if(Str(c,"kind")=="label"&&list.Count==1)rh=Math.Max(24,Measure(c,width)+4);
                else if(Flag(c,"multi"))rh=110;
                else if(list.Any(i=>Flag(i!,"big")))rh=54;
                else if(c["marks"]!=null)rh=44;
                else if(type=="single"&&Str(c,"kind")=="range")rh=23;
                else if(Str(c,"role")=="art")rh=144;
                bool numbered=c["number"]!=null;
                bool queueRow=list.Any(i=>Flag(i!,"queueEpisode"));
                if(Flag(c,"manualHeading")){
                    if(y>0)y+=20;
                    rh=Math.Max(28,Num(c,"size")+12);
                }
                if(c["queueLines"]!=null){
                    if(Num(c,"queueLines")==2)y+=10;
                    rh=Math.Min(rh,Num(c,"queueLines")*(Num(c,"size")+5)+4);
                }
                if(Flag(c,"queueStop"))rh=Math.Max(32,Num(c,"size")+10);
                if(queueRow){
                    var episode=list[^1]!;
                    var lines=episode["lines"]!.AsArray();
                    var first=lines[0]!;
                    first["strong"]=true;
                    int titleHeight=Measure(first)>width-72?2*(Num(first,"size")+3):Num(first,"size")+4;
                    episode["titleHeight"]=titleHeight;
                    int subtitle=lines.Count>1?Num(lines[1]!,"size")+7:0;
                    rh=Math.Max(60,titleHeight+subtitle+15);
                }
                if(list.Any(i=>Flag(i!,"channelEpisode")))rh=Math.Max(86,Num(c,"size")*2+60);
                var note=list.FirstOrDefault(v=>Flag(v!,"note"));
                if(note!=null)rh=Num(note,"noteHeight");
                if(c["listenRatio"]!=null){
                    rh=58;
                    c["durationWidth"]=Measure(c["lines"]![1]!)+3;
                }
                if(Flag(c,"fitChoice")){
                    var fitLines=c["lines"]!.AsArray();
                    var headline=fitLines[0]!;
                    headline["strong"]=true;
                    int fitTitle=Num(headline,"size")+6;
                    string caption=Str(headline,"text");
                    if(Measure(headline)>width || caption.Contains('\n')){
                        // Match the multiline GDI+ renderer in MediaCell, in
                        // logical units. Leave single-line GDI metrics alone.
                        using var g=view.CreateGraphics();
                        using var font=Typeface(caption,Num(headline,"size"),true);
                        int wrapped=(int)Math.Ceiling(g.MeasureString(caption,font,width).Height);
                        fitTitle=Math.Max(2*fitTitle,wrapped);
                    }
                    c["titleHeight"]=fitTitle;
                    rh=fitTitle+Num(fitLines[1]!,"size")+Num(fitLines[2]!,"size")+26;
                }
                if(Flag(c,"replayEntry"))rh=44;
                if(Flag(c,"categoryItem"))rh=36;
                if(Flag(c,"searchAgain"))rh=40;
                if(Flag(c,"guideCard"))rh=62;
                if(Flag(c,"recentHeading"))rh=Num(c,"size")+2;
                if(numbered)rh=Math.Max(53,Num(c,"size")*2+27);
                if(Str(c,"role")=="disclosure")rh=44;
                bool isDestination=c["destination"]!=null;
                if(isDestination)rh=Str(c,"destination") switch {"playlist"=>76,"personal"=>60,_=>44};
                if(Str(c,"destination")=="personal"){
                    var title=c["lines"]![0]!;
                    int full=(Num(title,"size")+6)*(Measure(title)>width-68?2:1);
                    c["titleHeight"]=full;
                    rh=Math.Max(rh,full+Num(c["lines"]![1]!,"size")+9);
                }
                if(assigning && Str(c,"kind")=="check")rh=38;
                bool video=Flag(c,"video");
                if(login!="") {
                    if(loginStart<0 && Flag(row,"loginContent"))loginStart=cells.Count;
                    rh=Num(row,"loginHeight");
                    if(Str(c,"kind")=="label" && list.Count==1)rh=Math.Max(rh,Measure(c,width));
                    else if(c["qr"]==null)rh=Math.Max(rh,Num(c,"size")+9);
                }
                int gap=Flag(c,"episodeCheck") || numbered || video || login!="" && Str(c,"kind")=="segment"?0:queueRow||note!=null||Flag(list[^1]!,"episodeFile")?12:isPlayer?5:Flag(c,"roomyCover")?16:9,avail=Math.Max(1,width-gap*(list.Count-1));
                int[] widths=list.Select(i=>Natural(i!)).ToArray();
                if(Flag(c,"cloudTitle") && widths.Length==2)widths[1]=Math.Max(50,widths[1]-5);
                if(note!=null && list.Count>=3){widths[^2]=28;widths[^1]=16;}
                if(sharing && Str(c,"kind")=="check")widths[0]=Math.Min(width,Measure(c)+50);
                if(numbered)for(int i=1;i<list.Count;i++)
                    widths[i]=Flag(list[i]!,"trackAction") && Str(list[i]!,"action")!="moreActions"?38:40;
                if(video){
                    widths=[width];
                    var title=c["lines"]![0]!;
                    int author=Math.Min(width/3,Measure(c["lines"]![1]!));
                    c["authorWidth"]=author;
                    int lineCount=Measure(title)>width-author-10?2:1;
                    if(y==0)y=-8;
                    rh=16+(Num(title,"size")+4)*lineCount;
                }
                if(type=="single" && !(sharing && Str(c,"kind")=="check"))widths[0]=Str(c,"role")=="art"?rh:Str(c,"kind")=="picture"?(sharing?rh*3/4:300):width;
                else if(type!="center" && type!="single") {
                    int flex=Array.FindIndex(list.ToArray(),i=>Str(i!,"kind")=="search"||Str(i!,"role")=="row");
                    if(Str(c,"role")=="symbol"&&list.Count>1)flex=1;
                    flex=Math.Max(0,flex);
                    widths[flex]=Math.Max(30,widths[flex]+avail-widths.Sum());
                }
                if(type=="single" && Flag(c,"centered") && Str(c,"kind")=="button")
                    widths[0]=Math.Min(width,Str(c,"action") is "smsNext" or "qrRefresh"?Math.Max(64,Measure(c)+18):Math.Max(120,Natural(c)+20));
                if(login!="" && Str(c,"kind")=="segment")PickerWidths(list,widths,avail);
                if(Flag(c,"secret"))widths[0]=Math.Max(1,width-32);
                if(Flag(c,"cloudTitle"))rh=Math.Max(rh,Measure(c,widths[0])+2);
                if(Flag(row,"phone")){
                    c["phonePrefix"]=true;
                    int prefix=Math.Max(23,Measure(c));
                    widths=[prefix,Math.Max(1,avail-prefix-32)];
                }
                if(c["qr"]!=null)widths[0]=rh;
                var roomy=list.FirstOrDefault(v=>Flag(v!,"channelEpisode") && !Flag(v!,"note"));
                if(roomy!=null){
                    int space=widths[list.IndexOf(roomy)]-(roomy["art"]!=null?70:0)-(Flag(roomy,"current")?24:0);
                    var lines=roomy["lines"]!.AsArray();
                    var title=lines[0]!;
                    title["strong"]=true;
                    int titleHeight=(Num(title,"size")+6)*(Measure(title)>space?2:1);
                    roomy["titleHeight"]=titleHeight;
                    rh=Math.Max(rh,titleHeight+Num(lines[1]!,"size")+39);
                }
                if(note!=null){
                    var lines=note["lines"]!.AsArray();
                    var title=lines[0]!;
                    bool picker=note["order"]!=null;
                    int space=widths[list.IndexOf(note)]-(picker?34:0);
                    title["strong"]=!picker;
                    int full=(Num(title,"size")+3)*(Measure(title)>space?2:1);
                    note["titleHeight"]=full;
                    if(picker)rh=full+(lines.Count-1)*(Num(lines[1]!,"size")+8)+29;
                }
                int sum=widths.Sum();
                if(sum>avail)for(int i=0;i<widths.Length;i++)widths[i]=Math.Max(1,widths[i]*avail/sum);
                int pos=x+((type=="single"||type=="center"||Flag(row,"phone"))?(avail-widths.Sum())/2:0);
                if(login!="" && Str(c,"kind")=="segment")pos+=Math.Min(4,(avail-widths.Sum())/2);
                for(int i=0;i<list.Count;i++){
                    var cell=list[i]!;
                    int ch=Str(cell,"role")=="symbol"&&!Flag(cell,"big")?Math.Min(rh,numbered?44:34):rh;
                    if(Flag(c,"cloudTitle") && i>0)ch=Math.Min(ch,Math.Max(24,Num(cell,"size")+9));
                    bool rule=ListDivider(cell);
                    int cy=y+(rh-ch)/2-(Flag(cell,"recentHeading")?2:Flag(cell,"loginTitle")?5:0);
                    // WinForms labels include glyph padding. Match the GTK and SwiftUI baselines.
                    int leading=Flag(cell,"cloudTitle")?4:0;
                    if(leading>0)cy--;
                    if(Flag(row,"loginContent")){
                        if(login=="netease" && Str(cell,"kind")=="label")cy+=Flag(cell,"scanHint")?2:1;
                        if(Flag(frame,"codeEntry") || (Flag(frame,"biliQR") && !Flag(cell,"scanHint")))
                            cy+=Str(cell,"kind")=="button"?2:1;
                    }
                    cells.Add((cell,new(pos-leading,cy,widths[i]+leading,ch-(rule?1:0)),false));
                    if(Num(cell,"id")==Num(frame,"center"))top=y-(clip.Height-rh)/2;
                    pos+=widths[i]+gap;
                }
                y+=rh+(login!=""?Num(row,"loginGap"):Flag(c,"fitChoice")?10:c["listenRatio"]!=null?18:Flag(frame,"manualQueue") || Flag(c,"replayEntry") || numbered || video || isDestination || note!=null || roomy!=null?0:isPlayer?3:type=="line"?1:Flag(c,"recentHeading")?13:12);
            }
            if(loginStart>=0 && y<clip.Height) {
                int shift=(clip.Height-y)/2;
                if(Flag(frame,"phoneEntry"))shift+=Math.Min(14,shift);
                for(int i=loginStart;i<cells.Count;i++) {
                    var entry=cells[i];
                    entry.Rect.Offset(0,shift);
                    cells[i]=entry;
                }
            }
            if(Flag(frame,"musicHome")){
                y+=78; // 90 points including the final row gap.
                if(!reserveMusicScroll && y+pad>clip.Height)return false;
            }
            WindowButtons(frame);
            requested.IntersectWith(cells.Select(row=>Num(row.Cell,"id")));
            frame["center"]=0;
            int anchor=Num(frame,"readingTarget");
            frame.Remove("readingTarget");
            if(anchor!=0)top=cells.FirstOrDefault(r=>!r.Fixed && Num(r.Cell,"id")==anchor).Rect.Top;
            // The last result has no following row. Exclude its divider and gap
            // from scroll extent, or five results acquire a spurious scrollbar.
            if(Flag(frame,"fitSheet") && cells.Any(r=>Flag(r.Cell,"fitChoice")))y-=11;
            if(gate!=null)y-=6; // Replace the final paragraph gap with 8 points above the footer.
            if(Flag(frame,"pinnedPlaylist"))pad=90;
            top=Math.Clamp(top,0,Math.Max(0,y+pad-clip.Height));
            if(anchor!=0)ReportScroll();
            scrollbar.Maximum=Math.Max(clip.Height,y+pad)-1;
            scrollbar.LargeChange=clip.Height;scrollbar.SmallChange=46;
            scrollbar.Value=top;
            scrollbar.Bounds=ScaleRect(new(modal.IsEmpty?w-16:x+width+2,y0,15,clip.Height));
            scrollbar.Visible=y+pad>clip.Height;
            return true;
        }
    }
    void DisplayScene(){
        if(frame==null)return;
        var visible=new JsonArray();
        sheetOffset=(int)Math.Round(14*Math.Pow(Math.Max(0,1-(Environment.TickCount64-sheetStart)/180.0),3));
        double phase=Math.Pow(Math.Max(0,1-(Environment.TickCount64-started)/(frame["search"]!.AsArray().Count>0?220.0:160.0)),3);
        int page=Num(frame,"pager");
        int shift=Reduced?0:(int)Math.Round(phase*travel)+DragOffset(distance,page,Num(frame,"pagerCount"));
        var centers=new List<int>(3);
        double t=Math.Min(1,(Environment.TickCount64-appear)/320.0);
        int lift=t<1?(int)(barHeight*Math.Exp(-6*t)*Math.Cos(t*5)):0;
        wave=Rectangle.Empty;
        underline=Rectangle.Empty;
        void Place(JsonNode cell,Rectangle r,int lo,int hi){
            int offset=Math.Max(0,lo-r.Y),shown=Math.Min(hi,r.Bottom)-r.Y-offset;
            if(shown<4 || r.Width<1)return;
            var d=cell.DeepClone().AsObject();
            d["x"]=r.X;d["y"]=r.Y+offset+sheetOffset;d["w"]=r.Width;d["h"]=shown;d["offset"]=offset;d["full"]=r.Height;
            if(!chipBox.IsEmpty && Str(d,"role")=="chip"){
                int left=chipBox.Left+shift;
                r.X-=chipOffset;
                int start=Math.Max(r.X,left),shownWidth=Math.Min(r.Right,left+chipBox.Width)-start;
                if(shownWidth<1)return;
                d["x"]=start;d["w"]=shownWidth;d["clipLeft"]=start-r.X;d["fullWidth"]=r.Width;
            }
            if(Str(d,"kind")=="music"){
                centers.Add(r.X+r.Width/2);
                if(Flag(d,"selected"))underline=new(r.X+r.Width/2-14,r.Bottom+1,28,3);
            }
            if(Flag(d,"large")){
                int waveWidth=d["waveWidth"]!=null?Num(d,"waveWidth"):r.Width*9/7;
                int waveHeight=d["waveHeight"]!=null?Num(d,"waveHeight"):r.Height;
                wave=new(r.X-(waveWidth-r.Width)/2,r.Y-(waveHeight-r.Height)/2,waveWidth,waveHeight);
            }
            if(Str(d,"kind") is "media" or "side")MediaRects(d,r.Width,r.Height);
            if((Flag(d,"needsArt") || Flag(d,"onAppear")) && requested.Add(Num(d,"id")))
                Post(new{control=new{id=Num(d,"id"),@event=Flag(d,"onAppear")?"appeared":"art"}});
            visible.Add(d);
        }
        foreach(var (c,rect,fixedCell) in cells) {
            var r=rect;
            if(!fixedCell)r.Offset(frame["search"]!.AsArray().Count>0 && Num(frame,"pager")>=0 && c["cardSection"]==null?0:shift,clip.Y-top);
            if(fixedCell && Flag(c,"bar"))r.Offset(0,lift);
            if(fixedCell && Str(c,"action")=="titlePlayback" && Flag(frame,"queue") &&
               cells.Any(row=>row.Cell["number"]!=null && Flag(row.Cell,"current") &&
                   row.Rect.Bottom>top && row.Rect.Top<top+clip.Height))continue;
            Place(c,r,fixedCell?0:clip.Top,fixedCell?Dp(view.Height):clip.Bottom);
        }
        if(lyrics!=null){
            var r=lyricsBox;r.Offset(shift,-top);
            int first=Math.Max(0,(lyricOffset-r.Height/2)/lyricPitch);
            for(int i=first;i<Math.Min(lyrics.Count,first+r.Height/lyricPitch+3);i++)
                Place(lyrics[i]!,new(r.X,r.Y+(r.Height-lyricPitch)/2+i*lyricPitch-lyricOffset,r.Width,lyricPitch),Math.Max(clip.Top,r.Y),Math.Min(clip.Bottom,r.Bottom));
        }
        ripple.Enabled=!wave.IsEmpty && Flag(frame,"playing") && !Reduced;
        if(!underline.IsEmpty && page>=0 && page<centers.Count && !Reduced){
            underline.X=TabMarker(centers,page,distance)-14;
            if(!oldLine.IsEmpty)underline.X+=(int)Math.Round((oldLine.X-underline.X)*phase);
        }
        var spec=new JsonObject{{"fields",visible}};
        foreach(string k in new[]{"ink","toolbar","panel","paper","muted","accent","fill","sidebar","selection","searchFill"})spec[k]=Str(frame,k);
        if(frame["link"]!=null)spec["link"]=Str(frame,"link");
        if(!modal.IsEmpty)spec["paper"]=Str(frame,"panel");
        ApplyControls(spec.ToJsonString());
        view.Invalidate();
    }
    static void MediaRects(JsonObject d,int w,int h) {
        if(d["cardSection"]!=null)return;
        bool tile=Str(d,"role")=="tile";
        int lead=0;
        if(d["strokes"]!=null){
            int size=Flag(d,"episodeFile")?20:Flag(d,"listeningIcon")?15:Flag(d,"blankSymbol")?46:Flag(d,"big")?32:Flag(d,"trackAction")?15:19;
            int x=Str(d,"role")=="row"||d["count"]!=null?4:(w-size)/2;
            if(Str(d,"role")=="genre"){x=w-39;size=22;}
            if(Str(d,"role")=="disclosure"){x=w-16;size=16;}
            if(Str(d,"role")=="sidebar"){x=6;size=19;}
            if(Str(d,"role") is "source" or "scan"){x=1;size=16;}
            if(d["number"]!=null){x=0;size=16;}
            if(Str(d,"destination")=="personal"){size=Math.Min(30,Num(d,"size")+1);x=(30-size)/2;}
            if(d["fitStep"]!=null){size=12;x=(w-size)/2;}
            if(Flag(d,"guideCard")){x=14;size=22;}
            if(Flag(d,"replayEntry")){x=0;size=16;}
            if(Flag(d,"noteJump")){size=15;x=(w-size)/2;}
            if(Flag(d,"fitEntry")){x=11;size=16;}
            if(Flag(d,"stationAction")){x=6;size=16;}
            if(Flag(d,"playlistMenu")){x=12;size=Flag(d,"selected")?15:13;}
            int offsetY=Flag(d,"playlistMenu")&&!Flag(d,"selected")?1:0;
            if(Str(d,"fitStep")=="up")offsetY--;
            if(Flag(d,"loginClose")){size=16;x=w-size;offsetY=-2;}
            d["symbol"]=new JsonArray(x,(h-size)/2+offsetY,size,size);
            lead=Str(d,"destination")=="personal"?42:d["destination"]!=null?size+12:30;
        }
        if(Flag(d,"fitEntry")){
            d["lines"]![0]!["rect"]=new JsonArray(33,0,w-38,h);
            return;
        }
        if(Flag(d,"replayEntry"))lead=24;
        if(Flag(d,"guideCard"))lead=48;
        if(d["art"]!=null){
            int side=tile?w:Str(d,"role")=="art"?Math.Min(w,h):Math.Min(Str(d,"destination")=="playlist"?60:Flag(d,"channelEpisode")?54:Flag(d,"queueEpisode")?44:Flag(d,"stationEpisode")?40:46,h);
            d["image"]=new JsonArray(lead,tile?0:(h-side)/2,side,side);
            d["radius"]=Math.Min(Num(d,"radius"),side/2);
            lead+=side+(Flag(d,"channelEpisode")?16:12);
        }
        if(Flag(d,"stationEpisode")){
            var lines=d["lines"]!.AsArray();
            // Reserve the divider outside the opaque WinForms child.
            int center=(h+1)/2;
            if(d["image"]!=null)d["image"]![1]=center-20;
            lines[0]!["rect"]=new JsonArray(lead,center-18,Math.Max(1,w-lead),20);
            lines[1]!["rect"]=new JsonArray(lead,center,Math.Max(1,w-lead),20);
            return;
        }
        if(Flag(d,"channelEpisode") && !Flag(d,"note")){
            var lines=d["lines"]!.AsArray();
            int full=Num(d,"titleHeight"),small=Num(lines[1]!,"size")+5;
            // Round up so GDI single-line captions sit on the same baseline as the cover.
            int start=(h-full-small-3+1)/2,indent=Flag(d,"current")?24:0;
            if(indent>0){
                if(d["art"]!=null){d["image"]![0]=0;lead-=30;}
                d["symbol"]=new JsonArray(lead,start,18,18);
            }
            lines[0]!["rect"]=new JsonArray(lead+indent,start,Math.Max(1,w-lead-indent),full);
            lines[1]!["rect"]=new JsonArray(lead,start+full+3,Math.Max(1,w-lead),small);
            return;
        }
        if(d["listenRatio"]!=null){
            if(d["art"]!=null)d["image"]=new JsonArray(0,0,40,40);
            lead=d["art"]!=null?52:0;
            int duration=Num(d,"durationWidth");
            d["lines"]![0]!["rect"]=new JsonArray(lead,8,Math.Max(1,w-lead-duration-8),24);
            d["lines"]![1]!["rect"]=new JsonArray(w-duration,9,duration,22);
            return;
        }
        int index=0;
        foreach(var line in d["lines"]!.AsArray()){
            if(Flag(d,"fitChoice")){
                int title=Num(d,"titleHeight");
                int start=index==0?1:title+2+(index==2?Num(d["lines"]![1]!,"size")+7:0);
                line!["rect"]=new JsonArray(0,start,w,index==0?title:Num(line!,"size")+5);
            }else if(Flag(d,"note")){
                int left=d["order"]!=null?34:0;
                int title=Num(d,"titleHeight");
                int sub=Num(d["lines"]![1]!,"size")+8;
                int start=(h-title-sub*(d["lines"]!.AsArray().Count-1))/2;
                line!["rect"]=new JsonArray(left,index==0?start:start+title+(left>0?2:0)+(index-1)*sub,Math.Max(1,w-left),index==0?title:sub);
            }else if(Flag(d,"replayEntry")||Flag(d,"categoryItem")||Flag(d,"searchAgain"))
                line!["rect"]=new JsonArray(lead,(h-20)/2,Math.Max(1,w-lead),20);
            else if(Str(d,"destination")=="playlist"){
                int count=d["lines"]!.AsArray().Count>1?64:0;
                line!["rect"]=index==0?new JsonArray(lead,(h-44)/2,Math.Max(1,w-lead-26-count),44):
                    new JsonArray(w-26-count,(h-20)/2,count,20);
            } else if(Flag(d,"queueEpisode")){
                var lines=d["lines"]!.AsArray();
                int title=Num(d,"titleHeight"), sub=lines.Count>1?Num(lines[1]!,"size")+7:0;
                int start=(h-title-sub)/2;
                line!["rect"]=new JsonArray(lead,index==0?start:start+title+3,Math.Max(1,w-lead-(index==0?16:0)),index==0?title:sub-3);
            } else if(Str(d,"destination")=="personal"){
                int title=Num(d,"titleHeight"),small=Num(d["lines"]![1]!,"size")+9;
                int start=(h-title-small)/2+2;
                // GDI+ wraps into two shorter lines. Keep the subtitle close
                // without moving the row's icon or the next hit target.
                bool wraps=title>Num(d["lines"]![0]!,"size")+6;
                int inset=wraps?1:0;
                line!["rect"]=new JsonArray(lead,index==0?start+inset:start+title-inset,Math.Max(1,w-lead-26),index==0?title:small);
            } else if(d["destination"]!=null){
                int step=Math.Max(19,Num(d,"size")+5);
                int start=(h-step*d["lines"]!.AsArray().Count)/2;
                line!["rect"]=new JsonArray(lead,start+index*step,Math.Max(1,w-lead-26),step);
            } else if(Flag(d,"video")){
                int byline=Num(d,"authorWidth");
                line!["rect"]=index==0?new JsonArray(0,8,w-byline-10,h-16):new JsonArray(w-byline-1,(h-20)/2+1,byline,20);
            } else if(d["number"]!=null) {
                int step=Math.Max(17,Num(d,"size")+4);
                line!["rect"]=new JsonArray(38,h/2-step+(step+2)*index,Math.Max(1,w-98),step);
            } else if(Flag(d,"bar") && Str(d,"role")=="row"){
                int step=Math.Max(16,Num(d,"size")+3);
                line!["rect"]=new JsonArray(0,h/2-step+index*step+(index==0?0:1),w,step);
            } else line!["rect"]=tile?new JsonArray(0,w+5+24*index,w,23):new JsonArray(lead,(h-44)/2+22*index,Math.Max(1,w-lead-4),22);
            index++;
        }
    }

    static bool ListDivider(JsonNode cell) => cell["order"]!=null || Flag(cell,"manualHeading") || Flag(cell,"queueStop") ||
        Num(cell,"queueLines")==2;

    void Background(object? sender,PaintEventArgs e){
        if(frame==null)return;
        var g=e.Graphics;
        Color C(string k)=>ColorTranslator.FromHtml(Str(frame,k));
        g.Clear(C("paper"));
        using var toolbar=new SolidBrush(C("toolbar"));
        if(!modal.IsEmpty){
            if(behind!=null)g.DrawImage(behind,view.ClientRectangle);
            double reveal=1-sheetOffset/14.0;
            using var shade=new SolidBrush(Color.FromArgb((int)(61*reveal),Color.Black));
            g.FillRectangle(shade,view.ClientRectangle);
            g.SmoothingMode=SmoothingMode.AntiAlias;
            var bounds=ScaleRect(modal);
            bounds.Offset(0,Px(sheetOffset));
            for(int r=18;r>0;r-=2){
                using var shadow=new SolidBrush(Color.FromArgb((int)Math.Round(7*reveal*(1-r/21.0)),Color.Black));
                using var shape=MediaCell.Round(bounds.X-Px(r),bounds.Y+Px(6-r),bounds.Width+2*Px(r),bounds.Height+2*Px(r),Px(18+r));
                g.FillPath(shadow,shape);
            }
            using var panel=new SolidBrush(C("panel"));
            using var card=MediaCell.Round(bounds.X,bounds.Y,bounds.Width,bounds.Height,Px(18));
            if(isPlayer)g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.Half;
            g.FillPath(panel,card);
            if(Str(frame,"login")=="sms" && !SystemInformation.HighContrast){
                // Frame the native EDIT on the sheet, leaving room for its
                // entire client area and the placeholder when it has focus.
                foreach(var (cell,rect,_) in cells){
                    if(!Flag(cell,"sms"))continue;
                    var box=ScaleRect(new Rectangle(rect.X,clip.Y+rect.Y-top+sheetOffset,rect.Width,rect.Height));
                    using var shape=MediaCell.Round(box.X,box.Y,box.Width-1,box.Height-1,Px(6));
                    using var edge=new Pen(Color.FromArgb(32,C("ink")),Math.Max(1,Px(1)));
                    g.DrawPath(edge,shape);
                }
            }
            if(Flag(frame,"stationEditor")){
                using var group=MediaCell.Round(bounds.X+Px(20),bounds.Y+Px(52-top),bounds.Width-Px(40),Px(149),Px(12));
                g.FillPath(toolbar,group);
                using var line=new SolidBrush(Color.FromArgb(15,C("ink")));
                for(int i=1;i<4;i++)g.FillRectangle(line,bounds.X+Px(30),bounds.Y+Px(51+37*i-top),bounds.Width-Px(60),Px(1));
            }
        } else {
            g.FillRectangle(toolbar,0,0,view.Width,Px(52));
            if(frame["radioSearch"]!=null){
                using var line=new SolidBrush(Color.FromArgb(30,C("ink")));
                foreach(var entry in cells){
                    int lineY=clip.Y+entry.Rect.Bottom-top;
                    if(lineY<clip.Y || lineY>=clip.Bottom)continue;
                    if(Flag(entry.Cell,"sectionHeading"))g.FillRectangle(line,Px(clip.X),Px(lineY),Px(clip.Width),Px(1));
                    if(Flag(entry.Cell,"stationEpisode"))g.FillRectangle(line,Px(clip.X+52),Px(lineY),Px(clip.Width-52),Px(1));
                }
            }
            if(frame["consentGate"]!=null){
                g.SmoothingMode=SmoothingMode.AntiAlias;
                var dashOffsetMode=g.PixelOffsetMode;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                using var dash=MediaCell.Round(Px(28),Px(113),Px(40),Px(3),Px(3)/2f);
                using var color=new SolidBrush(C("accent"));
                g.FillPath(color,dash);
                g.PixelOffsetMode=dashOffsetMode;
            }
            bool footer=frame["footer"]!.AsArray().Count>0;
            using var side=new SolidBrush(C("sidebar"));
            if (leftWidth>0) {
                int height=view.Height-Px(52)-(footer?Px(barHeight):0);
                g.FillRectangle(side,0,Px(52),Px(leftWidth-1),height);
                using var edge=new SolidBrush(Color.FromArgb(26,C("ink")));
                g.FillRectangle(edge,Px(leftWidth-1),Px(52),Px(leftWidth)-Px(leftWidth-1),height);
            }
            if(footer){
                using var divider=new SolidBrush(Color.FromArgb(26,C("ink")));
                g.FillRectangle(divider,0,view.Height-Px(barHeight+1),view.Width,Px(1));
            }
            if(!searchBox.IsEmpty){
                g.SmoothingMode=SmoothingMode.AntiAlias;
                var previous=g.PixelOffsetMode;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                var field=ScaleRect(searchBox);
                bool discovery=frame["search"]!.AsArray().Count>0 || frame["radioSearch"]!=null;
                using var shape=MediaCell.Round(field.X,field.Y,field.Width,field.Height,Px(Flag(frame,"video")||discovery?8:14));
                if(Flag(frame,"video")||discovery){
                    if(discovery){
                        using var surface=new SolidBrush(C("panel"));
                        g.FillPath(surface,shape);
                    }
                    using var outline=new Pen(Color.FromArgb(89,C("muted")),Px(1));
                    g.DrawPath(outline,shape);
                } else {
                    using var brush=new SolidBrush(C("searchFill"));
                    g.FillPath(brush,shape);
                }
                g.PixelOffsetMode=previous;
            }
        }
        int coverIndex=cells.FindIndex(c=>!c.Fixed);
        if(coverIndex>=0 && Flag(cells[coverIndex].Cell,"channelCover")){
            var (_,cover,_)=cells[coverIndex];
            var restore=g.Save();
            g.SetClip(ScaleRect(new Rectangle(0,clip.Top,Dp(view.Width),clip.Height)),CombineMode.Intersect);
            g.SmoothingMode=SmoothingMode.AntiAlias;
            cover.Offset(0,clip.Top-top);
            g.ScaleTransform(view.DeviceDpi/96f,view.DeviceDpi/96f);
            MediaCell.ChannelShadow(g,cover);
            g.Restore(restore);
        }
        if(Flag(frame,"manualQueue") || Flag(frame,"notePicker")){
            using var line=new SolidBrush(Color.FromArgb(30,C("ink")));
            // A one-pixel rule sits between opaque child controls.
            // The rounded sheet background uses antialiasing, so snap only
            // these rules to the device grid before restoring the transform.
            var previous=g.PixelOffsetMode;
            g.PixelOffsetMode=PixelOffsetMode.Half;
            foreach(var entry in cells){
                if(entry.Fixed || !ListDivider(entry.Cell))continue;
                int lineY=clip.Y+entry.Rect.Bottom-top;
                if(lineY>=clip.Y && lineY<clip.Bottom)
                    g.FillRectangle(line,Px(clip.X),Px(lineY+sheetOffset),Px(clip.Width),Px(1));
            }
            g.PixelOffsetMode=previous;
        }
        using var tint=new SolidBrush(C("accent"));
        Effects(g,C("accent"));
        if(!underline.IsEmpty){
            var mark=ScaleRect(underline);
            using var stroke=MediaCell.Round(mark.X,mark.Y,mark.Width,mark.Height,mark.Height/2f);
            g.SmoothingMode=SmoothingMode.AntiAlias;
            var previous=g.PixelOffsetMode;
            g.PixelOffsetMode=PixelOffsetMode.Half;
            g.FillPath(tint,stroke);
            g.PixelOffsetMode=previous;
        }
    }

    Bitmap PaintPicture(JsonElement item,int size=0,int inset=0){
        if(item.ValueKind==JsonValueKind.Array){
            int border=inset>0?1:4, modules=item.GetArrayLength()+2*border;
            if(size<=0)size=modules*6;
            // Round adjacent module edges on the same pixel grid without interpolation.
            int Edge(int i)=>inset+(i*(size-2*inset)+modules/2)/modules;
            var code=new Bitmap(size,size);
            using var pen=Graphics.FromImage(code);
            pen.Clear(Color.White);
            int y=border;
            foreach(var row in item.EnumerateArray()){
                int x=border;
                foreach(char bit in row.GetString()!){
                    if(bit=='1')pen.FillRectangle(Brushes.Black,Edge(x),Edge(y),Edge(x+1)-Edge(x),Edge(y+1)-Edge(y));
                    x++;
                }
                y++;
            }
            return code;
        }
        return SharePoster(item);
    }
    string Poster(string data){
        using var doc=JsonDocument.Parse(data);
        using var image=PaintPicture(doc.RootElement);
        using var ms=new MemoryStream();
        image.Save(ms,System.Drawing.Imaging.ImageFormat.Png);
        return Convert.ToBase64String(ms.ToArray());
    }
}
