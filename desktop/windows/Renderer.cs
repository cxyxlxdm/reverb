using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

sealed partial class Reverb
{
    static async Task<string> FindRenderers()
    {
        const string search = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\n" +
            "MX: 2\r\nST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n\r\n";
        using var udp = new UdpClient(AddressFamily.InterNetwork);
        udp.Client.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastTimeToLive, 1);
        await udp.SendAsync(Encoding.ASCII.GetBytes(search), new IPEndPoint(IPAddress.Parse("239.255.255.250"), 1900));
        using var timer = new CancellationTokenSource(2500);
        var found = new HashSet<string>();
        try {
            while (found.Count < 16) {
                var packet = await udp.ReceiveAsync(timer.Token);
                if (!Peer.Local(packet.RemoteEndPoint.Address) || packet.Buffer.Length > 8192) continue;
                string location = Regex.Match(Encoding.ASCII.GetString(packet.Buffer), @"(?im)^location:[ \t]*(\S+)").Groups[1].Value;
                if (Uri.TryCreate(location, UriKind.Absolute, out var uri) && uri.Host == packet.RemoteEndPoint.Address.ToString())
                    found.Add(location);
            }
        } catch (OperationCanceledException) { }
        return JsonSerializer.Serialize(found);
    }

    static async Task<string> Cast(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var payload = doc.RootElement;
        string action = payload.GetProperty("action").GetString()!;
        if (action == "discover") return await FindRenderers();
        var url = new Uri(payload.GetProperty("url").GetString()!);
        if (url.Scheme != "http" || url.UserInfo.Length != 0 || !Peer.Local(IPAddress.Parse(url.Host)))
            throw new IOException();
        using var http = new HttpClient(new HttpClientHandler {
            AllowAutoRedirect = false, UseCookies = false, UseProxy = false
        }) { Timeout = TimeSpan.FromSeconds(5), MaxResponseContentBufferSize = 524288 };
        using var request = new HttpRequestMessage(HttpMethod.Get, url);
        if (action is "SetAVTransportURI" or "Play" or "Pause" or "Stop") {
            request.Method = HttpMethod.Post;
            request.Content = new StringContent(payload.GetProperty("xml").GetString()!, Encoding.UTF8, "text/xml");
            request.Headers.Add("SOAPACTION", "\"urn:schemas-upnp-org:service:AVTransport:1#" + action + "\"");
        } else if (action != "describe") throw new IOException();
        using var response = await http.SendAsync(request);
        if (response.StatusCode != HttpStatusCode.OK) throw new IOException();
        return await response.Content.ReadAsStringAsync();
    }
}
