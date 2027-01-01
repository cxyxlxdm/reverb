using System.Text.Json;
using Windows.Media.Core;
using Windows.Media.Playback;

// Local media is addressed by library ID only. Provider streams retain separate host restrictions.
sealed partial class Reverb
{
    MediaPlayer? native;
    MediaSource? nativeSource;
    int track;
    volatile string? terminal;
    bool ready;
    string? playbackCode;
    Uri StreamUri(string provider, string source)
    {
        if (provider == "guide" && source == "guide")
            return new Uri(Path.Combine(AppContext.BaseDirectory, "ui", "guide.m4a"));
        if (provider == "local") {
            string file = MediaFile(source);
            if (File.GetAttributes(file).HasFlag(FileAttributes.ReparsePoint)) throw new IOException();
            return new Uri(file);
        }
        var uri = new Uri(source);
        if (provider == "podcast" && uri.Scheme is ("http" or "https") && uri.UserInfo.Length == 0) return uri;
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

    async Task<string> Playback(string data)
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
            terminal = playbackCode = null;
            var player = native = new MediaPlayer { AutoPlay = false };
            void Update(Action action) {
                if (!IsDisposed && IsHandleCreated)
                    BeginInvoke(() => { if (native == player) action(); });
            }
            player.MediaOpened += (_, _) => Update(() => ready = true);
            player.MediaFailed += (_, failure) => {
                string code = $"{failure.Error}-{failure.ExtendedErrorCode?.HResult:X8}";
                Update(() => { terminal = "error"; playbackCode = code; });
            };
            player.MediaEnded += (_, _) => Update(() => terminal = "ended");
            player.Volume = Math.Clamp(args.GetProperty("volume").GetDouble(), 0, 1);
            var source = uri.IsFile
                ? MediaSource.CreateFromStorageFile(await Windows.Storage.StorageFile.GetFileFromPathAsync(uri.LocalPath))
                : MediaSource.CreateFromUri(uri);
            if (native != player) { source.Dispose(); throw new IOException(); }
            player.Source = nativeSource = source;
            return "ok";
        }
        if (native == null || track != id) throw new IOException();
        var session = native.PlaybackSession;
        double Value() => args.GetProperty("value").GetDouble();
        switch (cmd) {
            case "play": terminal = null; native.Play(); break;
            case "pause": native.Pause(); break;
            case "stop": StopNative(); break;
            case "seek": terminal = null; session.Position = TimeSpan.FromSeconds(Math.Max(0, Value())); break;
            case "volume": native.Volume = Math.Clamp(Value(), 0, 1); break;
            case "rate": session.PlaybackRate = Math.Clamp(Value(), .5, 3); break;
            case "status":
                return JsonSerializer.Serialize(new {
                    phase = terminal ?? (!ready ? "loading" :
                        session.PlaybackState == MediaPlaybackState.Playing ? "playing" : "paused"),
                    code = playbackCode, position = session.Position.TotalSeconds, duration = session.NaturalDuration.TotalSeconds
                });
            default: throw new IOException();
        }
        return "ok";
    }
}
