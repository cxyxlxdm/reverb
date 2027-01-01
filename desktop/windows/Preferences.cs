using System.Text.Json;

sealed partial class Reverb
{
    PreferencesWindow? preferences;

    void PreferenceEvent(string key, object? value)
    {
        if (!consent || IsDisposed || Disposing || view.IsDisposed || view.CoreWebView2.Source != page) return;
        view.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(new { preference = new { key, value } }));
    }

    string ShowPreferences(string data)
    {
        if (data == "close") {
            preferences?.Close();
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
        if (create) panel.Show(this);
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

    sealed class PreferencesWindow : Form
    {
        readonly Action<string, object?> notify;
        readonly Panel scroll = new() { AutoScroll = true, Dock = DockStyle.Fill };
        readonly Dictionary<string, Control> fields = new();
        readonly Font heading;
        bool updating;
        string? signature;

        public PreferencesWindow(Action<string, object?> send)
        {
            notify = send;
            heading = new Font(Font, FontStyle.Bold);
            StartPosition = FormStartPosition.CenterParent;
            ShowInTaskbar = false;
            AutoScaleMode = AutoScaleMode.Dpi;
            MinimumSize = SizeFromClientSize(new Size(460, 560));
            ClientSize = new Size(520, 620);
            Controls.Add(scroll);
            FormClosed += (_, _) => heading.Dispose();
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys key)
        {
            if (key == Keys.Escape || key == (Keys.Control | Keys.W)) {
                if (ActiveControl is ComboBox combo && combo.DroppedDown) combo.DroppedDown = false;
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
                .Select(r => r.GetProperty("label").GetString())));
            updating = true;
            try {
                if (layout != signature) {
                    Build(groups);
                    signature = layout;
                }
                bool dark = spec.GetProperty("dark").GetBoolean();
                BackColor = dark ? Color.FromArgb(36, 36, 36) : Color.FromArgb(245, 245, 245);
                ForeColor = dark ? Color.WhiteSmoke : Color.FromArgb(32, 32, 32);
                var card = dark ? Color.FromArgb(50, 50, 50) : Color.White;
                foreach (var group in groups) {
                    foreach (var row in group.GetProperty("rows").EnumerateArray()) {
                        var field = fields[row.GetProperty("key").GetString()!];
                        field.Parent!.BackColor = card;
                        switch (field) {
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

        void Build(JsonElement[] groups)
        {
            var focus = fields.FirstOrDefault(kv => kv.Value.ContainsFocus).Key ?? "theme";
            int top = -scroll.AutoScrollPosition.Y;
            scroll.SuspendLayout();
            try {
                scroll.AutoScrollPosition = Point.Empty;
                fields.Clear();
                while (scroll.Controls.Count > 0) scroll.Controls[0].Dispose();
                int Px(int n) => LogicalToDeviceUnits(n);
                int y = Px(18), margin = Px(18);
                int width = scroll.ClientSize.Width - 2 * margin - (scroll.VerticalScroll.Visible ? 0 : SystemInformation.VerticalScrollBarWidth);
                foreach (var group in groups) {
                    var caption = new Label {
                        Text = group.GetProperty("label").GetString(), Font = heading, AutoSize = true,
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
                            case "action":
                                var button = new Button { Text = "›", Size = new Size(Px(36), Px(30)), FlatStyle = FlatStyle.Flat };
                                button.FlatAppearance.BorderSize = 0;
                                button.Click += (_, _) => notify(key, null);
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
                        control.Anchor = AnchorStyles.Top | AnchorStyles.Right;
                        control.Location = new Point(width - control.Width - Px(14), (line.Height - control.Height) / 2);
                        var title = new Label { Text = label, UseMnemonic = false, AutoEllipsis = true,
                            TextAlign = ContentAlignment.MiddleLeft,
                            Bounds = new Rectangle(Px(14), 0, control.Left - Px(22), line.Height),
                            Anchor = AnchorStyles.Left | AnchorStyles.Top | AnchorStyles.Right };
                        if (control is Button btn) title.Click += (_, _) => btn.PerformClick();
                        if (control is CheckBox check) title.Click += (_, _) => check.Checked = !check.Checked;
                        line.Controls.Add(title);
                        scroll.Controls.Add(line);
                        y += line.Height + 1;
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
