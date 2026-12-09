// LoopFollow
// Basals.swift

import Foundation

extension MainViewController {
    // NS Temp Basal Response Processor
    func processNSBasals(entries: [[String: AnyObject]], suspensions: [DateInterval] = []) {
        infoManager.clearInfoData(type: .basal)

        var temps: [BasalTimeline.TempBasal] = []
        for entry in entries.reversed() {
            guard let rawDateStr = entry["timestamp"] as? String ?? entry["created_at"] as? String,
                  let dateParsed = NightscoutUtils.parseDate(rawDateStr),
                  let basalRate = entry["absolute"] as? Double
            else {
                continue
            }
            temps.append(.init(start: dateParsed.timeIntervalSince1970,
                               rate: basalRate,
                               duration: entry["duration"] as? Double))
        }

        let now = Date()
        let timeline = BasalTimeline.points(
            temps: temps,
            now: now.timeIntervalSince1970,
            windowStart: dateTimeUtils.getTimeIntervalNHoursAgo(N: 24 * Storage.shared.downloadDays.value),
            schedule: profileManager.scheduledBasalSegments
        )
        basalData = timeline.points

        // The rate now: the schedule's once the last temp has ended, otherwise the last temp's.
        let currentRate = timeline.lastEnd <= now.timeIntervalSince1970
            ? profileManager.basalRate(at: now) ?? 0.0
            : temps.last?.rate ?? 0.0
        latestBasal = Localizer.formatToLocalizedString(currentRate, maxFractionDigits: 2, minFractionDigits: 0)

        basalData = PumpSuspension.applying(suspensions, to: basalData)
        if suspensions.contains(where: { $0.contains(Date()) }) {
            latestBasal = Localizer.formatToLocalizedString(0.0, maxFractionDigits: 2, minFractionDigits: 0)
        }

        if Storage.shared.graphBasal.value {
            updateBasalGraph()
        }

        if let profileBasal = profileManager.currentBasal(),
           profileBasal != latestBasal
        {
            latestBasal = "\(profileBasal) → \(latestBasal)"
        }
        infoManager.updateInfoData(type: .basal, value: latestBasal)
        Storage.shared.lastBasal.value = latestBasal
    }
}
