import CoreText
import ImageIO
import SwiftUI
import WidgetKit

// "Tekst van de dag" on the home screen.
//
// The widget fetches the verse itself from the public feed the website uses, so
// it is filled from the moment it is added and follows the day without the app
// ever being opened. The app only tells it which translation the reader has
// chosen (lib/features/widget). The look copies VerseWidgetCard: the day's
// photo, two dark layers, the reference and the verse in Lora. Photos and fonts
// are read from the app's own Flutter assets, so nothing is shipped twice.

private let appGroupId = "group.com.bijbel-studie.app"

// The sites of lib/i18n/content.dart, and the words of the widget itself.
private struct Language {
    let site: String
    let bible: String
    let title: String
    let name: String
    let about: String
    let cacheKey: String
    let offline: [Verse]
}

/// The app's language. A widget from before there was a second one is Dutch;
/// one added before the app was opened follows the phone.
private var language: Language {
    let defaults = UserDefaults(suiteName: appGroupId)
    let code = defaults?.string(forKey: "app_language")
        ?? (defaults?.string(forKey: "verse_version") != nil ? "nl" : String((Locale.preferredLanguages.first ?? "nl").prefix(2)))
    switch code {
    case "nl": return dutch
    case "de": return german
    case "es": return spanish
    case "pt": return portuguese
    case "fr": return french
    default: return english
    }
}

// The feed names the book in Dutch, in every language: these give the reader's
// name, as lib/i18n/books.dart does. Dutch stays as it came.
private let dutchBooks = "Genesis|Exodus|Leviticus|Numeri|Deuteronomium|Jozua|Richteren|Ruth|1 Samuël|2 Samuël|1 Koningen|2 Koningen|1 Kronieken|2 Kronieken|Ezra|Nehemia|Esther|Job|Psalmen|Spreuken|Prediker|Hooglied|Jesaja|Jeremia|Klaagliederen|Ezechiël|Daniël|Hosea|Joël|Amos|Obadja|Jona|Micha|Nahum|Habakuk|Zefanja|Haggaï|Zacharia|Maleachi|Mattheüs|Markus|Lukas|Johannes|Handelingen|Romeinen|1 Korinthe|2 Korinthe|Galaten|Efeziërs|Filippenzen|Kolossenzen|1 Thessalonicenzen|2 Thessalonicenzen|1 Timotheüs|2 Timotheüs|Titus|Filémon|Hebreeën|Jakobus|1 Petrus|2 Petrus|1 Johannes|2 Johannes|3 Johannes|Judas|Openbaring".components(separatedBy: "|")
private let dutchAliases = ["1 Corinthiërs": "1 Korinthe", "2 Corinthiër": "2 Korinthe", "Colossenzen": "Kolossenzen"]
private let localBooks: [String: (psalm: String, verse: String, names: String)] = [
    "de": ("Psalm", ",",
        "1. Mose|2. Mose|3. Mose|4. Mose|5. Mose|Josua|Richter|Rut|1. Samuel|2. Samuel|1. Könige|2. Könige|1. Chronik|2. Chronik|Esra|Nehemia|Ester|Hiob|Psalmen|Sprüche|Prediger|Hoheslied|Jesaja|Jeremia|Klagelieder|Hesekiel|Daniel|Hosea|Joel|Amos|Obadja|Jona|Micha|Nahum|Habakuk|Zefanja|Haggai|Sacharja|Maleachi|Matthäus|Markus|Lukas|Johannes|Apostelgeschichte|Römer|1. Korinther|2. Korinther|Galater|Epheser|Philipper|Kolosser|1. Thessalonicher|2. Thessalonicher|1. Timotheus|2. Timotheus|Titus|Philemon|Hebräer|Jakobus|1. Petrus|2. Petrus|1. Johannes|2. Johannes|3. Johannes|Judas|Offenbarung"),
    "en": ("Psalm", ":",
        "Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|1 Kings|2 Kings|1 Chronicles|2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalms|Proverbs|Ecclesiastes|Song of Songs|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|Philippians|Colossians|1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|3 John|Jude|Revelation"),
    "es": ("Salmo", ":",
        "Génesis|Éxodo|Levítico|Números|Deuteronomio|Josué|Jueces|Rut|1 Samuel|2 Samuel|1 Reyes|2 Reyes|1 Crónicas|2 Crónicas|Esdras|Nehemías|Ester|Job|Salmos|Proverbios|Eclesiastés|Cantares|Isaías|Jeremías|Lamentaciones|Ezequiel|Daniel|Oseas|Joel|Amós|Abdías|Jonás|Miqueas|Nahúm|Habacuc|Sofonías|Hageo|Zacarías|Malaquías|Mateo|Marcos|Lucas|Juan|Hechos|Romanos|1 Corintios|2 Corintios|Gálatas|Efesios|Filipenses|Colosenses|1 Tesalonicenses|2 Tesalonicenses|1 Timoteo|2 Timoteo|Tito|Filemón|Hebreos|Santiago|1 Pedro|2 Pedro|1 Juan|2 Juan|3 Juan|Judas|Apocalipsis"),
    "pt": ("Salmo", ":",
        "Gênesis|Êxodo|Levítico|Números|Deuteronômio|Josué|Juízes|Rute|1 Samuel|2 Samuel|1 Reis|2 Reis|1 Crônicas|2 Crônicas|Esdras|Neemias|Ester|Jó|Salmos|Provérbios|Eclesiastes|Cânticos|Isaías|Jeremias|Lamentações|Ezequiel|Daniel|Oseias|Joel|Amós|Obadias|Jonas|Miqueias|Naum|Habacuque|Sofonias|Ageu|Zacarias|Malaquias|Mateus|Marcos|Lucas|João|Atos|Romanos|1 Coríntios|2 Coríntios|Gálatas|Efésios|Filipenses|Colossenses|1 Tessalonicenses|2 Tessalonicenses|1 Timóteo|2 Timóteo|Tito|Filemom|Hebreus|Tiago|1 Pedro|2 Pedro|1 João|2 João|3 João|Judas|Apocalipse"),
    "fr": ("Psaume", ".",
        "Genèse|Exode|Lévitique|Nombres|Deutéronome|Josué|Juges|Ruth|1 Samuel|2 Samuel|1 Rois|2 Rois|1 Chroniques|2 Chroniques|Esdras|Néhémie|Esther|Job|Psaumes|Proverbes|Ecclésiaste|Cantique des cantiques|Ésaïe|Jérémie|Lamentations|Ézéchiel|Daniel|Osée|Joël|Amos|Abdias|Jonas|Michée|Nahum|Habacuc|Sophonie|Aggée|Zacharie|Malachie|Matthieu|Marc|Luc|Jean|Actes|Romains|1 Corinthiens|2 Corinthiens|Galates|Éphésiens|Philippiens|Colossiens|1 Thessaloniciens|2 Thessaloniciens|1 Timothée|2 Timothée|Tite|Philémon|Hébreux|Jacques|1 Pierre|2 Pierre|1 Jean|2 Jean|3 Jean|Jude|Apocalypse"),
]

private func localReference(_ verse: Verse, _ code: String) -> String {
    let book = verse.book
    guard let local = localBooks[code],
          let index = dutchBooks.firstIndex(of: dutchAliases[book] ?? book),
          verse.reference.hasPrefix("\(book) ")
    else { return verse.reference }
    let name = book == "Psalmen" ? local.psalm : local.names.components(separatedBy: "|")[index]
    return name + verse.reference.dropFirst(book.count).replacingOccurrences(of: ":", with: local.verse)
}

struct Verse: Codable {
    let text: String
    let reference: String
    let book: String
    let chapter: Int
    let verse: Int
    let versionId: String?
    let attribution: String?

    var versionLabel: String {
        switch versionId ?? "" {
        case "statenvertaling": return "SV"
        case "hsv": return "HSV"
        case "nbg51": return "NBG51"
        case "openvertaling": return "OV"
        case "luther1912": return "LUT"
        case "bsb": return "BSB"
        case "rv1909": return "RV1909"
        case "blivre": return "BLIVRE"
        case "lsg1910": return "LSG"
        case "kjv": return "KJV"
        case "web": return "WEB"
        default: return ""
        }
    }

    var link: URL? {
        var components = URLComponents()
        components.scheme = "bijbelstudie"
        components.host = "read"
        components.queryItems = [
            URLQueryItem(name: "book", value: book),
            URLQueryItem(name: "chapter", value: String(chapter)),
            URLQueryItem(name: "verse", value: String(verse)),
            // home_widget recognises a widget tap by this item.
            URLQueryItem(name: "homeWidget", value: nil),
        ]
        return components.url
    }
}

// The offline verses are only for a widget added without any connection
// (public-domain texts), replaced as soon as the feed answers. The book stays
// the Dutch key the app's links use.
private func psalm(_ chapter: Int, _ verse: Int, _ reference: String, _ versionId: String, _ text: String) -> Verse {
    Verse(text: text, reference: reference, book: "Psalmen", chapter: chapter, verse: verse,
          versionId: versionId, attribution: nil)
}

private let dutch = Language(
    site: "https://www.bijbelstudie.io", bible: "statenvertaling", title: "TEKST VAN DE DAG",
    name: "Tekst van de dag", about: "Elke dag een vers op je beginscherm.", cacheKey: "widget_verse",
    offline: [
        psalm(119, 105, "Psalmen 119:105", "statenvertaling", "Uw woord is een lamp voor mijn voet, en een licht voor mijn pad."),
        psalm(23, 1, "Psalmen 23:1", "statenvertaling", "De HEERE is mijn Herder, mij zal niets ontbreken."),
    ])

private let german = Language(
    site: "https://de.bibleleap.app", bible: "luther1912", title: "VERS DES TAGES",
    name: "Vers des Tages", about: "Jeden Tag ein Vers auf deinem Startbildschirm.", cacheKey: "widget_verse_de",
    offline: [
        psalm(119, 105, "Psalm 119,105", "luther1912", "Dein Wort ist meines Fußes Leuchte und ein Licht auf meinem Wege."),
        psalm(23, 1, "Psalm 23,1", "luther1912", "Der HERR ist mein Hirte, mir wird nichts mangeln."),
    ])

private let english = Language(
    site: "https://en.bibleleap.app", bible: "bsb", title: "VERSE OF THE DAY",
    name: "Verse of the day", about: "A verse on your home screen every day.", cacheKey: "widget_verse_en",
    offline: [
        psalm(119, 105, "Psalm 119:105", "bsb", "Your word is a lamp to my feet and a light to my path."),
        psalm(23, 1, "Psalm 23:1", "bsb", "The LORD is my shepherd; I shall not want."),
    ])

private let spanish = Language(
    site: "https://es.bibleleap.app", bible: "rv1909", title: "VERSÍCULO DEL DÍA",
    name: "Versículo del día", about: "Cada día un versículo en tu pantalla de inicio.", cacheKey: "widget_verse_es",
    offline: [
        psalm(119, 105, "Salmos 119:105", "rv1909", "Lámpara es á mis pies tu palabra, y lumbrera á mi camino."),
        psalm(23, 1, "Salmos 23:1", "rv1909", "Jehová es mi pastor; nada me faltará."),
    ])

private let portuguese = Language(
    site: "https://pt.bibleleap.app", bible: "blivre", title: "VERSÍCULO DO DIA",
    name: "Versículo do dia", about: "Um versículo por dia na sua tela inicial.", cacheKey: "widget_verse_pt",
    offline: [
        psalm(119, 105, "Salmos 119:105", "blivre", "Tua palavra é lâmpada para meus pés e luz para meu caminho."),
        psalm(23, 1, "Salmos 23:1", "blivre", "Salmo de Davi: O SENHOR é meu pastor, nada me faltará."),
    ])

private let french = Language(
    site: "https://fr.bibleleap.app", bible: "lsg1910", title: "VERSET DU JOUR",
    name: "Verset du jour", about: "Chaque jour un verset sur ton écran d’accueil.", cacheKey: "widget_verse_fr",
    offline: [
        psalm(119, 105, "Psaumes 119.105", "lsg1910", "Ta parole est une lampe à mes pieds, Et une lumière sur mon sentier."),
        psalm(23, 1, "Psaumes 23.1", "lsg1910", "Cantique de David. L'Eternel est mon berger: je ne manquerai de rien."),
    ])

private func dayNumber(_ date: Date) -> Int {
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    let midnight = utc.date(from: parts) ?? date
    return Int(midnight.timeIntervalSince1970 / 86_400)
}

/// The feed changes at midnight in Amsterdam, wherever the phone is.
private var amsterdam: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam") ?? .current
    return calendar
}

struct VerseEntry: TimelineEntry {
    let date: Date
    let verse: Verse
}

struct VerseProvider: TimelineProvider {
    private var defaults: UserDefaults? { UserDefaults(suiteName: appGroupId) }

    private var version: String {
        defaults?.string(forKey: "verse_version") ?? language.bible
    }

    private func cached() -> Verse? {
        guard let data = defaults?.data(forKey: language.cacheKey) else { return nil }
        return try? JSONDecoder().decode(Verse.self, from: data)
    }

    private func offline() -> Verse {
        language.offline[dayNumber(Date()) % language.offline.count]
    }

    private func fetch(_ completion: @escaping (Verse?) -> Void) {
        var components = URLComponents(string: "\(language.site)/api/bible/daytext")!
        components.queryItems = [URLQueryItem(name: "version", value: version)]
        let request = URLRequest(url: components.url!, timeoutInterval: 10)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let verse = try? JSONDecoder().decode(Verse.self, from: data)
            else { return completion(nil) }
            defaults?.set(data, forKey: language.cacheKey)
            completion(verse)
        }.resume()
    }

    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: Date(), verse: cached() ?? offline())
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        fetch { verse in
            completion(VerseEntry(date: Date(), verse: verse ?? cached() ?? offline()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        fetch { verse in
            let now = Date()
            let midnight = amsterdam.startOfDay(for: amsterdam.date(byAdding: .day, value: 1, to: now)!)
            // Just after midnight for the next verse; sooner when there was no
            // connection.
            let next = verse == nil ? now.addingTimeInterval(1800) : midnight.addingTimeInterval(300)
            let entry = VerseEntry(date: now, verse: verse ?? cached() ?? offline())
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

// The containing app: <Runner.app>/PlugIns/VerseWidget.appex
private let flutterAssets = Bundle.main.bundleURL
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("Frameworks/App.framework/flutter_assets/assets")

private let registerFonts: Void = {
    for file in ["Lora-Variable.ttf", "Inter-Regular.ttf", "Inter-Bold.ttf"] {
        let url = flutterAssets.appendingPathComponent("fonts/\(file)")
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}()

/// The day's photo, downscaled: WidgetKit refuses oversized images.
private func dayPhoto(_ date: Date) -> UIImage? {
    let name = String(format: "%03d.jpg", dayNumber(date) % 365 + 1)
    let url = flutterAssets.appendingPathComponent("images/daytext/\(name)")
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 1000,
    ]
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return UIImage(cgImage: image)
}

private struct VerseBackground: View {
    let date: Date

    var body: some View {
        ZStack {
            Color(red: 0x3B / 255, green: 0x4A / 255, blue: 0x52 / 255)
            if let photo = dayPhoto(date) {
                GeometryReader { area in
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: area.size.width, height: area.size.height)
                        .clipped()
                }
            }
            Color.black.opacity(0.32)
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.50), location: 0),
                    .init(color: .black.opacity(0.28), location: 0.45),
                    .init(color: .black.opacity(0.56), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    private var small: Bool { family == .systemSmall }

    private var reference: String {
        let label = entry.verse.versionLabel
        let shown = localReference(entry.verse, String(language.cacheKey.suffix(2)))
        return small || label.isEmpty ? shown : "\(shown) \(label)"
    }

    var body: some View {
        let _ = registerFonts
        VStack(alignment: .leading, spacing: 3) {
            Text(language.title)
                .font(.custom("Inter", fixedSize: 9.5).weight(.bold))
                .kerning(1.4)
                .foregroundColor(.white.opacity(0.72))
            Text(reference)
                .font(.custom("Inter", fixedSize: small ? 12 : 14).weight(.bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            Text(entry.verse.text)
                .font(.custom("Lora", fixedSize: small ? 14 : 16).weight(.medium))
                .foregroundColor(.white)
                .lineSpacing(2)
                .lineLimit(small ? 5 : 4)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            // Licensed translations carry their notice with the text.
            if let attribution = entry.verse.attribution {
                Text(attribution)
                    .font(.custom("Inter", fixedSize: 6.5))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, small ? 14 : 18)
        .padding(.top, small ? 14 : 16)
        .padding(.bottom, small ? 12 : 14)
        .widgetURL(entry.verse.link)
        .verseBackground(entry.date)
    }
}

private extension View {
    @ViewBuilder
    func verseBackground(_ date: Date) -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(for: .widget) { VerseBackground(date: date) }
        } else {
            self.background(VerseBackground(date: date))
        }
    }
}

@main
struct VerseWidget: Widget {
    let kind = "VerseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
        }
        .configurationDisplayName(language.name)
        .description(language.about)
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabledIfAvailable()
    }
}

private extension WidgetConfiguration {
    func contentMarginsDisabledIfAvailable() -> some WidgetConfiguration {
        if #available(iOSApplicationExtension 17.0, *) {
            return self.contentMarginsDisabled()
        }
        return self
    }
}
