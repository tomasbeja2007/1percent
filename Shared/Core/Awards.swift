import Foundation

/// Stable award identifiers. Raw values are the asset-catalog names.
public enum AwardID: String, Codable, CaseIterable, Sendable, Identifiable {
    case firstLight = "award-first-light"
    case smallSpark = "award-small-spark"
    case threeRidges = "award-three-ridges"
    case returningLight = "award-returning-light"
    case sevenDays = "award-seven-days"
    case longView = "award-long-view"
    case hundredLights = "award-hundred-lights"
    case fullOrbit = "award-full-orbit"

    public var id: String { rawValue }
    public var assetName: String { rawValue }

    public var displayName: String {
        switch self {
        case .firstLight: return "First Light"
        case .smallSpark: return "Small Spark"
        case .threeRidges: return "Three Ridges"
        case .returningLight: return "Returning Light"
        case .sevenDays: return "Seven Days"
        case .longView: return "Long View"
        case .hundredLights: return "Hundred Lights"
        case .fullOrbit: return "Full Orbit"
        }
    }

    public var criterion: String {
        switch self {
        case .firstLight: return "Keep a first promise, full or tiny."
        case .smallSpark: return "Keep a promise using its tiny version for the first time."
        case .threeRidges: return "Practice on three distinct days."
        case .returningLight: return "Keep a promise after seven full days away, following an earlier kept promise."
        case .sevenDays: return "Practice on seven distinct days, in any span of time."
        case .longView: return "Practice on 30 distinct days."
        case .hundredLights: return "Keep 100 promises in total, across any number of days."
        case .fullOrbit: return "Practice on 365 distinct days, across any number of years."
        }
    }
}

public struct AwardRecord: Codable, Hashable, Sendable {
    public let id: AwardID
    public let earnedDay: DayKey

    public init(id: AwardID, earnedDay: DayKey) {
        self.id = id
        self.earnedDay = earnedDay
    }
}

public enum AwardEngine {
    /// Minimum number of complete local dates with no completion between two
    /// practice days for the later one to count as a return.
    public static let returningGap = 7

    /// Derives every earned award and its earliest qualifying local date from
    /// the full completion log, archived promises included. Pure and
    /// deterministic: rebuilding history, relaunching or undoing a completion
    /// always yields the same answer for the same log.
    public static func earned(from completions: [Completion]) -> [AwardID: DayKey] {
        guard !completions.isEmpty else { return [:] }
        var result: [AwardID: DayKey] = [:]

        let ordered = completions.sorted { lhs, rhs in
            lhs.day != rhs.day ? lhs.day < rhs.day : lhs.recordedAt < rhs.recordedAt
        }
        result[.firstLight] = ordered[0].day

        if let tiny = ordered.first(where: { $0.variant == .tiny }) {
            result[.smallSpark] = tiny.day
        }

        // Each local date counts once, however many promises were kept on it.
        let practiceDays = Array(Set(ordered.map(\.day))).sorted()
        let milestones: [(AwardID, Int)] = [(.threeRidges, 3), (.sevenDays, 7), (.longView, 30), (.fullOrbit, 365)]
        for (award, count) in milestones where practiceDays.count >= count {
            result[award] = practiceDays[count - 1]
        }

        if ordered.count >= 100 {
            result[.hundredLights] = ordered[99].day
        }

        if practiceDays.count >= 2 {
            for index in 1..<practiceDays.count {
                let gap = practiceDays[index - 1].days(to: practiceDays[index]) - 1
                if gap >= returningGap {
                    result[.returningLight] = practiceDays[index]
                    break
                }
            }
        }
        return result
    }
}
