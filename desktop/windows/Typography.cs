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
