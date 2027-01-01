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
    }
}
