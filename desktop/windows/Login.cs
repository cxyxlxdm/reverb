using System.Net;
using System.Text.Json;
using System.Text.RegularExpressions;

sealed partial class Reverb
{
    // Only a QR issued by this window can be polled. Never accept a URL or key
    // from the page. Closing the dialog invalidates even an outstanding request.
    sealed class Challenge
    {
        internal string? Key;
        internal string? Identity;
        internal string? Device;
        internal string? Verification;
        internal readonly long Start = Environment.TickCount64;
    }
    readonly Dictionary<string, Challenge> challenges = new();
    static (string? value, long seconds) LoginCookie(IEnumerable<string> headers, string name)
    {
        foreach (var header in headers) {
            foreach (var pair in Regex.Split(header, @",\s*(?=[^,;\s=]+=)")) {
                var match = Regex.Match(pair, @"(?:^|;\s*)" + name + @"=([^;\s,]+)");
                if (!match.Success) continue;
                var value = match.Groups[1].Value;
                if (value.Length >= 8192 || value.Any(c => c <= 32 || c >= 127)) continue;
                var ttl = Regex.Match(pair[(match.Index + match.Length)..], @"(?i);\s*max-age=(-?[0-9]+)");
                long seconds = 2592000;
                if (ttl.Success && (!long.TryParse(ttl.Groups[1].Value, out seconds) || seconds <= 0)) continue;
                return (value, Math.Min(2592000L, seconds));
            }
        }
        return (null, 0);
    }

    async Task<string> Login(string data, HttpMessageHandler? transport = null)
    {
        using var input = JsonDocument.Parse(data);
        var name = input.RootElement.GetProperty("provider").GetString()!;
        var scope = Sessions.Scope(name);
        var cmd = input.RootElement.GetProperty("cmd").GetString();
        if (cmd == "cancel") { challenges.Remove(name); return "ok"; }
        var bili = name == "bilibili";
        var begin = cmd == "begin";
        Challenge? challenge;
        if (begin) challenges[name] = challenge = new() { Device = bili ? null : Accounts.DeviceId() };
        else if (!challenges.TryGetValue(name, out challenge) ||
                 challenge.Key == null || Environment.TickCount64 - challenge.Start > 180000)
            return "expired";
        if (cmd == "verify" && !bili && challenge.Verification is string page) {
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(page) { UseShellExecute = true });
            return "ok";
        }
        if (!begin && cmd != "poll") return "expired";
        var target = bili ? "https://passport.bilibili.com/x/passport-login/web/qrcode/" +
                (begin ? "generate?source=main-web" : "poll?qrcode_key=" + challenge.Key)
            : "https://music.163.com/api/login/qrcode/" + (begin ? "unikey" : "client/login");
        using var req = new HttpRequestMessage(bili ? HttpMethod.Get : HttpMethod.Post, target);
        if (!bili) {
            var fields = new Dictionary<string,string>();
            if (!begin) fields.Add("key",challenge.Key!);
            fields.Add("type","3");
            req.Content = new FormUrlEncodedContent(fields);
            req.Content.Headers.ContentType!.CharSet = "utf-8";
            var cookie = "os=pc; appver=3.0.6; osver=10.0.19045; channel=netease; deviceId=" +
                challenge.Device + "; buildver=" + DateTimeOffset.UtcNow.ToUnixTimeSeconds();
            if (challenge.Identity != null) cookie += "; NMTID=" + challenge.Identity;
            req.Headers.Add("Cookie", cookie);
        }
        req.Headers.Referrer = new Uri(scope.origin);
        req.Headers.UserAgent.ParseAdd("Reverb/0.7");
        using var http = new HttpClient(transport ?? new HttpClientHandler {
            AutomaticDecompression = DecompressionMethods.All, AllowAutoRedirect = false, UseCookies = false
        }) { MaxResponseContentBufferSize = 256 << 10, Timeout = TimeSpan.FromSeconds(12) };
        using var response = await http.SendAsync(req);
        response.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        if (!consent || !challenges.TryGetValue(name, out var active) || active != challenge)
            return "expired";
        if (Environment.TickCount64 - challenge.Start > 180000) {
            challenges.Remove(name);
            return "expired";
        }
        var root = doc.RootElement;
        if (bili) {
            if (root.GetProperty("code").GetInt32() != 0) throw new IOException();
            root = root.GetProperty("data");
        }
        var headers = response.Headers.TryGetValues("Set-Cookie", out var values) ? values.ToList() : new List<string>();
        if (!bili) challenge.Identity = LoginCookie(headers, "NMTID").value ?? challenge.Identity;
        challenge.Verification = null;
        if (!bili && root.TryGetProperty("code", out var status) && status.ToString() == "8821") {
            if (begin) { challenges.Remove(name); return "official-login"; }
            if (root.TryGetProperty("redirectUrl", out var rawUrl) && rawUrl.ValueKind == JsonValueKind.String &&
                rawUrl.GetString() is { Length: <= 2048 } link &&
                Regex.IsMatch(link, @"\Ahttps://qa-yyy\.igame\.163\.com/anquanhuanjingfengxian/?(?:\?[a-zA-Z0-9_.~%=&+-]+)?\z")) {
                challenge.Verification = link;
                return "verify-site";
            }
            return "verify-phone";
        }
        if (begin) {
            if (!root.TryGetProperty(bili ? "qrcode_key" : "unikey", out var rawKey) ||
                rawKey.ValueKind != JsonValueKind.String || rawKey.GetString() is not string key ||
                !Regex.IsMatch(key, @"\A[A-Za-z0-9_-]{8,160}\z")) {
                challenges.Remove(name);
                return "invalid-qr";
            }
            var qr = bili ? root.GetProperty("url").GetString()! : "https://music.163.com/login?codekey=" + key;
            var uri = new Uri(qr);
            if (bili && (uri.Scheme != "https" || uri.Authority != "account.bilibili.com" ||
                         uri.UserInfo.Length != 0 || !uri.Query.Contains(key))) throw new IOException();
            challenge.Key = key;
            return qr;
        }
        if (!int.TryParse(root.GetProperty("code").ToString(), out var code)) throw new IOException();
        if (code == (bili ? 86101 : 801)) return "waiting";
        if (code == (bili ? 86090 : 802)) return "confirm";
        challenges.Remove(name);
        if (code == (bili ? 86038 : 800)) return "expired";
        if (code != (bili ? 0 : 803)) return "rejected";
        if (!bili && root.TryGetProperty("cookie", out var raw) && raw.ValueKind == JsonValueKind.String)
            headers.Add(raw.GetString()!);
        var (value, seconds) = LoginCookie(headers, scope.key);
        if (value == null) return "no-session";
        try {
            Accounts.Save(name, value, DateTimeOffset.UtcNow.ToUnixTimeSeconds() + seconds);
        } catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Security.Cryptography.CryptographicException) {
            return "storage-error";
        }
        return "saved";
    }
}
