using System.Text.Json;

sealed partial class Reverb
{
    PreferencesWindow? preferences;

    void PreferenceEvent(string key, object? value)
    {
        if (!consent || IsDisposed || Disposing) return;
        Post(new { preference = new { key, value } });
    }

    async Task<string> ShowPreferences(string data)
    {
        if (data == "close") {
            if (preferences is { } closing) {
                var closed = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
                closing.FormClosed += (_,_) => closed.TrySetResult(true);
                closing.Close();
                await closed.Task;
            }
            Activate();
            return "ok";
        }
        using var doc = JsonDocument.Parse(data);
        var spec = doc.RootElement;
        bool raise = spec.GetProperty("raise").GetBoolean();
        bool create = preferences == null;
        if (create) {
            if (!raise) return "closed";
            preferences = new PreferencesWindow(PreferenceEvent) { Icon = Icon };
            preferences.FormClosed += (_, _) => {
                preferences = null;
                PreferenceEvent("closed", null);
            };
        }
        var panel = preferences!;
        panel.Apply(spec);
        if (create) {
            var area = Screen.FromControl(this).WorkingArea;
            panel.MinimumSize = new Size(Math.Min(panel.MinimumSize.Width, area.Width), Math.Min(panel.MinimumSize.Height, area.Height));
            int w = Math.Min(area.Width, panel.Width), h = Math.Min(area.Height, panel.Height);
            panel.SetBounds(Math.Clamp(Left + (Width - w) / 2, area.Left, area.Right - w),
                            Math.Clamp(Top + (Height - h) / 2, area.Top, area.Bottom - h), w, h);
            WindowMotion(panel);
            panel.Show(this);
        }
        if (raise) {
            if (panel.WindowState == FormWindowState.Minimized) panel.WindowState = FormWindowState.Normal;
            panel.Activate();
        }
        return create ? "opened" : "updated";
    }

    string ReadBackup(string kind)
    {
        using var dialog = new OpenFileDialog {
            Filter = kind switch {
                "lrc" => "LRC (*.lrc)|*.lrc",
                "transcript" => "Transcript|*.vtt;*.srt;*.txt;*.json",
                "json" => "JSON (*.json)|*.json",
                "opml" => "OPML (*.opml, *.xml)|*.opml;*.xml",
                _ => throw new ArgumentException()
            },
            RestoreDirectory = true
        };
        if (dialog.ShowDialog(this) != DialogResult.OK) return "";
        if (new FileInfo(dialog.FileName).Length > 32 * 1024 * 1024) throw new IOException();
        return File.ReadAllText(dialog.FileName);
    }

    sealed class PreferencesWindow : ReverbWindow
    {
        readonly Action<string, object?> notify;
        readonly Panel scroll = new() { AutoScroll = true, Dock = DockStyle.Fill };
        readonly Dictionary<string, Control> fields = new();
        Font? heading,body,captionFont,sceneFont;
        Color navTint;
        bool updating, editing;
        int rootScroll;
        Panel? articleScroll;
        string? articleSignature, articleKey;
        readonly Button articleBack = new() { Text = "‹", FlatStyle=FlatStyle.Flat, Visible=false };
        Font? articleTitle;
        string? signature;

        public PreferencesWindow(Action<string, object?> send)
        {
            notify = send;
            HandleCreated += (_,_) => CaptionTheme(this, BackColor.GetBrightness() < .5f);
            BackColorChanged += (_,_) => CaptionTheme(this, BackColor.GetBrightness() < .5f);
            StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = false;
            AutoScaleMode = AutoScaleMode.Dpi;
            MinimumSize = SizeFromClientSize(new Size(460, 560));
            ClientSize = new Size(520, 620);
            if (unifiedTitle) {
                Padding = new Padding(0, LogicalToDeviceUnits(52), 0, 0);
                Paint += (_,e) => {
                    using var titleFont=Typeface(Text,LogicalToDeviceUnits(15),true);
                    int side=LogicalToDeviceUnits(84);
                    TextRenderer.DrawText(e.Graphics,Text,titleFont,
                        new Rectangle(side,0,Math.Max(0,ClientSize.Width-side*2),Padding.Top),ForeColor,
                        TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine|TextFormatFlags.EndEllipsis|
                        TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter);
                };
                TextChanged += (_,_) => Invalidate();
                ResizeRedraw = true;
            }
            Controls.Add(scroll);
            articleBack.FlatAppearance.BorderSize = 0;
            articleBack.Click += (_,_) => notify("cancel",null);
            Controls.Add(articleBack);
            FormClosed += (_, _) => {
                articleTitle?.Dispose(); heading?.Dispose(); body?.Dispose(); captionFont?.Dispose(); sceneFont?.Dispose();
            };
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys key)
        {
            if (key == Keys.Escape || key == (Keys.Control | Keys.W)) {
                if (ActiveControl is ComboBox combo && combo.DroppedDown) combo.DroppedDown = false;
                else if ((editing || articleScroll!=null) && key == Keys.Escape) notify("cancel", null);
                else Close();
                return true;
            }
            return base.ProcessCmdKey(ref msg, key);
        }

        public void Apply(JsonElement spec)
        {
            Text = spec.GetProperty("title").GetString();
            var groups = spec.GetProperty("groups").EnumerateArray().ToArray();
            bool reading = spec.TryGetProperty("article", out var article);
            string layout = reading ? article.GetRawText() : JsonSerializer.Serialize(groups.Select(g => g.GetProperty("rows").EnumerateArray()
                .Select(r => new { key = r.GetProperty("key").GetString(), label = r.GetProperty("label").GetString(),
                    route = r.TryGetProperty("route", out var drag) ? drag.GetRawText() : "",
                    options = r.TryGetProperty("options", out var list) ? list.GetRawText() : "" })));
            updating = true;
            try {
                // Use the same 13-point logical body and semibold headings as the main window.
                int pixels=LogicalToDeviceUnits(13);
                if (!SystemInformation.HighContrast && (body==null || body.Size!=pixels ||
                    body.Name!=Face(Text,false) || heading?.Name!=Face(Text,true))) {
                    var oldBody=body;
                    var oldHeading=heading;
                    Font=body=Typeface(Text,pixels,false);
                    heading=Typeface(Text,pixels,true);
                    captionFont?.Dispose();
                    sceneFont?.Dispose();
                    captionFont=Typeface(Text,LogicalToDeviceUnits(10),false);
                    sceneFont=Typeface(Text,LogicalToDeviceUnits(12),false);
                    signature=null;
                    oldBody?.Dispose();
                    oldHeading?.Dispose();
                }
                bool dark = spec.GetProperty("dark").GetBoolean();
                BackColor = dark ? Color.FromArgb(36, 36, 36) : Color.White;
                ForeColor = dark ? Color.WhiteSmoke : Color.FromArgb(32, 32, 32);
                var labels=spec.GetProperty("windowLabels");
                SetTitleControls(this,true,BackColor,i=>labels[i].GetString()!);
                var card = dark ? Color.FromArgb(50, 50, 50) : Color.FromArgb(247,247,247);
                var accent = ColorTranslator.FromHtml(spec.GetProperty("accent").GetString()!);
                navTint=dark ? Color.FromArgb((accent.R+255)/2,(accent.G+255)/2,(accent.B+255)/2) : accent;
                if (reading) {
                    if (articleSignature!=layout) {
                        articleScroll?.Dispose();
                        BuildArticle(article);
                        articleSignature=layout;
                    }
                    return;
                }
                if (articleScroll!=null) {
                    articleScroll.Dispose();
                    articleScroll=null;
                    articleSignature=null;
                    articleBack.Hide();
                    scroll.Show();
                    if (articleKey!=null && fields.TryGetValue(articleKey,out var origin)) origin.Select();
                    scroll.AutoScrollPosition=new Point(0,rootScroll);
                }
                if (layout != signature) {
                    Build(groups, spec.GetProperty("editing").GetBoolean());
                    signature = layout;
                }
                foreach (var group in groups) {
                    foreach (var row in group.GetProperty("rows").EnumerateArray()) {
                        var field = fields[row.GetProperty("key").GetString()!];
                        field.Parent!.BackColor = card;
                        if (field is Button) field.Invalidate();
                        switch (field) {
                            case TrackBar slider:
                                slider.Value = row.GetProperty("value").GetInt32();
                                slider.BackColor = card;
                                ((Label)slider.Tag!).Text = row.GetProperty("options")[slider.Value].GetString();
                                break;
                            case TableLayoutPanel segments:
                                segments.BackColor = dark ? Color.FromArgb(66,66,66) : Color.FromArgb(237,237,237);
                                int selected = row.GetProperty("value").GetInt32();
                                foreach (RadioButton b in segments.Controls) {
                                    b.Checked = b.TabIndex == selected;
                                    b.TabStop = b.Checked;
                                    b.FlatAppearance.CheckedBackColor = Color.FromArgb(
                                        (card.R * 4 + accent.R) / 5, (card.G * 4 + accent.G) / 5, (card.B * 4 + accent.B) / 5);
                                    b.ForeColor = b.Checked ? navTint : (dark ? Color.LightGray : Color.DimGray);
                                }
                                break;
                            case ComboBox combo:
                                combo.BackColor = card;
                                combo.ForeColor = ForeColor;
                                combo.SelectedIndex = row.GetProperty("value").GetInt32();
                                break;
                            case CheckBox toggle:
                                toggle.Checked = row.GetProperty("value").GetBoolean();
                                break;
                            case Label text:
                                text.Text = row.GetProperty("value").GetString();
                                break;
                        }
                    }
                }
            } finally { updating = false; }
        }

        Control Scenes(JsonElement row, string key)
        {
            var choices = row.GetProperty("options").EnumerateArray().Select(s => s.GetString()!).ToArray();
            var prompt = row.GetProperty("confirm").GetString();
            var strip = new TableLayoutPanel { RowCount = 1, ColumnCount = choices.Length, Dock = DockStyle.Fill,
                Padding = new Padding(LogicalToDeviceUnits(3)), Font=sceneFont ?? Font };
            RoundCorners(strip,13);
            foreach (var name in choices) {
                int index = strip.Controls.Count;
                strip.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100f / choices.Length));
                var option = new RadioButton { Text = name, Appearance = Appearance.Button, TabIndex = index,
                    FlatStyle = FlatStyle.Flat, AutoCheck = false, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleCenter };
                option.Margin = new Padding(LogicalToDeviceUnits(1),0,LogicalToDeviceUnits(1),0);
                option.FlatAppearance.BorderSize = 0;
                RoundCorners(option,10);
                option.Click += (_, _) => {
                    if (!option.Checked && MessageBox.Show(this, name, prompt, MessageBoxButtons.OKCancel,
                        MessageBoxIcon.Question) == DialogResult.OK) notify(key, index);
                };
                strip.Controls.Add(option);
            }
            return strip;
        }

        // Keep drag state inside this editor, without accepting files or clipboard data.
        sealed record RouteDrag(int Revision, string Id);

        RouteDrag? dragging;

        void AddRouteControls(Panel line, Label label, JsonElement route)
        {
            int Px(int n) => LogicalToDeviceUnits(n);
            string id = route.GetProperty("id").GetString()!;
            var source = new RouteDrag(route.GetProperty("revision").GetInt32(), id);
            var grip = new Label {
                Text = "☰", AccessibleName = route.GetProperty("dragLabel").GetString(),
                Cursor = Cursors.SizeNS, TextAlign = ContentAlignment.MiddleCenter,
                Bounds = new Rectangle(Px(6), 0, Px(40), line.Height)
            };
            var home = new Button {
                Text = "⌂", FlatStyle = FlatStyle.Flat, AccessibleName = route.GetProperty("homeLabel").GetString(),
                Bounds = new Rectangle(label.Right - Px(40), Px(4), Px(40), line.Height - Px(8)),
                Anchor = AnchorStyles.Top | AnchorStyles.Right
            };
            home.FlatAppearance.BorderSize = 0;
            if (route.GetProperty("home").GetBoolean()) {
                home.BackColor = SystemColors.Highlight;
                home.ForeColor = SystemColors.HighlightText;
            }
            home.Click += (_, _) => notify("home." + id, null);
            label.SetBounds(grip.Right, 0, home.Left - grip.Right, line.Height);
            line.Controls.AddRange([grip, home]);
            Point origin = Point.Empty;
            grip.MouseDown += (_, e) => { if (e.Button == MouseButtons.Left) { origin = e.Location; grip.Capture = true; } };
            grip.MouseMove += (_, e) => {
                if (e.Button == MouseButtons.Left && grip.Capture &&
                    (Math.Abs(e.X - origin.X) >= SystemInformation.DragSize.Width ||
                     Math.Abs(e.Y - origin.Y) >= SystemInformation.DragSize.Height)) {
                    dragging = source;
                    try { grip.DoDragDrop("Reverb navigation", DragDropEffects.Move); }
                    finally { dragging = null; }
                }
            };
            line.AllowDrop = true;
            Color original = Color.Empty;
            line.DragEnter += (_, e) => {
                if (dragging is RouteDrag other && other.Revision == source.Revision && other.Id != id) {
                    e.Effect = DragDropEffects.Move;
                    original = line.BackColor;
                    line.BackColor = SystemColors.GradientActiveCaption;
                }
            };
            void Restore() {
                if (!original.IsEmpty) line.BackColor = original;
                original = Color.Empty;
            }
            line.DragLeave += (_, _) => Restore();
            line.DragDrop += (_, e) => {
                Restore();
                if (dragging is RouteDrag other && other.Revision == source.Revision && other.Id != id)
                    notify("moveRoute", new { revision = source.Revision, from = other.Id, to = id });
            };
        }

        // 原生按钮保留 Tab、空格与读屏语义。整行共享一次点击，图标不单独抢焦点。
        void NavigationButton(Button button, string key, string title, string? hint)
        {
            button.Text = "";
            button.AccessibleDescription=hint;
            button.Dock = DockStyle.Fill;
            button.Paint += (_,e) => {
                int Px(int n) => LogicalToDeviceUnits(n);
                var g=e.Graphics;
                g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
                using var pen=new Pen(navTint,Math.Max(1,DeviceDpi/96f * 1.4f));
                int mid=button.Height/2;
                if(key=="action.aboutApp"){
                    g.DrawEllipse(pen,Px(15),mid-Px(7),Px(14),Px(14));
                    g.DrawLine(pen,Px(22),mid-Px(2),Px(22),mid+Px(4));
                    g.DrawLine(pen,Px(22),mid-Px(5),Px(22),mid-Px(4));
                }else if(key=="action.licenseTitle"){
                    g.DrawRectangle(pen,Px(15),mid-Px(8),Px(11),Px(15));
                    foreach(int dy in new[]{-4,-1})g.DrawLine(pen,Px(18),mid+Px(dy),Px(23),mid+Px(dy));
                    g.DrawEllipse(pen,Px(22),mid,Px(6),Px(6));
                    g.DrawLine(pen,Px(27),mid+Px(5),Px(30),mid+Px(8));
                }else if(key=="action.privacyTitle"){
                    Point P(int x,int y)=>new(Px(22+x),mid+Px(y));
                    g.DrawPolygon(pen,new[]{P(-7,-7),P(0,-9),P(7,-7),P(7,0),P(4,5),P(0,8),P(-4,5),P(-7,0)});
                    g.DrawLines(pen,new[]{P(-4,-1),P(-1,2),P(4,-4)});
                }else if(hint==null){
                    for(int i=0;i<3;i++){
                        int y=mid+Px(4)*(i-1), x=Px(i==1?25:19);
                        g.DrawLine(pen,Px(15),y,x-Px(2),y);
                        g.DrawLine(pen,x+Px(2),y,Px(29),y);
                        g.DrawEllipse(pen,x-Px(2),y-Px(2),Px(4),Px(4));
                    }
                }else{
                    for(int i=0;i<4;i++)
                        g.DrawRectangle(pen,Px(16+i%2*7),mid+Px(i/2*7)-Px(6),Px(5),Px(5));
                }
                int right=button.Width-Px(12);
                var muted=BackColor.GetBrightness()<.5f?Color.LightGray:Color.DimGray;
                pen.Color=muted;
                if(key=="action.privacyTitle"){
                    g.DrawLine(pen,right-Px(9),mid+Px(5),right,mid-Px(4));
                    g.DrawLines(pen,new Point[]{new(right-Px(8),mid-Px(4)),new(right,mid-Px(4)),new(right,mid+Px(4))});
                }else g.DrawLines(pen,new Point[]{new(right-Px(4),mid-Px(4)),new(right,mid),new(right-Px(4),mid+Px(4))});
                var format=TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix|TextFormatFlags.EndEllipsis|
                    TextFormatFlags.SingleLine|TextFormatFlags.VerticalCenter;
                int left=Px(46),width=right-left-Px(14);
                TextRenderer.DrawText(g,title,Font,new Rectangle(left,mid-Px(hint==null?10:18),width,Px(20)),ForeColor,format);
                if(hint!=null)TextRenderer.DrawText(g,hint,captionFont??Font,new Rectangle(left,mid+Px(2),width,Px(15)),muted,format);
            };
        }

        void RoundCorners(Control control,int radius, bool first=true, bool last=true)
        {
            if(SystemInformation.HighContrast || !(first||last))return;
            void Clip()
            {
                int r=LogicalToDeviceUnits(radius);
                if(control.Height<2*r || control.Width<2*r)return;
                using var shape=MediaCell.Round(0,first?0:-r,control.Width,control.Height+(first&&last?0:r),r);
                control.Region=new Region(shape);
            }
            control.SizeChanged+=(_,_)=>Clip();
            Clip();
        }

        // GDI adds external leading to every wrapped line. Keep its word breaks
        // and accessibility text, drawing each line in the callout's line box.
        sealed class ArticleLabel : Label
        {
            public int LineHeight, Pitch;
            protected override void OnPaint(PaintEventArgs e)
            {
                if(SystemInformation.HighContrast || Pitch<=0 || Pitch>=LineHeight || Width<=0 || Height<LineHeight){
                    base.OnPaint(e);
                    return;
                }
                int count=1+(Height-LineHeight)/Pitch;
                // Shape once at the native line height, keeping punctuation and
                // fallback faces together. Never re-wrap a substring in isolation.
                // GDI doesn't preserve the alpha channel of an ARGB DIB.
                // Use the article's opaque surface so antialiasing is applied once.
                using var page=new Bitmap(Width,count*LineHeight,System.Drawing.Imaging.PixelFormat.Format32bppRgb);
                using(var g=Graphics.FromImage(page)){
                    g.Clear(BackColor);
                    g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
                    TextRenderer.DrawText(g,Text,Font,new Rectangle(Point.Empty,page.Size),ForeColor,
                        TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix);
                }
                // CJK fallback can add another pixel of top bearing on lines
                // starting with punctuation. Align the ink within the em box.
                bool han=Text.Any(c=>c is >= '\u4e00' and <= '\u9fff');
                int inset=(LineHeight-Pitch)/2;
                var leading=new int[count];
                if(han){
                    // The panel already includes the callout baseline offset.
                    // Inspect the native row buffer only for the leading above each line.
                    int contrast=Math.Max(1,Math.Abs(BackColor.G-ForeColor.G)/4);
                    int paper=BackColor.G;
                    int[] pixels=new int[Width];
                    var data=page.LockBits(new Rectangle(Point.Empty,page.Size),
                        System.Drawing.Imaging.ImageLockMode.ReadOnly,page.PixelFormat);
                    try{
                        for(int i=0;i<count;i++){
                            while(leading[i]<LineHeight-Pitch){
                                int y=i*LineHeight+leading[i];
                                System.Runtime.InteropServices.Marshal.Copy(data.Scan0+y*data.Stride,pixels,0,Width);
                                if(pixels.Any(pixel=>Math.Abs(((pixel>>8)&255)-paper)>=contrast))break;
                                leading[i]++;
                            }
                        }
                    }finally{page.UnlockBits(data);}
                }
                for(int i=0;i<count;i++){
                    int origin=i*LineHeight;
                    int top=han?leading[i]:inset;
                    int height=i==count-1 ? LineHeight-Math.Max(inset,top) : Pitch;
                    var dest=new Rectangle(0,i*Pitch+inset,Width,height);
                    e.Graphics.DrawImage(page,dest,0,origin+top,Width,height,GraphicsUnit.Pixel);
                }
            }
        }

        void BuildArticle(JsonElement article)
        {
            int Px(int n) => LogicalToDeviceUnits(n);
            articleBack.AccessibleName=article.GetProperty("back").GetString();
            articleBack.Bounds=new Rectangle(Px(86),Px(10),Px(32),Px(32));
            articleBack.ForeColor=navTint;
            articleBack.Visible=unifiedTitle;
            articleBack.BringToFront();
            articleBack.Font=Font;
            articleTitle?.Dispose();
            articleTitle=Typeface(Text,Px(22),true);
            articleBack.Font=articleTitle;
            var muted=Color.FromArgb((ForeColor.R*62+BackColor.R*38)/100,
                (ForeColor.G*62+BackColor.G*38)/100,(ForeColor.B*62+BackColor.B*38)/100);
            // Keep the root form alive. Windows can scroll the previously focused
            // control back into view while a shared AutoScroll panel is being rebuilt.
            rootScroll=-scroll.AutoScrollPosition.Y;
            scroll.Hide();
            articleKey=article.GetProperty("key").GetString();
            var viewport=articleScroll=new Panel { Name="preferencesArticle", AutoScroll=true, Dock=DockStyle.Fill };
            var column=new Panel { Location=Point.Empty, Margin=Padding.Empty };
            Controls.Add(viewport);
            viewport.BringToFront();
            articleBack.BringToFront();
            if (!unifiedTitle) {
                var back=new Button { Text=articleBack.AccessibleName, AutoSize=true };
                back.Click+=(_,_)=>notify("cancel",null);
                column.Controls.Add(back);
            }
            var details=new Dictionary<Label,Label>();
            foreach(var line in article.GetProperty("lines").EnumerateArray()){
                string style=line.GetProperty("style").GetString()!;
                string text=line.GetProperty("text").GetString()!;
                var label=new ArticleLabel {
                    TextAlign=ContentAlignment.MiddleLeft, UseMnemonic=false,
                    Text=style=="title"?text.Replace(" · ","\u2009·\u2009"):text,
                    Tag=style switch {"title"=>26, "body"=>15, "caption"=>13, _=>16},
                    Font=style switch {"title"=>articleTitle,"heading"=>heading,"body"=>sceneFont,"caption"=>captionFont,_=>body} ?? Font,
                    ForeColor=SystemInformation.HighContrast || style is not ("body" or "caption")?ForeColor:muted,
                    Margin=new Padding(0,Px(line.GetProperty("gap").GetInt32()),0,0)
                };
                column.Controls.Add(label);
                if(line.TryGetProperty("detail",out var detail)){
                    details[label]=new Label {
                        TextAlign=ContentAlignment.MiddleRight, UseMnemonic=false,
                        Text=detail.GetString(), Font=captionFont??Font,
                        ForeColor=SystemInformation.HighContrast?ForeColor:muted
                    };
                }
            }
            // Reflow only the main column. Its secondary captions share the row.
            var rows=column.Controls.Cast<Control>().ToArray();
            foreach(var detail in details.Values)column.Controls.Add(detail);
            void Reflow(){
                int width=Math.Max(1,viewport.ClientSize.Width-Px(44));
                int y=Px(24);
                column.SuspendLayout();
                foreach(var line in rows){
                    if(line is not Label label){
                        line.Location=new Point(Px(22),y);
                        y+=line.Height+Px(8);
                        continue;
                    }
                    y+=line.Margin.Top;
                    int available=width;
                    if(details.TryGetValue(label,out var detail)){
                        int right=Math.Max(1,Math.Min(width/2,TextRenderer.MeasureText(detail.Text,detail.Font).Width));
                        available=Math.Max(1,width-right-Px(16));
                        int height=TextRenderer.MeasureText(detail.Text,detail.Font,new Size(right,int.MaxValue),
                            TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix).Height;
                        detail.Bounds=new Rectangle(Px(22)+width-right,y+Math.Max(0,Px(10)-height/2),right,height);
                    }
                    int measured=TextRenderer.MeasureText(line.Text,line.Font,new Size(available,int.MaxValue),
                        TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix).Height;
                    // Center native single-line glyphs on the SwiftUI line box.
                    // Wrapped text retains all of GDI's measured lines.
                    // Measure both with GDI. Font.Height comes from GDI+ and
                    // can be smaller even when there is no line break.
                    int single=TextRenderer.MeasureText(line.Text,line.Font,new Size(int.MaxValue,int.MaxValue),
                        TextFormatFlags.SingleLine|TextFormatFlags.NoPrefix).Height;
                    int box=SystemInformation.HighContrast?single:Px((int)line.Tag!);
                    int leading=(single-box)/2;
                    bool license=articleKey=="action.licenseTitle";
                    int baseline=SystemInformation.HighContrast || line.Font==articleTitle || line.Font==body?0:
                        line.Font==captionFont?(license?0:Px(1)):line.Font==heading && !license?0:Px(2);
                    if(!SystemInformation.HighContrast && !license && line.Font==sceneFont &&
                        label is ArticleLabel callout && single>box && measured%single==0){
                        callout.LineHeight=single;
                        callout.Pitch=box;
                        measured=single+(measured/single-1)*box;
                    }
                    line.Bounds=new Rectangle(Px(22),y-leading+baseline,available,measured);
                    int extra=Math.Max(0,measured-single);
                    // Absorb GDI's additional leading in the following paragraph
                    // gap, never inside the label's native hit or drawing area.
                    if(!SystemInformation.HighContrast && extra>0 && (license && line.Font==sceneFont || line.Font==captionFont)){
                        int allowance=license && line.Font==sceneFont?1:3;
                        extra-=Math.Min(Px(allowance),Math.Max(0,single-box)*(measured/single-1));
                    }
                    y+=Math.Max(box+extra,detail?.Height??0);
                }
                // Leave the trailing inset outside the scrollable child. Otherwise
                // showing the vertical scrollbar also creates a horizontal range.
                column.Size=new Size(width+Px(22),y+Px(24));
                column.ResumeLayout(true);
            }
            viewport.ClientSizeChanged+=(_,_)=>Reflow();
            Reflow();
            viewport.Controls.Add(column);
            if(unifiedTitle)articleBack.Select();
        }

        void Build(JsonElement[] groups, bool editLayout)
        {
            var focus = fields.FirstOrDefault(kv => kv.Value.ContainsFocus).Key ?? "theme";
            int top = -scroll.AutoScrollPosition.Y;
            if (editing != editLayout) {
                editing = editLayout;
                if (editing) rootScroll = top;
                top = editing ? 0 : rootScroll;
                focus = editing ? "templates" : "action.custom";
            }
            scroll.SuspendLayout();
            try {
                scroll.AutoScrollPosition = Point.Empty;
                fields.Clear();
                while (scroll.Controls.Count > 0) scroll.Controls[0].Dispose();
                int Px(int n) => LogicalToDeviceUnits(n);
                int y = Px(20), margin = Px(20);
                int width = scroll.ClientSize.Width - 2 * margin;
                foreach (var group in groups) {
                    var caption = new Label {
                        Text = group.GetProperty("label").GetString(), Font = heading ?? Font, AutoSize = true,
                        Location = new Point(margin+Px(10), y), UseMnemonic = false
                    };
                    scroll.Controls.Add(caption);
                    y += Px(26);
                    var rows=group.GetProperty("rows");
                    int rowIndex=0;
                    foreach (var row in rows.EnumerateArray()) {
                        var key = row.GetProperty("key").GetString()!;
                        var label = row.GetProperty("label").GetString()!;
                        bool navigation = key is "quickAccess" or "action.custom" or "action.aboutApp"
                            or "action.privacyTitle" or "action.licenseTitle";
                        int height = key switch {
                            "scene"=>66, "quickAccess"=>58, "action.custom" or "action.aboutApp" or "action.privacyTitle" or "action.licenseTitle"=>48, "fontScale"=>58,
                            _=>editLayout?46:37
                        };
                        var line = new Panel { Bounds = new Rectangle(margin, y, width, Px(height)),
                            Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
                        RoundCorners(line,12,rowIndex==0,rowIndex==rows.GetArrayLength()-1);
                        rowIndex++;
                        Control control;
                        switch (row.GetProperty("kind").GetString()) {
                            case "segments":
                                line.Padding=new Padding(Px(10),Px(10),Px(10),Px(6));
                                control = Scenes(row, key);
                                break;
                            case "slider":
                                var percent = new Label { Width = Px(54), Height = Px(30), Left = width - Px(64),
                                    Anchor = AnchorStyles.Top | AnchorStyles.Right, TextAlign = ContentAlignment.MiddleRight };
                                line.Controls.Add(percent);
                                var slider = new TrackBar { Minimum = 0, Maximum = row.GetProperty("options").GetArrayLength() - 1,
                                    Tag = percent, LargeChange = 1, Width = Px(252), TickStyle = TickStyle.BottomRight,
                                    AutoSize = false, Height = Px(26) };
                                slider.ValueChanged += (_, _) => { if (!updating) notify(key, slider.Value); };
                                control = slider;
                                break;
                            case "choice":
                                var combo = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = Px(184),
                                    FlatStyle = SystemInformation.HighContrast?FlatStyle.Standard:FlatStyle.Flat };
                                if (!SystemInformation.HighContrast) {
                                    // 仅把收起时的当前值靠右。展开后的菜单保持系统的选中、焦点和阅读顺序。
                                    combo.DrawMode = DrawMode.OwnerDrawFixed;
                                    combo.ItemHeight = Font.Height + Px(2);
                                    combo.DrawItem += (_, e) => {
                                        if (e.Index < 0) return;
                                        bool current = e.State.HasFlag(DrawItemState.ComboBoxEdit);
                                        // 收起时系统也会给当前项加选区色，保留键盘焦点框即可。
                                        if (current) {
                                            using var fill = new SolidBrush(combo.BackColor);
                                            e.Graphics.FillRectangle(fill, e.Bounds);
                                        } else e.DrawBackground();
                                        var format = TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix |
                                            TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis |
                                            (current ? TextFormatFlags.Right : TextFormatFlags.Left);
                                        TextRenderer.DrawText(e.Graphics, combo.GetItemText(combo.Items[e.Index]),
                                            combo.Font, e.Bounds, current ? combo.ForeColor : e.ForeColor, format);
                                        e.DrawFocusRectangle();
                                    };
                                }
                                foreach (var opt in row.GetProperty("options").EnumerateArray()) combo.Items.Add(opt.GetString()!);
                                combo.SelectedIndexChanged += (_, _) => { if (!updating) notify(key, combo.SelectedIndex); };
                                control = combo;
                                break;
                            case "toggle":
                                var toggle = new CheckBox { AutoSize = true };
                                toggle.CheckedChanged += (_, _) => { if (!updating) notify(key, toggle.Checked); };
                                control = toggle;
                                break;
                            case "routes":
                            case "action":
                                var button = new Button { Text = "›", Size = new Size(Px(36), Px(30)), FlatStyle = FlatStyle.Flat };
                                button.FlatAppearance.BorderSize = 0;
                                if (row.TryGetProperty("options", out var routes)) {
                                    var menu = new ContextMenuStrip { ShowImageMargin = false };
                                    foreach (var route in routes.EnumerateArray()) {
                                        int index = menu.Items.Count;
                                        menu.Items.Add(route.GetString(), null, (_, _) => notify(key, index));
                                    }
                                    button.Disposed += (_, _) => menu.Dispose();
                                    button.Click += (_, _) => menu.Show(button, new Point(0, button.Height));
                                } else button.Click += (_, _) => notify(key, null);
                                if(navigation){
                                    if(key=="quickAccess")line.Padding=new Padding(0,0,0,Px(10));
                                    NavigationButton(button,key,label,row.TryGetProperty("hint",out var hint)?hint.GetString():null);
                                }
                                control = button;
                                break;
                            default:
                                control = new Label { Width = Px(176), TextAlign = ContentAlignment.MiddleRight, UseMnemonic = false };
                                break;
                        }
                        fields[key] = control;
                        control.AccessibleName = label;
                        control.Name = key;
                        line.Controls.Add(control);
                        scroll.Controls.Add(line);
                        y += line.Height + (key=="scene" || rowIndex==rows.GetArrayLength()?0:1);
                        if (control is TableLayoutPanel || navigation) continue;
                        control.Anchor = AnchorStyles.Top | AnchorStyles.Right;
                        control.Location = new Point(width - control.Width - Px(10), control is TrackBar?Px(29):(line.Height - control.Height) / 2);
                        var title = new Label { Text = label, UseMnemonic = false, AutoEllipsis = true,
                            TextAlign = ContentAlignment.MiddleLeft,
                            Bounds = new Rectangle(Px(10), 0, control.Left - Px(18), line.Height),
                            Anchor = AnchorStyles.Left | AnchorStyles.Top | AnchorStyles.Right };
                        if (control is Button btn) title.Click += (_, _) => btn.PerformClick();
                        if (control is CheckBox check) title.Click += (_, _) => check.Checked = !check.Checked;
                        if (control is TrackBar) title.Size = new Size(width-Px(84),Px(30));
                        line.Controls.Add(title);
                        if (row.TryGetProperty("route", out var routeSpec)) AddRouteControls(line, title, routeSpec);
                    }
                    var help = group.GetProperty("help").GetString();
                    if (!string.IsNullOrEmpty(help)) {
                        var note = new Label { Text = help, UseMnemonic = false, AutoSize = true,
                            MaximumSize = new Size(width - Px(26), 0), Location = new Point(margin, y + Px(6)) };
                        scroll.Controls.Add(note);
                        y += note.PreferredHeight + Px(8);
                    }
                    y += Px(30);
                }
            } finally { scroll.ResumeLayout(true); }
            if (fields.TryGetValue(focus, out var field)) field.Select();
            scroll.AutoScrollPosition = new Point(0, top);
        }
    }
}
