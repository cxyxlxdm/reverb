using System.Text.Json;
using System.Net;

// Use the shipping Windows handler with a private profile and no live HTTP.
sealed partial class Reverb(Sessions accounts)
{
    readonly bool consent = true;
    Sessions Accounts => accounts;

    sealed class Reply(string device, string json, string? expected, string? cookie) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage message, CancellationToken token)
        {
            var identity = message.Headers.TryGetValues("Cookie", out var sent) ? sent.Single() : null;
            var parts = identity?.Split("; ") ?? [];
            if (parts.Length < 6 || parts[0] != "os=pc" || parts[4] != "deviceId=" + device ||
                parts.SingleOrDefault(x=>x.StartsWith("NMTID=")) != expected || message.RequestUri?.Host != "music.163.com")
                throw new IOException("Unexpected QR request scope");
            var response = new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(json) };
            if (cookie != null) response.Headers.Add("Set-Cookie", cookie);
            return Task.FromResult(response);
        }
    }

    sealed class VideoReply(string data, bool save=false) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage message, CancellationToken token)
        {
            if (message.RequestUri?.Host != "passport.bilibili.com" || message.Method != HttpMethod.Get ||
                message.Headers.Contains("Cookie")) throw new IOException("Unexpected Bilibili scope");
            var result = new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(data) };
            if (save) result.Headers.Add("Set-Cookie", "SESSDATA=video-test; Path=/; Max-Age=900");
            return Task.FromResult(result);
        }
    }

    sealed class SmsReply(string route,string json,bool save) : HttpMessageHandler
    {
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage message,CancellationToken token)
        {
            if(message.RequestUri?.AbsoluteUri!="https://passport.bilibili.com/x/passport-login/"+route ||
                message.Headers.Referrer?.AbsoluteUri!="https://passport.bilibili.com/login" ||
                message.Headers.Contains("Cookie"))throw new IOException("SMS request scope");
            if(route.StartsWith("captcha")) {
                if(message.Method!=HttpMethod.Get || message.Content!=null)throw new IOException("captcha");
            } else {
                var body=await message.Content!.ReadAsStringAsync(token);
                var expected=new Dictionary<string,string> {
                    ["tel"]="13000000000", ["cid"]="86", ["go_url"]="", ["source"]="main_web"
                };
                if(route=="web/sms/send") {
                    expected["challenge"]="completed";
                    expected["token"]="test-token";
                    expected["validate"]="test-proof";
                    expected["seccode"]="test-only";
                } else {
                    expected["captcha_key"]="test-key";
                    expected["code"]="000000";
                }
                var fields=body.Split('&').Select(x=>x.Split('=',2)).ToDictionary(x=>x[0],x=>WebUtility.UrlDecode(x[1]));
                if(message.Method!=HttpMethod.Post || fields.Count!=expected.Count ||
                    expected.Any(p=>fields.GetValueOrDefault(p.Key)!=p.Value))
                    throw new IOException("SMS fields");
            }
            var result=new HttpResponseMessage(HttpStatusCode.OK){Content=new StringContent(json)};
            if(save)result.Headers.Add("Set-Cookie","SESSDATA=video-test; Max-Age=900; Secure");
            return result;
        }
    }

    async Task CheckSms()
    {
        const string flow="11111111111111111111111111111111";
        Task<string> Step(string cmd,string route,string json,bool save=false,string proof="completed") =>
            Login(JsonSerializer.Serialize(new {provider="bilibili",cmd,flow,tel="13000000000",code="000000",
                challenge=proof,validate="test-proof",seccode="test-only"}),new SmsReply(route,json,save));
        Task<string> Start() => Step("sms-begin","captcha?source=main-fe",
            """{"code":0,"data":{"geetest":{"gt":"sample","challenge":"test-slider"},"token":"test-token"}}""");
        Task<string> Send() => Step("sms-send","web/sms/send","""{"code":0,"data":{"captcha_key":"test-key"}}""");
        Accounts.Forget("bilibili");
        if(!(await Start()).Contains("test-slider") ||
            await Step("sms-send","","",proof:"")!="verify-failed" ||
            await Step("sms-send","","",proof:"bad&field")!="verify-failed" ||
            await Step("cancel","","")!="ok")throw new IOException("Invalid slider result");
        foreach(var (message,suffix) in new[]{("private-test-marker 13000000000",""),("人机验证失败",":slider"),("短信发送过于频繁",":limit")}) {
            if(!(await Start()).Contains("test-slider") ||
                await Step("sms-send","web/sms/send",JsonSerializer.Serialize(new{code=86005,message}))!="rejected:86005"+suffix ||
                await Send()!="expired" || await Step("sms-code","","")!="expired" || Accounts.Read("bilibili")!=null)
                throw new IOException("SMS rejection isolation");
        }
        if (await Step("sms-begin","captcha?source=main-fe","""{"code":0,"data":{"type":"other"}}""")!="verify-failed" ||
            await Step("sms-begin","captcha?source=main-fe","""{"code":-400}""")!="rejected:-400" ||
            (await Start()).Contains("test-token") || await Step("cancel","","")!="ok" ||
            await Send()!="expired" || !(await Start()).Contains("test-slider") ||
            await Step("sms-send","web/sms/send","""{"code":-2032}""")!="too-frequent" ||
            await Send()!="expired" || !(await Start()).Contains("sample") || await Send()!="sent" ||
            await Send()!="expired" || await Step("sms-code","web/login/sms","""{"code":120}""")!="wrong-code" ||
            Accounts.Read("bilibili")!=null || await Step("sms-code","web/login/sms","""{"code":0}""",true)!="saved" ||
            Accounts.Read("bilibili")!="video-test" || await Step("sms-code","","")!="expired")
            throw new IOException("SMS fixture");
        Console.WriteLine("Bilibili SMS native flow, cancellation, retry and session passed");
    }


    internal async Task CheckLogin()
    {
        Task<string> Send(string cmd, string json, string? identity = null, string? issue = null) =>
            Login(JsonSerializer.Serialize(new { provider="netease", cmd }), new Reply(Accounts.DeviceId(),json,identity,issue));
        const string begin = """{"code":200,"unikey":"example123"}""";
        const string success = """{"code":803,"cookie":"MUSIC_U=deleted; Max-Age=0, MUSIC_U=test-sample; Max-Age=60; Path=/"}""";
        if (await Send("begin",begin,null,"NMTID=initial; Path=/") != "https://music.163.com/login?codekey=example123" ||
            await Send("poll","""{"code":"801"}""","NMTID=initial","NMTID=renewed; Path=/") != "waiting" ||
            await Send("poll","""{"code":802}""","NMTID=renewed") != "confirm" ||
            Accounts.Read("netease") != null || await Send("poll",success,"NMTID=renewed") != "saved" ||
            Accounts.Read("netease") != "test-sample" || await Send("poll",success) != "expired")
            throw new IOException("QR session");
        Accounts.Forget("netease");
        await Send("begin",begin);
        if (await Send("poll","""{"code":8821}""") != "verify-phone" || Accounts.Read("netease") != null ||
            await Send("poll","""{"code":8821,"redirectUrl":"https://qa-yyy.igame.163.com.example/anquanhuanjingfengxian"}""") != "verify-phone" ||
            await Send("poll","""{"code":8821,"redirectUrl":"https://qa-yyy.igame.163.com/anquanhuanjingfengxian"}""") != "verify-site" ||
            await Send("poll",success) != "saved" || Accounts.Read("netease") != "test-sample")
            throw new IOException("Official verification required");
        Accounts.Forget("netease");
        await Send("begin",begin);
        if (await Send("poll","""{"code":803}""") != "no-session" || Accounts.Read("netease") != null)
            throw new IOException("Missing session");

        Task<string> Video(string cmd, string data, bool save=false) =>
            Login(JsonSerializer.Serialize(new { provider="bilibili", cmd }), new VideoReply(data, save));
        const string start = """{"code":0,"data":{"qrcode_key":"testVideo123","url":"https://account.bilibili.com/h5-app/passport/login/scan?key=testVideo123"}}""";
        if (!(await Video("begin",start)).StartsWith("https://account.bilibili.com/") ||
            await Video("poll","""{"code":0,"data":{"code":86101}}""") != "waiting" ||
            await Video("poll","""{"code":0,"data":{"code":86090}}""") != "confirm" ||
            Accounts.Read("bilibili") != null ||
            await Video("poll","""{"code":0,"data":{"code":0}}""",true) != "saved" ||
            await Send("begin",begin) == "invalid-qr" || await Send("poll",success) != "saved")
            throw new IOException("Concurrent session fixtures");
        await CheckSms();
    }
}
