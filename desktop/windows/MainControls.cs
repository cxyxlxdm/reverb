using System.Text.Json;
using System.Runtime.InteropServices;

sealed partial class Reverb
{
    // Plain, selectable text. Rich Edit lets us set the same line pitch as
    // PrivacyConsentView without splitting words into separate controls.
    sealed class PolicyParagraph : RichTextBox
    {
        // PARAFORMAT2 has a fixed 32-element tab array. Only line spacing
        // is set, leaving the native margins and paragraph direction intact.
        [StructLayout(LayoutKind.Explicit,Size=188)]
        struct ParagraphFormat {
            [FieldOffset(0)] public int Size;
            [FieldOffset(4)] public int Mask;
            [FieldOffset(164)] public int Spacing;
            [FieldOffset(170)] public byte Rule;
        }
        [DllImport("user32.dll", EntryPoint="SendMessageW")]
        static extern nint SetParagraph(nint hwnd,int message,nint unused,ref ParagraphFormat format);

        public PolicyParagraph()
        {
            DetectUrls=false;
            ReadOnly=true;
            BorderStyle=BorderStyle.None;
            ScrollBars=RichTextBoxScrollBars.None;
            TabStop=false;
        }

        int pitch;
        public void SetContent(string text,int lineHeight)
        {
            if(pitch==lineHeight && Text==text)return;
            Text=text;
            pitch=lineHeight;
            const int EM_SETPARAFORMAT=0x447, PFM_LINESPACING=0x100;
            var format=new ParagraphFormat { Size=Marshal.SizeOf<ParagraphFormat>(),
                Mask=PFM_LINESPACING, Rule=4, Spacing=lineHeight*15 }; // logical pixels to twips
            SelectAll();
            SetParagraph(Handle,EM_SETPARAFORMAT,0,ref format);
            Select(0,0);
        }

        public int WrappedLines => GetLineFromCharIndex(Math.Max(0,TextLength-1))+1;
    }

    // A borderless Windows EDIT may omit its cue on a tinted background.
    // Keep the original editor for IME, selection, accessibility and shortcuts.
    sealed class SiteSearchBox(bool hintOnFocus = false) : TextBox
    {
        string hint = "";
        Color hintColor;

        internal void SetHint(string text, Color color)
        {
            if (hint==text && hintColor==color) return;
            hint=text;
            hintColor=color;
            Invalidate();
        }
        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
        protected override void WndProc(ref Message message)
        {
            const int PaintClient=0x000F, PrintWindow=0x0317, PrintClient=0x0318;
            base.WndProc(ref message);
            if(message.Msg is not (PaintClient or PrintWindow or PrintClient) ||
               (Focused && !hintOnFocus) || TextLength!=0 || string.IsNullOrEmpty(hint))return;
            if(message.Msg!=PaintClient && message.WParam==IntPtr.Zero)return;
            using var g=message.Msg==PaintClient?CreateGraphics():Graphics.FromHdc(message.WParam);
            TextRenderer.DrawText(g,hint,Font,ClientRectangle,hintColor,BackColor,
                TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine|
                TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
        }
    }

    // SwiftUI leaves 12 points between the text bounds. Both measurement
    // and painting must exclude GDI's automatic glyph overhang padding.
    const TextFormatFlags MusicTabText = TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix;

    // Keep the system TrackBar for keyboard navigation and UI Automation.
    // The macOS minute slider uses a full rail with a 10-point thumb inset.
    sealed class MinuteSlider : TrackBar
    {
        public MinuteSlider()
        {
            AutoSize=false;
            TickStyle=TickStyle.None;
            SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|
                ControlStyles.OptimizedDoubleBuffer|ControlStyles.ResizeRedraw,true);
            ValueChanged+=(_,_)=>Invalidate();
        }
        void Slide(int x)
        {
            int inset=LogicalToDeviceUnits(10);
            double fraction=Math.Clamp((x-inset)/(double)Math.Max(1,Width-2*inset),0,1);
            SetMinute(Minimum+(int)Math.Round(fraction*(Maximum-Minimum)));
        }
        void SetMinute(int value)
        {
            if(value==Value)return;
            Value=value;
            OnScroll(EventArgs.Empty);
        }
        protected override void WndProc(ref Message message)
        {
            // A stock track click moves just one page. Follow the pointer
            // immediately and continue updating after it leaves the rail.
            switch(message.Msg){
                // The native trackbar does not reliably notify the model of
                // Home/End after a captured drag beyond the client bounds.
                case 0x100 when (Keys)message.WParam.ToInt32() is Keys.Home or Keys.End:
                    SetMinute((Keys)message.WParam.ToInt32()==Keys.End?Maximum:Minimum);
                    return;
                case 0x201: // WM_LBUTTONDOWN
                case 0x203: // WM_LBUTTONDBLCLK
                    Focus();
                    Capture=true;
                    Slide((short)message.LParam.ToInt64());
                    Invalidate();
                    return;
                case 0x200 when Capture && (message.WParam.ToInt64() & 1)!=0: // WM_MOUSEMOVE
                    Slide((short)message.LParam.ToInt64());
                    return;
                case 0x202 when Capture: // WM_LBUTTONUP
                    Slide((short)message.LParam.ToInt64());
                    Capture=false;
                    Invalidate();
                    return;
            }
            base.WndProc(ref message);
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g=e.Graphics;
            g.Clear(BackColor);
            float scale=DeviceDpi/96f;
            g.ScaleTransform(scale,scale);
            g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.Half;
            float width=Width/scale,cy=Height/(2*scale),span=Math.Max(1,width-20);
            int steps=Math.Max(1,Maximum-Minimum);
            float cx=10+MathF.Round((Value-Minimum)*span/steps);
            bool dark=BackColor.GetBrightness()<.5;
            SolidBrush Gray(int light,int night){
                int n=dark?night:light;
                return new SolidBrush(Color.FromArgb(n,n,n));
            }
            using var rail=MediaCell.Round(0,cy-3,width,6,3);
            using var track=Gray(230,78);
            g.FillPath(track,rail);
            using var filled=MediaCell.Round(0,cy-3,cx,6,3);
            using var active=Gray(197,133);
            g.FillPath(active,filled);
            using var tick=Gray(204,115);
            for(int i=0;i<=steps;i++)g.FillRectangle(tick,9+MathF.Round(i*span/steps),cy+6,2,2);
            using var shadow=new SolidBrush(Color.FromArgb(22,Color.Black));
            g.FillEllipse(shadow,cx-11,cy-10,22,22);
            using var thumb=Gray(Capture?248:255,225);
            g.FillEllipse(thumb,cx-10,cy-10,20,20);
            if(Focused && ShowFocusCues){
                using var focus=new Pen(SystemColors.Highlight,2);
                g.DrawEllipse(focus,cx-11,cy-11,22,22);
            }
        }
    }

    sealed class MeasuredHeading : Label
    {
        readonly TitleMetrics metrics=new();
        protected override void OnPaint(PaintEventArgs e)
        {
            if(SystemInformation.HighContrast){base.OnPaint(e);return;}
            var bounds=ClientRectangle;
            bounds.Y+=metrics.Offset(Text,Font,bounds.Size);
            e.Graphics.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            TextRenderer.DrawText(e.Graphics,Text,Font,bounds,ForeColor,MusicTabText|
                TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
        }
    }

    sealed class RoundedButton : Button
    {
        public Color Surface;
        public bool Borderless, Capsule, HeaderTab, LeftEnd, RightEnd, Divider, SnapToPixels;
        bool hover, down;
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hover=true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover=down=false; Invalidate(); }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); down=true; Invalidate(); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); down=false; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e)
        {
            if (SystemInformation.HighContrast || Height<4 || Width<4) { base.OnPaint(e); return; }
            var g=e.Graphics;
            g.Clear(Surface);
            g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            if(SnapToPixels)g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.Half;
            float unit=DeviceDpi/96f;
            g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            float inset=unit/2, left=HeaderTab&&!LeftEnd?-7*unit:0, right=HeaderTab&&!RightEnd?7*unit:0;
            using var path=MediaCell.Round(left+inset,inset,Width-left+right-unit,Height-unit,Capsule?(Height-unit)/2:6*unit);
            using var fill=new SolidBrush(BackColor);
            using var edge=new Pen(Color.FromArgb(HeaderTab?19:26,ForeColor),unit);
            g.FillPath(fill,path);
            if (hover || down) {
                using var tint=new SolidBrush(Color.FromArgb(down?30:14,ForeColor));
                g.FillPath(tint,path);
            }
            if (!Borderless) g.DrawPath(edge,path);
            if (HeaderTab && Divider) g.DrawLine(edge,Width-unit,4*unit,Width-unit,Height-4*unit);
            var flags=Borderless ? MusicTabText : TextFormatFlags.SingleLine|TextFormatFlags.NoPrefix;
            TextRenderer.DrawText(g,Text,Font,ClientRectangle,Enabled?ForeColor:SystemColors.GrayText,
                flags|TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
            if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g,Rectangle.Inflate(ClientRectangle,-3,-3));
        }
    }

    sealed class EpisodeCheck : CheckBox
    {
        public Color Accent;
        protected override void OnPaintBackground(PaintEventArgs e)
        {
            base.OnPaintBackground(e);
            float unit=DeviceDpi/96f;
            if(!Checked)return;
            var g=e.Graphics;
            var saved=g.Save();
            g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            using var path=MediaCell.Round(0,2*unit,Width+10*unit,Height-4*unit,10*unit);
            using var tint=new SolidBrush(Color.FromArgb(28,Accent));
            g.FillPath(tint,path);
            g.Restore(saved);
        }
    }

    sealed class ToggleSwitch : CheckBox
    {
        public Color Accent;
        public bool QueueStop;
        protected override void OnPaint(PaintEventArgs e)
        {
            var g=e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            float unit=DeviceDpi/96f, x=Width-(QueueStop?54:34)*unit;
            float radius=(QueueStop?12:9)*unit;
            using var track=new Pen(Checked?Accent:Color.FromArgb(QueueStop?30:75,ForeColor),2*radius) {
                StartCap=System.Drawing.Drawing2D.LineCap.Round,EndCap=System.Drawing.Drawing2D.LineCap.Round };
            g.DrawLine(track,x+radius,Height/2f,Width-radius,Height/2f);
            float thumb=(QueueStop?32:14)*unit;
            float left=Checked?Width-thumb-2*unit:x+2*unit;
            using var knob=MediaCell.Round(left,Height/2f-radius+2*unit,thumb,2*radius-4*unit,radius);
            g.FillPath(Brushes.White,knob);
            TextRenderer.DrawText(g,Text,Font,new Rectangle(0,0,Math.Max(1,(int)(x-6*unit)),Height),
                ForeColor,TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine|TextFormatFlags.NoPrefix|TextFormatFlags.EndEllipsis);
            if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g,ClientRectangle);
        }
    }

    sealed class MainField(Control control, string kind)
    {
        public Control Widget { get; } = control;
        public string Kind { get; } = kind;
        public int Revision;
        public Font? Font;
        public string? Face;
        public bool Strong;
        public bool Tracking;
    }

    readonly Dictionary<int, MainField> mainFields = new();
    bool updatingControls;

    void SendControl(int id, string action, object? value = null)
    {
        if (updatingControls || IsDisposed || Disposing || !mainFields.TryGetValue(id,out var field)) return;
        var control = new { id, @event = action, value, revision = field.Revision };
        Post(new { control });
    }

    void RemoveField(int id)
    {
        var field = mainFields[id];
        mainFields.Remove(id);
        if (field.Widget.ContainsFocus && !view.IsDisposed && !Disposing) view.Focus();
        field.Widget.Dispose();
        field.Font?.Dispose();
    }

    // A native EDIT scrolls to the caret using its current client width.
    // Apply the layout width before filling a fresh editor so short URLs start at the left edge.
    static void SetEditorValue(TextBox input, int width, string value)
    {
        input.Width=width;
        input.Text=value;
        input.SelectionStart=input.TextLength;
    }

    MainField CreateField(int id, string kind, JsonElement spec)
    {
        Control widget;
        if (kind is "media" or "side") {
            widget = new MediaCell((evt,value) => SendControl(id,evt,value));
        } else if (kind == "picture") {
            widget = new PictureBox { SizeMode = PictureBoxSizeMode.Zoom };
            widget.Disposed += (_, _) => ((PictureBox)widget).Image?.Dispose();
        } else if (kind == "label" && spec.TryGetProperty("selectable",out _)) {
            widget = new PolicyParagraph();
        } else if (kind == "label" && (spec.TryGetProperty("loginTitle",out _) || spec.TryGetProperty("phonePrefix",out _) || spec.TryGetProperty("playlistHeading",out _) || spec.TryGetProperty("sectionHeading",out _))) {
            widget = new MeasuredHeading { AutoEllipsis=true, UseMnemonic=false, TextAlign=ContentAlignment.MiddleLeft };
        } else if (kind == "label") {
            widget = new Label { AutoEllipsis=true, UseMnemonic=false, TextAlign=ContentAlignment.MiddleLeft };
        } else if (kind == "check") {
            widget = spec.TryGetProperty("toggleSwitch",out _) ? new ToggleSwitch() : spec.TryGetProperty("episodeCheck",out _) ? new EpisodeCheck() : new CheckBox { UseMnemonic=false };
        } else if (kind == "search") {
            bool loginInput=spec.TryGetProperty("sms",out _);
            TextBox editor=loginInput || spec.TryGetProperty("inSearch",out _)
                ? new SiteSearchBox(loginInput || spec.TryGetProperty("action",out var searchAction) && searchAction.GetString()=="radioSearch") : new TextBox();
            if(spec.TryGetProperty("stationField",out _))editor.TextAlign=HorizontalAlignment.Right;
            editor.Multiline=spec.GetProperty("multi").GetBoolean();
            editor.UseSystemPasswordChar=spec.TryGetProperty("secret",out var secret) && secret.GetBoolean();
            editor.BorderStyle=SystemInformation.HighContrast && spec.TryGetProperty("sms",out _)?BorderStyle.FixedSingle:BorderStyle.None;
            editor.MaxLength=spec.GetProperty("limit").GetInt32();
            widget=editor;
        } else if (kind == "choice") {
            widget = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, IntegralHeight = true };
        } else if (kind == "range") {
            widget = spec.TryGetProperty("liveRange",out _) && !SystemInformation.HighContrast ?
                new MinuteSlider() : new TrackBar { TickStyle = TickStyle.None, Minimum = 0, AutoSize = false };
        } else {
            bool segment=kind=="segment" && (spec.GetProperty("header").GetBoolean() || spec.TryGetProperty("panelTab",out _));
            bool primaryLogin=spec.TryGetProperty("loginButton",out _) && spec.GetProperty("primary").GetBoolean();
            bool rounded=segment || primaryLogin || spec.TryGetProperty("queueButton",out _) || spec.TryGetProperty("sharing",out _);
            Button button = kind=="music" || spec.TryGetProperty("transportMode",out _) || spec.TryGetProperty("action",out var action) && action.GetString()=="readPolicy" ? new RoundedButton { Borderless=true } :
                rounded ? new RoundedButton() : new Button();
            button.FlatStyle=FlatStyle.Flat;
            button.UseMnemonic=false;
            button.AutoEllipsis=true;
            button.TextAlign=spec.TryGetProperty("markChoice",out _)?ContentAlignment.MiddleLeft:ContentAlignment.MiddleCenter;
            button.FlatAppearance.BorderSize = 0;
            widget = button;
        }
        var field = new MainField(widget, kind);
        switch (widget) {
            case MediaCell: break;
            case PolicyParagraph: break;
            case TextBox input:
                input.GotFocus += (_, _) => SendControl(id, "focus");
                input.TextChanged += (_, _) => {
                    if (!updatingControls) { field.Revision++; SendControl(id, "input", input.Text); }
                };
                input.KeyDown += (_, e) => {
                    if (e.KeyCode != Keys.Enter || input.Multiline && !e.Control) return;
                    e.SuppressKeyPress = true;
                    SendControl(id, "enter", input.Text);
                };
                break;
            case ComboBox menu:
                menu.SelectionChangeCommitted += (_, _) => SendControl(id, "choose", menu.SelectedIndex);
                break;
            case TrackBar slider:
                bool live=spec.TryGetProperty("liveRange",out _);
                slider.MouseDown += (_, _) => field.Tracking = true;
                slider.MouseCaptureChanged += (_, _) => { if(live && !slider.Capture)field.Tracking=false; };
                slider.MouseUp += (_, _) => { field.Tracking = false; if(!live)SendControl(id, "choose", slider.Value); };
                slider.Scroll += (_, _) => { if (live || !field.Tracking && !slider.Capture) SendControl(id, "choose", slider.Value); };
                break;
            default:
                widget.Click += (_, _) => SendControl(id, "click");
                break;
        }
        view.Controls.Add(widget);
        widget.BringToFront();
        return field;
    }

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        var field = mainFields.FirstOrDefault(kv => kv.Value.Widget.ContainsFocus);
        var focused = field.Value?.Widget;
        if (focused is ComboBox { DroppedDown:true }) return base.ProcessCmdKey(ref msg,keyData);
        if (keyData==Keys.Escape) {
            if(focused is MediaCell timeline && timeline.CancelScrub())return true;
            ActionEvent("escape");
            return true;
        }
        if (keyData is Keys.PageUp or Keys.PageDown && focused is not (TrackBar or TextBox {Multiline:true})) {
            ScrollPage((keyData==Keys.PageUp?-1:1)*clip.Height*9/10);
            return true;
        }
        if (keyData is Keys.Home or Keys.End && focused is not (TextBox or ComboBox or MediaCell or TrackBar)) {
            ScrollPage(keyData==Keys.Home?-top:scrollbar.Maximum);
            return true;
        }
        if (keyData==Keys.Space && view.Focused) { ActionEvent("shortcut"," "); return true; }
        if (keyData==(Keys.Control|Keys.F)) {ActionEvent("shortcut","f");return true;}
        if (keyData==(Keys.Control|Keys.Oemcomma)) {ActionEvent("shortcut",",");return true;}
        int key=(int)(keyData & Keys.KeyCode);
        if ((keyData & Keys.Modifiers)==Keys.Control && key>=49 && key<=53 && focused is not TextBox) {
            ActionEvent("shortcut",((char)key).ToString());
            return true;
        }
        if (field.Value?.Kind is "segment" or "music" or "side" && keyData is Keys.Left or Keys.Up or Keys.Right or Keys.Down) {
            SendControl(field.Key,"arrow",keyData is Keys.Left or Keys.Up ? -1 : 1);
            return true;
        }
        return base.ProcessCmdKey(ref msg, keyData);
    }

    string ApplyControls(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var spec = doc.RootElement;
        var items = spec.GetProperty("fields").EnumerateArray().ToArray();
        var wanted = items.Select(item => item.GetProperty("id").GetInt32()).ToHashSet();
        Color Palette(string name) => ColorTranslator.FromHtml(spec.GetProperty(name).GetString()!);
        var ink = Palette("ink");
        var toolbar = Palette("toolbar");
        var panel = Palette("panel");
        var paper = Palette("paper");
        var accent = Palette("accent");
        Color Tint(int percent,Color? surface=null) {
            Color background=surface??toolbar;
            int Mix(int a, int b) => (a * (100 - percent) + b * percent) / 100;
            return Color.FromArgb(Mix(background.R,ink.R), Mix(background.G,ink.G), Mix(background.B,ink.B));
        }
        int Px(int n) => (int)Math.Round(n * view.DeviceDpi / 96.0);
        updatingControls = true;
        view.SuspendLayout();
        try {
            foreach (int id in mainFields.Keys.Except(wanted).ToArray()) RemoveField(id);
            foreach (var item in items) {
                int id = item.GetProperty("id").GetInt32();
                string kind = item.GetProperty("kind").GetString()!;
                if(mainFields.TryGetValue(id,out var prior) && prior.Kind!=kind)RemoveField(id);
                if (!mainFields.TryGetValue(id, out var field))
                    field = mainFields[id] = CreateField(id, kind, item);
                var w = field.Widget;
                int Read(string key) => item.GetProperty(key).GetInt32();
                string TextOf(string key) => item.GetProperty(key).GetString()!;
                bool selected = item.GetProperty("selected").GetBoolean();
                bool strong = selected && kind!="segment" || item.GetProperty("strong").GetBoolean();
                string face = Face(TextOf("text"), strong);
                int size = Math.Max(8, Px(Read("size")));
                if (field.Font == null || field.Font.Size != size || field.Face!=face || field.Strong!=strong) {
                    var old = field.Font;
                    field.Face=face;
                    field.Strong=strong;
                    w.Font = field.Font = Typeface(TextOf("text"),size,strong);
                    old?.Dispose();
                }
                w.Enabled = !item.GetProperty("disabled").GetBoolean();
                w.AccessibleName = TextOf("label");
                w.ForeColor = kind == "music" ? selected ? accent : Palette("muted") : ink;
                w.BackColor = kind switch {
                    "label" or "button" or "choice" when item.GetProperty("header").GetBoolean() => toolbar,
                    "side" => Palette("sidebar"),
                    "segment" => selected ? panel : Tint(5),
                    "search" => item.TryGetProperty("inSearch",out _) ? Palette("searchFill") : panel,
                    _ => paper
                };
                if (item.GetProperty("muted").GetBoolean()) w.ForeColor = Palette("muted");
                if (item.TryGetProperty("sectionHeading",out _) && paper.ToArgb()==Color.White.ToArgb()) w.ForeColor=Color.Gray;
                if (item.TryGetProperty("stationField",out _)) w.BackColor=toolbar;
                if (item.TryGetProperty("stationError",out var error) && error.GetBoolean()) w.ForeColor=Color.FromArgb(220,56,56);
                if (kind=="button" && !item.TryGetProperty("transportMode",out _)) w.ForeColor=accent;
                if (item.TryGetProperty("markChoice",out _))w.ForeColor=ink;
                if (spec.TryGetProperty("link",out _) && item.TryGetProperty("action",out var action) && action.GetString()=="readPolicy") w.ForeColor=Palette("link");
                if (item.TryGetProperty("queueButton",out _)) {w.BackColor=Tint(8);w.ForeColor=ink;}
                if (item.GetProperty("primary").GetBoolean()) {w.ForeColor=Color.White;w.BackColor=Palette("fill");}
                if (kind=="button" && item.TryGetProperty("sharing",out _) && !item.GetProperty("primary").GetBoolean()) {
                    w.BackColor=Tint(3);
                    w.ForeColor=ink;
                }
                if (w is RoundedButton rounded) {
                    rounded.SnapToPixels=isPlayer && kind=="segment" || item.TryGetProperty("loginButton",out _);
                    rounded.Surface=kind=="segment" && item.GetProperty("header").GetBoolean()?toolbar:paper;
                    if (item.TryGetProperty("panelTab",out _)) {
                        w.BackColor=Tint(selected?18:6);
                        w.ForeColor=ink;
                    } else if (item.TryGetProperty("loginButton",out _) && !w.Enabled) w.BackColor=Tint(5,panel);
                    rounded.Capsule=item.TryGetProperty("channelButton",out _);
                    rounded.HeaderTab=kind=="segment" && (item.GetProperty("header").GetBoolean() || item.TryGetProperty("panelTab",out _));
                    if (rounded.HeaderTab) {
                        rounded.LeftEnd=selected || item.GetProperty("firstTab").GetBoolean();
                        rounded.RightEnd=selected || item.GetProperty("lastTab").GetBoolean();
                        rounded.Divider=item.GetProperty("tabDivider").GetBoolean();
                        rounded.Invalidate();
                        if (item.GetProperty("header").GetBoolean()) {
                            w.BackColor=selected?Tint(6):toolbar;
                            w.ForeColor=selected?ink:Palette("muted");
                        }
                    }
                }
                int width = Px(Read("w")), height = Px(Read("h")), y = Px(Read("y"));
                // Scroll full-size content under the viewport without resampling
                // images or reflowing paragraphs at the clipping boundary.
                void SetClippedBounds() {
                    int offset=Px(Read("offset")), full=Px(Read("full"));
                    var oldRegion=w.Region;
                    w.Region=offset>0 || full>height ? new Region(new Rectangle(0,offset,width,height)) : null;
                    oldRegion?.Dispose();
                    w.SetBounds(Px(Read("x")),y-offset,width,full);
                }
                switch (w) {
                    case PictureBox picture:
                        var source=item.TryGetProperty("qr",out var matrix)?matrix:item.GetProperty("poster");
                        int side=source.ValueKind==JsonValueKind.Array?Math.Min(width,Px(Read("full"))):0;
                        int qrInset=item.TryGetProperty("qrInset",out _)?Px(Read("qrInset")):0;
                        string key=side+":"+qrInset+":"+source.GetRawText();
                        if (picture.Tag as string != key) {
                            picture.Image?.Dispose();
                            picture.SizeMode=side>0?PictureBoxSizeMode.CenterImage:PictureBoxSizeMode.Zoom;
                            picture.Image=PaintPicture(source,side,qrInset);
                            picture.Tag=key;
                        }
                        SetClippedBounds();
                        continue;
                    case CheckBox check:
                        if (check is ToggleSwitch toggle) {
                            toggle.Accent=Palette("fill");
                            toggle.QueueStop=item.TryGetProperty("queueStop",out _);
                        }
                        if(check is EpisodeCheck episode){
                            episode.Accent=Palette("accent");
                            episode.Padding=new Padding((int)(10*episode.DeviceDpi/96f),0,0,0);
                        }
                        check.Text=TextOf("text");
                        check.Checked=item.GetProperty("checked").GetBoolean();
                        break;
                    case Label label:
                        label.Text=TextOf("text");
                        label.TextAlign=(item.TryGetProperty("align",out var align)?align.GetString():null) switch {
                            "left"=>ContentAlignment.MiddleLeft, "right"=>ContentAlignment.MiddleRight,
                            _=>isPlayer || item.TryGetProperty("centered",out _)?ContentAlignment.MiddleCenter:ContentAlignment.MiddleLeft
                        };
                        break;
                    case MediaCell cell:
                        cell.UpdateCell(item,ink,accent,Palette("fill"),Palette("muted"),Palette("selection"),
                            kind=="side" ? Palette("sidebar") : item.TryGetProperty("inSearch",out _) ? Palette("searchFill") : item.GetProperty("header").GetBoolean() ?
                            toolbar : item.GetProperty("resume").GetBoolean() ? panel : paper,thumbnails);
                        break;
                    case PolicyParagraph paragraph:
                        paragraph.SetContent(TextOf("text"),Read("size")+3);
                        SetClippedBounds();
                        continue;
                    case TextBox input:
                        if(input is SiteSearchBox query) {
                            query.SetHint(TextOf("placeholder"),Palette("muted"));
                        } else input.PlaceholderText = TextOf("placeholder");
                        if (field.Revision <= Read("revision") && input.Text != TextOf("value")) {
                            field.Revision = Read("revision");
                            SetEditorValue(input,width,TextOf("value"));
                        }
                        if(!input.Multiline)height = input.PreferredHeight;
                        break;
                    case ComboBox menu:
                        string[] options = item.GetProperty("options").EnumerateArray().Select(o => o.GetString()!).ToArray();
                        if (!menu.Items.Cast<string>().SequenceEqual(options)) {
                            menu.Items.Clear();
                            menu.Items.AddRange(options);
                            menu.DropDownWidth = Math.Max(width, Px(180));
                        }
                        if (!menu.DroppedDown) menu.SelectedIndex = Read("value");
                        height = menu.PreferredHeight;
                        break;
                    case TrackBar slider:
                        if (!field.Tracking && !slider.Capture) {
                            slider.Maximum = Math.Max(1,Read("max"));
                            slider.Value = Math.Clamp(Read("value"), 0, slider.Maximum);
                        }
                        break;
                    default:
                        w.Text = TextOf("text");
                        break;
                }
                int inset=item.TryGetProperty("sms",out _) && !SystemInformation.HighContrast?Px(7):0;
                w.SetBounds(Px(Read("x"))+inset, y + (Px(Read("h"))-height)/2, Math.Max(1,width-2*inset), height);
                if (item.GetProperty("focus").GetBoolean() && !w.Focused && ContainsFocus) w.Focus();
            }
            scrollbar.BringToFront();
        } catch {
            foreach (int id in mainFields.Keys.ToArray()) RemoveField(id);
            throw;
        } finally {
            view.ResumeLayout();
            updatingControls = false;
        }
        return mainFields.Count.ToString();
    }

}
