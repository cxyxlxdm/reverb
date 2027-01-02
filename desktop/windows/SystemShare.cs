using System.Text.Json;
using Windows.ApplicationModel.DataTransfer;
using Windows.Storage.Streams;
using WinRT.Interop;

sealed partial class Reverb
{
    DataTransferManager? shareManager;
    DataPackage? pendingShare;

    // Keep the bitmap in memory. No file paths, cookies or provider URLs
    // are exposed to the share target, only the user's selected payload.
    async Task<DataPackage> SharePackage(JsonElement item)
    {
        var package = new DataPackage { RequestedOperation = DataPackageOperation.Copy };
        package.Properties.Title = item.GetProperty("title").GetString()!;
        if (item.TryGetProperty("poster", out var poster)) {
            using var image = SharePoster(poster);
            using var bytes = new MemoryStream();
            image.Save(bytes, System.Drawing.Imaging.ImageFormat.Png);
            var stream = new InMemoryRandomAccessStream();
            using (var writer = new DataWriter(stream)) {
                writer.WriteBytes(bytes.ToArray());
                await writer.StoreAsync();
                writer.DetachStream();
            }
            stream.Seek(0);
            var bitmap = RandomAccessStreamReference.CreateFromStream(stream);
            package.SetBitmap(bitmap);
            package.Properties.Thumbnail = bitmap;
        } else {
            package.SetText(item.GetProperty("text").GetString()!);
        }
        return package;
    }

    void RequestedShare(DataTransferManager sender, DataRequestedEventArgs args)
    {
        var package = pendingShare;
        pendingShare = null;
        if (package != null && consent) args.Request.Data = package;
    }

    async Task<string> ShowShare(string json)
    {
        using var doc = JsonDocument.Parse(json);
        var package = await SharePackage(doc.RootElement);
        if (IsDisposed || !consent || !ContainsFocus) return "unavailable";
        if (shareManager == null) {
            shareManager = DataTransferManagerInterop.GetForWindow(Handle);
            shareManager.DataRequested += RequestedShare;
        }
        pendingShare = package;
        try {
            DataTransferManagerInterop.ShowShareUIForWindow(Handle);
            return "ok";
        } catch {
            pendingShare = null;
            return "unavailable";
        }
    }

    protected override void OnHandleDestroyed(EventArgs e)
    {
        if (shareManager != null) shareManager.DataRequested -= RequestedShare;
        shareManager = null;
        pendingShare = null;
        base.OnHandleDestroyed(e);
    }
}
