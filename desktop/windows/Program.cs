using System.Diagnostics;
using System.Text;
using System.Xml.Linq;
using System.Text.Json;

sealed partial class Reverb : Form
{
    readonly Panel view = new Scene { Dock = DockStyle.Fill, TabStop = true };
    Process? model;
    // Windows pipes can block both endpoints if a large frame and a save
    // cross in flight. Drain replies in FIFO order off the window thread.
    readonly System.Threading.Channels.Channel<string> replies =
        System.Threading.Channels.Channel.CreateUnbounded<string>();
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
        if (Environment.GetEnvironmentVariable("REVERB_TEST_PROFILE") is string root) {
            Application.ThreadException+=(_,e)=>{
                File.AppendAllText(Path.Combine(root,"native-errors.txt"),e.Exception.ToString());
                Application.Exit();
            };
        }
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
        FormClosed += (_, _) => { replies.Writer.TryComplete(); if (model is {HasExited:false}) model.Kill(); motion.Stop(); challenges.Clear(); StopNative(); offline?.Cancel(); peer?.Dispose(); client.Dispose(); };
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
            var info = new ProcessStartInfo(Path.Combine(AppContext.BaseDirectory,"node.exe")) {
                CreateNoWindow=true, UseShellExecute=false, RedirectStandardOutput=true, RedirectStandardInput=true,
                StandardOutputEncoding=new UTF8Encoding(false), StandardInputEncoding=new UTF8Encoding(false)
            };
            foreach (var key in info.Environment.Keys.Where(k=>k.StartsWith("NODE_",StringComparison.OrdinalIgnoreCase)).ToArray())
                info.Environment.Remove(key);
            info.ArgumentList.Add(Path.Combine(AppContext.BaseDirectory,"ui","model.cjs"));
            info.ArgumentList.Add(System.Globalization.CultureInfo.CurrentUICulture.Name);
            model=Process.Start(info)!;
            model.StandardInput.AutoFlush=true;
            var sink=model.StandardInput;
            _=Task.Run(async()=>{
                try {
                    await foreach (var line in replies.Reader.ReadAllAsync())
                        await sink.WriteLineAsync(line);
                } catch (IOException) { /* The child exited. Its stdout signals closure. */ }
            });
            InitLayoutHost();
            while (await model.StandardOutput.ReadLineAsync() is string line && !IsDisposed)
                Message(line);
            if (!IsDisposed) Close();
        } catch (Exception error) {
            if (!IsDisposed) {
                if(Environment.GetEnvironmentVariable("REVERB_TEST_PROFILE") is string root)
                    File.AppendAllText(Path.Combine(root,"native-errors.txt"),error.ToString());
                else MessageBox.Show(error.Message,"Reverb");
                Close();
            }
        }
    }

    void Post(object payload)
    {
        if (!IsDisposed && !Disposing && model is {HasExited:false})
            replies.Writer.TryWrite(JsonSerializer.Serialize(payload));
    }

    static string ParseXml(string data)
    {
        if (data.Contains("<!DOCTYPE",StringComparison.OrdinalIgnoreCase)) throw new IOException();
        object Read(XElement element,int depth) {
            if (depth>80) throw new IOException();
            return new object[]{element.Name.LocalName,element.Attributes().ToDictionary(a=>a.Name.ToString(),a=>a.Value),
                element.FirstNode is XText text ? text.Value : "",element.Elements().Select(c=>Read(c,depth+1)).ToArray()};
        }
        return JsonSerializer.Serialize(Read(XElement.Parse(data),0),new JsonSerializerOptions{MaxDepth=180});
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
        menu.Show(Cursor.Position);
        return await result.Task;
    }

    async void Message(string line)
    {
        int id = 0;
        string? value = null;
        var file = Path.Combine(home, "library-v1.json");
        try {
            using var request = JsonDocument.Parse(line);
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
                        if (!consent) { foreach (int field in mainFields.Keys.ToArray()) RemoveField(field); preferences?.Close(); StopNative(); offline?.Cancel(); peer?.Dispose(); peer = null; }
                    }
                    value = "ok";
                    break;
                case "cover" when consent && allowArt:
                    value = await LoadArtwork(data);
                    break;
                case "frame":
                    Frame(data);
                    return;
                case "xml":
                    value = await Task.Run(()=>ParseXml(data));
                    break;
                case "poster" when consent:
                    value = Poster(data);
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
                    value = Website(data);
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
        } catch (Exception) when(id!=0) { value = null; }
        if (!IsDisposed && !view.IsDisposed)
            Post(new { id, value });
    }
}
