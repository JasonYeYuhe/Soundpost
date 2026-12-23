import SwiftUI
import WidgetKit

/// "Coming up" on the Home Screen: the next days a capsule opens or echoes (M26).
///
/// Dates only, from the small file the app writes (`UpcomingDates`): never which capsule,
/// and never what is in it. Home Screen only, because a date by itself can give away an
/// anniversary to whoever is looking at a locked phone. Tapping it opens the app.
struct ComingUpWidget: Widget {
    /// Never change it once shipped; see `UpcomingDates.widgetKind`.
    static let kind = UpcomingDates.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ComingUpProvider()) { entry in
            ComingUpView(entry: entry)
                // Above this size a date no longer fits across the small widget, so larger
                // text would show less of it.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .configurationDisplayName("Coming up")
        .description("The next days a capsule opens or echoes. It shows dates only, never what is in a capsule.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .disfavoredLocations(Self.disfavored, for: [.systemSmall, .systemMedium])
    }

    static var disfavored: [WidgetLocation] {
        if #available(iOS 26.0, *) {
            return [.lockScreen, .standBy, .carPlay, .iPhoneWidgetsOnMac]
        }
        return [.lockScreen, .standBy, .iPhoneWidgetsOnMac]
    }
}

struct ComingUpEntry: TimelineEntry {
    let date: Date
    /// `nil` when the app has not written its dates yet, which is not the same as having none.
    let upcoming: UpcomingDates?
}

struct ComingUpProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComingUpEntry {
        ComingUpEntry(date: .now, upcoming: .sample(from: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (ComingUpEntry) -> Void) {
        // The widget gallery shows an example; anywhere else shows the person's own dates.
        completion(ComingUpEntry(date: .now, upcoming: context.isPreview ? .sample(from: .now) : current()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComingUpEntry>) -> Void) {
        let upcoming = current()
        let redraws = (upcoming ?? UpcomingDates(items: [])).redraws(from: .now)
        completion(Timeline(entries: redraws.map { ComingUpEntry(date: $0, upcoming: upcoming) }, policy: .atEnd))
    }

    private func current() -> UpcomingDates? {
        UpcomingDates.read(from: UpcomingDates.fileURL())
    }
}

extension UpcomingDates {
    static func sample(from now: Date) -> UpcomingDates {
        UpcomingDates(items: [(5, Kind.echo), (28, .seal), (200, .seal)].compactMap { days, kind in
            Calendar.current.date(byAdding: .day, value: days, to: now).map { Item(date: $0, kind: kind) }
        })
    }
}

struct ComingUpView: View {
    @Environment(\.widgetFamily) private var family
    @ScaledMetric(relativeTo: .subheadline) private var glyphWidth: CGFloat = 20
    let entry: ComingUpEntry

    var body: some View {
        // At large text sizes the title is the first thing to go.
        ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Coming up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                content
            }
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    @ViewBuilder
    private var content: some View {
        if let upcoming = entry.upcoming {
            let items = upcoming.next(after: entry.date, limit: family == .systemSmall ? 1 : 3)
            if items.isEmpty {
                message("Nothing is coming up.")
            } else if family == .systemSmall {
                ForEach(items, id: \.self) { large($0) }
            } else {
                // Then the word "Opens" or "Echo", which the glyph beside it also says.
                ViewThatFits(in: .horizontal) {
                    rows(items, namingKind: true)
                    rows(items, namingKind: false)
                }
            }
        } else {
            message("Open Soundpost to show your dates here.")
        }
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.subheadline)
            .minimumScaleFactor(0.7)
    }

    private func large(_ item: UpcomingDates.Item) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                glyph(item)
                kind(item)
            }
            .font(.subheadline)
            Text(day(item))
                .font(.title3.weight(.semibold))
                .minimumScaleFactor(0.45) // "2028年12月28日" on the narrowest phone
            Text(UpcomingDates.distance(from: entry.date, to: item.date))
                .font(.subheadline)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .privacySensitive()
        .accessibilityElement(children: .combine)
    }

    private func rows(_ items: [UpcomingDates.Item], namingKind: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 8) {
                    glyph(item)
                        .frame(width: glyphWidth)
                    Text(day(item))
                        .fontWeight(.semibold)
                    if namingKind {
                        kind(item)
                    }
                    Spacer(minLength: 4)
                    Text(UpcomingDates.distance(from: entry.date, to: item.date))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .privacySensitive()
    }

    /// The same two glyphs and words as the app's own "Coming up" strip. VoiceOver reads
    /// the word from the glyph, which is always there.
    private func glyph(_ item: UpcomingDates.Item) -> some View {
        Image(systemName: item.kind == .seal ? "lock.fill" : "bell.badge")
            .foregroundStyle(.secondary)
            .widgetAccentable()
            .accessibilityLabel(kindName(item))
    }

    private func kind(_ item: UpcomingDates.Item) -> some View {
        kindName(item)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    private func kindName(_ item: UpcomingDates.Item) -> Text {
        item.kind == .seal ? Text("Opens") : Text("Echo")
    }

    /// The year only when it is not this one.
    private func day(_ item: UpcomingDates.Item) -> String {
        let sameYear = Calendar.current.isDate(item.date, equalTo: entry.date, toGranularity: .year)
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return item.date.formatted(sameYear ? style : style.year())
    }
}
