Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class LogoTool {
    // Black background -> transparent, by flood fill from the image edge only
    // (dark pixels inside the logo stay opaque). Pixels next to the cleared area
    // get partial alpha from their brightness so the edge is soft.
    public static Bitmap Key(Bitmap src, int thresh) {
        int w = src.Width, h = src.Height;
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, w, h);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        var px = new byte[w * h * 4];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        var bg = new bool[w * h];
        var q = new Queue<int>();
        Func<int, int> mx = i => Math.Max(px[i * 4], Math.Max(px[i * 4 + 1], px[i * 4 + 2]));
        for (int x = 0; x < w; x++) { q.Enqueue(x); q.Enqueue((h - 1) * w + x); }
        for (int y = 0; y < h; y++) { q.Enqueue(y * w); q.Enqueue(y * w + w - 1); }
        while (q.Count > 0) {
            int i = q.Dequeue();
            if (bg[i] || mx(i) > thresh) continue;
            bg[i] = true;
            int x = i % w, y = i / w;
            if (x > 0) q.Enqueue(i - 1);
            if (x < w - 1) q.Enqueue(i + 1);
            if (y > 0) q.Enqueue(i - w);
            if (y < h - 1) q.Enqueue(i + w);
        }
        for (int i = 0; i < w * h; i++) {
            if (bg[i]) { px[i * 4 + 3] = 0; continue; }
            int x = i % w, y = i / w;
            bool edge = (x > 0 && bg[i - 1]) || (x < w - 1 && bg[i + 1]) || (y > 0 && bg[i - w]) || (y < h - 1 && bg[i + w]);
            if (edge) px[i * 4 + 3] = (byte)Math.Min(255, 64 + mx(i) * 3);
        }
        Marshal.Copy(px, 0, data.Scan0, px.Length);
        bmp.UnlockBits(data);
        return bmp;
    }

    // Draw region r of src into a w x h canvas, fitted (aspect kept) and centred, with
    // pad pixels of margin. fill = background colour (transparent when alpha 0).
    public static Bitmap Fit(Bitmap src, Rectangle r, int w, int h, int pad, Color fill) {
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp)) {
            g.Clear(fill);
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.SmoothingMode = SmoothingMode.HighQuality;
            double s = Math.Min((w - 2.0 * pad) / r.Width, (h - 2.0 * pad) / r.Height);
            int dw = (int)Math.Round(r.Width * s), dh = (int)Math.Round(r.Height * s);
            var dest = new Rectangle((w - dw) / 2, (h - dh) / 2, dw, dh);
            using (var ia = new ImageAttributes()) {
                ia.SetWrapMode(WrapMode.TileFlipXY);
                g.DrawImage(src, dest, r.X, r.Y, r.Width, r.Height, GraphicsUnit.Pixel, ia);
            }
        }
        return bmp;
    }

    // Clear (alpha 0) every pixel above a piecewise-linear top edge or below a
    // piecewise-linear bottom edge. Edges are x/y points (image coordinates), sorted by x.
    static int EdgeAt(int[] xs, int[] ys, int x) {
        if (x <= xs[0]) return ys[0];
        for (int i = 1; i < xs.Length; i++) {
            if (x <= xs[i]) return ys[i - 1] + (ys[i] - ys[i - 1]) * (x - xs[i - 1]) / Math.Max(1, xs[i] - xs[i - 1]);
        }
        return ys[ys.Length - 1];
    }
    public static Bitmap ClearOutside(Bitmap src, int[] topX, int[] topY, int[] botX, int[] botY) {
        int w = src.Width, h = src.Height;
        var b = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(b)) g.DrawImage(src, 0, 0, w, h);
        var data = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        var px = new byte[w * h * 4];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        for (int x = 0; x < w; x++) {
            int top = EdgeAt(topX, topY, x), bot = EdgeAt(botX, botY, x);
            for (int y = 0; y < h; y++) if (y < top || y > bot) px[(y * w + x) * 4 + 3] = 0;
        }
        Marshal.Copy(px, 0, data.Scan0, px.Length);
        b.UnlockBits(data);
        return b;
    }

    // Smallest rectangle holding every pixel with alpha > 8.
    public static Rectangle Bounds(Bitmap b) {
        int minX = b.Width, minY = b.Height, maxX = -1, maxY = -1;
        var data = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var px = new byte[b.Width * b.Height * 4];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        b.UnlockBits(data);
        for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++) {
            if (px[(y * b.Width + x) * 4 + 3] > 8) {
                if (x < minX) minX = x; if (x > maxX) maxX = x;
                if (y < minY) minY = y; if (y > maxY) maxY = y;
            }
        }
        return Rectangle.FromLTRB(minX, minY, maxX + 1, maxY + 1);
    }

    // Uncompressed 32-bit TGA, top-left origin (what WoW reads).
    public static void SaveTga(Bitmap b, string path) {
        int w = b.Width, h = b.Height;
        var data = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var px = new byte[w * h * 4];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        b.UnlockBits(data);
        using (var f = new BinaryWriter(File.Create(path))) {
            f.Write(new byte[] { 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0 });
            f.Write((ushort)w); f.Write((ushort)h);
            f.Write((byte)32); f.Write((byte)0x28);
            f.Write(px); // GDI+ ARGB in memory is B,G,R,A = TGA order
        }
    }
}
'@
