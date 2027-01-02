sealed partial class Reverb
{
    // Use the same face for width measurement and painting. Windows' GDI+
    // fallback for Han text can otherwise select a serif face.
    static readonly HashSet<string> Faces = InstalledFaces();
    static HashSet<string> InstalledFaces()
    {
        var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var family in FontFamily.Families) {
            using (family) names.Add(family.GetName(0x409));
        }
        return names;
    }

    // GDI centres the font cell, including unused ascent. For compact Han
    // titles, align the ink of a single run to the em box, as in GTK. Retain
    // only the last measurement on the visible control, never the bitmap.
    sealed class TitleMetrics
    {
        (string Text,string Face,FontStyle Style,int Em,int Width,int Height) last;
        int shift;

        public int Offset(string text,Font font,Size box)
        {
            int em=(int)font.Size;
            if(SystemInformation.HighContrast || box.Height<em+2 || box.Height>96 ||
               box.Width<em || !text.Any(c=>c is >= '\u4e00' and <= '\u9fff'))return 0;
            int width=Math.Min(box.Width,em*20);
            var key=(text,font.Name,font.Style,em,width,box.Height);
            if(last==key)return shift;
            last=key;
            shift=0;
            using var sample=new Bitmap(width,box.Height);
            using (var g=Graphics.FromImage(sample)){
                g.Clear(Color.White);
                g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
                TextRenderer.DrawText(g,text,font,new Rectangle(Point.Empty,sample.Size),Color.Black,
                    TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine|
                    TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
            }
            var bounds=sample.LockBits(new Rectangle(Point.Empty,sample.Size),
                System.Drawing.Imaging.ImageLockMode.ReadOnly,System.Drawing.Imaging.PixelFormat.Format32bppArgb);
            try {
                var pixels=new int[width];
                int target=(box.Height-em+1)/2;
                int limit=Math.Max(1,em/10);
                for(int y=0;y<=target+limit;y++){
                    System.Runtime.InteropServices.Marshal.Copy(bounds.Scan0+y*bounds.Stride,pixels,0,width);
                    if(pixels.Any(pixel=>(pixel&255)<204)){
                        shift=Math.Clamp(target-y,-limit,limit);
                        break;
                    }
                }
            } finally { sample.UnlockBits(bounds); }
            return shift;
        }
    }

    static bool Traditional;
    static string Face(string text, bool bold)
    {
        if (text.Any(c => c is >= '\u3000' and <= '\u9fff' or >= '\uff01' and <= '\uff60')) {
            // Prefer the locale's UI face, including machines without the UI variants.
            if (Traditional && Faces.Contains("Microsoft JhengHei UI")) return "Microsoft JhengHei UI";
            if (Traditional && Faces.Contains("Microsoft JhengHei")) return "Microsoft JhengHei";
            if (Traditional && Faces.Contains("Noto Sans CJK TC")) return "Noto Sans CJK TC";
            if (Faces.Contains("Microsoft YaHei UI")) return "Microsoft YaHei UI";
            if (Faces.Contains("Microsoft YaHei")) return "Microsoft YaHei";
            if (Faces.Contains("Noto Sans CJK SC")) return "Noto Sans CJK SC";
            if (Faces.Contains("Microsoft JhengHei UI")) return "Microsoft JhengHei UI";
            if (Faces.Contains("Microsoft JhengHei")) return "Microsoft JhengHei";
        }
        return bold && Faces.Contains("Segoe UI Semibold") ? "Segoe UI Semibold" : "Segoe UI";
    }

    static Font Typeface(string text, int pixels, bool bold, bool underline=false)
    {
        string face = Face(text,bold);
        var style = bold && face!="Segoe UI Semibold" ? FontStyle.Bold : FontStyle.Regular;
        if (underline) style |= FontStyle.Underline;
        return new Font(face,pixels,style,GraphicsUnit.Pixel);
    }
}
