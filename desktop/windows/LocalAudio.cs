using System.Text.Json;
using System.Text.RegularExpressions;

sealed partial class Reverb
{
    string Media => Path.Combine(home, "media");
    static readonly string[] AudioFormats = [".mp3", ".wav", ".m4a", ".aac", ".ogg", ".flac", ".opus", ".webm"];

    // 下载和导入都只管理应用目录里的副本。删除不接受来自订阅或备份的文件路径。
    string MediaFile(string id)
    {
        if (!Regex.IsMatch(id, @"\A[0-9a-f]{32}\.[a-z0-9]+\z") || !AudioFormats.Contains(Path.GetExtension(id)))
            throw new ArgumentException();
        return Path.Combine(Media, id);
    }

    async Task<object> StoreAudio(string source, bool local, Action<int>? progress = null)
    {
        var url = local ? null : new Uri(source);
        if (url != null && (url.Scheme is not ("https" or "http") || url.UserInfo.Length != 0))
            throw new ArgumentException();
        var suffix = Path.GetExtension(url?.AbsolutePath ?? source).ToLowerInvariant();
        var id = Guid.NewGuid().ToString("N") + (AudioFormats.Contains(suffix) ? suffix : ".mp3");
        string path = MediaFile(id), temp = Path.ChangeExtension(path, ".part");
        using var timeout = new CancellationTokenSource(TimeSpan.FromMinutes(30));
        using var response = local ? null : await client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, timeout.Token);
        response?.EnsureSuccessStatusCode();
        if (response?.Content.Headers.ContentType?.MediaType?.Split('/')[0] is "image" or "text")
            throw new InvalidDataException();
        await using var input = local ? File.OpenRead(source) : await response!.Content.ReadAsStreamAsync(timeout.Token);
        long size = 0;
        try {
            await using (var output = new FileStream(temp, FileMode.CreateNew, FileAccess.Write, FileShare.None, 131072, true)) {
                var buffer = new byte[131072];
                int count, last = -1;
                while ((count = await input.ReadAsync(buffer, timeout.Token)) > 0) {
                    size += count;
                    if (size > 1L << 30) throw new InvalidDataException();
                    await output.WriteAsync(buffer.AsMemory(0, count), timeout.Token);
                    if (progress != null && response?.Content.Headers.ContentLength is long length && length > 0) {
                        int percent = (int)Math.Min(99, size * 100 / length);
                        if (percent > last) progress(last = percent);
                    }
                }
            }
            if (size == 0 || (response?.Content.Headers.ContentLength is long expected && size != expected))
                throw new InvalidDataException();
            File.Move(temp, path);
            return new { id, uri = new Uri(path).AbsoluteUri, size, title = local ? Path.GetFileNameWithoutExtension(source) : "" };
        } finally { File.Delete(temp); }
    }

    async Task<string> ImportAudio()
    {
        using var dialog = new OpenFileDialog { Multiselect = true,
            Filter = "Audio|" + string.Join(";", AudioFormats.Select(f => "*" + f)) };
        var tracks = new List<object>();
        if (dialog.ShowDialog(this) == DialogResult.OK)
            foreach (var path in dialog.FileNames) {
                try { tracks.Add(await StoreAudio(path, true)); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        return JsonSerializer.Serialize(tracks);
    }

    // 稿件与每五秒写一次的播放记录分开。外部输入永远不作为文件名。
    string Reading(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var payload = doc.RootElement;
        var action = payload.GetProperty("action").GetString();
        var folder = Path.Combine(home, "readings");
        Directory.CreateDirectory(folder);
        if (File.GetAttributes(folder).HasFlag(FileAttributes.ReparsePoint)) throw new IOException();
        if (action == "clear") {
            foreach (var item in Directory.EnumerateFiles(folder))
                if (Regex.IsMatch(Path.GetFileName(item), @"\A[0-9a-f]{64}\.(json|tmp)\z")) File.Delete(item);
            return "ok";
        }
        var key = System.Text.Encoding.UTF8.GetBytes(payload.GetProperty("key").GetString()!);
        var name = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(key));
        var path = Path.Combine(folder, name + ".json");
        if (action == "delete") { File.Delete(path); return "ok"; }
        if (action == "load") {
            if (!File.Exists(path)) return "";
            if (File.GetAttributes(path).HasFlag(FileAttributes.ReparsePoint)) throw new IOException();
            return File.ReadAllText(path);
        }
        if (action != "save") throw new ArgumentException();
        var text = payload.GetProperty("text").GetString()!;
        if (System.Text.Encoding.UTF8.GetByteCount(text) > 4 << 20) throw new InvalidDataException();
        var tmp = Path.ChangeExtension(path, ".tmp");
        File.Delete(tmp);
        try {
            using (var writer = new StreamWriter(new FileStream(tmp, FileMode.CreateNew, FileAccess.Write)))
                writer.Write(text);
            File.Move(tmp, path, true);
        } finally { File.Delete(tmp); }
        return "ok";
    }

    string Export(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var ext = doc.RootElement.GetProperty("type").GetString() switch { "opml" => "opml", "txt" => "txt", "md" => "md", "png" => "png", _ => "json" };
        using var dialog = new SaveFileDialog { FileName = "Reverb." + ext, DefaultExt = ext,
            Filter = ext.ToUpperInvariant() + "|*." + ext };
        if (dialog.ShowDialog(this) != DialogResult.OK) return "";
        var text = doc.RootElement.GetProperty("text").GetString()!;
        if (ext == "png") File.WriteAllBytes(dialog.FileName, Convert.FromBase64String(text));
        else File.WriteAllText(dialog.FileName, text);
        return "ok";
    }
}
