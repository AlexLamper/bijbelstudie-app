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
        val reference = localReference(verse, language.cacheKey.substringAfterLast('_')) +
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

        /**
         * The feed names the book in Dutch, in every language: this gives the
         * reader's name, as lib/i18n/books.dart does. Dutch stays as it came.
         */
        private fun localReference(verse: JSONObject, code: String): String {
            val reference = verse.optString("reference")
            val local = BOOKS[code] ?: return reference
            val book = verse.optString("book")
            val index = DUTCH_BOOKS.indexOf(DUTCH_ALIASES[book] ?: book)
            if (index < 0 || !reference.startsWith("$book ")) return reference
            val name = if (book == "Psalmen") local.psalm else local.names.split('|')[index]
            return name + reference.substring(book.length).replace(":", local.verse)
        }

        private class Books(val psalm: String, val verse: String, val names: String)

        private val DUTCH_BOOKS = "Genesis|Exodus|Leviticus|Numeri|Deuteronomium|Jozua|Richteren|Ruth|1 Samuël|2 Samuël|1 Koningen|2 Koningen|1 Kronieken|2 Kronieken|Ezra|Nehemia|Esther|Job|Psalmen|Spreuken|Prediker|Hooglied|Jesaja|Jeremia|Klaagliederen|Ezechiël|Daniël|Hosea|Joël|Amos|Obadja|Jona|Micha|Nahum|Habakuk|Zefanja|Haggaï|Zacharia|Maleachi|Mattheüs|Markus|Lukas|Johannes|Handelingen|Romeinen|1 Korinthe|2 Korinthe|Galaten|Efeziërs|Filippenzen|Kolossenzen|1 Thessalonicenzen|2 Thessalonicenzen|1 Timotheüs|2 Timotheüs|Titus|Filémon|Hebreeën|Jakobus|1 Petrus|2 Petrus|1 Johannes|2 Johannes|3 Johannes|Judas|Openbaring".split('|')

        private val DUTCH_ALIASES = mapOf("1 Corinthiërs" to "1 Korinthe", "2 Corinthiër" to "2 Korinthe", "Colossenzen" to "Kolossenzen")

        private val BOOKS = mapOf(
            "de" to Books("Psalm", ",",
                "1. Mose|2. Mose|3. Mose|4. Mose|5. Mose|Josua|Richter|Rut|1. Samuel|2. Samuel|1. Könige|2. Könige|1. Chronik|2. Chronik|Esra|Nehemia|Ester|Hiob|Psalmen|Sprüche|Prediger|Hoheslied|Jesaja|Jeremia|Klagelieder|Hesekiel|Daniel|Hosea|Joel|Amos|Obadja|Jona|Micha|Nahum|Habakuk|Zefanja|Haggai|Sacharja|Maleachi|Matthäus|Markus|Lukas|Johannes|Apostelgeschichte|Römer|1. Korinther|2. Korinther|Galater|Epheser|Philipper|Kolosser|1. Thessalonicher|2. Thessalonicher|1. Timotheus|2. Timotheus|Titus|Philemon|Hebräer|Jakobus|1. Petrus|2. Petrus|1. Johannes|2. Johannes|3. Johannes|Judas|Offenbarung"),
            "en" to Books("Psalm", ":",
                "Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|1 Kings|2 Kings|1 Chronicles|2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalms|Proverbs|Ecclesiastes|Song of Songs|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|Philippians|Colossians|1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|3 John|Jude|Revelation"),
            "es" to Books("Salmo", ":",
                "Génesis|Éxodo|Levítico|Números|Deuteronomio|Josué|Jueces|Rut|1 Samuel|2 Samuel|1 Reyes|2 Reyes|1 Crónicas|2 Crónicas|Esdras|Nehemías|Ester|Job|Salmos|Proverbios|Eclesiastés|Cantares|Isaías|Jeremías|Lamentaciones|Ezequiel|Daniel|Oseas|Joel|Amós|Abdías|Jonás|Miqueas|Nahúm|Habacuc|Sofonías|Hageo|Zacarías|Malaquías|Mateo|Marcos|Lucas|Juan|Hechos|Romanos|1 Corintios|2 Corintios|Gálatas|Efesios|Filipenses|Colosenses|1 Tesalonicenses|2 Tesalonicenses|1 Timoteo|2 Timoteo|Tito|Filemón|Hebreos|Santiago|1 Pedro|2 Pedro|1 Juan|2 Juan|3 Juan|Judas|Apocalipsis"),
            "pt" to Books("Salmo", ":",
                "Gênesis|Êxodo|Levítico|Números|Deuteronômio|Josué|Juízes|Rute|1 Samuel|2 Samuel|1 Reis|2 Reis|1 Crônicas|2 Crônicas|Esdras|Neemias|Ester|Jó|Salmos|Provérbios|Eclesiastes|Cânticos|Isaías|Jeremias|Lamentações|Ezequiel|Daniel|Oseias|Joel|Amós|Obadias|Jonas|Miqueias|Naum|Habacuque|Sofonias|Ageu|Zacarias|Malaquias|Mateus|Marcos|Lucas|João|Atos|Romanos|1 Coríntios|2 Coríntios|Gálatas|Efésios|Filipenses|Colossenses|1 Tessalonicenses|2 Tessalonicenses|1 Timóteo|2 Timóteo|Tito|Filemom|Hebreus|Tiago|1 Pedro|2 Pedro|1 João|2 João|3 João|Judas|Apocalipse"),
            "fr" to Books("Psaume", ".",
                "Genèse|Exode|Lévitique|Nombres|Deutéronome|Josué|Juges|Ruth|1 Samuel|2 Samuel|1 Rois|2 Rois|1 Chroniques|2 Chroniques|Esdras|Néhémie|Esther|Job|Psaumes|Proverbes|Ecclésiaste|Cantique des cantiques|Ésaïe|Jérémie|Lamentations|Ézéchiel|Daniel|Osée|Joël|Amos|Abdias|Jonas|Michée|Nahum|Habacuc|Sophonie|Aggée|Zacharie|Malachie|Matthieu|Marc|Luc|Jean|Actes|Romains|1 Corinthiens|2 Corinthiens|Galates|Éphésiens|Philippiens|Colossiens|1 Thessaloniciens|2 Thessaloniciens|1 Timothée|2 Timothée|Tite|Philémon|Hébreux|Jacques|1 Pierre|2 Pierre|1 Jean|2 Jean|3 Jean|Jude|Apocalypse"),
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
