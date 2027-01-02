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
        Font? heading,body;
        bool updating, editing;
        int rootScroll;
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
            FormClosed += (_, _) => { heading?.Dispose(); body?.Dispose(); };
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys key)
        {
            if (key == Keys.Escape || key == (Keys.Control | Keys.W)) {
                if (ActiveControl is ComboBox combo && combo.DroppedDown) combo.DroppedDown = false;
                else if (editing && key == Keys.Escape) notify("cancel", null);
                else Close();
                return true;
            }
            return base.ProcessCmdKey(ref msg, key);
        }

        public void Apply(JsonElement spec)
        {
            Text = spec.GetProperty("title").GetString();
            var groups = spec.GetProperty("groups").EnumerateArray().ToArray();
            string layout = JsonSerializer.Serialize(groups.Select(g => g.GetProperty("rows").EnumerateArray()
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
                    signature=null;
                    oldBody?.Dispose();
                    oldHeading?.Dispose();
                }
                if (layout != signature) {
                    Build(groups, spec.GetProperty("editing").GetBoolean());
                    signature = layout;
                }
                bool dark = spec.GetProperty("dark").GetBoolean();
                BackColor = dark ? Color.FromArgb(36, 36, 36) : Color.FromArgb(245, 245, 245);
                ForeColor = dark ? Color.WhiteSmoke : Color.FromArgb(32, 32, 32);
                var labels=spec.GetProperty("windowLabels");
                SetTitleControls(this,true,BackColor,i=>labels[i].GetString()!);
                var card = dark ? Color.FromArgb(50, 50, 50) : Color.White;
                var accent = ColorTranslator.FromHtml(spec.GetProperty("accent").GetString()!);
                foreach (var group in groups) {
                    foreach (var row in group.GetProperty("rows").EnumerateArray()) {
                        var field = fields[row.GetProperty("key").GetString()!];
                        field.Parent!.BackColor = card;
                        switch (field) {
                            case TrackBar slider:
                                slider.Value = row.GetProperty("value").GetInt32();
                                slider.BackColor = card;
                                ((Label)slider.Tag!).Text = row.GetProperty("options")[slider.Value].GetString();
                                break;
                            case TableLayoutPanel segments:
                                int selected = row.GetProperty("value").GetInt32();
                                foreach (RadioButton b in segments.Controls) {
                                    b.Checked = b.TabIndex == selected;
                                    b.TabStop = b.Checked;
                                    b.FlatAppearance.CheckedBackColor = Color.FromArgb(
                                        (card.R * 4 + accent.R) / 5, (card.G * 4 + accent.G) / 5, (card.B * 4 + accent.B) / 5);
                                    b.ForeColor = b.Checked && !dark ? accent : ForeColor;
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
            var strip = new TableLayoutPanel { RowCount = 1, ColumnCount = choices.Length, Dock = DockStyle.Fill };
            foreach (var name in choices) {
                int index = strip.Controls.Count;
                strip.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100f / choices.Length));
                var option = new RadioButton { Text = name, Appearance = Appearance.Button, TabIndex = index,
                    FlatStyle = FlatStyle.Flat, AutoCheck = false, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleCenter };
                option.FlatAppearance.BorderSize = 0;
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
                int y = Px(18), margin = Px(18);
                int width = scroll.ClientSize.Width - 2 * margin;
                foreach (var group in groups) {
                    var caption = new Label {
                        Text = group.GetProperty("label").GetString(), Font = heading ?? Font, AutoSize = true,
                        Location = new Point(margin, y), UseMnemonic = false
                    };
                    scroll.Controls.Add(caption);
                    y += Px(27);
                    foreach (var row in group.GetProperty("rows").EnumerateArray()) {
                        var key = row.GetProperty("key").GetString()!;
                        var label = row.GetProperty("label").GetString()!;
                        var line = new Panel { Bounds = new Rectangle(margin, y, width, Px(46)),
                            Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
                        Control control;
                        switch (row.GetProperty("kind").GetString()) {
                            case "segments":
                                control = Scenes(row, key);
                                break;
                            case "slider":
                                var percent = new Label { Width = Px(47), Height = line.Height, Left = width - Px(242),
                                    Anchor = AnchorStyles.Top | AnchorStyles.Right, TextAlign = ContentAlignment.MiddleRight };
                                line.Controls.Add(percent);
                                var slider = new TrackBar { Minimum = 0, Maximum = row.GetProperty("options").GetArrayLength() - 1,
                                    Tag = percent, LargeChange = 1, Width = Px(176), TickStyle = TickStyle.None,
                                    AutoSize = false, Height = Px(26) };
                                slider.ValueChanged += (_, _) => { if (!updating) notify(key, slider.Value); };
                                control = slider;
                                break;
                            case "choice":
                                var combo = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = Px(184) };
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
                        y += line.Height + 1;
                        if (control is TableLayoutPanel) continue;
                        control.Anchor = AnchorStyles.Top | AnchorStyles.Right;
                        control.Location = new Point(width - control.Width - Px(14), (line.Height - control.Height) / 2);
                        var title = new Label { Text = label, UseMnemonic = false, AutoEllipsis = true,
                            TextAlign = ContentAlignment.MiddleLeft,
                            Bounds = new Rectangle(Px(14), 0, control.Left - Px(22), line.Height),
                            Anchor = AnchorStyles.Left | AnchorStyles.Top | AnchorStyles.Right };
                        if (control is Button btn) title.Click += (_, _) => btn.PerformClick();
                        if (control is CheckBox check) title.Click += (_, _) => check.Checked = !check.Checked;
                        if (control is TrackBar) title.Width -= Px(52);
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
                    y += Px(18);
                }
            } finally { scroll.ResumeLayout(true); }
            if (fields.TryGetValue(focus, out var field)) field.Select();
            scroll.AutoScrollPosition = new Point(0, top);
        }
    }
}
