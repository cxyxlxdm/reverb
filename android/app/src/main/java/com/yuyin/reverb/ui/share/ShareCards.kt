package com.yuyin.reverb.ui.share

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import androidx.core.content.FileProvider
import com.yuyin.reverb.R
import com.yuyin.reverb.util.QrCode
import coil.imageLoader
import coil.request.ImageRequest
import com.yuyin.reverb.data.local.SettingsStore
import com.yuyin.reverb.data.model.Podcast
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.math.sin

/**
 * 分享卡片:纯本地用 Android Canvas 绘制水墨风位图,经系统分享导出为图片。
 * 不接任何三方分享 SDK,只用系统 ACTION_SEND;图片落在 cacheDir/shares 经 FileProvider 授权。
 */
object ShareCards {

    // 水墨调色(与 App 深色主题一致)
    private const val INK = 0xFF0E1416.toInt()
    private const val CELADON = 0xFF7FD1C0.toInt()
    private const val GOLD = 0xFFE9C879.toInt()
    private const val TEXT = 0xFFEAF0EF.toInt()
    private const val DIM = 0xFF95A3A0.toInt()

    private suspend fun cover(context: Context, url: String, channel: String = ""): Bitmap =
        loadArtwork(context, url) ?: loadArtwork(context, channel)
            ?: android.graphics.BitmapFactory.decodeResource(context.resources, R.drawable.mountain_echo)

    private suspend fun loadArtwork(context: Context, url: String): Bitmap? {
        if (url.isBlank() || !SettingsStore(context).thirdPartyContentEnabled.value) return null
        return try {
            val req = ImageRequest.Builder(context).data(url).allowHardware(false).build()
            val result = context.imageLoader.execute(req)
            if (!SettingsStore(context).thirdPartyContentEnabled.value) return null
            (result.drawable as? android.graphics.drawable.BitmapDrawable)?.bitmap
        } catch (e: Exception) {
            null
        }
    }

    internal suspend fun musicCard(context: Context, song: MusicShare, branded: Boolean): Bitmap =
        withContext(Dispatchers.IO) {
            if (song.lyrics.isNotEmpty()) return@withContext lyricCard(context, song, branded)
            val result = Bitmap.createBitmap(1080, 1440, Bitmap.Config.ARGB_8888)
            val c = Canvas(result)
            drawInkBackground(c, 1080, 1440)
            val top = if (branded) 128f else 238f
            val record = Paint(Paint.ANTI_ALIAS_FLAG)
            record.color = 0xff1b282a.toInt()
            c.drawCircle(680f, top + 300, 285f, record)
            record.style = Paint.Style.STROKE
            record.color = 0x405bbdb2
            record.strokeWidth = 3f
            for (r in 130..274 step 18) c.drawCircle(680f, top + 300, r.toFloat(), record)
            record.style = Paint.Style.FILL
            record.color = GOLD
            c.drawCircle(680f, top + 300, 101f, record)
            drawRoundedBitmap(c, cover(context, song.artwork), RectF(115f, top, 715f, top + 600), 40f)
            val bottom = drawWrappedCentered(c, song.title, 1080, top + 680, 62f, TEXT, true, 2, 86)
            drawWrappedCentered(c, song.artist, 1080, bottom + 20, 42f, CELADON, false, 2, 86)
            if (branded) drawCredit(context, c)
            result
        }

    /** 摘词按实际换行测量高度，二维码区域独立留白，不截断所选句子。 */
    private suspend fun lyricCard(context: Context, song: MusicShare, branded: Boolean): Bitmap {
        fun block(text: String, size: Float, color: Int, maxLines: Int = Int.MAX_VALUE): StaticLayout {
            val style = paint(size, color, false)
            if (maxLines == Int.MAX_VALUE) style.typeface = Typeface.SERIF
            return StaticLayout.Builder.obtain(text, 0, text.length, style, 900)
                .setLineSpacing(0f, 1.42f).setIncludePad(false)
                .apply { if (maxLines != Int.MAX_VALUE) setMaxLines(maxLines).setEllipsize(TextUtils.TruncateAt.END) }
                .build()
        }
        val lyrics = block(song.lyrics, if (song.lyrics.length > 72) 54f else 64f, TEXT)
        val title = block(song.title, 44f, CELADON, 2)
        val artist = block(song.artist, 38f, DIM, 1)
        val body = maxOf(320, lyrics.height)
        val height = 546 + body + 116 + title.height + artist.height + if (branded) 354 else 124
        val result = Bitmap.createBitmap(1080, height, Bitmap.Config.ARGB_8888)
        val c = Canvas(result)
        c.drawColor(INK)
        drawRoundedBitmap(c, cover(context, song.artwork), RectF(0f, 0f, 1080f, 480f), 0f)
        c.drawRect(0f, 155f, 1080f, 480f, Paint().apply {
            shader = android.graphics.LinearGradient(0f, 155f, 0f, 480f, INK and 0xffffff, INK,
                android.graphics.Shader.TileMode.CLAMP)
        })
        c.drawText("“", 78f, 566f, paint(174f, GOLD, true).apply { typeface = Typeface.SERIF })
        c.save()
        c.translate(90f, 546f + (body - lyrics.height) / 2f)
        lyrics.draw(c)
        c.restore()
        c.save()
        c.translate(90f, 546f + body + 40f)
        c.drawRect(0f, 0f, 84f, 5f, paint(1f, GOLD, false))
        c.translate(0f, 46f)
        title.draw(c)
        c.translate(0f, title.height + 16f)
        artist.draw(c)
        c.restore()
        if (branded) drawCredit(context, c)
        return result
    }

    /** 剪藏卡片:封面 + 标题 + 频道 + 时间点 + 水墨波纹,记录「此刻听到的这一段」。 */
    internal suspend fun momentCard(context: Context, moment: Moment, words: String, includeLink: Boolean, branded: Boolean): Bitmap =
        withContext(Dispatchers.IO) {
            val w = 1080
            val showLink = includeLink && moment.link != null
            val h = when {
                !branded -> 1500
                showLink -> 1730
                words.length > 45 -> 1630
                else -> 1460
            }
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            drawInkBackground(c, w, h)

            // 封面
            val art = cover(context, moment.artworkUrl, moment.channelArtworkUrl)
            val artSize = if (words.isEmpty()) 560 else 430
            val artLeft = (w - artSize) / 2f
            val artTop = if (words.isEmpty()) 140f else 90f
            drawRoundedBitmap(c, art, RectF(artLeft, artTop, artLeft + artSize, artTop + artSize), 40f)

            var y = artTop + artSize + 90f
            // 标题(最多两行,居中)
            y = drawWrappedCentered(c, moment.title, w, y, textSize = 56f, color = TEXT, bold = true, maxLines = 2, sidePad = 90)
            y += 18f
            // 频道
            if (moment.podcastTitle.isNotBlank())
                y = drawWrappedCentered(c, moment.podcastTitle, w, y, textSize = 38f, color = CELADON, bold = false, maxLines = 1, sidePad = 120)
            y += 40f
            // 时间点徽标
            drawCenteredText(c, formatClock(moment.positionMs), w / 2f, y + 30f, 40f, GOLD, bold = false)
            if (words.isNotEmpty()) {
                drawWrappedCentered(c, words, w, y + 100f, textSize = 39f, color = TEXT,
                    bold = false, maxLines = 7, sidePad = 110)
            }
            if (includeLink && moment.link != null)
                drawCenteredText(c, moment.link, w / 2f, 1418f, 29f, CELADON, bold = false)
            if (branded) drawCredit(context, c)
            bmp
        }

    /**
     * 朋友圈海报:频道 Logo + 频道名 + 简介(最多四行,超出省略)+ App 落款,
     * 不携带可能含私有凭据的 RSS 地址。
     *
     * 3:4(1080×1440)而不是原来的 1080×1500:微信朋友圈的单图预览按 3:4 收,
     * 带码时缩小封面，给三行标题、四行简介与独立落款留出空间。
     */
    suspend fun channelCard(context: Context, podcast: Podcast, branded: Boolean): Bitmap =
        withContext(Dispatchers.IO) {
            val w = 1080
            val h = 1440
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            drawInkBackground(c, w, h)

            val art = cover(context, podcast.artworkUrl)
            val artSize = if (branded) 530 else 620
            val artLeft = (w - artSize) / 2f
            val artTop = when {
                !branded -> 170f
                podcast.title.length <= 12 && podcast.description.length <= 40 -> 175f
                else -> 90f
            }
            val artRect = RectF(artLeft, artTop, artLeft + artSize, artTop + artSize)
            drawRoundedBitmap(c, art, artRect, 48f)

            var y = drawWrappedCentered(
                c, Moment.clean(podcast.title), w, artTop + artSize + 90f,
                textSize = 62f, color = TEXT, bold = true, maxLines = 3, sidePad = 90
            )
            if (podcast.description.isNotBlank()) {
                y += 34f
                y = drawWrappedCentered(
                    c, Moment.clean(podcast.description), w, y,
                    textSize = 36f, color = DIM, bold = false, maxLines = 4, sidePad = 110
                )
            }
            if (branded) drawCredit(context, c)
            bmp
        }

    /** 听觉足迹海报:把已盖的印章排成网格,标题化为一张可分享的年度足迹图。 */
    fun footprintPoster(context: Context, seals: List<String>, branded: Boolean): Bitmap {
        val w = 1080
        val cols = 3
        val cell = 300
        val gridTop = 240
        val rows = (seals.size + cols - 1) / cols
        val h = (gridTop + rows.coerceAtLeast(1) * cell + (if (branded) 260 else 120)).coerceAtLeast(900)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        drawInkBackground(c, w, h)

        drawCenteredText(c, context.getString(R.string.footprint_title), w / 2f, 130f, 64f, TEXT, bold = true)
        drawCenteredText(c, context.resources.getQuantityString(R.plurals.library_stamp_count, seals.size, seals.size), w / 2f, 185f, 36f, GOLD, bold = false)

        val gridLeft = (w - cols * cell) / 2f
        seals.forEachIndexed { i, seal ->
            val cx = gridLeft + (i % cols) * cell + cell / 2f
            val cy = gridTop + (i / cols) * cell + cell / 2f - 20f
            // 印章:圆角方框 + 中心印字
            val box = 150f
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE; strokeWidth = 5f; color = CELADON
            }
            c.drawRoundRect(RectF(cx - box / 2, cy - box / 2, cx + box / 2, cy + box / 2), 24f, 24f, stroke)
            drawCenteredText(c, seal, cx, cy + 30f, 84f, GOLD, bold = true)
        }
        if (branded) drawCredit(context, c)
        return bmp
    }

    /** 保存位图到系统相册(Pictures/余音)。Android 10+ 免权限;9 及以下需调用方先取得写外存权限。返回是否成功。 */
    fun saveToGallery(context: Context, bitmap: Bitmap, displayName: String): Boolean {
        return try {
            val resolver = context.contentResolver
            val values = android.content.ContentValues().apply {
                put(android.provider.MediaStore.Images.Media.DISPLAY_NAME, displayName)
                put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/png")
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                    put(android.provider.MediaStore.Images.Media.RELATIVE_PATH, android.os.Environment.DIRECTORY_PICTURES + "/余音")
                    put(android.provider.MediaStore.Images.Media.IS_PENDING, 1)
                }
            }
            val collection = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q)
                android.provider.MediaStore.Images.Media.getContentUri(android.provider.MediaStore.VOLUME_EXTERNAL_PRIMARY)
            else android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            val uri = resolver.insert(collection, values) ?: return false
            resolver.openOutputStream(uri)?.use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) } ?: return false
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                values.clear()
                values.put(android.provider.MediaStore.Images.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    /** 保存位图到 cacheDir/shares 并弹出系统分享。 */
    suspend fun share(context: Context, bitmap: Bitmap, fileName: String, chooserTitle: String) {
        val f = withContext(Dispatchers.IO) {
            val dir = File(context.cacheDir, "shares").apply { mkdirs() }
            File.createTempFile(fileName.removeSuffix(".png"), ".png", dir).also { file ->
                file.outputStream().use { check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)) }
            }
        }
        val uri = FileProvider.getUriForFile(context, context.packageName + ".fileprovider", f)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            // 把 uri 放进 ClipData,分享面板预览缩略图才能拿到读权限正常显示(否则只见系统占位图)
            clipData = android.content.ClipData.newUri(context.contentResolver, "Reverb", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(
            Intent.createChooser(send, chooserTitle).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
    }

    internal const val WEBSITE = "https://cxyxl.cn/reverb/"

    internal fun shareText(caption: String, credit: String, branded: Boolean) =
        if (branded) "$caption\n\n$credit\n$WEBSITE" else caption

    // 所有输出图宽 1080。整像素绘制，四周保留四格纯白静区。
    internal fun drawCredit(context: Context, canvas: Canvas, light: Boolean = false) {
        val qr = QrCode.encode(WEBSITE)
        val cell = 6
        val size = (qr.size + 8) * cell
        val left = canvas.width - size - 64
        val top = canvas.height - size - 54
        val ink = if (light) 0xff234740.toInt() else TEXT
        val p = Paint().apply { color = android.graphics.Color.WHITE }
        canvas.save()
        canvas.translate(left.toFloat(), top.toFloat())
        canvas.drawRect(0f, 0f, size.toFloat(), size.toFloat(), p)
        p.color = android.graphics.Color.BLACK
        for (y in 0 until qr.size) for (x in 0 until qr.size) {
            if (!qr.at(x, y)) continue
            val dx = (x + 4) * cell.toFloat()
            val dy = (y + 4) * cell.toFloat()
            canvas.drawRect(dx, dy, dx + cell, dy + cell, p)
        }
        canvas.restore()
        val mid = top + size / 2
        // 分享图固定使用方形母图，避免桌面启动器的圆形遮罩改变落款。
        val mark = android.graphics.BitmapFactory.decodeResource(context.resources, R.drawable.share_mark)
        drawRoundedBitmap(canvas, mark, RectF(64f, mid - 56f, 176f, mid + 56f), 25f)
        canvas.drawText("余音 · Reverb", 200f, mid - 4f, paint(44f, ink, true))
        val label = context.getString(R.string.share_scan)
        val style = paint(34f, if (light) ink else DIM, false)
        if (style.measureText(label) > left - 224) style.textSize *= (left - 224) / style.measureText(label)
        canvas.drawText(label, 200f, mid + 48f, style)
    }

    // ---- 绘制辅助 ----

    private fun drawInkBackground(c: Canvas, w: Int, h: Int) {
        c.drawColor(INK)
        // 顶部与底部各一层水墨波纹
        val wave = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE; strokeWidth = 3f; color = (CELADON and 0x00FFFFFF) or 0x33000000
        }
        for (layer in 0 until 2) {
            val baseY = if (layer == 0) h * 0.14f else h * 0.9f
            val amp = if (layer == 0) 26f else 20f
            val path = Path()
            val steps = 60
            for (i in 0..steps) {
                val x = w * i / steps.toFloat()
                val yy = baseY + amp * sin(i / steps.toFloat() * 2.4f * Math.PI.toFloat() + layer)
                if (i == 0) path.moveTo(x, yy) else path.lineTo(x, yy)
            }
            c.drawPath(path, wave)
        }
    }

    private fun drawRoundedBitmap(c: Canvas, src: Bitmap, dst: RectF, radius: Float) {
        val shader = android.graphics.BitmapShader(src, android.graphics.Shader.TileMode.CLAMP, android.graphics.Shader.TileMode.CLAMP)
        // 缩放贴合目标框
        val m = android.graphics.Matrix()
        val scale = maxOf(dst.width() / src.width, dst.height() / src.height)
        m.setScale(scale, scale)
        m.postTranslate(dst.left - (src.width * scale - dst.width()) / 2f, dst.top - (src.height * scale - dst.height()) / 2f)
        shader.setLocalMatrix(m)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader }
        c.drawRoundRect(dst, radius, radius, p)
    }

    private fun paint(textSize: Float, color: Int, bold: Boolean) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color
        this.textSize = textSize
        typeface = if (bold) Typeface.create(Typeface.DEFAULT, Typeface.BOLD) else Typeface.DEFAULT
    }

    private fun drawCenteredText(c: Canvas, text: String, cx: Float, baseY: Float, size: Float, color: Int, bold: Boolean) {
        val p = paint(size, color, bold).apply { textAlign = Paint.Align.CENTER }
        c.drawText(text, cx, baseY, p)
    }

    /** 居中绘制可换行文本,返回绘制后底部 y。 */
    private fun drawWrappedCentered(
        c: Canvas, text: String, w: Int, top: Float, textSize: Float, color: Int, bold: Boolean, maxLines: Int, sidePad: Int
    ): Float {
        val tp = paint(textSize, color, bold)
        val width = w - sidePad * 2
        val layout = StaticLayout.Builder.obtain(text, 0, text.length, tp, width)
            .setAlignment(Layout.Alignment.ALIGN_CENTER)
            .setMaxLines(maxLines)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build()
        c.save()
        c.translate(sidePad.toFloat(), top)
        layout.draw(c)
        c.restore()
        return top + layout.height
    }

    internal fun formatClock(ms: Long): String {
        val total = (ms / 1000).coerceAtLeast(0)
        val h = total / 3600
        val m = (total % 3600) / 60
        val s = total % 60
        return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%d:%02d".format(m, s)
    }
}
