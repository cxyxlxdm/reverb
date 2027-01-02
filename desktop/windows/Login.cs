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
        internal string? Flow, Token, Tel, SmsKey;
        internal long Start = Environment.TickCount64;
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
        _ = Sessions.Scope(name);
        var cmd = input.RootElement.GetProperty("cmd").GetString();
        if (cmd == "cancel") { challenges.Remove(name); return "ok"; }
        var bili = name == "bilibili";
        if (bili && cmd!=null && cmd.StartsWith("sms-")) return await Sms(input.RootElement,cmd,transport);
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
        using var response=await LoginRequest(req,name,transport);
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
        return SaveLogin(name,headers);
    }

    string SaveLogin(string name,IEnumerable<string> headers)
    {
        var (value, seconds) = LoginCookie(headers, Sessions.Scope(name).key);
        if (value == null) return "no-session";
        try {
            Accounts.Save(name, value, DateTimeOffset.UtcNow.ToUnixTimeSeconds() + seconds);
        } catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Security.Cryptography.CryptographicException) {
            return "storage-error";
        }
        return "saved";
    }

    static async Task<HttpResponseMessage> LoginRequest(HttpRequestMessage req,string name,HttpMessageHandler? transport)
    {
        req.Headers.Referrer ??= new Uri(Sessions.Scope(name).origin);
        req.Headers.UserAgent.ParseAdd("Reverb/0.7");
        using var http = new HttpClient(transport ?? new HttpClientHandler {
            AutomaticDecompression = DecompressionMethods.All, AllowAutoRedirect = false, UseCookies = false
        }) { MaxResponseContentBufferSize = 256 << 10, Timeout = TimeSpan.FromSeconds(12) };
        var response = await http.SendAsync(req);
        if (!response.IsSuccessStatusCode) { response.Dispose(); throw new IOException(); }
        return response;
    }

    async Task<string> Sms(JsonElement args, string cmd, HttpMessageHandler? transport)
    {
        const string name = "bilibili";
        string Input(string key) => args.GetProperty(key).GetString()!;
        string flow=Input("flow");
        int lifetime=cmd=="sms-code"?300000:180000;
        if (!Regex.IsMatch(flow,@"\A[a-f0-9]{32}\z")) return "expired";
        Challenge? pending;
        string path;
        Dictionary<string,string>? form=null;
        if (cmd=="sms-begin") {
            challenges[name]=pending=new() { Flow=flow };
            path="captcha?source=main-fe";
        } else {
            if (!challenges.TryGetValue(name,out pending) || pending.Flow!=flow ||
                Environment.TickCount64-pending.Start>lifetime) return "expired";
            if (cmd=="sms-browser" && pending.Token!=null) {
                string page=Input("url");
                if (!Regex.IsMatch(page,@"\Ahttp://127\.0\.0\.1:[0-9]{4,5}/[a-f0-9]{48}\z")) return "expired";
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(page) { UseShellExecute=true });
                return "ok";
            }
            form=new() { ["cid"]="86", ["source"]="main_web", ["go_url"]="" };
            if (cmd=="sms-send" && pending.Token!=null && Regex.IsMatch(Input("tel"),@"\A1[3-9][0-9]{9}\z")) {
                path="web/sms/send";
                foreach (string key in new[]{"validate","seccode"}) {
                    if (!Regex.IsMatch(Input(key),@"\A[!-~]{1,512}\z")) return "verify-failed";
                    form[key]=Input(key);
                }
                // The slider may rotate its challenge. Only the token stays local.
                if (!args.TryGetProperty("challenge",out var value) || value.ValueKind!=JsonValueKind.String ||
                    !Regex.IsMatch(value.GetString()!,@"\A[a-zA-Z0-9_-]{1,256}\z")) return "verify-failed";
                form["tel"]=pending.Tel=Input("tel");
                form["challenge"]=value.GetString()!;
                form["token"]=pending.Token;
                pending.Token=null;
            } else if (cmd=="sms-code" && pending.SmsKey!=null && Regex.IsMatch(Input("code"),@"\A[0-9]{6}\z")) {
                path="web/login/sms";
                form["tel"]=pending.Tel!;
                form["code"]=Input("code");
                form["captcha_key"]=pending.SmsKey;
            } else return "expired";
        }
        using var req=new HttpRequestMessage(form==null?HttpMethod.Get:HttpMethod.Post,
            "https://passport.bilibili.com/x/passport-login/"+path);
        if (form!=null) req.Content=new FormUrlEncodedContent(form);
        req.Headers.Referrer=new Uri("https://passport.bilibili.com/login");
        req.Headers.Add("Origin","https://passport.bilibili.com");
        using var response=await LoginRequest(req,name,transport);
        using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        if (!consent || !challenges.TryGetValue(name,out var active) || active!=pending ||
            Environment.TickCount64-pending.Start>lifetime) return "expired";
        var root=doc.RootElement;
        int status=root.GetProperty("code").GetInt32();
        if (status==86005 && cmd=="sms-send") {
            // Only forward a fixed category, never the raw service message.
            string? reason=root.TryGetProperty("message",out var message) && message.ValueKind==JsonValueKind.String
                ? message.GetString() : null;
            return reason switch {
                "操作过于频繁" or "短信发送过于频繁" or "发送过于频繁，请稍后再试" => "rejected:86005:limit",
                "极验验证失败" or "人机验证失败" or "验证码验证失败" => "rejected:86005:slider",
                _ => "rejected:86005"
            };
        }
        if (status is -2032 or -3009 or 86203 or 1003) return "too-frequent";
        if (status!=0) {
            if (cmd=="sms-code" && status is -2001 or 120) return "wrong-code";
            return status is -105 or -2001 or 2400 or 2406 ? "verify-failed" : $"rejected:{status}";
        }
        if (cmd=="sms-begin") {
            var data=root.GetProperty("data");
            if (data.TryGetProperty("type",out var kind) && kind.GetString()!="geetest") return "verify-failed";
            var slider=data.GetProperty("geetest");
            string? gt=slider.GetProperty("gt").GetString();
            string? challenge=slider.GetProperty("challenge").GetString();
            pending.Token=data.GetProperty("token").GetString();
            if (string.IsNullOrEmpty(pending.Token)||string.IsNullOrEmpty(gt)||string.IsNullOrEmpty(challenge))
                return "verify-failed";
            return JsonSerializer.Serialize(new {gt,challenge});
        }
        if (cmd=="sms-send") {
            var key=root.GetProperty("data").GetProperty("captcha_key").GetString();
            if (string.IsNullOrEmpty(key)) return "rejected";
            pending.SmsKey=key;
            pending.Start=Environment.TickCount64;
            return "sent";
        }
        challenges.Remove(name);
        return SaveLogin(name,response.Headers.TryGetValues("Set-Cookie",out var cookies)?cookies:[]);
    }

}
