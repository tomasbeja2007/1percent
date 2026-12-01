import SwiftUI
import UIKit

/// Editable state for one promise, shared by onboarding and the editor.
struct PromiseDraft: Equatable {
    var identity: String = ""
    var full: String = ""
    var tiny: String = ""
    var schedule: Schedule = .daily
    var remind: Bool = false
    var reminderTime: Date = PromiseDraft.defaultReminderTime

    static var defaultReminderTime: Date {
        Calendar.current.date(from: DateComponents(hour: 8, minute: 30)) ?? Date()
    }

    init() {}

    init(preset: IdentityPreset) {
        identity = preset.identity
        full = preset.full
        tiny = preset.tiny
    }

    init(promise: Promise) {
        identity = promise.identity
        full = promise.full
        tiny = promise.tiny
        schedule = promise.schedule
        if let reminder = promise.reminder {
            remind = true
            reminderTime = Calendar.current.date(from: DateComponents(hour: reminder.hour, minute: reminder.minute)) ?? PromiseDraft.defaultReminderTime
        }
    }

    var reminder: ReminderTime? {
        guard remind else { return nil }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        return ReminderTime(hour: parts.hour ?? 8, minute: parts.minute ?? 30)
    }

    var isValid: Bool {
        !full.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !tiny.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !schedule.isEmpty
    }
}

/// A labelled text field on a dark surface. Labels are plain language.
struct LabeledField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var hint: String?

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .oneType(.labelEmphasis)
                .foregroundStyle(palette.secondaryText)
            TextField(placeholder, text: $text, axis: .vertical)
                .oneType(.body)
                .foregroundStyle(Theme.ivory)
                .tint(Theme.apricot)
                .lineLimit(1...4)
                .submitLabel(.next)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Theme.elevated)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.edge, lineWidth: 1))
                )
                .accessibilityLabel(label)
            if let hint {
                Text(hint)
                    .oneType(.caption)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Every day, or chosen weekdays. Weekday chips wrap at large text sizes.
struct ScheduleField: View {
    @Binding var schedule: Schedule
    @Environment(\.palette) private var palette

    private var everyDay: Binding<Bool> {
        Binding(
            get: { schedule.isDaily },
            set: { schedule = $0 ? .daily : .weekdaysOnly }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Days")
                .oneType(.labelEmphasis)
                .foregroundStyle(palette.secondaryText)
            Toggle(isOn: everyDay) {
                Text("Every day").oneType(.body).foregroundStyle(Theme.ivory)
            }
            .tint(Theme.apricot)
            .frame(minHeight: Theme.minTarget)

            if !schedule.isDaily {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(Formats.orderedWeekdays(), id: \.self) { weekday in
                        WeekdayChip(weekday: weekday, isOn: schedule.weekdays.contains(weekday)) {
                            var days = schedule.weekdays
                            if days.contains(weekday) { days.remove(weekday) } else { days.insert(weekday) }
                            schedule = Schedule(weekdays: days)
                        }
                    }
                }
                if schedule.isEmpty {
                    Text("Choose at least one day.")
                        .oneType(.caption)
                        .foregroundStyle(Theme.danger)
                }
            }
        }
    }
}

private struct WeekdayChip: View {
    let weekday: Int
    let isOn: Bool
    let toggle: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        let names = Calendar.current.standaloneWeekdaySymbols
        Button(action: toggle) {
            Text(symbols[weekday - 1])
                .oneType(.labelEmphasis)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                .foregroundStyle(isOn ? Theme.onApricot : Theme.ivory)
                .background(Circle().fill(isOn ? Theme.apricot : Theme.elevated))
                .overlay(Circle().strokeBorder(isOn ? .clear : palette.edge, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.14), value: isOn)
        .accessibilityLabel(names[weekday - 1])
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

/// Optional reminder. Notification permission is requested only when the
/// user turns this on.
struct ReminderField: View {
    @Binding var remind: Bool
    @Binding var time: Date
    @Environment(\.palette) private var palette
    @State private var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { remind }, set: { setRemind($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remind me").oneType(.body).foregroundStyle(Theme.ivory)
                    Text("Optional. A quiet note on scheduled days.")
                        .oneType(.caption)
                        .foregroundStyle(palette.secondaryText)
                }
            }
            .tint(Theme.apricot)
            .frame(minHeight: Theme.minTarget)

            if remind {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .oneType(.body)
                    .foregroundStyle(Theme.ivory)
                    .tint(Theme.apricot)
                    .frame(minHeight: Theme.minTarget)
            }
            if denied {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Notifications are off for One Percent.")
                        .oneType(.caption)
                        .foregroundStyle(palette.secondaryText)
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open Settings", destination: url)
                            .oneType(.caption)
                            .foregroundStyle(Theme.apricot)
                    }
                }
                .frame(minHeight: Theme.minTarget)
            }
        }
    }

    private func setRemind(_ on: Bool) {
        guard on else {
            remind = false
            return
        }
        remind = true
        Task { @MainActor in
            let granted = await ReminderScheduler.shared.requestAuthorization()
            denied = !granted
            if !granted { remind = false }
        }
    }
}
