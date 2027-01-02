using System.Text.Json.Nodes;

sealed partial class Reverb
{
    NativePrompt? promptWindow;
    int promptId;

    // The model keeps the underlying page. Only the native dialog owns the
    // draft and the default button until it closes.
    bool UpdatePrompt(JsonObject next)
    {
        var request=next["prompt"];
        int id=request==null?0:Num(request,"id");
        if (id==promptId) return id!=0;
        promptId=id;
        if (promptWindow!=null) promptWindow.DialogResult=DialogResult.Cancel;
        if (request==null) return false;
        // Enter the modal loop after returning to the model's stdout reader.
        BeginInvoke(new Action(()=>{
            if (IsDisposed || promptId!=id) return;
            using var dialog=new NativePrompt(request,next);
            promptWindow=dialog;
            bool ok=dialog.ShowDialog(this)==DialogResult.OK;
            if (promptWindow==dialog) promptWindow=null;
            if (promptId==id) Post(new {control=new {id,@event="prompt",value=ok?dialog.Draft:null}});
        }));
        return true;
    }

    sealed class NativePrompt : ReverbWindow
    {
        readonly Font bodyFont;
        readonly Font? titleFont;
        Rectangle titleBounds;
        // Preserve the OS caption in high contrast. Otherwise the alert owns
        // one title, inset above the input, with a draggable background.
        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (unifiedTitle && m.Msg==0x84 && m.Result==1) {
                var at=PointToClient(new Point((short)m.LParam.ToInt64(),(short)(m.LParam.ToInt64()>>16)));
                if (at.Y<titleBounds.Bottom) m.Result=2;
            }
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            if (titleFont==null) return;
            TextRenderer.DrawText(e.Graphics,Text,titleFont,titleBounds,ForeColor,
                TextFormatFlags.SingleLine|TextFormatFlags.NoPrefix|TextFormatFlags.EndEllipsis|
                TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter);
        }
        readonly TextBox? editor;
        public string Draft => editor?.Text ?? "";
        public NativePrompt(JsonNode request, JsonNode palette)
        {
            Text=Str(request,"title");
            StartPosition=FormStartPosition.CenterParent;
            FormBorderStyle=FormBorderStyle.FixedDialog;
            MaximizeBox=MinimizeBox=ShowInTaskbar=ShowIcon=false;
            AutoScaleMode=AutoScaleMode.None;
            int D(int n)=>LogicalToDeviceUnits(n);
            bool destructive=request["value"]==null;
            string message=Str(request,"message");
            double scale=palette["scale"]!.GetValue<double>();
            bodyFont=Typeface(Text+message+Str(request,"cancel"),D((int)Math.Round(13*scale)),false);
            Font=bodyFont;
            if (!SystemInformation.HighContrast) {
                BackColor=ColorTranslator.FromHtml(Str(palette,"panel"));
                ForeColor=ColorTranslator.FromHtml(Str(palette,"ink"));
            }
            var cancel=new Button { Text=Str(request,"cancel"),DialogResult=DialogResult.Cancel,UseMnemonic=false };
            var ok=new Button { Text=Str(request,"ok"),DialogResult=DialogResult.OK,UseMnemonic=false };
            int gap=D(10),pad=D(20);
            int width=Math.Max(D(320),2*Math.Max(ok.PreferredSize.Width,cancel.PreferredSize.Width)+gap);
            int height=Math.Max(D(30),bodyFont.Height+D(12));
            int y=pad;
            if (unifiedTitle) {
                titleFont=Typeface(Text,D((int)Math.Round(15*scale)),true);
                width=Math.Max(width,Math.Min(D(520),TextRenderer.MeasureText(Text,titleFont).Width));
                titleBounds=new Rectangle(pad,y,width,titleFont.Height+D(4));
                y=titleBounds.Bottom+D(12);
            }
            if (destructive) {
                var label=new Label { Text=message,UseMnemonic=false,AutoSize=true,MaximumSize=new(width,0),Location=new(pad,y) };
                Controls.Add(label);
                y+=label.PreferredHeight;
                if(!SystemInformation.HighContrast)ok.ForeColor=BackColor.GetBrightness()<.5?Color.Salmon:Color.Firebrick;
            } else {
                editor=new TextBox { Text=Str(request,"value"),MaxLength=Num(request,"limit"),AccessibleName=Text,
                    Location=new(pad,y),Width=width,TabIndex=0,BackColor=BackColor,ForeColor=ForeColor };
                editor.TextChanged+=(_,_)=>ok.Enabled=!string.IsNullOrWhiteSpace(editor.Text);
                ok.Enabled=!string.IsNullOrWhiteSpace(editor.Text);
                Controls.Add(editor);
                y+=editor.Height;
            }
            y+=pad;
            cancel.SetBounds(pad,y,(width-gap)/2,height);
            ok.SetBounds(cancel.Right+gap,y,width-gap-cancel.Width,height);
            Controls.AddRange([cancel,ok]);
            ClientSize=new(width+pad*2,y+height+pad);
            CancelButton=cancel;
            AcceptButton=destructive?cancel:ok;
            ActiveControl=(Control?)editor??cancel;
            Shown+=(_,_)=>{
                CaptionTheme(this,BackColor.GetBrightness()<.5);
                editor?.SelectAll();
            };
        }
        protected override void Dispose(bool disposing)
        {
            if (disposing) { bodyFont.Dispose(); titleFont?.Dispose(); }
            base.Dispose(disposing);
        }
    }
}
