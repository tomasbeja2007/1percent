import SwiftUI

/// The evidence: what was kept, month by month, including the days when the
/// tiny version was all there was.
struct ProgressScreen: View {
    @Binding var tab: AppTab
    var isActive: Bool = true

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var month: DayKey?
    @State private var selected: DayKey?
    @State private var earlyLineVisible = false

    private var shownMonth: DayKey { month ?? store.today.firstOfMonth }
    private var selectedDay: DayKey { selected ?? store.today }

    var body: some View {
        ScrollViewReader { reader in
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                Text("Progress")
                    .oneType(.screenTitle)
                    .foregroundStyle(Theme.ivory)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 8)

                if earlyLineVisible {
                    HStack(spacing: 8) {
                        Text(Moments.earlyLine)
                            .oneType(.body)
                            .foregroundStyle(palette.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        IconButton(systemName: "xmark", label: "Dismiss") {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { earlyLineVisible = false }
                        }
                        .padding(.trailing, -10)
                    }
                    .transition(.opacity)
                }

                summary

                if let observation = Insights.observation(in: store.ledger, today: store.today) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(observation.text)
                            .oneType(.bodyEmphasis)
                            .foregroundStyle(Theme.ivory)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = observation.detail {
                            Text(detail)
                                .oneType(.label)
                                .foregroundStyle(palette.secondaryText)
                        }
                    }
                    .card()
                    .accessibilityElement(children: .combine)
                }

                if typeSize.isAccessibilitySize {
                    MonthAgenda(month: shownMonth, selected: selectionBinding)
                } else {
                    MonthCalendar(month: shownMonth, selected: selectionBinding)
                }

                ZStack {
                    DayDetail(day: selectedDay)
                        .id(selectedDay)
                        .transition(.opacity)
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: selectedDay)
                .id(Self.detailAnchor)

                if store.ledger.completions.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Kept promises gather here, day by day.")
                            .oneType(.body)
                            .foregroundStyle(palette.secondaryText)
                        Button("Back to Today") { tab = .today }
                            .buttonStyle(PillButtonStyle(kind: .quiet))
                    }
                    .card()
                }

                YearGrid(
                    year: shownMonth.year,
                    kept: Moments.keptDays(inYear: shownMonth.year, in: store.ledger),
                    today: store.today,
                    selected: selectedDay
                ) { day in
                    // Opens the day the same way the calendar does.
                    month = day.firstOfMonth
                    selected = day
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                        reader.scrollTo(Self.detailAnchor, anchor: .top)
                    }
                }

                AchievementsSection()
            }
            .sideMargins()
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        }
        .screenBackground()
        .onAppear { if isActive { considerEarlyLine() } }
        .onChange(of: isActive) { _, active in
            if active { considerEarlyLine() } else { earlyLineVisible = false }
        }
        .onChange(of: store.today) { old, new in
            if month == old.firstOfMonth { month = new.firstOfMonth }
            if selected == old { selected = new }
        }
    }

    private static let detailAnchor = "day-detail"

    /// Shown once, the first time Progress opens after about a week.
    private func considerEarlyLine() {
        guard store.shouldShowEarlyLine else { return }
        earlyLineVisible = true
        store.markEarlyLineShown()
    }

    private var selectionBinding: Binding<DayKey> {
        Binding(get: { selectedDay }, set: { selected = $0 })
    }

    // MARK: Summary + month selector

    private var summary: some View {
        let stats = Insights.month(containing: shownMonth, in: store.ledger)
        let isCurrent = shownMonth.isSameMonth(as: store.today)
        let earliest = store.ledger.earliestDay?.firstOfMonth ?? store.today.firstOfMonth
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(stats.kept)")
                        .oneType(.figure, monospacedDigits: true)
                        .foregroundStyle(stats.kept > 0 ? Theme.apricot : Theme.ivory)
                    Text(stats.kept == 1 ? "promise kept" : "promises kept")
                        .oneType(.bodyEmphasis)
                        .foregroundStyle(Theme.ivory)
                }
                Text(isCurrent ? "This month" : Formats.monthTitle(shownMonth))
                    .oneType(.label)
                    .foregroundStyle(palette.secondaryText)
                if stats.kept > 0 {
                    Text(practiceLine(stats))
                        .oneType(.caption, monospacedDigits: true)
                        .foregroundStyle(palette.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                IconButton(systemName: "chevron.left", label: "Previous month") { step(-1) }
                    .disabled(shownMonth <= earliest)
                    .opacity(shownMonth <= earliest ? 0.35 : 1)
                IconButton(systemName: "chevron.right", label: "Next month") { step(1) }
                    .disabled(isCurrent)
                    .opacity(isCurrent ? 0.35 : 1)
            }
            .padding(.trailing, -10)
        }
        .card()
    }

    private func practiceLine(_ stats: MonthSummary) -> String {
        let days = stats.practiceDays == 1 ? "1 day practiced" : "\(stats.practiceDays) days practiced"
        guard stats.tinyKept > 0 else { return days }
        return "\(days) · \(stats.tinyKept) tiny"
    }

    private func step(_ delta: Int) {
        let next = shownMonth.addingMonths(delta).firstOfMonth
        month = next
        if next.isSameMonth(as: store.today) {
            selected = store.today
        } else {
            selected = DayKey(year: next.year, month: next.month, day: next.daysInMonth)
        }
    }
}

// MARK: Calendar

struct MonthCalendar: View {
    let month: DayKey
    @Binding var selected: DayKey

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette

    var body: some View {
        let first = month.firstOfMonth
        let leading = (first.weekday - Calendar.current.firstWeekday + 7) % 7
        let days = (0..<first.daysInMonth).map { first.adding(days: $0) }
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Formats.orderedWeekdays(), id: \.self) { weekday in
                    Text(symbols[weekday - 1])
                        .oneType(.caption)
                        .foregroundStyle(palette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<leading, id: \.self) { _ in
                    Color.clear.frame(height: 50).accessibilityHidden(true)
                }
                ForEach(days, id: \.self) { day in
                    DayCell(
                        day: day,
                        status: store.ledger.status(on: day),
                        isToday: day == store.today,
                        isFuture: day > store.today,
                        isSelected: day == selected
                    ) { selected = day }
                }
            }
        }
        .card(padding: 12)
    }
}

private struct DayCell: View {
    let day: DayKey
    let status: DayStatus
    let isToday: Bool
    let isFuture: Bool
    let isSelected: Bool
    let select: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: select) {
            VStack(spacing: 3) {
                Text("\(day.day)")
                    .oneType(isToday ? .labelEmphasis : .label, monospacedDigits: true)
                    .foregroundStyle(numberColor)
                HorizonMark(kind: isFuture && status.kept == 0 ? .unscheduled : status.kind, fraction: status.fraction)
                    .frame(width: 22, height: 11)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.warmCharcoal.opacity(0.7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Theme.apricot.opacity(0.85), lineWidth: 1.5)
                        )
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var numberColor: Color {
        if isSelected || isToday { return Theme.ivory }
        if isFuture { return palette.secondaryText.opacity(0.5) }
        return status.kind == .unscheduled ? palette.secondaryText.opacity(0.7) : Theme.ivory.opacity(0.9)
    }

    private var accessibilityText: String {
        var parts = [Formats.longDate(day)]
        if isToday { parts.append("Today") }
        switch status.kind {
        case .unscheduled: parts.append(status.totalCompletions > 0 ? "\(status.totalCompletions) kept" : "Nothing scheduled")
        case .none: parts.append(isFuture ? "\(status.scheduled) scheduled" : "0 of \(status.scheduled) kept")
        case .partial, .complete: parts.append("\(status.kept) of \(status.scheduled) kept")
        }
        return parts.joined(separator: ". ")
    }
}

/// A miniature horizon. Shape carries meaning without colour: no mark (nothing
/// scheduled), an outlined sun below the line (none kept), a sun partly above
/// the line (some kept), a full disk above the line (all kept).
struct HorizonMark: View {
    let kind: DayStatus.Kind
    let fraction: Double
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            guard kind != .unscheduled else { return }
            let lineY = size.height - 1.5
            let r: CGFloat = 4.5
            let cx = size.width / 2
            let f: Double = kind == .complete ? 1 : (kind == .none ? 0 : max(0.35, fraction))
            let cy = lineY + r * CGFloat(0.84 - 2.04 * f)
            let disk = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            var sky = context
            sky.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: lineY)))
            if kind == .none {
                sky.stroke(Path(ellipseIn: CGRect(x: cx - r, y: lineY - r, width: r * 2, height: r * 2)),
                           with: .color(palette.secondaryText.opacity(0.8)), lineWidth: 1)
            } else {
                sky.fill(disk, with: .color(Theme.apricot.opacity(kind == .complete ? 1 : 0.75)))
            }
            context.fill(Path(CGRect(x: 1, y: lineY, width: size.width - 2, height: 1)),
                         with: .color(palette.secondaryText.opacity(0.55)))
        }
        .accessibilityHidden(true)
    }
}

/// At accessibility text sizes the grid becomes a readable list of days.
struct MonthAgenda: View {
    let month: DayKey
    @Binding var selected: DayKey

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette

    var body: some View {
        let first = month.firstOfMonth
        let last = min(store.today, DayKey(year: first.year, month: first.month, day: first.daysInMonth))
        let span = max(0, first.days(to: last))
        let days = (0...span).map { last.adding(days: -$0) }.filter { $0 >= first }
            .filter { store.ledger.status(on: $0).kind != .unscheduled || store.ledger.status(on: $0).totalCompletions > 0 }
        VStack(alignment: .leading, spacing: 8) {
            if days.isEmpty {
                Text("Nothing was scheduled this month.")
                    .oneType(.body)
                    .foregroundStyle(palette.secondaryText)
            }
            ForEach(days, id: \.self) { day in
                let status = store.ledger.status(on: day)
                Button { selected = day } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Formats.longDate(day))
                                .oneType(.bodyEmphasis)
                                .foregroundStyle(Theme.ivory)
                            Text(status.scheduled > 0 ? "\(status.kept) of \(status.scheduled) kept" : "\(status.totalCompletions) kept")
                                .oneType(.label, monospacedDigits: true)
                                .foregroundStyle(palette.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if day == selected {
                            Image(systemName: "checkmark").foregroundStyle(Theme.apricot)
                        }
                    }
                    .frame(minHeight: Theme.minTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CardRowButtonStyle())
                .accessibilityAddTraits(day == selected ? [.isSelected] : [])
            }
        }
        .card()
    }
}

// MARK: Day detail

/// The promises of one date and whether each was kept in its full or tiny
/// version. A completion can be reversed from here.
struct DayDetail: View {
    let day: DayKey

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @State private var pendingRemoval: Completion?

    var body: some View {
        let ledger = store.ledger
        let scheduled = ledger.scheduledPromises(on: day)
        let completions = ledger.completions(on: day)
        let extraIDs = completions.map(\.promiseID).filter { id in !scheduled.contains { $0.id == id } }
        let promises = scheduled + extraIDs.compactMap { ledger.promise($0) }

        VStack(alignment: .leading, spacing: 12) {
            Text(day == store.today ? "Today" : Formats.longDate(day))
                .oneType(.bodyEmphasis)
                .foregroundStyle(Theme.ivory)
                .accessibilityAddTraits(.isHeader)
            if promises.isEmpty {
                Text(day > store.today ? "Nothing scheduled." : "Nothing was scheduled.")
                    .oneType(.body)
                    .foregroundStyle(palette.secondaryText)
            }
            ForEach(promises) { promise in
                let completion = ledger.completion(for: promise.id, on: day)
                let term = promise.term(on: day)
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: completion == nil ? "circle" : "checkmark.circle.fill")
                        .foregroundStyle(completion == nil ? palette.controlStroke : Theme.apricot)
                        .font(.system(size: 18))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(term?.full ?? promise.full)
                            .oneType(.body)
                            .foregroundStyle(Theme.ivory)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(statusText(completion))
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let completion {
                        Button(day == store.today ? "Undo" : "Remove") {
                            if day == store.today { store.undo(completion.id) } else { pendingRemoval = completion }
                        }
                        .oneType(.labelEmphasis)
                        .buttonStyle(TintButtonStyle())
                        .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .card()
        .confirmationDialog(
            "Remove this kept promise?",
            isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
            titleVisibility: .visible,
            presenting: pendingRemoval
        ) { completion in
            Button("Remove from \(Formats.shortDate(completion.day))", role: .destructive) {
                store.undo(completion.id)
            }
        } message: { completion in
            Text("“\(completion.actionText)” will no longer count for that day.")
        }
    }

    private func statusText(_ completion: Completion?) -> String {
        guard let completion else {
            if day > store.today { return "Scheduled" }
            return day == store.today ? "Still open" : "Not recorded"
        }
        return completion.variant == .full ? "Kept · \(completion.actionText)" : "Kept, tiny version · \(completion.actionText)"
    }
}

// MARK: Year grid

/// The whole year as small dots, one row per month. Filled where something
/// was kept. No legend, no title but the year.
struct YearGrid: View {
    let year: Int
    let kept: Set<DayKey>
    let today: DayKey
    let selected: DayKey
    let select: (DayKey) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: String(year))
                .oneType(.bodyEmphasis, monospacedDigits: true)
                .foregroundStyle(Theme.ivory)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 4) {
                ForEach(1...12, id: \.self) { month in
                    monthRow(month)
                }
            }
        }
        .card()
    }

    private func monthRow(_ month: Int) -> some View {
        let first = DayKey(year: year, month: month, day: 1)
        let count = first.daysInMonth
        let keptCount = kept.filter { $0.month == month }.count
        return HStack(spacing: 0) {
            ForEach(1...31, id: \.self) { dayNumber in
                if dayNumber <= count {
                    let day = DayKey(year: year, month: month, day: dayNumber)
                    Button { select(day) } label: {
                        Dot(kept: kept.contains(day), isFuture: day > today, isToday: day == today, isSelected: day == selected)
                            .frame(maxWidth: .infinity, minHeight: 13)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(maxWidth: .infinity, minHeight: 13)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Formats.monthTitle(first))
        .accessibilityValue(keptCount == 1 ? "Something kept on 1 day" : "Something kept on \(keptCount) days")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            let target = kept.filter { $0.month == month }.max() ?? (first > today ? first : min(today, DayKey(year: year, month: month, day: count)))
            select(target)
        }
    }

    private struct Dot: View {
        let kept: Bool
        let isFuture: Bool
        let isToday: Bool
        let isSelected: Bool
        @Environment(\.palette) private var palette

        var body: some View {
            ZStack {
                Circle()
                    .fill(kept ? Theme.apricot : Color.white.opacity(isFuture ? 0.04 : 0.09))
                    .frame(width: 6, height: 6)
                if isSelected || isToday {
                    Circle()
                        .strokeBorder(isSelected ? Theme.apricot : palette.secondaryText.opacity(0.7), lineWidth: 1)
                        .frame(width: 11, height: 11)
                }
            }
        }
    }
}
