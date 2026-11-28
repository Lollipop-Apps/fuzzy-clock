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

    /// 3-stop blend across the text width: `start` at the left edge (0.0),
    /// the system color at the centre (0.5, the ±0 point), `end` at the right
    /// edge (1.0). Pure so it can be unit-tested without AppKit.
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
