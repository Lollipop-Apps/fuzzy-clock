import XCTest

@testable import FuzzyClock

/// Tests load the REAL shipped resource files from Sources/FuzzyClock/Resources
/// so the Ost/West tables in fuzzy.de.json are what actually gets verified.
final class FuzzyEngineTests: XCTestCase {
  private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
  }()

  private func date(_ h: Int, _ m: Int, _ s: Int = 0) -> Date {
    DateComponents(
      calendar: cal, year: 2026, month: 11, day: 27,
      hour: h, minute: m, second: s
    ).date!
  }

  private func load(_ lang: String) throws -> LanguageConfig {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .appendingPathComponent("../../Sources/FuzzyClock/Resources/fuzzy.\(lang).json")
      .standardizedFileURL
    return try JSONDecoder().decode(LanguageConfig.self, from: Data(contentsOf: url))
  }

  /// Auslieferungszustand ist die Ost-Variante (Thomas, 06.12.).
  private var deDefault: LanguageConfig { try! load("de") }
  private var deOst: LanguageConfig {
    var c = try! load("de")
    c.slots = c.presets?["Ost"] ?? c.slots
    return c
  }
  private var deWest: LanguageConfig {
    var c = try! load("de")
    c.slots = c.presets?["West"] ?? c.slots
    return c
  }
  private var en: LanguageConfig { try! load("en") }

  // MARK: Slot rounding (±2.5 min)

  func testSlotRounding() {
    XCTAssertEqual(FuzzyEngine.slot(for: date(8, 2, 20), calendar: cal).minute, 0)
    XCTAssertEqual(FuzzyEngine.slot(for: date(8, 2, 40), calendar: cal).minute, 5)
    XCTAssertEqual(FuzzyEngine.slot(for: date(8, 3, 0), calendar: cal).minute, 5)
    XCTAssertEqual(FuzzyEngine.slot(for: date(8, 7, 29), calendar: cal).minute, 5)
    XCTAssertEqual(FuzzyEngine.slot(for: date(8, 7, 31), calendar: cal).minute, 10)
  }

  func testSlotHourWrap() {
    XCTAssertEqual(FuzzyEngine.slot(for: date(23, 58), calendar: cal).hour24, 0)
    XCTAssertEqual(FuzzyEngine.slot(for: date(11, 58), calendar: cal).hour24, 12)
    XCTAssertEqual(FuzzyEngine.slot(for: date(0, 2), calendar: cal).hour24, 0)
  }

  func testHour12() {
    XCTAssertEqual(FuzzyEngine.hour12(from24: 0), 12)
    XCTAssertEqual(FuzzyEngine.hour12(from24: 12), 12)
    XCTAssertEqual(FuzzyEngine.hour12(from24: 13), 1)
    XCTAssertEqual(FuzzyEngine.hour12(from24: 20), 8)
  }

  func testProgress() {
    XCTAssertEqual(FuzzyEngine.progress(for: date(8, 2, 30), calendar: cal), 0, accuracy: 0.001)
    XCTAssertEqual(FuzzyEngine.progress(for: date(8, 5), calendar: cal), 0.5, accuracy: 0.001)
    XCTAssertEqual(FuzzyEngine.progress(for: date(8, 7, 0), calendar: cal), 0.9, accuracy: 0.001)
  }

  // MARK: Text rendering — the IDEA.md table

  func testWestTexts() {
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 0), config: deWest, calendar: cal), "Acht Uhr")
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 5), config: deWest, calendar: cal), "5 nach Acht")
    // IDEA.md West-Spalte: "Kurz nach Acht" gehoert in den Westen, und zwar auf :10.
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 10), config: deWest, calendar: cal), "Kurz nach Acht")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 15), config: deWest, calendar: cal), "Viertel nach Acht")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 20), config: deWest, calendar: cal), "10 vor halb Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 25), config: deWest, calendar: cal), "Kurz vor halb Neun")
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 30), config: deWest, calendar: cal), "Halb Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 35), config: deWest, calendar: cal), "Kurz nach halb Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 40), config: deWest, calendar: cal), "10 nach halb Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 45), config: deWest, calendar: cal), "Viertel vor Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 50), config: deWest, calendar: cal), "10 vor Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 55), config: deWest, calendar: cal), "Kurz vor Neun")
    XCTAssertEqual(FuzzyEngine.text(for: date(21, 0), config: deWest, calendar: cal), "Neun Uhr")
  }

  func testOstTexts() {
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 5), config: deOst, calendar: cal), "Kurz nach Acht")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 15), config: deOst, calendar: cal), "Viertel Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 45), config: deOst, calendar: cal), "Dreiviertel Neun")
    // Identical to West outside the 05/15/45 trio:
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 30), config: deOst, calendar: cal), "Halb Neun")
  }

  /// Entschieden am 06.12.2026 (Thomas): Ost ist der Auslieferungszustand,
  /// West nur noch Preset. Default-Slots MUESSEN dem Ost-Preset entsprechen.
  func testOstIsShippedDefault() {
    let c = deDefault
    XCTAssertEqual(c.slots, c.presets?["Ost"])
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 5), config: c, calendar: cal), "Kurz nach Acht")
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 15), config: c, calendar: cal), "Viertel Neun")
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 45), config: c, calendar: cal), "Dreiviertel Neun")
  }

  func testMidnightReadsTwelve() {
    XCTAssertEqual(FuzzyEngine.text(for: date(0, 1), config: deWest, calendar: cal), "Zwölf Uhr")
    XCTAssertEqual(FuzzyEngine.text(for: date(23, 58), config: deWest, calendar: cal), "Zwölf Uhr")
  }

  func testEnglish() {
    XCTAssertEqual(
      FuzzyEngine.text(for: date(14, 45), config: en, calendar: cal), "quarter to three")
    XCTAssertEqual(FuzzyEngine.text(for: date(14, 30), config: en, calendar: cal), "half past two")
  }

  func testUserEditedHourWord() {
    var c = deWest
    c.hourWords[7] = "Uhrzeit"
    XCTAssertEqual(
      FuzzyEngine.text(for: date(20, 15), config: c, calendar: cal), "Viertel nach Uhrzeit")
  }

  func testUserEditedSlotTemplate() {
    var c = deWest
    if let i = c.slots.firstIndex(where: { $0.minutes == 15 }) {
      c.slots[i].template = "viertel %s"
      c.slots[i].hourRef = .next  // user flips the radio
    }
    XCTAssertEqual(FuzzyEngine.text(for: date(20, 15), config: c, calendar: cal), "viertel Neun")
  }

  // MARK: - Farbverlauf (Issue #1)

  private let cRed = UserConfig.HexColor(red: 1, green: 0, blue: 0)
  private let cGrey = UserConfig.HexColor(red: 0.5, green: 0.5, blue: 0.5)
  private let cBlue = UserConfig.HexColor(red: 0, green: 0, blue: 1)

  func testBlendStops() {
    func blend(_ p: Double) -> UserConfig.HexColor {
      FuzzyEngine.blend(start: cRed, system: cGrey, end: cBlue, at: p)
    }
    // Ränder und Mitte (±0 = Systemfarbe)
    XCTAssertEqual(blend(0).red, 1, accuracy: 1e-9)
    XCTAssertEqual(blend(0.5).red, 0.5, accuracy: 1e-9)
    XCTAssertEqual(blend(0.5).green, 0.5, accuracy: 1e-9)
    XCTAssertEqual(blend(1).blue, 1, accuracy: 1e-9)
    // Linksmitte: exakte Mischung rot→grau, Blau noch nicht im Spiel
    XCTAssertEqual(blend(0.25).red, 0.75, accuracy: 1e-9)
    XCTAssertEqual(blend(0.25).green, 0.25, accuracy: 1e-9)
    XCTAssertEqual(blend(0.25).blue, 0.25, accuracy: 1e-9)
    // Rechtsmitte: Mischung grau→blau
    XCTAssertEqual(blend(0.75).red, 0.25, accuracy: 1e-9)
    XCTAssertEqual(blend(0.75).blue, 0.75, accuracy: 1e-9)
  }

  func testBlendClampsOutOfRange() {
    XCTAssertEqual(FuzzyEngine.blend(start: cRed, system: cGrey, end: cBlue, at: -1), cRed)
    XCTAssertEqual(FuzzyEngine.blend(start: cRed, system: cGrey, end: cBlue, at: 2), cBlue)
  }

  // MARK: - Pille-Kontrast (Issue #9 adaptiv, 11.12.)

  private let cWhite = UserConfig.HexColor(red: 1, green: 1, blue: 1)
  private let cBlack = UserConfig.HexColor(red: 0, green: 0, blue: 0)
  /// Pastellrosa wie im Screenshot vom 11.12. (#F7D9EA) — der Realfall.
  private let cPastel = UserConfig.HexColor(red: 0.969, green: 0.851, blue: 0.918)

  func testRelativeLuminance() {
    XCTAssertEqual(FuzzyEngine.relativeLuminance(cWhite), 1, accuracy: 1e-9)
    XCTAssertEqual(FuzzyEngine.relativeLuminance(cBlack), 0, accuracy: 1e-9)
    // Nur Rot trägt bei: Koeffizient 0.2126.
    XCTAssertEqual(FuzzyEngine.relativeLuminance(cRed), 0.2126, accuracy: 1e-9)
  }

  func testPillAlphaScalesWithTextBrightness() {
    XCTAssertEqual(FuzzyEngine.pillAlpha(for: cBlack), 0.12, accuracy: 1e-9)  // nur Schleier
    XCTAssertEqual(FuzzyEngine.pillAlpha(for: cWhite), 0.8, accuracy: 1e-9)  // Obergrenze
    // Monoton: je heller der Text, desto dunkler die Pille.
    XCTAssertLessThan(FuzzyEngine.pillAlpha(for: cPastel), FuzzyEngine.pillAlpha(for: cWhite))
    XCTAssertGreaterThan(FuzzyEngine.pillAlpha(for: cPastel), FuzzyEngine.pillAlpha(for: cBlack))
  }

  /// Kontrast-Nachweis auf dem worst case: weißer Desktop. Pille (schwarz,
  /// alpha) über weißem Grund kompositieren, dann WCAG-Kontrast zum Text.
  private func contrastOnWhite(_ text: UserConfig.HexColor) -> Double {
    let bg = 1 - FuzzyEngine.pillAlpha(for: text)  // sRGB-Grau nach Komposition
    let bgLum = FuzzyEngine.relativeLuminance(
      UserConfig.HexColor(red: bg, green: bg, blue: bg))
    let textLum = FuzzyEngine.relativeLuminance(text)
    let (hi, lo) = textLum >= bgLum ? (textLum, bgLum) : (bgLum, textLum)
    return (hi + 0.05) / (lo + 0.05)
  }

  func testPillGivesWhiteTextAaContrastOnWhiteDesktop() {
    // Alte flache 0.2-Pille: nur ~2:1. Neu: WCAG AA für Fließtext.
    XCTAssertGreaterThanOrEqual(contrastOnWhite(cWhite), 4.5)
    XCTAssertGreaterThanOrEqual(contrastOnWhite(cPastel), 4.5)
  }

  func testPillDoesNotEatDarkTextContrast() {
    // Dunkler Text: Pille muss schwächer sein als die alte 0.2-Regel.
    let defaultStart = UserConfig.HexColor(red: 0.45, green: 0.45, blue: 0.50)
    XCTAssertLessThan(FuzzyEngine.pillAlpha(for: defaultStart), 0.2)
    XCTAssertGreaterThan(contrastOnWhite(defaultStart), 3.0)
  }

  // MARK: - Wallpaper-aware Pille (11.12.)

  /// Gegenprobe wie im Engine-Code: Wallpaper als neutrales Grau seiner
  /// Luminanz, Pille in sRGB-Raum darüber kompositiert, WCAG-Kontrast zum Text.
  private func srgbFromLum(_ l: Double) -> Double {
    l <= 0.0031308 ? l * 12.92 : 1.055 * pow(l, 1 / 2.4) - 0.055
  }

  private func contrast(
    _ text: UserConfig.HexColor, _ fill: (light: Bool, alpha: Double), overWlum w: Double
  ) -> Double {
    let g = srgbFromLum(w)
    let bg = g * (1 - fill.alpha) + (fill.light ? 1 : 0) * fill.alpha
    let bgLum = FuzzyEngine.relativeLuminance(UserConfig.HexColor(red: bg, green: bg, blue: bg))
    let t = FuzzyEngine.relativeLuminance(text)
    return (max(t, bgLum) + 0.05) / (min(t, bgLum) + 0.05)
  }

  func testPillFillFallsBackWithoutWallpaper() {
    let f = FuzzyEngine.pillFill(text: cWhite, wallpaperLum: nil)
    XCTAssertFalse(f.light)
    XCTAssertEqual(f.alpha, FuzzyEngine.pillAlpha(for: cWhite), accuracy: 1e-9)
  }

  func testPillFillLightTextOnLightWallpaperGoesDark() {
    let f = FuzzyEngine.pillFill(text: cWhite, wallpaperLum: 1.0)
    XCTAssertFalse(f.light)
    XCTAssertGreaterThanOrEqual(contrast(cWhite, f, overWlum: 1.0), 4.5)
    let p = FuzzyEngine.pillFill(text: cPastel, wallpaperLum: 0.85)
    XCTAssertFalse(p.light)
    XCTAssertGreaterThanOrEqual(contrast(cPastel, p, overWlum: 0.85), 4.5)
  }

  func testPillFillDarkTextOnDarkWallpaperGoesLight() {
    // Der Fall, den die rein textbasierte Regel nicht konnte: dunkle
    // Nutzerfarbe auf dunklem Wallpaper (dunkles Slideshow-Bild).
    let f = FuzzyEngine.pillFill(text: cBlack, wallpaperLum: 0.02)
    XCTAssertTrue(f.light)
    XCTAssertGreaterThanOrEqual(contrast(cBlack, f, overWlum: 0.02), 4.5)
  }

  func testPillFillStaysInvisibleWhenContrastAlreadySufficient() {
    // Heller Text auf dunklem Grund: braucht fast keine Pille.
    XCTAssertEqual(
      FuzzyEngine.pillFill(text: cWhite, wallpaperLum: 0.02).alpha, 0.12,
      accuracy: 1e-9)
    // Dunkler Text auf hellem Grund: ebenso.
    XCTAssertEqual(
      FuzzyEngine.pillFill(text: cBlack, wallpaperLum: 1.0).alpha, 0.12,
      accuracy: 1e-9)
  }

  func testPillFillPrefersSideForHysteresis() {
    // Beide Seiten bestehen hier ab 0.12: ohne Präferenz gewinnt dunkel,
    // mit dunkler Präferenz bleibt dunkel, mit heller wechselt es.
    XCTAssertEqual(FuzzyEngine.pillFill(text: cWhite, wallpaperLum: 0.02).light, false)
    XCTAssertEqual(
      FuzzyEngine.pillFill(text: cWhite, wallpaperLum: 0.02, preferred: false).light,
      false)
    XCTAssertEqual(
      FuzzyEngine.pillFill(text: cWhite, wallpaperLum: 0.02, preferred: true).light,
      true)
  }

  func testPillFillBestEffortOnImpossibleCombinations() {
    // Mittegrau auf mittel-hellem Grund: kein Weg zu AA -> volle Pulle,
    // Seite mit dem besseren Kontrast.
    let mid = UserConfig.HexColor(red: 0.5, green: 0.5, blue: 0.5)
    let f = FuzzyEngine.pillFill(text: mid, wallpaperLum: 0.18)
    XCTAssertEqual(f.alpha, 0.8, accuracy: 1e-9)
  }
}
