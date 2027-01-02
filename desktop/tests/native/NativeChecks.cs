using System.Text.Json;
using System.Text.Json.Nodes;
using Windows.ApplicationModel.DataTransfer;

// Compiled only into the test program. Exercise the production controls
// without starting the model, invoking a share target or opening an account.
internal static class NativeChecks
{
    [STAThread]
    static int Main()
    {
        ApplicationConfiguration.Initialize();
        return Reverb.CheckWindow();
    }
}

sealed partial class Reverb
{
    internal static int CheckWindow()
    {
        using var app = new Reverb();
        app.Shown -= app.Start;
        int result = 1;
        app.Shown += async (_,_) => {
            try {
                await app.CheckNative();
                result = 0;
            } catch (Exception error) {
                Console.Error.WriteLine(error);
            } finally {
                Application.ExitThread();
            }
        };
        Application.Run(app);
        return result;
    }

    async Task CheckNative()
    {
        static void Check(bool ok,string name) {
            if (!ok) throw new InvalidOperationException(name);
        }
        if (unifiedTitle) {
            frame=JsonNode.Parse("""{"windowLabels":["Close","Minimize","Zoom","Restore"],"toolbar":"#f5f4f4"}""")!.AsObject();
            WindowButtons(frame);
            Check(windowButtons.Count==3 && windowButtons[0].Visible,"window controls");
            var screen=view.PointToScreen(new Point(Px(126),Px(24)));
            var hit=System.Windows.Forms.Message.Create(Handle,0x84,0,(IntPtr)((screen.Y<<16)|(screen.X&65535)));
            WndProc(ref hit);
            Check(hit.Result==2,"draggable caption");
            windowButtons[2].PerformClick();
            Check(WindowState==FormWindowState.Maximized,"zoom");
            windowButtons[2].PerformClick();
            Check(WindowState==FormWindowState.Normal,"restore");
            Console.WriteLine("Title drag hit test, maximize and restore passed");
        }
        var text = (await SharePackage(JsonSerializer.SerializeToElement(new {title="Share text",text="余音 Reverb"}))).GetView();
        Check(await text.GetTextAsync()=="余音 Reverb" && !text.Contains(StandardDataFormats.Bitmap),"text package");
        var image = (await SharePackage(JsonSerializer.SerializeToElement(new {
            title="Share image",poster=new {layout="song",title="余音",author="Reverb",cover="guide",credit=false}
        }))).GetView();
        Check(!image.Contains(StandardDataFormats.Text),"image only");
        var bitmap=await image.GetBitmapAsync();
        using var stream=await bitmap.OpenReadAsync();
        var decoder=await Windows.Graphics.Imaging.BitmapDecoder.CreateAsync(stream);
        Check(decoder.PixelWidth==1080 && decoder.PixelHeight==1440,"image size");
        Console.WriteLine("Windows share text and bitmap passed");
    }
}
