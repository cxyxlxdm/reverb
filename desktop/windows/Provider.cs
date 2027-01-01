using System.Net;
using System.Text.Json;

sealed partial class Reverb
{
    // Public catalog and lyrics stay anonymous. Only account lists and playback
    // requests can use the matching saved session. Redirects are disabled.
    static readonly Dictionary<string, string> catalogPaths = new() {
        ["ranking"]="web-interface/ranking/v2", ["videos"]="web-interface/wbi/search/type", ["video"]="web-interface/view",
        ["navigation"]="web-interface/nav", ["creators"]="relation/followings", ["uploads"]="space/wbi/arc/search",
        ["biliProfile"]="web-interface/nav", ["following"]="polymer/web-dynamic/v1/feed/all", ["captions"]="player/v2",
        ["daily"]="v3/discovery/recommend/songs", ["profile"]="nuser/account/get",
        ["mine"]="user/playlist", ["myCollection"]="v6/playlist/detail",
        ["songs"]="cloudsearch/pc", ["tags"]="playlist/catalogue", ["selections"]="playlist/list",
        ["recommendedLists"]="personalized/playlist",
        ["videoStream"]="player/playurl", ["songStream"]="song/enhance/player/url", ["lyrics"]="song/lyric",
        ["collection"]="v6/playlist/detail", ["details"]="v3/song/detail"
    };
    // Match the macOS read-only WBI request format. Navigation uses no login.
    async Task<string> SignedQuery(Dictionary<string,string> fields)
    {
        using var doc = JsonDocument.Parse(await Catalog("""{"op":"navigation","fields":{}}"""));
        var images = doc.RootElement.GetProperty("data").GetProperty("wbi_img");
        string Key(string k) => Path.GetFileNameWithoutExtension(new Uri(images.GetProperty(k).GetString()!).AbsolutePath);
        var raw = Key("img_url") + Key("sub_url");
        int[] order = [46,47,18,2,53,8,23,32,15,50,10,31,58,3,45,35,
                       27,43,5,49,33,9,42,19,29,28,14,39,12,38,41,13];
        var key = new string(order.Select(i=>raw[i]).ToArray());
        fields["wts"] = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString(System.Globalization.CultureInfo.InvariantCulture);
        var query = string.Join("&", fields.OrderBy(p=>p.Key, StringComparer.Ordinal).Select(p=>
            Uri.EscapeDataString(p.Key) + "=" + Uri.EscapeDataString(string.Concat(p.Value.Where(c=>!"!'()*".Contains(c))))));
        var hash = System.Security.Cryptography.MD5.HashData(System.Text.Encoding.UTF8.GetBytes(query + key));
        return query + "&w_rid=" + Convert.ToHexStringLower(hash);
    }

    Sessions Accounts => new(home);
    async Task<string> Catalog(string data, string? candidate = null)
    {
        if (data.Length > 32768) throw new IOException();
        using var doc = JsonDocument.Parse(data);
        var root = doc.RootElement;
        var op = root.GetProperty("op").GetString()!;
        var fields = root.GetProperty("fields").Deserialize<Dictionary<string,string>>()!;
        var bili = op is "ranking" or "videos" or "video" or "videoStream" or "captions" or "following" or "biliProfile" or "navigation" or "creators" or "uploads";
        var url = (bili ? "https://api.bilibili.com/x/" : "https://music.163.com/api/") + catalogPaths[op];
        using var form = new FormUrlEncodedContent(fields);
        var query = op is "uploads" or "following" ? await SignedQuery(fields) : await form.ReadAsStringAsync();
        using var req = new HttpRequestMessage(bili ? HttpMethod.Get : HttpMethod.Post,
            bili ? url + "?" + query : url);
        if (!bili) req.Content = form;
        req.Headers.Referrer = new Uri(bili ? "https://www.bilibili.com/" : "https://music.163.com/");
        req.Headers.UserAgent.ParseAdd("Reverb/0.7");
        using var http = new HttpClient(new HttpClientHandler {
            AutomaticDecompression = DecompressionMethods.All, AllowAutoRedirect = false, UseCookies = false
        }) { MaxResponseContentBufferSize = 8 << 20, Timeout = TimeSpan.FromSeconds(16) };
        if (!consent) throw new IOException();
        if (op is "songStream" or "videoStream" or "daily" or "profile" or "mine" or "myCollection" or "following" or "biliProfile" or "creators") {
            var name = bili ? "bilibili" : "netease";
            if ((op == "profile" && candidate != null ? candidate : Accounts.Read(name)) is string token)
                req.Headers.Add("Cookie", Sessions.Scope(name).key + "=" + token);
            else if (op is not ("songStream" or "videoStream")) throw new IOException();
        }
        using var response = await http.SendAsync(req);
        if (op == "uploads" && response.StatusCode == HttpStatusCode.PreconditionFailed)
            return JsonSerializer.Serialize(new { httpStatus = 412, retryAfter = response.Headers.Contains("Retry-After") });
        response.EnsureSuccessStatusCode();
        return await response.Content.ReadAsStringAsync();
    }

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

    string Website(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var root = doc.RootElement;
        string provider = root.GetProperty("provider").GetString()!;
        switch (root.GetProperty("cmd").GetString()) {
            case "saved": return Accounts.Read(provider) == null ? "no" : "yes";
            case "forget":
                challenges.Remove(provider);
                Accounts.Forget(provider);
                return "ok";
            case "validate" when AllowedSite(provider,root.GetProperty("url").GetString()): return "ok";
            case "open":
                string url = root.GetProperty("url").GetString()!;
                if (!AllowedSite(provider, url)) throw new IOException();
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(url) { UseShellExecute = true });
                return "ok";
            default: throw new IOException();
        }
    }
}
