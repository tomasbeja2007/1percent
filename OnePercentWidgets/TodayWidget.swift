import SwiftUI
import WidgetKit

// MARK: Timeline

struct TodayEntry: TimelineEntry {
    let date: Date
    let day: TodaySnapshot.Day
    let hasPromises: Bool
}

/// Reads the snapshot the app wrote to the App Group. One entry now, then one
/// at each coming midnight, so the widget turns the page on its own. The app
/// reloads timelines whenever something is kept, undone or edited.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), day: Self.sampleDay, hasPromises: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: Date(), from: SharedStore.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = SharedStore.read()
        let now = Date()
        var entries = [entry(at: now, from: snapshot)]
        var key = DayKey(now)
        for _ in 0..<7 {
            key = key.adding(days: 1)
            entries.append(entry(at: key.startDate(), from: snapshot))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date, from snapshot: TodaySnapshot) -> TodayEntry {
        TodayEntry(date: date, day: snapshot.day(for: DayKey(date)), hasPromises: snapshot.hasPromises)
    }

    static let sampleDay = TodaySnapshot.Day(day: DayKey(Date()), items: [
        .init(id: UUID(), full: "Read 10 pages", tiny: "Read one page", identity: "Someone who makes time to read", state: .tiny, reminder: nil),
        .init(id: UUID(), full: "Walk for 15 minutes", tiny: "Walk for one minute", identity: "Someone who moves every day", state: .open, reminder: ReminderTime(hour: 18, minute: 0)),
    ])
}

// MARK: Widget

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OnePercentToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .widgetURL(SharedStore.todayURL)
                .containerBackground(for: .widget) { WidgetBackground(entry: entry) }
        }
        .configurationDisplayName("Today")
        .description("Today's promises and the light they've made.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct WidgetBackground: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline:
            AccessoryWidgetBackground().opacity(family == .accessoryCircular ? 1 : 0)
        default:
            ZStack(alignment: .bottom) {
                Theme.canvas
                // A low warm floor that brightens with the day, like the hero.
                LinearGradient(
                    colors: [Theme.apricot.opacity(0.03 + 0.14 * entry.day.fraction), .clear],
                    startPoint: .bottom, endPoint: .center
                )
            }
        }
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall: SmallTodayView(entry: entry)
        case .systemMedium: MediumTodayView(entry: entry)
        case .systemLarge: LargeTodayView(entry: entry)
        case .accessoryCircular: CircularTodayView(entry: entry)
        case .accessoryRectangular: RectangularTodayView(entry: entry)
        case .accessoryInline: Text(TodaySnapshot.inlineText(for: entry.day, hasPromises: entry.hasPromises))
        default: SmallTodayView(entry: entry)
        }
    }
}

// MARK: Shared pieces

private enum WidgetText {
    static func date(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    static func emptyLine(_ entry: TodayEntry) -> String {
        entry.hasPromises ? "Nothing scheduled today." : "Start with one small thing."
    }

    static func count(_ day: TodaySnapshot.Day) -> String { "\(day.kept) of \(day.scheduled) kept" }

    static func state(_ item: TodaySnapshot.Item) -> String {
        switch item.state {
        case .open:
            if let reminder = item.reminder {
                let date = Calendar.current.date(from: DateComponents(hour: reminder.hour, minute: reminder.minute)) ?? Date()
                return date.formatted(date: .omitted, time: .shortened)
            }
            return "Open"
        case .tiny: return "Tiny version"
        case .full: return "Kept"
        }
    }
}

/// Open: a quiet ring. Kept (full or tiny): an apricot disk with a check.
private struct StateMark: View {
    let kept: Bool
    var size: CGFloat = 18
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        ZStack {
            if kept {
                Circle().fill(renderingMode == .fullColor ? AnyShapeStyle(Theme.apricot) : AnyShapeStyle(.primary))
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(renderingMode == .fullColor ? AnyShapeStyle(Theme.onApricot) : AnyShapeStyle(.background))
            } else {
                Circle().strokeBorder(renderingMode == .fullColor ? AnyShapeStyle(Theme.lavender.opacity(0.7)) : AnyShapeStyle(.secondary), lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}

private struct PromiseLine: View {
    let item: TodaySnapshot.Item

    var body: some View {
        HStack(spacing: 10) {
            StateMark(kept: item.state.isKept)
            Text(item.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ivory)
                .lineLimit(1)
            Spacer(minLength: 6)
            Text(WidgetText.state(item))
                .font(.system(size: 12))
                .foregroundStyle(Theme.lavender)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(item.state.isKept ? (item.state == .tiny ? "kept, tiny version" : "kept") : "open")")
    }
}

// MARK: Home Screen

private struct SmallTodayView: View {
    let entry: TodayEntry
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(WidgetText.date(entry.date))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.lavender)
                Spacer()
                SunGlyph(fraction: entry.day.fraction, fullColor: renderingMode == .fullColor)
                    .frame(width: 30, height: 22)
            }
            Spacer(minLength: 6)
            if let first = entry.day.items.first {
                Text(first.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ivory)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                HStack(spacing: 6) {
                    StateMark(kept: first.state.isKept, size: 14)
                    Text(entry.day.scheduled > 1 ? WidgetText.count(entry.day) : WidgetText.state(first))
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(Theme.lavender)
                }
                .padding(.top, 6)
            } else {
                Text(WidgetText.emptyLine(entry))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ivory)
            }
        }
    }
}

private struct MediumTodayView: View {
    let entry: TodayEntry
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(WidgetText.date(entry.date))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.lavender)
                Spacer(minLength: 0)
                SunGlyph(fraction: entry.day.fraction, fullColor: renderingMode == .fullColor)
                    .frame(width: 44, height: 30)
                if entry.day.scheduled > 0 {
                    Text(WidgetText.count(entry.day))
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(Theme.lavender)
                }
            }
            .frame(width: 84, alignment: .leading)

            VStack(alignment: .leading, spacing: 10) {
                if entry.day.items.isEmpty {
                    Spacer(minLength: 0)
                    Text(WidgetText.emptyLine(entry))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ivory)
                    Spacer(minLength: 0)
                } else {
                    ForEach(entry.day.items.prefix(3)) { PromiseLine(item: $0) }
                    if entry.day.items.count > 3 {
                        Text("+\(entry.day.items.count - 3) more")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.lavender)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct LargeTodayView: View {
    let entry: TodayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            MiniHorizon(fraction: entry.day.fraction, neutral: entry.day.scheduled == 0)
                .frame(height: 130)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(WidgetText.date(entry.date))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.lavender)
                Text(headline)
                    .font(.system(size: 22, weight: .regular, design: .serif))
                    .foregroundStyle(Theme.ivory)
            }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(entry.day.items.prefix(5)) { PromiseLine(item: $0) }
            }
            Spacer(minLength: 0)
        }
    }

    private var headline: String {
        let day = entry.day
        guard entry.hasPromises else { return "Start with one small thing." }
        guard day.scheduled > 0 else { return "Nothing scheduled today." }
        if day.isResolved { return "You showed up today." }
        return "\(day.kept) of \(day.scheduled) kept."
    }
}

// MARK: Lock Screen

private struct CircularTodayView: View {
    let entry: TodayEntry
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        SunGlyph(fraction: entry.day.fraction, fullColor: renderingMode == .fullColor, lineWidth: 2)
            .padding(9)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TodaySnapshot.inlineText(for: entry.day, hasPromises: entry.hasPromises))
    }
}

private struct RectangularTodayView: View {
    let entry: TodayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let first = entry.day.items.first(where: { !$0.state.isKept }) ?? entry.day.items.first {
                HStack(spacing: 6) {
                    StateMark(kept: first.state.isKept, size: 12)
                    Text(first.title).font(.headline).lineLimit(1)
                }
                Text(entry.day.isResolved ? "You showed up today." : WidgetText.count(entry.day))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("One Percent").font(.headline)
                Text(WidgetText.emptyLine(entry)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry(date: Date(), day: TodayProvider.sampleDay, hasPromises: true)
}
