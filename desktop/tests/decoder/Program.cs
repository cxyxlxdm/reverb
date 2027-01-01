using Windows.Media.MediaProperties;
using Windows.Media.Transcoding;
using Windows.Storage;

if (args is ["--restore", var folder]) {
    var fresh = new Sessions(folder);
    if (fresh.Read("bilibili") != "video-test" || fresh.Read("netease") != "test-sample")
        throw new IOException("DPAPI restart");
    fresh.Forget("netease");
    if (fresh.Read("bilibili") != "video-test" || fresh.Read("netease") != null)
        throw new IOException("DPAPI provider isolation");
    fresh.Forget("bilibili");
    return;
}
var home = Directory.CreateTempSubdirectory();
try {
    var vault = new Sessions(home.FullName);
    var marker = Guid.NewGuid().ToString();
    vault.Save("bilibili", marker, DateTimeOffset.UtcNow.AddMinutes(2).ToUnixTimeSeconds());
    if (File.ReadAllText(home.GetFiles().Single().FullName).Contains(marker) ||
        new Sessions(home.FullName).Read("bilibili") != marker || vault.Read("netease") != null)
        throw new IOException("Session isolation");
    vault.Forget("bilibili");
    if (vault.Read("bilibili") != null) throw new IOException("Forget");
    await new Reverb(vault).CheckLogin();
    var restart = new System.Diagnostics.ProcessStartInfo(Environment.ProcessPath!) { UseShellExecute=false };
    restart.ArgumentList.Add("--restore");
    restart.ArgumentList.Add(home.FullName);
    using var child = System.Diagnostics.Process.Start(restart)!;
    if (!child.WaitForExit(15000) || child.ExitCode != 0 ||
        vault.Read("netease") != null || vault.Read("bilibili") != null || Directory.EnumerateFiles(home.FullName).Any())
        throw new IOException("DPAPI restart cleanup");
    Console.WriteLine("Windows QR fixtures and two-provider DPAPI restart, isolation and logout passed");
} finally { home.Delete(true); }

// A cloud image without a render endpoint can still decode the packaged
// guide via Media Foundation. This probe never ships in the client.
var guide = await StorageFile.GetFileFromPathAsync(Path.GetFullPath(args[0]));
var output = await StorageFile.GetFileFromPathAsync(Path.GetTempFileName());
try {
    var transcode = await new MediaTranscoder().PrepareFileTranscodeAsync(guide, output,
        MediaEncodingProfile.CreateWav(AudioEncodingQuality.Medium));
    if (!transcode.CanTranscode) throw new IOException(transcode.FailureReason.ToString());
    await transcode.TranscodeAsync();
    var bytes = File.ReadAllBytes(output.Path);
    if (bytes.Length < 65536 || !bytes.AsSpan(0,4).SequenceEqual("RIFF"u8) ||
        !bytes.AsSpan(8,4).SequenceEqual("WAVE"u8) || !bytes.Skip(4096).Any(x => x != 0))
        throw new IOException("No decoded audio");
    File.WriteAllBytes(Path.ChangeExtension(guide.Path, ".wav"), bytes);
    Console.WriteLine($"Packaged guide decoded to PCM ({bytes.Length} bytes)");
} finally {
    File.Delete(output.Path);
}
