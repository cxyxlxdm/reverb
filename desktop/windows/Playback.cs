using System.Text.Json;
using Windows.Media.Core;
using Windows.Media.Playback;

// Only the packaged guide and HTTPS media hosts returned by each provider.
// The page never passes filesystem paths or authentication headers to the decoder.
sealed partial class Reverb
{
    MediaPlayer? native;
    MediaSource? nativeSource;
    int track;
    volatile string? terminal;
    bool ready;
    static Uri StreamUri(string provider, string source)
    {
        if (provider == "guide" && source == "guide")
            return new Uri(Path.Combine(AppContext.BaseDirectory, "ui", "guide.m4a"));
        var uri = new Uri(source);
        if (uri.Scheme != "https" || !uri.IsDefaultPort || uri.UserInfo.Length != 0 ||
            !(provider == "bilibili" && (uri.Host.EndsWith(".bilivideo.com") || uri.Host.EndsWith(".bilivideo.cn")) ||
              provider == "netease" && (uri.Host.EndsWith(".music.126.net") || uri.Host.EndsWith(".music.163.com"))))
            throw new IOException();
        return uri;
    }

    void StopNative()
    {
        var previous = native;
        native = null;
        previous?.Dispose();
        nativeSource?.Dispose();
        nativeSource = null;
    }

    string Playback(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var args = doc.RootElement;
        int id = args.GetProperty("id").GetInt32();
        var cmd = args.GetProperty("cmd").GetString();
        if (cmd == "open") {
            var uri = StreamUri(args.GetProperty("provider").GetString()!, args.GetProperty("source").GetString()!);
            StopNative();
            track = id;
            ready = false;
            terminal = null;
            var player = native = new MediaPlayer { AutoPlay = false };
            void Update(Action action) {
                if (!IsDisposed && IsHandleCreated)
                    BeginInvoke(() => { if (native == player) action(); });
            }
            player.MediaOpened += (_, _) => Update(() => ready = true);
            player.MediaFailed += (_, _) => Update(() => terminal = "error");
            player.MediaEnded += (_, _) => Update(() => terminal = "ended");
            player.Volume = Math.Clamp(args.GetProperty("volume").GetDouble(), 0, 1);
            player.Source = nativeSource = MediaSource.CreateFromUri(uri);
            return "ok";
        }
        if (native == null || track != id) throw new IOException();
        var session = native.PlaybackSession;
        double Value() => args.GetProperty("value").GetDouble();
        switch (cmd) {
            case "play": terminal = null; native.Play(); break;
            case "pause": native.Pause(); break;
            case "stop": StopNative(); break;
            case "seek": session.Position = TimeSpan.FromSeconds(Math.Max(0, Value())); break;
            case "volume": native.Volume = Math.Clamp(Value(), 0, 1); break;
            case "rate": session.PlaybackRate = Math.Clamp(Value(), .5, 3); break;
            case "status":
                return JsonSerializer.Serialize(new {
                    phase = terminal ?? (!ready ? "loading" :
                        session.PlaybackState == MediaPlaybackState.Playing ? "playing" : "paused"),
                    position = session.Position.TotalSeconds, duration = session.NaturalDuration.TotalSeconds
                });
            default: throw new IOException();
        }
        return "ok";
    }
}
