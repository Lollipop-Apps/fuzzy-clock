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
