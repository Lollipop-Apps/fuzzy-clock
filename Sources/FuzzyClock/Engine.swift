import Foundation

/// Pure fuzzy-time logic. No AppKit, no state — everything is testable here.
enum FuzzyEngine {
    /// The displayed 5-minute slot (±2.5 min around it), with hour wrap.
    static func slot(for date: Date, calendar: Calendar = .current) -> (hour24: Int, minute: Int) {
        let c = calendar.dateComponents([.hour, .minute, .second], from: date)
        let total = Double((c.hour ?? 0) * 60 + (c.minute ?? 0)) + Double(c.second ?? 0) / 60.0
        var rounded = Int((total + 2.5) / 5.0) * 5   // round to nearest 5, half up
        rounded %= 24 * 60                            // 23:58 -> 00:00
        return (rounded / 60, rounded % 60)
    }

    /// 24h -> 12h (0 and 12 both become 12).
    static func hour12(from24 h: Int) -> Int {
        let r = h % 12
        return r == 0 ? 12 : r
    }

    /// Position inside the current 5-minute window: 0 at -2.5 min, 1 at +2.5 min.
    static func progress(for date: Date, calendar: Calendar = .current) -> Double {
        let c = calendar.dateComponents([.minute, .second], from: date)
        let m = Double(c.minute ?? 0) + Double(c.second ?? 0) / 60.0
        let t = (m + 2.5).truncatingRemainder(dividingBy: 5.0) / 5.0
        return min(max(t, 0), 1)
    }

    /// 3-stop blend over TIME within the 5-minute window: `start` at -2.5 min
    /// (p = 0), the system color at the ±0 point (p = 0.5), `end` at +2.5 min
    /// (p = 1). The text itself always carries one uniform colour. Pure so it
    /// can be unit-tested without AppKit.
    static func blend(start: UserConfig.HexColor,
                      system: UserConfig.HexColor,
                      end: UserConfig.HexColor,
                      at p: Double) -> UserConfig.HexColor {
        let p = min(max(p, 0), 1)
        let (a, b, f) = p <= 0.5
            ? (start, system, p / 0.5)
            : (system, end, (p - 0.5) / 0.5)
        return UserConfig.HexColor(
            red:   a.red   + (b.red   - a.red)   * f,
            green: a.green + (b.green - a.green) * f,
            blue:  a.blue  + (b.blue  - a.blue)  * f)
    }

    /// ISO-8601 week number (1...53) of the given date.
    static func isoWeek(for date: Date) -> Int {
        Calendar(identifier: .iso8601).component(.weekOfYear, from: date)
    }

    /// Month calendar as Monday-first week rows with their ISO week numbers.
    struct MonthGrid: Equatable {
        var year: Int
        var month: Int
        var rows: [[Int?]]   // day of month, nil = padding outside the month
        var weeks: [Int]     // ISO week number per row (from the row's Thursday)
    }

    /// Calendar grid for the month containing `date`. Rows always have 7 cells.
    static func monthGrid(for date: Date, calendar: Calendar = .current) -> MonthGrid {
        let monthStart = calendar.dateInterval(of: .month, for: date)!.start
        let days = calendar.range(of: .day, in: .month, for: monthStart)!.count
        let c = calendar.dateComponents([.year, .month], from: monthStart)
        // Offset of the 1st within a Monday-first week (Mo=0 ... So=6).
        let weekday = calendar.component(.weekday, from: monthStart) // 1 = Sunday
        let offset = (weekday + 5) % 7

        var cells: [Int?] = Array(repeating: nil, count: offset)
        cells.append(contentsOf: (1...days).map { Optional($0) })
        while cells.count % 7 != 0 { cells.append(nil) }
        let rows = stride(from: 0, to: cells.count, by: 7).map {
            Array(cells[$0..<$0 + 7])
        }

        // ISO rule: the week number is defined by the week's Thursday.
        let weeks = rows.indices.map { row in
            let rowStart = calendar.date(byAdding: .day, value: row * 7 - offset,
                                         to: monthStart)!
            let thursday = calendar.date(byAdding: .day, value: 3, to: rowStart)!
            return isoWeek(for: thursday)
        }
        return MonthGrid(year: c.year!, month: c.month!, rows: rows, weeks: weeks)
    }

    /// The fuzzy text for a given instant and language config.
    static func text(for date: Date, config: LanguageConfig, calendar: Calendar = .current) -> String {
        let (hour24, minute) = slot(for: date, calendar: calendar)
        let current = hour12(from24: hour24)
        let next = current == 12 ? 1 : current + 1

        let slotDef = config.slots.first { $0.minutes == minute }
            ?? config.slots.first { $0.minutes == 0 }
        guard let slotDef else { return "\(current) Uhr" }

        let ref = slotDef.hourRef == .current ? current : next
        let wordIndex = min(max(ref - 1, 0), config.hourWords.count - 1)
        let word = config.hourWords[wordIndex]
        return slotDef.template.replacingOccurrences(of: "%s", with: word)
    }
}
