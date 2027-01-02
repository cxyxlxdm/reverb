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
        using (var reader=new PolicyParagraph { Width=Px(182), Height=Px(360) })
        using (var font=Typeface("隐私",Px(13),false)) {
            const string copy="隐私与数据 Privacy and permissions. Choisissez une langue. 最后一行。";
            reader.Font=font;
            reader.SetContent(copy,16);
            int second=reader.GetFirstCharIndexFromLine(1);
            Check(second>0 && reader.WrappedLines>=2 && reader.ReadOnly && !reader.DetectUrls,"privacy wrap");
            int pitch=reader.GetPositionFromCharIndex(second).Y-reader.GetPositionFromCharIndex(0).Y;
            Check(Math.Abs(pitch-Px(16))<=1,"privacy line pitch "+pitch);
            reader.Select(0,5);
            reader.SetContent(copy,16);
            Check(reader.SelectedText=="隐私与数据","privacy selection on scroll");
            reader.Width=Px(720);
            Check(reader.WrappedLines==1,"privacy reflow");
            Console.WriteLine("WinForms privacy wrap, selection and reflow passed");
        }
        using (var editor=new TextBox { BorderStyle=BorderStyle.None, Width=64 }) {
            view.Controls.Add(editor);
            editor.CreateControl();
            const string url="https://example.invalid/live0";
            SetEditorValue(editor,Px(310),url);
            Check(editor.GetPositionFromCharIndex(0).X>=0 && editor.SelectionStart==url.Length,"prefilled editor URL");
            Console.WriteLine("Prefilled editor URL origin passed");
        }
        Check(PageStep(0,3,-104)==0 && PageStep(2,3,104)==0 && PageStep(1,3,52)==0 &&
              PageStep(1,3,104)==1 && PageStep(1,3,-104)==-1,"pager limits");
        Check(TabMarker([20,60,120],1,70)==90 && TabMarker([20,60,120],0,-90)==20 &&
              DragOffset(52,1,3)==-26 && DragOffset(52,2,3)==-8,"interactive marker");
        Console.WriteLine("WinForms tab interpolation and edge resistance passed");
        var chips=new JsonArray();
        for(int i=0;i<5;i++)chips.Add(new JsonObject{
            ["text"]=new string((char)('A'+i),60),["size"]=13,["selected"]=i==4});
        clip=new(0,52,500,400);top=10;
        PlaylistStrip(chips,20,60,400,32);
        Check(cells.All(c=>c.Rect.Y==60 && c.Rect.Width==208) && chipOffset==672 && chipLimit==672,"playlist cap");
        Check(!ScrollChips(new(24,98),-52) && ScrollChips(new(24,108),-52) && chipOffset==620,"playlist wheel");
        Check(ScrollChips(new(24,108),-2000) && chipOffset==0,"playlist edge");
        cells.Clear();clip=chipBox=Rectangle.Empty;top=0;
        Console.WriteLine("WinForms horizontal playlist strip passed");
        if (unifiedTitle) {
            frame=JsonNode.Parse("""{"windowLabels":["Close","Minimize","Zoom","Restore"],"toolbar":"#f5f4f4"}""")!.AsObject();
            WindowButtons(frame);
            Check(windowButtons.Count==3 && windowButtons[0].Visible,"window controls");
            var screen=view.PointToScreen(new Point(Px(126),Px(24)));
            var hit=System.Windows.Forms.Message.Create(Handle,0x84,0,(IntPtr)((screen.Y<<16)|(screen.X&65535)));
            WndProc(ref hit);
            Check(hit.Result==2,"draggable caption");
            Check((CreateParams.Style & 0x00C00000)==0,"single titlebar");
            using (var capture=new Bitmap(Width,Height)) {
                DrawToBitmap(capture,new Rectangle(Point.Empty,Size));
                Point dot=windowButtons[0].PointToScreen(new Point(Px(10),Px(10)));
                int red=0;
                for (int y=-Px(6);y<=Px(6);y++) {
                    var pixel=capture.GetPixel(dot.X-Left,dot.Y-Top+y);
                    if (pixel.R>200 && pixel.G<145 && pixel.B<145) red++;
                }
                Check(red>=Px(10),"unobstructed title controls");
            }
            windowButtons[2].PerformClick();
            Check(WindowState==FormWindowState.Maximized,"zoom");
            windowButtons[2].PerformClick();
            Check(WindowState==FormWindowState.Normal,"restore");
            Console.WriteLine("Title drag hit test, maximize and restore passed");
        }
        var events = new List<string>();
        using (var settings = new PreferencesWindow((key,_)=>events.Add(key))) {
            using var data=JsonDocument.Parse("""
                {"title":"Settings","windowLabels":["Close","Minimize","Zoom","Restore"],
                 "dark":true,"accent":"#29776a","editing":false,
                 "groups":[{"label":"Scenes","help":"","rows":[
                  {"key":"action.custom","kind":"action","label":"Customize navigation"},
                  {"key":"quickAccess","kind":"routes","label":"Quick access","hint":"Temporary","options":["Library"]},
                  {"key":"fontScale","kind":"slider","label":"Scale","options":["85%","100%","130%"],"value":1},
                  {"key":"contextualRadio","kind":"choice","label":"Mix","options":["Random","Contextual"],"value":0}
                 ]}]}
                """);
            settings.Apply(data.RootElement);
            settings.Show(this);
            Control Field(string name)=>settings.Controls.Find(name,true).Single();
            Check(events.Count==0,"silent preference init");
            var quick=Field("quickAccess");
            var custom=(Button)Field("action.custom");
            Check(quick.Width>Px(400) && custom.Width>Px(400) && quick.AccessibleDescription=="Temporary","navigation hit area");
            custom.PerformClick();
            ((TrackBar)Field("fontScale")).Value=2;
            ((ComboBox)Field("contextualRadio")).SelectedIndex=1;
            Check(string.Join(",",events)=="action.custom,fontScale,contextualRadio","preference dispatch");
            events.Clear();
            settings.Apply(data.RootElement);
            Check(events.Count==0 && ((TrackBar)Field("fontScale")).Value==1,"silent preference refresh");
            // Opening a shorter article after a scrolled one must start at the top.
            foreach(int count in new[]{52,3}){
                var spec=JsonSerializer.SerializeToElement(new {
                    title="About", windowLabels=new[]{"Close","Minimize","Zoom","Restore"},
                    dark=true, accent="#29776a", editing=true, groups=Array.Empty<object>(),
                    article=new { key="action.custom",back="Back",lines=Enumerable.Range(0,count)
                        .Select(i=>new { style="body",text="Desktop "+i,gap=i==0?0:6 }).ToArray() }
                });
                settings.Apply(spec);
                var pane=(Panel)Field("preferencesArticle");
                var first=pane.Controls[0].Controls.OfType<Label>().First();
                int offset=pane.PointToClient(first.PointToScreen(Point.Empty)).Y;
                int backHeight=pane.Controls[0].Controls.OfType<Button>().Sum(button=>button.Height+Px(8));
                Check(offset>=Px(18)+backHeight && offset<=Px(28)+backHeight,"article starts at top");
                var second=pane.Controls[0].Controls.OfType<Label>().Skip(1).First();
                if(!SystemInformation.HighContrast)
                    Check(second.Top-first.Top==Px(15)+Px(6),"article body pitch");
                if(count>3)pane.AutoScrollPosition=new Point(0,Px(220));
                settings.Apply(data.RootElement);
                Check(ReferenceEquals(custom,Field("action.custom")) && custom.Visible,"restore root controls");
            }
            settings.Close();
            Console.WriteLine("WinForms preferences full rows, slider and mix passed");
        }
        var palette=new JsonObject {["panel"]="#ffffff",["ink"]="#292929",["scale"]=1.0};
        foreach (bool editing in new[]{true,false}) {
            var request=new JsonObject {["title"]=editing?"重命名":"清空音乐播放历史？",
                ["cancel"]="取消",["ok"]=editing?"重命名":"清空播放历史"};
            if(editing){request["value"]="清晨散步";request["limit"]=500;}
            else request["message"]="此操作无法撤销。";
            using var dialog=new NativePrompt(request,palette);
            Exception? failure=null;
            dialog.Shown+=(_,_)=>dialog.BeginInvoke(new Action(()=>{
                try {
                    Check(dialog.Text==request["title"]!.GetValue<string>(),"prompt title");
                    Check(dialog.Owner==this && dialog.Modal,"modal owner");
                    using var bitmap=new Bitmap(dialog.Width,dialog.Height);
                    dialog.DrawToBitmap(bitmap,new Rectangle(Point.Empty,bitmap.Size));
                    string shots=Path.Combine(Environment.GetEnvironmentVariable("GITHUB_WORKSPACE")??Environment.CurrentDirectory,"desktop","build");
                    Directory.CreateDirectory(shots);
                    bitmap.Save(Path.Combine(shots,editing?"prompt-rename.png":"prompt-clear.png"),
                        System.Drawing.Imaging.ImageFormat.Png);
                    if(editing){
                        var input=dialog.Controls.OfType<TextBox>().Single();
                        Check(input.SelectedText=="清晨散步","selected input");
                        input.Text="  ";
                        Check(!((Button)dialog.AcceptButton!).Enabled,"empty input");
                        input.Text="午后书房";
                    } else Check(dialog.AcceptButton==dialog.CancelButton,"safe default");
                    dialog.AcceptButton!.PerformClick();
                } catch(Exception error) {failure=error;dialog.Close();}
            }));
            var result=dialog.ShowDialog(this);
            if(failure!=null)throw failure;
            Check(editing?result==DialogResult.OK && dialog.Draft=="午后书房":result==DialogResult.Cancel,"prompt reply");
        }
        Console.WriteLine("WinForms native prompt focus, submit and safe cancellation passed");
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
