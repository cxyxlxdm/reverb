using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

// Credentials never cross the UI bridge. The two providers have different
// protection scopes and may only receive their own session.
sealed class Sessions(string home)
{
    internal static (string key, string domain, string origin) Scope(string name) => name switch {
        "bilibili" => ("SESSDATA", ".bilibili.com", "https://api.bilibili.com/"),
        "netease" => ("MUSIC_U", ".music.163.com", "https://music.163.com/"),
        _ => throw new IOException()
    };
    record Session(string Value, long Expires);
    internal string DeviceId()
    {
        var path = Path.Combine(home, "netease-device");
        if (File.Exists(path)) {
            var value = File.ReadAllText(path);
            if (value.Length == 52 && value.All(char.IsAsciiHexDigitUpper)) return value;
        }
        var id = Convert.ToHexString(RandomNumberGenerator.GetBytes(26));
        File.WriteAllText(path, id);
        return id;
    }
    string FileName(string name) => Path.Combine(home, Scope(name).key + ".protected");
    static byte[] Purpose(string name) => Encoding.UTF8.GetBytes("Reverb/1/" + name);
    static bool Valid(Session data) => data.Value.Length is > 0 and < 8192 &&
        data.Value.All(c => c > 32 && c < 127 && c != ';') &&
        data.Expires > DateTimeOffset.UtcNow.ToUnixTimeSeconds();
    internal void Save(string name, string value, long expires)
    {
        string path = FileName(name);
        var data = new Session(value, expires);
        if (!Valid(data)) throw new IOException();
        var cipher = ProtectedData.Protect(JsonSerializer.SerializeToUtf8Bytes(data), Purpose(name),
            DataProtectionScope.CurrentUser);
        File.WriteAllBytes(path + ".tmp", cipher);
        File.Move(path + ".tmp", path, true);
    }
    internal string? Read(string name)
    {
        string path = FileName(name);
        if (!File.Exists(path)) return null;
        var bytes = ProtectedData.Unprotect(File.ReadAllBytes(path), Purpose(name), DataProtectionScope.CurrentUser);
        var data = JsonSerializer.Deserialize<Session>(bytes)!;
        if (Valid(data)) return data.Value;
        Forget(name);
        return null;
    }
    internal void Forget(string name)
    {
        var path = FileName(name);
        if (name == "netease") File.Delete(Path.Combine(home, "netease-device"));
        File.Delete(path);
        File.Delete(path + ".tmp");
    }
}
