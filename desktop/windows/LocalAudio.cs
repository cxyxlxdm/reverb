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

    async Task<object> StoreAudio(string source, bool local)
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
                int count;
                while ((count = await input.ReadAsync(buffer, timeout.Token)) > 0) {
                    size += count;
                    if (size > 1L << 30) throw new InvalidDataException();
                    await output.WriteAsync(buffer.AsMemory(0, count), timeout.Token);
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

    string Export(string data)
    {
        using var doc = JsonDocument.Parse(data);
        var ext = doc.RootElement.GetProperty("type").GetString() switch { "opml" => "opml", "txt" => "txt", _ => "json" };
        using var dialog = new SaveFileDialog { FileName = "Reverb." + ext, DefaultExt = ext,
            Filter = ext.ToUpperInvariant() + "|*." + ext };
        if (dialog.ShowDialog(this) != DialogResult.OK) return "";
        File.WriteAllText(dialog.FileName, doc.RootElement.GetProperty("text").GetString());
        return "ok";
    }
}
