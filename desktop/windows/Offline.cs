using System.Diagnostics;
using System.Text;
using System.Text.Json;

sealed partial class Reverb
{
    CancellationTokenSource? offline;

    string Tool(string key, string name)
    {
        string file = Environment.GetEnvironmentVariable("REVERB_" + key) ?? Path.Combine(home, "tools", name);
        if (!Path.IsPathFullyQualified(file) || file.StartsWith(@"\\") || !File.Exists(file))
            throw new IOException();
        return file;
    }

    static async Task<string> RunTool(string dir, CancellationToken token, string exe, string[] args, string? input = null)
    {
        token.ThrowIfCancellationRequested();
        var utf8 = new UTF8Encoding(false);
        var start = new ProcessStartInfo(exe) {
            WorkingDirectory = dir, UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardInput = true, StandardInputEncoding = utf8,
            RedirectStandardOutput = true, StandardOutputEncoding = utf8, RedirectStandardError = true
        };
        start.Environment["PYTHONUTF8"] = "1";
        foreach (var arg in args) start.ArgumentList.Add(arg);
        using var proc = Process.Start(start) ?? throw new IOException();
        using var stop = token.Register(() => {
            try { proc.Kill(true); } catch (InvalidOperationException) { }
        });
        var errors = proc.StandardError.BaseStream.CopyToAsync(Stream.Null);
        var output = input == null ? null : proc.StandardOutput.ReadToEndAsync();
        var discard = input == null ? proc.StandardOutput.BaseStream.CopyToAsync(Stream.Null) : Task.CompletedTask;
        try {
            if (input != null) await proc.StandardInput.WriteAsync(input);
            proc.StandardInput.Close();
            await proc.WaitForExitAsync();
            await Task.WhenAll(errors, discard);
            if (proc.ExitCode != 0) throw new IOException();
            return output == null ? "" : await output;
        } finally {
            if (!proc.HasExited) proc.Kill(true);
        }
    }

    async Task<string> Offline(string data)
    {
        using var doc = JsonDocument.Parse(data);
        string Get(string key) => doc.RootElement.GetProperty(key).GetString()!;
        string action = Get("action");
        if (action == "cancel") { offline?.Cancel(); return "ok"; }
        if (offline != null) throw new IOException();
        var folder = Directory.CreateTempSubdirectory("reverb-");
        using var timer = new CancellationTokenSource(TimeSpan.FromHours(1));
        offline = timer;
        string work = folder.FullName;
        try {
            if (action == "translate") {
                string source = Get("from"), target = Get("to"), text = Get("text");
                if (!(source == "en" && target == "zh" || source == "zh" && target == "en") ||
                    text.Length == 0 || Encoding.UTF8.GetByteCount(text) > 4 << 20) throw new IOException();
                return await RunTool(work, timer.Token, Tool("TRANSLATOR", "argos-translate.exe"),
                    ["--from-lang", source, "--to-lang", target], text);
            }
            if (action != "transcribe") throw new IOException();
            string audio = MediaFile(Get("id"));
            if (File.GetAttributes(audio).HasFlag(FileAttributes.ReparsePoint)) throw new IOException();
            string model = Tool("WHISPER_MODEL", "model.bin"), whisper = Tool("WHISPER", "whisper-cli.exe");
            await RunTool(work, timer.Token, Tool("FFMPEG", "ffmpeg.exe"),
                ["-nostdin", "-protocol_whitelist", "file", "-format_whitelist", "mp3,wav,mov,flac,ogg,matroska,aac",
                 "-i", audio, "-vn", "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", "audio.wav"]);
            await RunTool(work, timer.Token, whisper,
                ["-m", model, "-l", "auto", "-f", "audio.wav", "-ovtt", "-of", "result"]);
            var result = Path.Combine(work, "result.vtt");
            if (new FileInfo(result).Length > 4 << 20) throw new IOException();
            return await File.ReadAllTextAsync(result, timer.Token);
        } finally {
            offline = null;
            folder.Delete(true);
        }
    }
}
