using System.Drawing.Drawing2D;
using System.Text.Json.Nodes;

sealed partial class Reverb
{
    void WindowButtons(JsonObject spec) => SetTitleControls(view,modal.IsEmpty,
        ColorTranslator.FromHtml(Str(spec,"toolbar")),i=>spec["windowLabels"]![i]!.GetValue<string>());
}

abstract class ReverbWindow : Form
{
    Control? titleSurface;
    protected readonly List<WindowButton> windowButtons = new();
    protected readonly bool unifiedTitle = !SystemInformation.HighContrast;

    // Remove the caption at creation. Reclaiming only its client space
    // still lets Windows paint over the custom buttons in WM_PRINT.
    // Keep the sizing frame, system menu and minimize/maximize styles.
    protected override CreateParams CreateParams
    {
        get {
            const int CaptionStyle=0x00C00000;
            var cp=base.CreateParams;
            if (unifiedTitle) cp.Style &= ~CaptionStyle;
            return cp;
        }
    }

    protected override void WndProc(ref Message m)
    {
        const int HitTest = 0x84, Client = 1, Caption = 2;
        base.WndProc(ref m);
        if (unifiedTitle && m.Msg == HitTest && m.Result == Client && titleSurface != null) {
            var pt = PointToClient(new Point((short)m.LParam.ToInt64(), (short)(m.LParam.ToInt64() >> 16)));
            if (pt.Y < LogicalToDeviceUnits(52)) {
                var target=titleSurface.GetChildAtPoint(titleSurface.PointToClient(PointToScreen(pt)),GetChildAtPointSkip.Invisible);
                if (target is null or Label) m.Result = Caption;
            }
        }
    }

    protected sealed class WindowButton(int index) : Button
    {
        public bool Hover;
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.Half;
            g.ScaleTransform(Width/20f,Height/20f);
            var tint = index switch { 0=>0xff5f57, 1=>0xffbd2e, _=>0x28c840 };
            using var fill = new SolidBrush(Color.FromArgb(tint | unchecked((int)0xff000000)));
            using var edge = new Pen(Color.FromArgb(36,Color.Black),.75f);
            g.FillEllipse(fill,4,4,12,12);
            g.DrawEllipse(edge,4,4,12,12);
            if (Hover || (Focused && ShowFocusCues)) {
                using var ink = new Pen(Color.FromArgb(159,Color.Black),1.3f);
                if (index == 0) { g.DrawLine(ink,7,7,13,13); g.DrawLine(ink,7,13,13,7); }
                else {
                    g.DrawLine(ink,6,10,14,10);
                    if (index == 2) g.DrawLine(ink,10,6,10,14);
                }
            }
            if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g,new Rectangle(1,1,18,18));
        }
    }

    protected void SetTitleControls(Control surface, bool visible, Color color, Func<int,string> label)
    {
        int Px(int value)=>LogicalToDeviceUnits(value);
        titleSurface=visible?surface:null;
        if (!unifiedTitle) return;
        if (windowButtons.Count == 0) {
            void Hover(bool show) {
                foreach(var b in windowButtons) { b.Hover=show; b.Invalidate(); }
            }
            for (int i=0;i<3;i++) {
                var button = new WindowButton(i) { FlatStyle=FlatStyle.Flat, TabStop=true };
                button.MouseEnter+=(_,_)=>Hover(true);
                button.MouseLeave+=(_,_)=>Hover(false);
                windowButtons.Add(button);
                surface.Controls.Add(button);
            }
            windowButtons[0].Click+=(_,_)=>Close();
            windowButtons[1].Click+=(_,_)=>WindowState=FormWindowState.Minimized;
            windowButtons[2].Click+=(_,_)=>WindowState=WindowState==FormWindowState.Maximized?
                FormWindowState.Normal:FormWindowState.Maximized;
        }
        for (int i=0;i<3;i++) {
            var b=windowButtons[i];
            b.Visible=visible;
            b.BackColor=color;
            b.AccessibleName=label(i==2 && WindowState==FormWindowState.Maximized?3:i);
            b.SetBounds(Px(16+i*20),Px(16),Px(20),Px(20));
        }
    }
}
