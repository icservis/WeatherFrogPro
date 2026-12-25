import Foundation

/// What a new forecast changes about the notifications. A spell is announced once, an hour before it starts,
/// and again only when something worse comes than the person has been told of or can see out of the window.
public struct AlertPlan: Sendable, Hashable {
    /// The one switch for an open legal question: may an alert appear after its forecast has expired?
    /// Clause 1.6 of the WeatherKit terms allows storing weather only for a short time.
    public static let mayOutliveForecast = false

    private static let lead: TimeInterval = LocalHours.length
    /// A spell whose start moves by up to this much is still the same one and stays silent.
    private static let slack: TimeInterval = 2 * LocalHours.length
    /// How long a warning is remembered once it is gone, in case it comes back.
    private static let warningMemory: TimeInterval = 24 * LocalHours.length

    /// To hand to the system. One with the `id` of a waiting notification replaces it.
    public private(set) var schedule: [AlertNotice] = []
    /// Worth announcing, but the forecast expires first. Not scheduled; the next forecast may bring them back.
    public private(set) var withheld: [AlertNotice] = []
    /// Waiting notifications to take back.
    public private(set) var withdraw: [String] = []
    /// Spells that are over. What was shown about them can go too. Never one that is scheduled.
    public private(set) var finished: [String] = []
    /// To be saved once the system has taken the notifications, and handed in next time.
    public private(set) var record: AlertRecord

    private let spot: AlertRecord.Spot
    private let now: Date
    private let manner: String
    private let mayOutliveForecast: Bool

    /// - Parameters:
    ///   - place: the one place that alerts are for. Notifications waiting for another are taken back.
    ///   - manner: how notifications look and sound now. What waits in another manner is handed over again.
    public init(
        forecast: Forecast, place: Place.ID, now: Date, record: AlertRecord, manner: String = "",
        mayOutliveForecast: Bool = AlertPlan.mayOutliveForecast
    ) {
        self.record = record
        self.now = now
        self.manner = manner
        self.mayOutliveForecast = mayOutliveForecast
        spot = AlertRecord.Spot(place: place, coordinate: forecast.place)
        self.record.settle(at: now)
        for index in self.record.entries.indices where !self.record.entries[index].spot.isSame(as: spot) {
            takeBack(index)
        }
        finish { [spot] in !$0.spot.isSame(as: spot) }

        if !isOutdated(forecast) {
            self.record.latest = .init(spot: spot, fetchedAt: forecast.fetchedAt)
            // Without unexpired hours nothing is known, which is no reason to take anything back.
            if let hours = forecast.hours, !hours.isExpired(at: now) {
                update(with: WeatherAlert.allSpells(in: hours.value, now: now), expires: hours.expires) {
                    $0 != .warning
                }
            }
            if let report = forecast.warnings, !report.isExpired(at: now), report.value.coverage == .available {
                update(with: WeatherAlert.warnings(in: report.value, now: now), expires: report.expires) {
                    $0 == .warning
                }
            }
        }
        self.record.removeUnknown()
    }

    /// Another window may still hold a forecast from before the one that the record comes from.
    private func isOutdated(_ forecast: Forecast) -> Bool {
        guard let latest = record.latest, latest.spot.isSame(as: spot) else { return false }
        // A time still to come is from before the clock was set back.
        return forecast.fetchedAt < latest.fetchedAt && latest.fetchedAt <= now
    }

    private mutating func update(
        with alerts: [WeatherAlert], expires: Date, isConcerned: (WeatherAlert.Family) -> Bool
    ) {
        let spot = spot
        func concerned(_ entry: AlertRecord.Entry) -> Bool {
            entry.spot.isSame(as: spot) && isConcerned(entry.family)
        }
        var open = Set(record.entries.indices.filter { concerned(record.entries[$0]) })
        // The closest pairs first, so that of two spells the one that was announced finds itself.
        let pairs = alerts.indices.flatMap { alert in open.sorted().map { (alert: alert, entry: $0) } }
            .filter { isSame(alerts[$0.alert], record.entries[$0.entry]) }
            .sorted { distance(alerts[$0.alert], $0.entry) < distance(alerts[$1.alert], $1.entry) }
        var entries: [Int: Int] = [:]
        for pair in pairs where entries[pair.alert] == nil && open.contains(pair.entry) {
            entries[pair.alert] = pair.entry
            open.remove(pair.entry)
        }
        // The forecast no longer has these.
        for index in open {
            takeBack(index)
            record.entries[index].isListed = false
            record.entries[index].cover = nil
        }
        for (index, alert) in alerts.enumerated() where entries[index] == nil && !isOver(alert) {
            entries[index] = record.entries.count
            record.entries.append(AlertRecord.Entry(
                id: newID(for: alert), spot: spot, family: alert.family, warning: alert.warning?.key,
                link: alert.link, start: alert.start, until: alert.lastKnown,
                told: announcedAsWorse(alert, among: open)))
        }
        // Rain last, because it asks what is known of its thunderstorm.
        for index in alerts.indices.filter({ alerts[$0].family != .falling })
            + alerts.indices.filter({ alerts[$0].family == .falling }) {
            guard let entry = entries[index] else { continue }
            let cover = alerts.indices.first { alerts[$0].covers(alerts[index]) && entries[$0] != nil }
            tell(alerts[index], index: entry, cover: cover.flatMap { entries[$0] }, expires: expires)
        }
        // Only now, so that a spell that goes on longer than was thought is not taken for a new one.
        finish(concerned)
    }

    /// Decides whether a spell is to be announced, now or later.
    private mutating func tell(_ alert: WeatherAlert, index: Int, cover: Int?, expires: Date) {
        record.entries[index].isListed = true
        record.entries[index].link = alert.link
        record.entries[index].start = alert.start
        record.entries[index].until = alert.family == .warning
            ? now.addingTimeInterval(Self.warningMemory) : alert.lastKnown
        record.entries[index].cover = cover.map { record.entries[$0].id }

        let isNew = record.entries[index].told == nil && alert.levelSoFar == 0
        let coverLevel = cover.flatMap { record.entries[$0].told } ?? 0
        let known = max(record.entries[index].told ?? 0, alert.levelSoFar, coverLevel)
        if known > 0 { record.entries[index].told = known }
        guard cover == nil, !isOver(alert), alert.level > known else { return takeBack(index) }

        let news = isNew || alert.family == .warning ? alert : alert.fromItsWorst
        let fireAt = max(now, news.start.addingTimeInterval(-Self.lead))
        let notice = AlertNotice(
            id: record.entries[index].id, alert: news, fireAt: fireAt, outlivesForecast: fireAt >= expires)
        guard mayOutliveForecast || !notice.outlivesForecast else {
            withheld.append(notice)
            return takeBack(index)
        }
        let pending = AlertRecord.Pending(notice: notice, manner: manner)
        guard pending != record.entries[index].pending else { return }
        record.entries[index].pending = pending
        schedule.append(notice)
    }

    private mutating func takeBack(_ index: Int) {
        guard record.entries[index].pending != nil else { return }
        withdraw.append(record.entries[index].id)
        record.entries[index].pending = nil
    }

    private mutating func finish(_ isConcerned: (AlertRecord.Entry) -> Bool) {
        let over = record.entries.indices.filter {
            isConcerned(record.entries[$0]) && record.entries[$0].pending == nil && record.entries[$0].until <= now
        }
        finished += over.map { record.entries[$0].id }
        for index in over.reversed() { record.entries.remove(at: index) }
    }

    // MARK: Which spell is which

    private func isOver(_ alert: WeatherAlert) -> Bool { alert.family != .warning && alert.lastKnown <= now }

    private func isSame(_ alert: WeatherAlert, _ entry: AlertRecord.Entry) -> Bool {
        guard alert.family == entry.family else { return false }
        guard alert.family == .warning else { return isNear(alert, entry) }
        guard alert.warning?.key == entry.warning else { return false }
        // Agencies use the same titles again and again. A renewed warning may get a new link too,
        // but then the old one was there until just now.
        return alert.link == entry.link || entry.isListed && now <= entry.start.addingTimeInterval(Self.slack)
    }

    private func isNear(_ alert: WeatherAlert, _ entry: AlertRecord.Entry) -> Bool {
        if abs(alert.start.timeIntervalSince(entry.start)) <= Self.slack { return true }
        // One dry hour does not end a spell, two do. What begins after two dry hours is not the spell
        // that has already begun, whatever end that one was thought to have.
        let gap = LocalHours.length
        if entry.start <= now, alert.start > now.addingTimeInterval(gap) { return false }
        return alert.start <= entry.until.addingTimeInterval(gap)
            && entry.start <= alert.lastKnown.addingTimeInterval(gap)
    }

    private func distance(_ alert: WeatherAlert, _ entry: Int) -> TimeInterval {
        abs(alert.start.timeIntervalSince(record.entries[entry].start))
    }

    /// A thunderstorm or ice was announced and turned into mere rain. That is no news.
    private func announcedAsWorse(_ alert: WeatherAlert, among gone: Set<Int>) -> Int? {
        guard alert.family == .falling else { return nil }
        return gone.map { record.entries[$0] }
            .filter { [.storm, .ice].contains($0.family) && $0.until > now && isNear(alert, $0) }
            .compactMap(\.told).max()
    }

    private func newID(for alert: WeatherAlert) -> String {
        let name = alert.warning?.key ?? String(Int(alert.start.timeIntervalSince1970))
        var id = "\(spot.place).\(alert.family.rawValue).\(name)"
        while record.entries.contains(where: { $0.id == id }) { id += "+" }
        return id
    }
}

extension OfficialWarning {
    /// Without the link, which may change when the agency renews a warning, and without the severity,
    /// so that a warning that got worse is still the same one.
    var key: String { [agency, region ?? "", summary].joined(separator: "|") }
}
