using System.Drawing.Drawing2D;
using System.Text.Json;

sealed partial class Reverb
{
    // The screen preview, clipboard and PNG all use the same 3x raster.
    Bitmap SharePoster(JsonElement item)
    {
        string Get(string key)=>item.GetProperty(key).GetString()!;
        bool song=Get("layout")=="song", lyrics=Get("layout")=="lyrics", stamps=Get("layout") is "month" or "seals", dark=song||lyrics||stamps;
        var image=new Bitmap(1080,1440);
        using var g=Graphics.FromImage(image);
        g.ScaleTransform(3,3);
        g.SmoothingMode=SmoothingMode.AntiAlias;
        g.InterpolationMode=InterpolationMode.HighQualityBicubic;
        g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
        Color Hex(string hex)=>ColorTranslator.FromHtml(hex);
        using var ink=new SolidBrush(Hex(dark?"#ffffff":"#183f41"));
        using var sub=new SolidBrush(Hex(dark?"#a6d6cc":"#55706a"));
        using var gold=new SolidBrush(Hex("#e9c779"));
        g.Clear(Hex(dark?"#0e1416":"#faf6eb"));
        using var cover=MediaCell.Cover(Get("cover"),thumbnails);
        void Picture(Image source,int x,int y,int w,int h,int radius) {
            float scale=Math.Max((float)w/source.Width,(float)h/source.Height);
            using var brush=new TextureBrush(source,WrapMode.TileFlipXY);
            brush.TranslateTransform(x+(w-source.Width*scale)/2,y+(h-source.Height*scale)/2);
            brush.ScaleTransform(scale,scale);
            if (radius==0) g.FillRectangle(brush,x,y,w,h);
            else {
                using var path=MediaCell.Round(x,y,w,h,radius);
                g.FillPath(brush,path);
            }
        }
        void TextBlock(string text,int x,int y,int w,int h,int size,Brush color,bool bold=false,bool centered=false,int minimum=0) {
            if (text.Length==0) return;
            using var format=new StringFormat { Trimming=StringTrimming.EllipsisCharacter,
                Alignment=centered?StringAlignment.Center:StringAlignment.Near, LineAlignment=StringAlignment.Center };
            for (int pt=size;pt>=Math.Max(1,minimum);pt--) {
                using var font=Typeface(text,pt,bold);
                if (minimum>0 && pt>minimum && g.MeasureString(text,font,w,format).Height>h) continue;
                g.DrawString(text,font,color,new RectangleF(x,y,w,h),format);
                return;
            }
        }
        if (stamps) {
            bool month=Get("layout")=="month";
            TextBlock(Get("title"),16,19,328,36,23,ink,true,true);
            TextBlock(Get("author"),16,55,328,23,13,sub,false,true);
            using var tint=new SolidBrush(Hex("#183f41"));
            int i=0;
            foreach(var entry in item.GetProperty("cells").EnumerateArray()){
                string title=entry[0].GetString()!, value=entry[1].GetString()!;
                if(month){
                    int x=19+i%7*46,y=85+i/7*45;
                    TextBlock(title,x,y,46,20,12,sub,false,true);
                    TextBlock(value,x,y+18,46,24,14,gold,true,true,10);
                }else{
                    int x=18+i%3*108,y=88+i/3*80;
                    using var shape=MediaCell.Round(x+34,y,40,40,10);
                    g.FillPath(tint,shape);
                    TextBlock(title,x,y,108,40,22,sub,true,true);
                    TextBlock(value,x+3,y+42,102,32,10,ink,false,true);
                }
                i++;
            }
        } else if (song) {
            using var bg=new LinearGradientBrush(new Rectangle(0,0,360,480),Hex("#1a3838"),Hex("#0d1417"),50f);
            g.FillRectangle(bg,0,0,360,480);
            g.FillEllipse(Brushes.Black,109,55,218,218);
            using var groove=new Pen(Hex("#242628"),.7f);
            for (int r=47;r<=107;r+=3) g.DrawEllipse(groove,218-r,164-r,r*2,r*2);
            g.FillEllipse(gold,179,125,78,78);
            g.FillEllipse(Brushes.Black,214,160,8,8);
            Picture(cover!,34,64,200,200,14);
            TextBlock(Get("title"),20,287,320,57,20,ink,true,true);
            TextBlock(Get("author"),20,348,320,44,15,sub,false,true);
        } else {
            Picture(cover!,0,0,360,lyrics?160:195,0);
            if (lyrics) {
                using var fade=new LinearGradientBrush(new Rectangle(0,65,360,96),Color.Transparent,Hex("#0e1416"),90f);
                g.FillRectangle(fade,0,65,360,96);
                TextBlock("“",22,120,65,74,56,gold,true);
                TextBlock(Get("quote"),30,181,300,148,21,ink,false,false,10);
                g.FillRectangle(gold,30,339,28,1.5f);
                TextBlock(Get("title"),30,349,300,39,15,sub,true);
                TextBlock(Get("author"),30,390,300,20,13,ink);
            } else {
                bool quote=Get("quote").Length>0;
                if (Get("time").Length>0) {
                    using var shade=new SolidBrush(Color.FromArgb(155,10,38,40));
                    using var rounded=MediaCell.Round(20,18,90,28,14);
                    g.FillPath(shade,rounded);
                    TextBlock(Get("time"),20,18,90,28,14,Brushes.White,false,true);
                }
                if (quote) TextBlock(Get("quote"),30,209,300,109,17,ink,false,false,10);
                TextBlock(Get("title"),30,quote?322:228,300,quote?54:88,quote?17:22,ink,true);
                TextBlock(Get("author"),30,quote?378:322,300,29,14,sub);
            }
        }
        if (item.GetProperty("credit").GetBoolean()) {
            using var logo=MediaCell.Cover("guide",thumbnails);
            Picture(logo!,20,428,36,36,8);
            TextBlock("余音 · Reverb",64,426,210,21,13,ink,true);
            TextBlock(Get("scan"),64,447,210,18,11,sub);
            var code=item.GetProperty("code");
            int n=code.GetArrayLength(),unit=180/(n+8),start=930-n*unit/2;
            g.ResetTransform();
            g.SmoothingMode=SmoothingMode.None;
            g.FillRectangle(Brushes.White,840,1248,180,180);
            int cy=start+408;
            foreach (var row in code.EnumerateArray()) {
                int cx=start;
                foreach (char bit in row.GetString()!) {
                    if(bit=='1') g.FillRectangle(Brushes.Black,cx,cy,unit,unit);
                    cx+=unit;
                }
                cy+=unit;
            }
        }
        return image;
    }
}
