using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using System.Text.Json;

sealed partial class Reverb : Form
{
    readonly WebView2 view = new() { Dock = DockStyle.Fill };
    readonly string page = new Uri(Path.Combine(AppContext.BaseDirectory, "ui", "index.html")).AbsoluteUri;
    readonly string home = Path.Combine(Environment.GetEnvironmentVariable("REVERB_TEST_PROFILE") ?? Environment.GetFolderPath(
        Environment.SpecialFolder.LocalApplicationData), "Reverb", "Desktop");
    readonly HttpClient client = new(new HttpClientHandler {
        AutomaticDecompression = System.Net.DecompressionMethods.All,
        UseCookies = false, MaxAutomaticRedirections = 5
    }) { Timeout = TimeSpan.FromSeconds(20), MaxResponseContentBufferSize = 16 << 20 };
    bool consent;

    [STAThread]
    static void Main()
    {
        using var instance = new Mutex(true, "Local\\ReverbDesktopPreview", out bool first);
        if (!first) return;
        ApplicationConfiguration.Initialize();
        Application.Run(new Reverb());
    }

    Reverb()
    {
        client.DefaultRequestHeaders.UserAgent.ParseAdd("Reverb/0.7");
        Text = "Reverb";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        MinimumSize = SizeFromClientSize(new Size(760, 560));
        ClientSize = new Size(1240, 860);
        StartPosition = FormStartPosition.CenterScreen;
        Controls.Add(view);
        Shown += Start;
        FormClosed += (_, _) => { challenges.Clear(); StopNative(); offline?.Cancel(); peer?.Dispose(); client.Dispose(); };
    }

    async void Start(object? sender, EventArgs e)
    {
        // H368：工作区不含任务栏，还要给标题栏和缩放后的边框留空间。
        var area = Screen.FromControl(this).WorkingArea;
        int width = Math.Min(Width, area.Width - 16);
        int height = Math.Min(Height, area.Height - 16);
        MinimumSize = new Size(Math.Min(MinimumSize.Width, width), Math.Min(MinimumSize.Height, height));
        SetBounds(area.Left + (area.Width - width) / 2, area.Top + (area.Height - height) / 2, width, height);
        try {
            Directory.CreateDirectory(Media);
            foreach (var partial in Directory.EnumerateFiles(Media, "*.part")) File.Delete(partial);
            view.CreationProperties = new CoreWebView2CreationProperties {
                // A native row click is not a DOM gesture. Only the locked local
                // page uses this environment. Provider windows have separate profiles.
                AdditionalBrowserArguments = "--autoplay-policy=no-user-gesture-required",
                UserDataFolder = Path.Combine(home, "WebView"), IsInPrivateModeEnabled = true
            };
            await view.EnsureCoreWebView2Async();
            var browser = view.CoreWebView2;
            browser.Settings.AreDevToolsEnabled = false;
            browser.Settings.AreDefaultContextMenusEnabled = false;
            browser.Settings.IsPasswordAutosaveEnabled = false;
            browser.Settings.IsGeneralAutofillEnabled = false;
            browser.NavigationStarting += (_, args) => args.Cancel = args.Uri != page;
            browser.NewWindowRequested += (_, args) => args.Handled = true;
            browser.PermissionRequested += (_, args) => args.State = CoreWebView2PermissionState.Deny;
            browser.DownloadStarting += (_, args) => args.Cancel = true;
            browser.DocumentTitleChanged += (_, _) => Text = browser.DocumentTitle;
            // H369：无桌面焦点的 ARM 测试机只操作隔离配置中的本地页面，不监听调试端口。
            if (Environment.GetEnvironmentVariable("REVERB_TEST_PROFILE") != null &&
                Environment.GetEnvironmentVariable("REVERB_TEST_VIEW") == "1")
                browser.DocumentTitleChanged += TestView;
            browser.WebMessageReceived += Message;
            browser.Navigate(page);
        } catch (Exception error) {
            MessageBox.Show(error.Message, "Reverb · Microsoft Edge WebView2");
            Close();
        }
    }

    async void TestView(object? sender, object args)
    {
        var browser = view.CoreWebView2;
        if (browser.Source != page) return;
        try {
            if (browser.DocumentTitle == "TEST-ENTER") {
                await browser.CallDevToolsProtocolMethodAsync("Runtime.evaluate",
                    """{"expression":"document.activeElement.click()","userGesture":true}""");
            } else if (browser.DocumentTitle.StartsWith("TEST-PASS") || browser.DocumentTitle.StartsWith("TEST-FAIL")) {
                await Task.Delay(300);
                using (var file = File.Create(Path.Combine(home, "capture.tmp"))) {
                    if (preferences is { Visible: true } panel && browser.DocumentTitle == "TEST-PASS preferences") {
                        using var bitmap = new Bitmap(panel.Width, panel.Height);
                        panel.DrawToBitmap(bitmap, new Rectangle(0, 0, panel.Width, panel.Height));
                        bitmap.Save(file, System.Drawing.Imaging.ImageFormat.Png);
                    } else await CaptureMain(file);
                }
                File.Move(Path.Combine(home, "capture.tmp"), Path.Combine(home, "capture.png"), true);
            }
        } catch (Exception error) {
            Text = "TEST-FAIL " + error.Message;
        }
    }

    async Task<string> ItemMenu(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var spec = doc.RootElement;
        var items = spec.GetProperty("items");
        if (items.GetArrayLength() is < 1 or > 64) throw new ArgumentException();
        using var menu = new ContextMenuStrip { ShowImageMargin = false };
        foreach (var item in items.EnumerateArray()) {
            var title = item.GetString()!.Replace("&", "&&");
            menu.Items.Add(title);
        }
        var result = new TaskCompletionSource<string>(TaskCreationOptions.RunContinuationsAsynchronously);
        menu.ItemClicked += (_, e) => result.TrySetResult(menu.Items.IndexOf(e.ClickedItem!).ToString());
        menu.Closed += (_, _) => result.TrySetResult("");
        int Offset(string key) => (int)Math.Round(spec.GetProperty(key).GetInt32() * view.DeviceDpi / 96.0 * view.ZoomFactor);
        menu.Show(view, new Point(Offset("x"), Offset("y")));
        return await result.Task;
    }

    async void Message(object? sender, CoreWebView2WebMessageReceivedEventArgs e)
    {
        if (e.Source != page) return;
        int id = 0;
        string? value = null;
        var file = Path.Combine(home, "library-v1.json");
        try {
            using var request = JsonDocument.Parse(e.TryGetWebMessageAsString());
            var root = request.RootElement;
            id = root.GetProperty("id").GetInt32();
            var data = root.GetProperty("data").GetString()!;
            switch (root.GetProperty("op").GetString()) {
                case "quit":
                    Close();
                    return;
                case "load":
                    value = File.Exists(file) ? File.ReadAllText(file) : "{}";
                    using (var doc = JsonDocument.Parse(value)) {
                        allowArt = ArtworkEnabled(doc.RootElement);
                        consent = doc.RootElement.TryGetProperty("consent", out var flag) && flag.GetInt32() == 1;
                    }
                    break;
                case "save":
                    // 同一窗口的写入顺序必须和用户操作顺序一致，避免旧进度覆盖新进度。
                    using (var doc = JsonDocument.Parse(data)) {
                        bool accepted = doc.RootElement.GetProperty("consent").GetInt32() == 1;
                        if (!accepted) {
                            challenges.Clear();
                            Accounts.Forget("bilibili");
                            Accounts.Forget("netease");
                        }
                        File.WriteAllText(file + ".tmp", data);
                        File.Move(file + ".tmp", file, true);
                        consent = accepted;
                        allowArt = accepted && ArtworkEnabled(doc.RootElement);
                        if (!allowArt) thumbnails.Clear();
                        if (!consent) { foreach (int field in mainFields.Keys.ToArray()) RemoveField(field); preferences?.Close(); DismissSite(true); StopNative(); offline?.Cancel(); peer?.Dispose(); peer = null; }
                    }
                    value = "ok";
                    break;
                case "cover" when consent && allowArt:
                    value = await LoadArtwork(data);
                    break;
                case "controls" when consent:
                    value = ApplyControls(data);
                    break;
                case "contextMenu" when consent:
                    value = await ItemMenu(data);
                    break;
                case "preferences" when consent:
                    value = ShowPreferences(data);
                    break;
                case "importBackup" when consent:
                    value = ReadBackup(data);
                    break;
                case "download" when consent:
                    value = JsonSerializer.Serialize(await StoreAudio(data, false));
                    break;
                case "music" when consent:
                    value = await ImportAudio();
                    break;
                case "files" when consent:
                    value = JsonSerializer.Serialize(Directory.EnumerateFiles(Media)
                        .Where(p => AudioFormats.Contains(Path.GetExtension(p)) && !File.GetAttributes(p).HasFlag(FileAttributes.ReparsePoint))
                        .ToDictionary(p => Path.GetFileName(p), p => new Uri(p).AbsoluteUri));
                    break;
                case "delete" when consent:
                    File.Delete(MediaFile(data));
                    value = "ok";
                    break;
                case "playback" when consent:
                    value = await Playback(data);
                    break;
                case "login" when consent:
                    value = await Login(data);
                    break;
                case "website" when consent:
                    value = await Website(data);
                    break;
                case "catalog" when consent:
                    value = await Catalog(data);
                    break;
                case "browser" when consent:
                    if (!System.Text.RegularExpressions.Regex.IsMatch(data,
                        @"\Ahttps://(?:github\.com/cxyxlxdm/reverb/releases/tag/desktop-v\d+\.\d+\.\d+(?:-preview\.\d+)?|www\.bilibili\.com/video/BV[A-Za-z0-9]{10}|search\.bilibili\.com/all\?keyword=[^\s]+|music\.163\.com/\#/search/m/\?s=[^\s]+)\z")) break;
                    System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(data) { UseShellExecute = true });
                    value = "ok";
                    break;
                case "offline" when consent:
                    value = await Offline(data);
                    break;
                case "asset" when consent:
                    value = System.Runtime.InteropServices.RuntimeInformation.ProcessArchitecture == System.Runtime.InteropServices.Architecture.Arm64 ?
                        "Reverb-Windows-arm64.zip" : "Reverb-Windows-x64.zip";
                    break;
                case "cast" when consent:
                    value = await Cast(data);
                    break;
                case "peer" when consent:
                    value = await Pair(data);
                    break;
                case "reading" when consent:
                    value = Reading(data);
                    break;
                case "export" when consent:
                    value = Export(data);
                    break;
                case "feed" when consent:
                    var url = new Uri(data);
                    if (url.Scheme is not ("https" or "http") || url.UserInfo.Length != 0) break;
                    using (var response = await client.GetAsync(url)) {
                        response.EnsureSuccessStatusCode();
                        var bytes = await response.Content.ReadAsByteArrayAsync();
                        value = JsonSerializer.Serialize(new {
                            url = response.RequestMessage!.RequestUri!.AbsoluteUri,
                            body = Convert.ToBase64String(bytes)
                        });
                    }
                    break;
            }
        } catch (Exception) { value = null; }
        if (!IsDisposed && !view.IsDisposed)
            view.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(new { id, value }));
    }
}
