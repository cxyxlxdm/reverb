using System.Net;
using System.Text.Json;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

sealed partial class Reverb
{
    // Public catalog and lyrics stay anonymous. Only account lists and playback
    // requests can use the matching saved session. Redirects are disabled.
    static readonly Dictionary<string, string> catalogPaths = new() {
        ["ranking"]="web-interface/ranking/v2", ["videos"]="web-interface/wbi/search/type", ["video"]="web-interface/view",
        ["biliProfile"]="web-interface/nav", ["following"]="polymer/web-dynamic/v1/feed/all", ["captions"]="player/v2",
        ["daily"]="v3/discovery/recommend/songs", ["profile"]="nuser/account/get",
        ["mine"]="user/playlist", ["myCollection"]="v6/playlist/detail",
        ["songs"]="cloudsearch/pc", ["tags"]="playlist/catalogue", ["selections"]="playlist/list",
        ["videoStream"]="player/playurl", ["songStream"]="song/enhance/player/url", ["lyrics"]="song/lyric",
        ["collection"]="v6/playlist/detail", ["details"]="v3/song/detail"
    };
    Sessions Accounts => new(home);
    async Task<string> Catalog(string data)
    {
        if (data.Length > 32768) throw new IOException();
        using var doc = JsonDocument.Parse(data);
        var root = doc.RootElement;
        var op = root.GetProperty("op").GetString()!;
        var fields = root.GetProperty("fields").Deserialize<Dictionary<string,string>>()!;
        var bili = op is "ranking" or "videos" or "video" or "videoStream" or "captions" or "following" or "biliProfile";
        var url = (bili ? "https://api.bilibili.com/x/" : "https://music.163.com/api/") + catalogPaths[op];
        using var form = new FormUrlEncodedContent(fields);
        using var req = new HttpRequestMessage(bili ? HttpMethod.Get : HttpMethod.Post,
            bili ? url + "?" + await form.ReadAsStringAsync() : url);
        if (!bili) req.Content = form;
        req.Headers.Referrer = new Uri(bili ? "https://www.bilibili.com/" : "https://music.163.com/");
        req.Headers.UserAgent.ParseAdd("Reverb/0.7");
        using var http = new HttpClient(new HttpClientHandler {
            AutomaticDecompression = DecompressionMethods.All, AllowAutoRedirect = false, UseCookies = false
        }) { MaxResponseContentBufferSize = 8 << 20, Timeout = TimeSpan.FromSeconds(16) };
        if (op is "songStream" or "videoStream" or "daily" or "profile" or "mine" or "myCollection" or "following" or "biliProfile") {
            var name = bili ? "bilibili" : "netease";
            if (Accounts.Read(name) is string token)
                req.Headers.Add("Cookie", Sessions.Scope(name).key + "=" + token);
            else if (op is not ("songStream" or "videoStream")) throw new IOException();
        }
        using var response = await http.SendAsync(req);
        response.EnsureSuccessStatusCode();
        return await response.Content.ReadAsStringAsync();
    }

    WebView2? siteView;
    Panel? sitePanel;
    string? provider;

    static bool AllowedSite(string name, string? text)
    {
        if (!Uri.TryCreate(text, UriKind.Absolute, out var url) || url.Scheme != "https" ||
            !url.IsDefaultPort || url.UserInfo.Length != 0) return false;
        return name switch {
            "bilibili" => url.Host is "www.bilibili.com" or "m.bilibili.com" or "search.bilibili.com" or
                "space.bilibili.com" or "passport.bilibili.com" or "player.bilibili.com" or
                "t.bilibili.com" or "live.bilibili.com" or "dynamic.bilibili.com",
            "netease" => url.Host is "music.163.com" or "y.music.163.com",
            _ => false
        };
    }

    void DismissSite(bool end)
    {
        if (sitePanel == null) return;
        sitePanel.Hide();
        if (end) {
            siteView?.CoreWebView2?.CookieManager.DeleteAllCookies();
            sitePanel.Dispose();
            sitePanel = null;
            siteView = null;
            provider = null;
        }
        view.Focus();
        if (!IsDisposed && !view.IsDisposed && view.CoreWebView2?.Source == page)
            _ = view.CoreWebView2.ExecuteScriptAsync(end ? "siteEvent('end')" : "siteEvent('hide')");
    }

    async Task<string> Website(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var root = doc.RootElement;
        string Read(string key) => root.GetProperty(key).GetString()!;
        var cmd = Read("cmd");
        if (cmd is "end" or "hide") { DismissSite(cmd == "end"); return "ok"; }
        var name = Read("provider");
        if (cmd == "forget") {
            if (name == provider) DismissSite(true);
            challenges.Remove(name);
            Accounts.Forget(name);
            return "ok";
        }
        var (key, domain, origin) = Sessions.Scope(name);
        if (cmd == "saved") return Accounts.Read(name) == null ? "no" : "yes";
        if (cmd == "remember") {
            var active = siteView;
            if (provider != name || active == null) throw new IOException();
            var cookies = await active.CoreWebView2.CookieManager.GetCookiesAsync(origin);
            if (!consent || siteView != active) throw new IOException();
            var cookie = cookies.First(c => c.Name == key);
            var until = cookie.IsSession ? DateTimeOffset.UtcNow.AddDays(30) : new DateTimeOffset(cookie.Expires);
            Accounts.Save(name, cookie.Value, until.ToUnixTimeSeconds());
            return "ok";
        }
        string target = Read("url");
        if (name is not ("bilibili" or "netease") || (cmd != "resume" && !AllowedSite(name, target)))
            throw new IOException();
        if (cmd == "validate") return "ok";
        if (cmd is not ("open" or "prepare" or "resume") || (cmd == "resume" && provider != name))
            throw new IOException();
        if (provider != null && provider != name) throw new IOException();
        if (sitePanel == null) {
            provider = name;
            var panel = sitePanel = new Panel { Dock = DockStyle.Fill };
            var site = siteView = new WebView2 { Dock = DockStyle.Fill };
            var bar = new FlowLayoutPanel { Dock = DockStyle.Top, AutoSize = true, Padding = new Padding(4) };
            var host = new Label { Text = new Uri(target).Host, AutoSize = true, Margin = new Padding(10, 9, 10, 3) };
            void Add(string title, Action click)
            {
                var button = new Button { Text = title, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink };
                button.Click += (_, _) => click();
                bar.Controls.Add(button);
            }
            Add("←", () => { if (site.CanGoBack) site.GoBack(); });
            Add("→", () => { if (site.CanGoForward) site.GoForward(); });
            Add("↻", () => site.CoreWebView2?.Reload());
            bar.Controls.Add(host);
            Add(Read("hide"), () => DismissSite(false));
            Add(Read("end"), () => DismissSite(true));
            site.CreationProperties = new CoreWebView2CreationProperties {
                UserDataFolder = Path.Combine(home, "PrivateSite", name), IsInPrivateModeEnabled = true
            };
            panel.Controls.Add(site);
            panel.Controls.Add(bar);
            Controls.Add(panel);
            try {
                await site.EnsureCoreWebView2Async();
                if (!consent || site != siteView) throw new IOException();
                var web = site.CoreWebView2;
                if (Accounts.Read(name) is string token) {
                    var manager = web.CookieManager;
                    var cookie = manager.CreateCookie(key, token, domain, "/");
                    cookie.IsSecure = true;
                    cookie.IsHttpOnly = true;
                    manager.AddOrUpdateCookie(cookie);
                }
                web.Settings.IsWebMessageEnabled = false;
                web.Settings.AreHostObjectsAllowed = false;
                web.Settings.AreDevToolsEnabled = false;
                web.Settings.IsPasswordAutosaveEnabled = false;
                web.Settings.IsGeneralAutofillEnabled = false;
                web.Settings.AreDefaultContextMenusEnabled = false;
                web.Settings.AreDefaultScriptDialogsEnabled = false;
                web.PermissionRequested += (_, e) => e.State = CoreWebView2PermissionState.Deny;
                web.DownloadStarting += (_, e) => e.Cancel = true;
                web.NavigationStarting += (_, e) => e.Cancel = !AllowedSite(name, e.Uri);
                web.SourceChanged += (_, _) => {
                    if (AllowedSite(name, web.Source)) host.Text = new Uri(web.Source).Host;
                };
                web.NewWindowRequested += (_, e) => {
                    e.Handled = true;
                    if (e.IsUserInitiated && AllowedSite(name, e.Uri)) web.Navigate(e.Uri);
                };
                web.WindowCloseRequested += (_, _) => { if (site == siteView) DismissSite(true); };
            } catch {
                if (site == siteView) DismissSite(true);
                throw;
            }
        }
        if (cmd == "prepare") return "ok";
        sitePanel.Show();
        sitePanel.BringToFront();
        if (cmd == "open") siteView!.CoreWebView2.Navigate(target);
        siteView!.Focus();
        return "ok";
    }
}
