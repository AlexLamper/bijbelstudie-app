import SwiftUI
import WidgetKit

// "Tekst van de dag" on the home screen.
//
// The Flutter app draws the card itself (lib/features/widget, VerseWidgetCard:
// the daily photo, the dark layers, the reference and the verse in Lora) and
// writes two finished pictures into the shared App Group - `verse_small` and
// `verse_medium` hold their file paths. This extension only shows the right
// one and opens today's chapter on tap (`verse_link`). Same look as the app,
// by construction.

private let appGroupId = "group.com.bijbel-studie.app"

struct VerseEntry: TimelineEntry {
    let date: Date
    let smallPath: String?
    let mediumPath: String?
    let link: URL?
}

struct VerseProvider: TimelineProvider {
    private func load() -> VerseEntry {
        let defaults = UserDefaults(suiteName: appGroupId)
        return VerseEntry(
            date: Date(),
            smallPath: defaults?.string(forKey: "verse_small"),
            mediumPath: defaults?.string(forKey: "verse_medium"),
            link: defaults?.string(forKey: "verse_link").flatMap { URL(string: $0) }
        )
    }

    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: Date(), smallPath: nil, mediumPath: nil, link: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        completion(load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        // The app pushes a new picture whenever the verse changes
        // (WidgetCenter reload via home_widget). Asking again after midnight
        // picks up a picture the app may have prepared in the meantime.
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [load()], policy: .after(tomorrow)))
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    private var image: UIImage? {
        let path = family == .systemSmall ? entry.smallPath : entry.mediumPath
        return path.flatMap { UIImage(contentsOfFile: $0) }
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Text("Open BijbelStudie om de tekst van de dag te laden")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
        .widgetURL(entry.link?.appendingHomeWidgetMarker())
        .verseBackground()
    }
}

private extension URL {
    // home_widget recognises a widget tap by this query item.
    func appendingHomeWidgetMarker() -> URL {
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: false) else { return self }
        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "homeWidget", value: nil))
        components.queryItems = items
        return components.url ?? self
    }
}

private extension View {
    @ViewBuilder
    func verseBackground() -> some View {
        let fallback = Color(red: 0x3B / 255, green: 0x4A / 255, blue: 0x52 / 255)
        if #available(iOS 17.0, *) {
            self.containerBackground(fallback, for: .widget)
        } else {
            self.background(fallback)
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
        .configurationDisplayName("Tekst van de dag")
        .description("Elke dag een vers op je beginscherm.")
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
