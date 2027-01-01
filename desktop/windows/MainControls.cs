using System.Text.Json;

sealed partial class Reverb
{
    // Each control belongs to a single element in the packaged library. Nothing
    // is mounted on the provider WebView or allowed to receive provider messages.
    sealed class MainField(Control control, string kind)
    {
        public Control Widget { get; } = control;
        public string Kind { get; } = kind;
        public int Revision;
        public Font? Font;
        public bool Tracking;
    }

    readonly Dictionary<int, MainField> mainFields = new();
    bool updatingControls;

    void SendControl(int id, string action, object? value = null)
    {
        if (updatingControls || !consent || IsDisposed || Disposing || view.IsDisposed ||
            sitePanel is { Visible: true } || view.CoreWebView2.Source != page ||
            !mainFields.TryGetValue(id, out var field)) return;
        var control = new { id, @event = action, value, revision = field.Revision };
        view.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(new { control }));
    }

    void RemoveField(int id)
    {
        var field = mainFields[id];
        mainFields.Remove(id);
        if (field.Widget.ContainsFocus && !view.IsDisposed && !Disposing) view.Focus();
        field.Widget.Dispose();
        field.Font?.Dispose();
    }

    MainField CreateField(int id, string kind, JsonElement spec)
    {
        Control widget;
        if (kind == "media") {
            widget = new MediaCell((evt,value) => SendControl(id,evt,value));
        } else if (kind == "search") {
            widget = new TextBox { BorderStyle = BorderStyle.None, MaxLength = spec.GetProperty("limit").GetInt32() };
        } else if (kind == "choice") {
            widget = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, IntegralHeight = true };
        } else if (kind == "range") {
            widget = new TrackBar { TickStyle = TickStyle.None, Minimum = 0, AutoSize = false };
        } else {
            var button = new Button { FlatStyle = FlatStyle.Flat, UseMnemonic = false, AutoEllipsis = true,
                TextAlign = kind == "side" ? ContentAlignment.MiddleLeft : ContentAlignment.MiddleCenter };
            button.FlatAppearance.BorderSize = 0;
            widget = button;
        }
        var field = new MainField(widget, kind);
        switch (widget) {
            case MediaCell: break;
            case TextBox input:
                input.GotFocus += (_, _) => SendControl(id, "focus");
                input.TextChanged += (_, _) => {
                    if (!updatingControls) { field.Revision++; SendControl(id, "input", input.Text); }
                };
                input.KeyDown += (_, e) => {
                    if (e.KeyCode != Keys.Enter) return;
                    e.SuppressKeyPress = true;
                    SendControl(id, "enter", input.Text);
                };
                break;
            case ComboBox menu:
                menu.SelectionChangeCommitted += (_, _) => SendControl(id, "choose", menu.SelectedIndex);
                break;
            case TrackBar slider:
                slider.MouseDown += (_, _) => field.Tracking = true;
                slider.MouseUp += (_, _) => { field.Tracking = false; SendControl(id, "choose", slider.Value); };
                slider.Scroll += (_, _) => { if (!field.Tracking && !slider.Capture) SendControl(id, "choose", slider.Value); };
                break;
            default:
                widget.Click += (_, _) => SendControl(id, "click");
                break;
        }
        if (widget is not TrackBar) widget.MouseWheel += (_, e) => SendControl(id, "scroll", -e.Delta / 2);
        Controls.Add(widget);
        widget.BringToFront();
        return field;
    }

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        var field = mainFields.FirstOrDefault(kv => kv.Value.Widget.ContainsFocus);
        if (field.Value != null && field.Value.Widget is not ComboBox { DroppedDown: true }) {
            var key = keyData & Keys.KeyCode;
            if ((keyData & Keys.Modifiers) == Keys.Control) {
                string? code = key == Keys.Oemcomma ? "," : key == Keys.F ? "f" :
                    (int)key >= 49 && (int)key <= 53 ? ((char)key).ToString() : null;
                if (code != null) { SendControl(field.Key, "shortcut", code); return true; }
            }
            if (keyData == Keys.Escape) { view.Focus(); SendControl(field.Key, "escape"); return true; }
            if (field.Value.Widget is Button and not MediaCell && keyData is Keys.Left or Keys.Up or Keys.Right or Keys.Down) {
                SendControl(field.Key, "arrow", keyData is Keys.Left or Keys.Up ? -1 : 1);
                return true;
            }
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
        Color Tint(int percent) {
            int Mix(int a, int b) => (a * (100 - percent) + b * percent) / 100;
            return Color.FromArgb(Mix(toolbar.R,ink.R), Mix(toolbar.G,ink.G), Mix(toolbar.B,ink.B));
        }
        int Px(int n) => (int)Math.Round(n * view.DeviceDpi / 96.0 * view.ZoomFactor);
        updatingControls = true;
        SuspendLayout();
        try {
            foreach (int id in mainFields.Keys.Except(wanted).ToArray()) RemoveField(id);
            foreach (var item in items) {
                int id = item.GetProperty("id").GetInt32();
                string kind = item.GetProperty("kind").GetString()!;
                if (!mainFields.TryGetValue(id, out var field))
                    field = mainFields[id] = CreateField(id, kind, item);
                var w = field.Widget;
                int Read(string key) => item.GetProperty(key).GetInt32();
                string TextOf(string key) => item.GetProperty(key).GetString()!;
                bool selected = item.GetProperty("selected").GetBoolean();
                var fontStyle = selected ? FontStyle.Bold : FontStyle.Regular;
                int size = Math.Max(8, Px(Read("size")));
                if (field.Font == null || field.Font.Size != size || field.Font.Style != fontStyle) {
                    var old = field.Font;
                    w.Font = field.Font = new Font(Font.FontFamily, size, fontStyle, GraphicsUnit.Pixel);
                    old?.Dispose();
                }
                w.Enabled = !item.GetProperty("disabled").GetBoolean();
                w.AccessibleName = TextOf("label");
                w.ForeColor = kind == "music" ? selected ? accent : Palette("muted") : ink;
                w.BackColor = kind switch {
                    "side" => selected ? Tint(10) : toolbar,
                    "segment" => selected ? panel : Tint(5),
                    "search" => panel,
                    _ => paper
                };
                int width = Px(Read("w")), height = Px(Read("h")), y = Px(Read("y"));
                switch (w) {
                    case MediaCell cell:
                        cell.UpdateCell(item,ink,accent,Palette("fill"),Palette("muted"),item.GetProperty("bar").GetBoolean() ?
                            toolbar : item.GetProperty("resume").GetBoolean() ? panel : paper,thumbnails);
                        break;
                    case TextBox input:
                        input.PlaceholderText = TextOf("placeholder");
                        if (field.Revision <= Read("revision") && input.Text != TextOf("value")) {
                            field.Revision = Read("revision");
                            input.Text = TextOf("value");
                            input.SelectionStart = input.TextLength;
                        }
                        height = input.PreferredHeight;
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
                        w.Text = w.AccessibleName;
                        break;
                }
                w.SetBounds(Px(Read("x")), y + (Px(Read("h"))-height)/2, width, height);
                if (item.GetProperty("focus").GetBoolean() && !w.Focused && ContainsFocus) w.Focus();
            }
            sitePanel?.BringToFront();
        } catch {
            foreach (int id in mainFields.Keys.ToArray()) RemoveField(id);
            throw;
        } finally {
            ResumeLayout();
            updatingControls = false;
        }
        return mainFields.Count.ToString();
    }

    // WebView2's capture excludes sibling HWNDs. Include their actual rendered
    // bitmaps when an isolated, non-interactive ARM runner captures the window.
    async Task CaptureMain(Stream file)
    {
        using var image = new MemoryStream();
        await view.CoreWebView2.CapturePreviewAsync(Microsoft.Web.WebView2.Core.CoreWebView2CapturePreviewImageFormat.Png, image);
        image.Position = 0;
        using var bitmap = new Bitmap(image);
        using (var graphics = Graphics.FromImage(bitmap)) {
            foreach (var field in mainFields.Values) {
                var w = field.Widget;
                if (!w.Visible || w.Width == 0 || w.Height == 0) continue;
                using var part = new Bitmap(w.Width, w.Height);
                w.DrawToBitmap(part, new Rectangle(Point.Empty, w.Size));
                graphics.DrawImageUnscaled(part, w.Location);
            }
        }
        bitmap.Save(file, System.Drawing.Imaging.ImageFormat.Png);
    }
}
