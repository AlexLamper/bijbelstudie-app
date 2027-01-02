package com.bijbelstudie.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Shader
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import kotlin.concurrent.thread

/**
 * "Tekst van de dag" on the home screen.
 *
 * The widget fetches the verse itself from the public feed the website uses, so
 * it is filled from the moment it is added and follows the day without the app
 * being opened. The app only stores the reader's translation. The card is drawn
 * here like VerseWidgetCard (lib/features/widget), with the app's own photos
 * and fonts. The iOS twin is ios/VerseWidget/VerseWidget.swift.
 */
class VerseWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) = refresh(context, appWidgetManager, appWidgetIds, widgetData)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        refresh(context, appWidgetManager, intArrayOf(appWidgetId), HomeWidgetPlugin.getData(context))
    }

    private fun refresh(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
        data: SharedPreferences,
    ) {
        val pending = goAsync()
        thread {
            try {
                val language = language(data)
                val verse = fetch(data, language) ?: cached(data, language) ?: language.offline
                for (id in ids) manager.updateAppWidget(id, build(context, manager, id, verse, language))
            } finally {
                pending?.finish()
            }
        }
    }

    /**
     * The app's language. A widget from before there was a second one is
     * Dutch; one added before the app was opened follows the phone.
     */
    private fun language(data: SharedPreferences): Language {
        val code = data.getString("app_language", null)
            ?: if (data.getString("verse_version", null) != null) "nl" else Locale.getDefault().language
        return LANGUAGES[code] ?: LANGUAGES.getValue("en")
    }

    private fun fetch(data: SharedPreferences, language: Language): JSONObject? = try {
        val version = data.getString("verse_version", null) ?: language.bible
        val url = URL("${language.site}/api/bible/daytext?version=${Uri.encode(version)}")
        val connection = url.openConnection() as HttpURLConnection
        connection.connectTimeout = 4000
        connection.readTimeout = 4000
        try {
            val body = connection.inputStream.bufferedReader().use { it.readText() }
            JSONObject(body).also {
                require(it.has("text") && it.has("reference"))
                data.edit().putString(language.cacheKey, body).apply()
            }
        } finally {
            connection.disconnect()
        }
    } catch (_: Exception) {
        null
    }

    private fun cached(data: SharedPreferences, language: Language): JSONObject? =
        data.getString(language.cacheKey, null)?.let { runCatching { JSONObject(it) }.getOrNull() }

    private fun build(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        verse: JSONObject,
        language: Language,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.verse_widget)
        val options = manager.getAppWidgetOptions(id)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            .takeIf { it > 0 } ?: 320
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            .takeIf { it > 0 } ?: 160
        views.setImageViewBitmap(R.id.verse_image, draw(context, verse, language, width, height))

        val link = Uri.Builder().scheme("bijbelstudie").authority("read")
            .appendQueryParameter("book", verse.optString("book"))
            .appendQueryParameter("chapter", verse.optInt("chapter", 1).toString())
            .appendQueryParameter("verse", verse.optInt("verse", 1).toString())
            .build()
        views.setOnClickPendingIntent(
            R.id.verse_root,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, link),
        )
        return views
    }

    /** Draws in dp on a canvas scaled to the screen, capped for RemoteViews. */
    private fun draw(context: Context, verse: JSONObject, language: Language, width: Int, height: Int): Bitmap {
        val scale = minOf(context.resources.displayMetrics.density, 800f / width)
        val bitmap = Bitmap.createBitmap(
            (width * scale).toInt(), (height * scale).toInt(), Bitmap.Config.ARGB_8888,
        )
        val canvas = Canvas(bitmap)
        canvas.scale(scale, scale)
        val w = width.toFloat()
        val h = height.toFloat()
        val small = width <= height * 1.4

        canvas.drawColor(Color.parseColor("#3B4A52"))
        dayPhoto(context)?.let { photo ->
            // Centre crop.
            val ratio = w / h
            val srcW = minOf(photo.width.toFloat(), photo.height * ratio)
            val srcH = srcW / ratio
            val left = ((photo.width - srcW) / 2).toInt()
            val top = ((photo.height - srcH) / 2).toInt()
            canvas.drawBitmap(
                photo,
                Rect(left, top, left + srcW.toInt(), top + srcH.toInt()),
                Rect(0, 0, width, height),
                Paint(Paint.FILTER_BITMAP_FLAG),
            )
        }
        canvas.drawColor(0x52000000)
        val shade = Paint().apply {
            shader = LinearGradient(
                0f, 0f, 0f, h,
                intArrayOf(0x80000000.toInt(), 0x47000000, 0x8F000000.toInt()),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w, h, shade)

        val x = if (small) 14f else 18f
        var y = if (small) 14f else 16f
        val textWidth = (w - 2 * x).toInt()
        val bottom = h - if (small) 12f else 14f

        fun paint(font: String, size: Float, color: Int) =
            TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                typeface = runCatching {
                    Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$font")
                }.getOrDefault(Typeface.DEFAULT)
                textSize = size
                this.color = color
                setShadowLayer(4f, 0f, 1f, 0x66000000)
            }

        fun layout(text: String, paint: TextPaint, lines: Int) =
            StaticLayout.Builder.obtain(text, 0, text.length, paint, textWidth)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .setMaxLines(lines)
                .setEllipsize(TextUtils.TruncateAt.END)
                .build()

        fun show(layout: StaticLayout, top: Float) {
            canvas.save()
            canvas.translate(x, top)
            layout.draw(canvas)
            canvas.restore()
        }

        val eyebrow = paint("Inter-Bold.ttf", 9.5f, 0xB8FFFFFF.toInt())
        eyebrow.letterSpacing = 0.15f
        val top = layout(language.title, eyebrow, 1)
        show(top, y)
        y += top.height + 3

        val label = LABELS[verse.optString("versionId")].orEmpty()
        val reference = verse.optString("reference") +
            if (small || label.isEmpty()) "" else " $label"
        val heading = layout(reference, paint("Inter-Bold.ttf", if (small) 12f else 14f, Color.WHITE), 1)
        show(heading, y)
        y += heading.height + 2

        // Licensed translations carry their notice with the text.
        var end = bottom
        val attribution = if (verse.isNull("attribution")) "" else verse.optString("attribution")
        if (attribution.isNotEmpty()) {
            val notice = layout(attribution, paint("Inter-Regular.ttf", 6.5f, 0xB3FFFFFF.toInt()), 2)
            end -= notice.height
            show(notice, end)
        }

        // Shrink the verse until it fits; cut it off only at the smallest size.
        val text = verse.optString("text")
        var size = if (small) 14f else 16f
        var body = layout(text, paint("Lora-Variable.ttf", size, Color.WHITE), Int.MAX_VALUE)
        while (body.height > end - y && size > 11f) {
            size -= 0.5f
            body = layout(text, paint("Lora-Variable.ttf", size, Color.WHITE), Int.MAX_VALUE)
        }
        if (body.height > end - y) {
            val lines = maxOf(1, ((end - y) / (body.height / body.lineCount.toFloat())).toInt())
            body = layout(text, paint("Lora-Variable.ttf", size, Color.WHITE), lines)
        }
        show(body, y + maxOf(0f, (end - y - body.height) / 2))
        return bitmap
    }

    /** The same photo as the daily verse card: one for every day of the year. */
    private fun dayPhoto(context: Context): Bitmap? = runCatching {
        val local = Calendar.getInstance()
        val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            clear()
            set(local[Calendar.YEAR], local[Calendar.MONTH], local[Calendar.DAY_OF_MONTH])
        }
        val number = (utc.timeInMillis / 86_400_000L % 365 + 1).toString().padStart(3, '0')
        context.assets.open("flutter_assets/assets/images/daytext/$number.jpg")
            .use { BitmapFactory.decodeStream(it) }
    }.getOrNull()

    private class Language(
        val site: String,
        val bible: String,
        val title: String,
        val cacheKey: String,
        val offline: JSONObject,
    )

    private companion object {
        val LABELS = mapOf(
            "statenvertaling" to "SV",
            "hsv" to "HSV",
            "nbg51" to "NBG51",
            "openvertaling" to "OV",
            "luther1912" to "LUT",
            "bsb" to "BSB",
            "rv1909" to "RV1909",
            "blivre" to "BLIVRE",
            "lsg1910" to "LSG",
            "kjv" to "KJV",
            "web" to "WEB",
        )

        // Only for a widget added without any connection (public-domain
        // texts), replaced as soon as the feed answers. The book stays the
        // Dutch key the app's links use.
        private fun offline(text: String, reference: String, versionId: String) = JSONObject()
            .put("text", text)
            .put("reference", reference)
            .put("book", "Psalmen")
            .put("chapter", 119)
            .put("verse", 105)
            .put("versionId", versionId)

        // The sites of lib/i18n/content.dart.
        private val LANGUAGES = mapOf(
            "nl" to Language(
                "https://www.bijbelstudie.io", "statenvertaling", "TEKST VAN DE DAG", "widget_verse",
                offline("Uw woord is een lamp voor mijn voet, en een licht voor mijn pad.", "Psalmen 119:105", "statenvertaling"),
            ),
            "de" to Language(
                "https://de.bibleleap.app", "luther1912", "VERS DES TAGES", "widget_verse_de",
                offline("Dein Wort ist meines Fu\u00dfes Leuchte und ein Licht auf meinem Wege.", "Psalm 119,105", "luther1912"),
            ),
            "en" to Language(
                "https://en.bibleleap.app", "bsb", "VERSE OF THE DAY", "widget_verse_en",
                offline("Your word is a lamp to my feet and a light to my path.", "Psalm 119:105", "bsb"),
            ),
            "fr" to Language(
                "https://fr.bibleleap.app", "lsg1910", "VERSET DU JOUR", "widget_verse_fr",
                offline("Ta parole est une lampe \u00e0 mes pieds, Et une lumi\u00e8re sur mon sentier.", "Psaumes 119.105", "lsg1910"),
            ),
            "pt" to Language(
                "https://pt.bibleleap.app", "blivre", "VERS\u00cdCULO DO DIA", "widget_verse_pt",
                offline("Tua palavra \u00e9 l\u00e2mpada para meus p\u00e9s e luz para meu caminho.", "Salmos 119:105", "blivre"),
            ),
            "es" to Language(
                "https://es.bibleleap.app", "rv1909", "VERS\u00cdCULO DEL D\u00cdA", "widget_verse_es",
                offline("L\u00e1mpara es \u00e1 mis pies tu palabra, y lumbrera \u00e1 mi camino.", "Salmos 119:105", "rv1909"),
            ),
        )
    }
}
