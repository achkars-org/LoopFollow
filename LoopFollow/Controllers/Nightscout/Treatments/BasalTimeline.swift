// LoopFollow
// BasalTimeline.swift

import Foundation

/// Builds the basal chart's rate steps from Nightscout temp basals.
enum BasalTimeline {
    /// One temp basal treatment.
    struct TempBasal: Equatable {
        /// Start, in seconds since 1970.
        var start: TimeInterval
        /// Rate in U/h.
        var rate: Double
        /// Length in minutes, or nil when Nightscout gave none.
        var duration: Double?
    }

    /// Scheduled basal from a start to an end, one segment per schedule entry crossed,
    /// as `ProfileManager.scheduledBasalSegments(from:to:)` returns it.
    typealias Schedule = (Date, Date) -> [(start: Date, rate: Double)]

    /// The chart points for `temps`, oldest first, and where the last temp ends.
    ///
    /// A gap of more than 15 seconds between one temp's end and the next temp's start
    /// is filled from `schedule`, split at each schedule entry inside the gap. When the
    /// last temp ends by `now`, the schedule also fills from that end, but no earlier
    /// than `windowStart`, to 10 minutes past `now`. A stretch `schedule` has no rate
    /// for, such as before the profile loads, is drawn at 0.
    static func points(
        temps: [TempBasal],
        now: TimeInterval,
        windowStart: TimeInterval,
        schedule: Schedule
    ) -> (points: [MainViewController.basalGraphStruct], lastEnd: TimeInterval) {
        var points: [MainViewController.basalGraphStruct] = []
        var lastEnd = 0.0

        for (i, temp) in temps.enumerated() {
            if i > 0 {
                let prior = temps[i - 1]
                let priorEnd = prior.start + (prior.duration ?? 0) * 60
                if temp.start - priorEnd > 15 {
                    points += scheduled(from: priorEnd, to: temp.start, schedule: schedule)
                }
            }

            // A duration of 0 is a temp that ended where it started, such as one cancelled
            // within its first minute; only a missing duration is taken as still running.
            var end = temp.start + (temp.duration ?? 0) * 60
            if i == temps.count - 1, temp.duration == nil {
                end = temp.start + 30 * 60
            }
            // A temp ends where the next one starts.
            if i < temps.count - 1, temps[i + 1].start < end {
                end = temps[i + 1].start
            }

            points.append(.init(basalRate: temp.rate, date: temp.start))
            points.append(.init(basalRate: temp.rate, date: end))
            lastEnd = end
        }

        if lastEnd <= now {
            points += scheduled(from: max(lastEnd, windowStart), to: now + 10 * 60, schedule: schedule)
        }
        return (points, lastEnd)
    }

    /// The scheduled basal from `start` to `end` as rate steps.
    private static func scheduled(
        from start: TimeInterval,
        to end: TimeInterval,
        schedule: Schedule
    ) -> [MainViewController.basalGraphStruct] {
        guard end > start else { return [] }
        let startDate = Date(timeIntervalSince1970: start)
        let endDate = Date(timeIntervalSince1970: end)
        var segments = schedule(startDate, endDate)
        if segments.isEmpty {
            segments = [(start: startDate, rate: 0.0)]
        }
        var points: [MainViewController.basalGraphStruct] = []
        for (index, segment) in segments.enumerated() {
            let segmentEnd = index < segments.count - 1 ? segments[index + 1].start : endDate
            points.append(.init(basalRate: segment.rate, date: segment.start.timeIntervalSince1970))
            points.append(.init(basalRate: segment.rate, date: segmentEnd.timeIntervalSince1970))
        }
        return points
    }
}
