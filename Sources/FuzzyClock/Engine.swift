import Foundation

/// Pure fuzzy-time logic. No AppKit, no state — everything is testable here.
enum FuzzyEngine {
  /// The displayed 5-minute slot (±2.5 min around it), with hour wrap.
  static func slot(for date: Date, calendar: Calendar = .current) -> (hour24: Int, minute: Int) {
    let c = calendar.dateComponents([.hour, .minute, .second], from: date)
    let total = Double((c.hour ?? 0) * 60 + (c.minute ?? 0)) + Double(c.second ?? 0) / 60.0
    var rounded = Int((total + 2.5) / 5.0) * 5  // round to nearest 5, half up
    rounded %= 24 * 60  // 23:58 -> 00:00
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
  static func blend(
    start: UserConfig.HexColor,
    system: UserConfig.HexColor,
    end: UserConfig.HexColor,
    at p: Double
  ) -> UserConfig.HexColor {
    let p = min(max(p, 0), 1)
    let (a, b, f) =
      p <= 0.5
      ? (start, system, p / 0.5)
      : (system, end, (p - 0.5) / 0.5)
    return UserConfig.HexColor(
      red: a.red + (b.red - a.red) * f,
      green: a.green + (b.green - a.green) * f,
      blue: a.blue + (b.blue - a.blue) * f)
  }

  /// WCAG relative luminance (0…1) of an sRGB color: channels linearized,
  /// weighted by eye sensitivity. Definition: WCAG 2.x "relative luminance".
  static func relativeLuminance(_ c: UserConfig.HexColor) -> Double {
    0.2126 * linearChannel(c.red) + 0.7152 * linearChannel(c.green)
      + 0.0722 * linearChannel(c.blue)
  }

  /// sRGB gamma → linear channel (WCAG definition).
  private static func linearChannel(_ v: Double) -> Double {
    v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
  }

  /// Inverse of linearChannel: luminance of a neutral gray → its sRGB value.
  private static func srgbFromLuminance(_ l: Double) -> Double {
    l <= 0.0031308 ? l * 12.92 : 1.055 * pow(l, 1 / 2.4) - 0.055
  }

  /// Fill alpha of the dark pill behind the text — adaptive (11.12.): the
  /// brighter the text, the darker the pill. Bright/pastel user colors on a
  /// white desktop reach ≥ 4.5:1 (WCAG AA); the old flat 0.2 pill managed ~2.
  /// Dark text keeps only a faint 0.12 veil — a dark pill UNDER dark text
  /// would eat contrast, so it must not get darker there. Pure so it is
  /// unit-testable (contrast proof lives in FuzzyEngineTests).
  static func pillAlpha(for textColor: UserConfig.HexColor) -> Double {
    min(max(0.82 * relativeLuminance(textColor), 0.12), 0.8)
  }

  /// Full contrast solution for the pill given the desktop's luminance:
  /// picks fill side (dark vs. light) and the SMALLEST alpha that reaches
  /// WCAG AA (4.5:1) between text and the composited pill-over-wallpaper
  /// background. If neither side can reach AA, the side with the better
  /// contrast at alpha 0.8 wins. `preferred` (last used side) gets a 0.06
  /// alpha bonus so the pill does not flip sides on every tick when both
  /// sides are about equal. wallpaperLum nil (wallpaper unknown — e.g.
  /// dynamic .heic) falls back to the classic dark-only rule.
  static func pillFill(
    text: UserConfig.HexColor,
    wallpaperLum: Double?,
    preferred: Bool? = nil
  ) -> (light: Bool, alpha: Double) {
    guard let w = wallpaperLum else { return (false, pillAlpha(for: text)) }
    let t = relativeLuminance(text)
    // Treat the desktop as a neutral gray of that luminance; alpha
    // compositing happens in sRGB space, hence the inverse transform.
    let g = min(max(srgbFromLuminance(w), 0), 1)
    func contrast(light: Bool, alpha: Double) -> Double {
      let bg = linearChannel(g * (1 - alpha) + (light ? 1 : 0) * alpha)
      return (max(t, bg) + 0.05) / (min(t, bg) + 0.05)
    }
    // Smallest AA-passing alpha per side (0.02 steps — invisible, cheap).
    var pass: [Bool: Double] = [:]
    for light in [false, true] {
      var a = 0.12
      while a <= 0.8 + 1e-9 {
        if contrast(light: light, alpha: a) >= 4.5 {
          pass[light] = a
          break
        }
        a += 0.02
      }
    }
    if let dark = pass[false], let lightA = pass[true] {
      // Both sides work: take the gentler, `preferred` as tiebreaker.
      if preferred == true, lightA <= dark + 0.06 { return (true, lightA) }
      if preferred == false, dark <= lightA + 0.06 { return (false, dark) }
      return dark <= lightA ? (false, dark) : (true, lightA)
    }
    if let a = pass[false] { return (false, a) }
    if let a = pass[true] { return (true, a) }
    // Best effort: neither side reaches AA (mid-gray on mid-gray).
    return contrast(light: false, alpha: 0.8) >= contrast(light: true, alpha: 0.8)
      ? (false, 0.8) : (true, 0.8)
  }

  /// ISO-8601 week number (1...53) of the given date.
  static func isoWeek(for date: Date) -> Int {
    Calendar(identifier: .iso8601).component(.weekOfYear, from: date)
  }

  /// Month calendar as Monday-first week rows with their ISO week numbers.
  struct MonthGrid: Equatable {
    var year: Int
    var month: Int
    var rows: [[Int?]]  // day of month, nil = padding outside the month
    var weeks: [Int]  // ISO week number per row (from the row's Thursday)
  }

  /// Calendar grid for the month containing `date`. Rows always have 7 cells.
  static func monthGrid(for date: Date, calendar: Calendar = .current) -> MonthGrid {
    // Die Force-Unwraps in dieser Funktion sind sicher: Monats-Intervall,
    // Tages-Bereich und Datumsarithmetik können für gültige Daten in einem
    // gregorianischen Kalender nicht fehlschlagen.
    let monthStart = calendar.dateInterval(of: .month, for: date)!.start
    let days = calendar.range(of: .day, in: .month, for: monthStart)!.count
    let c = calendar.dateComponents([.year, .month], from: monthStart)
    // Offset of the 1st within a Monday-first week (Mo=0 ... So=6).
    let weekday = calendar.component(.weekday, from: monthStart)  // 1 = Sunday
    let offset = (weekday + 5) % 7

    var cells: [Int?] = Array(repeating: nil, count: offset)
    cells.append(contentsOf: (1...days).map { Optional($0) })
    while cells.count % 7 != 0 { cells.append(nil) }
    let rows = stride(from: 0, to: cells.count, by: 7).map {
      Array(cells[$0..<$0 + 7])
    }

    // ISO rule: the week number is defined by the week's Thursday.
    let weeks = rows.indices.map { row in
      let rowStart = calendar.date(
        byAdding: .day, value: row * 7 - offset,
        to: monthStart)!
      let thursday = calendar.date(byAdding: .day, value: 3, to: rowStart)!
      return isoWeek(for: thursday)
    }
    // Sicher: year/month sind aus monthStart extrahiert und damit immer gesetzt.
    return MonthGrid(year: c.year!, month: c.month!, rows: rows, weeks: weeks)
  }

  /// The fuzzy text for a given instant and language config.
  static func text(for date: Date, config: LanguageConfig, calendar: Calendar = .current) -> String
  {
    let (hour24, minute) = slot(for: date, calendar: calendar)
    let current = hour12(from24: hour24)
    let next = current == 12 ? 1 : current + 1

    let slotDef =
      config.slots.first { $0.minutes == minute }
      ?? config.slots.first { $0.minutes == 0 }
    guard let slotDef else { return "\(current) Uhr" }

    let ref = slotDef.hourRef == .current ? current : next
    let wordIndex = min(max(ref - 1, 0), config.hourWords.count - 1)
    let word = config.hourWords[wordIndex]
    return slotDef.template.replacingOccurrences(of: "%s", with: word)
  }
}
