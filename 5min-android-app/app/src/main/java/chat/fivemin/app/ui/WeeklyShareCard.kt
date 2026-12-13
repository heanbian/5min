package chat.fivemin.app.ui

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileOutputStream

/** Brand-green week share image via Canvas. */
object WeeklyShareCard {
    fun render(title: String, lines: List<String>, brand: String = "5min.chat"): Bitmap {
        val w = 720
        val h = 420
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(0xFFEEF6F1.toInt(), 0xFFDFF0E6.toInt()),
                null,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bg)

        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFF1F2A24.toInt()
            textSize = 36f
            isFakeBoldText = true
        }
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFF5F6F66.toInt()
            textSize = 22f
        }
        val brandPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFF2F9A68.toInt()
            textSize = 20f
            isFakeBoldText = true
        }
        canvas.drawText(title.take(36), 48f, 80f, titlePaint)
        var y = 140f
        for (line in lines.take(6)) {
            canvas.drawText(line.take(48), 48f, y, linePaint)
            y += 36f
        }
        canvas.drawText(brand.take(40), 48f, 380f, brandPaint)
        return bmp
    }

    fun share(context: Context, title: String, text: String, chooserTitle: String) {
        val bmp = render(title, text.lines())
        val dir = File(context.cacheDir, "share").apply { mkdirs() }
        val file = File(dir, "5min-weekly-share.png")
        FileOutputStream(file).use { out ->
            bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        }
        bmp.recycle()
        val uri: Uri? = try {
            FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        } catch (_: Exception) {
            null
        }
        val intent = if (uri != null) {
            Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_TEXT, text)
                putExtra(Intent.EXTRA_SUBJECT, title)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        } else {
            Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
                putExtra(Intent.EXTRA_SUBJECT, title)
            }
        }
        context.startActivity(Intent.createChooser(intent, chooserTitle))
    }
}
