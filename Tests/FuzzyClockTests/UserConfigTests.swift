import XCTest

@testable import FuzzyClock

/// The background-adaptation switch („Automatische Anpassung an
/// Hintergrundfarbe") lives in UserConfig. The critical contract for
/// existing installs: JSON persisted by 0.4.2 has NO key for the new field —
/// decoding must succeed and land on the ON default, never on OFF.
final class UserConfigTests: XCTestCase {
  func testDefaultIsOn() {
    XCTAssertTrue(UserConfig().autoAdaptBackground)
  }

  /// Blob as 0.4.2 wrote it (no `autoAdaptBackground` key, plus the legacy
  /// `overrides` key the decoder must keep ignoring): decodes cleanly and
  /// the switch lands on ON — fresh/updated installs behave exactly as before.
  func testLegacyJSONWithoutKeyDecodesAsOn() throws {
    let legacy = """
      {
        "colorStart": {"red": 0.45, "green": 0.45, "blue": 0.50},
        "colorEnd": {"red": 0.10, "green": 0.10, "blue": 0.12},
        "overrides": {"de": {"language": "de", "hourWords": [], "slots": []}}
      }
      """
    let cfg = try JSONDecoder().decode(UserConfig.self, from: Data(legacy.utf8))
    XCTAssertTrue(cfg.autoAdaptBackground)
    XCTAssertEqual(cfg.colorStart.red, 0.45, accuracy: 1e-9)
  }

  /// Ein Blob, wie persist() ihn schreibt, mit explizitem AUS.
  func testExplicitFalseInJSONDecodesAsOff() throws {
    let json = """
      {
        "languageOverride": null,
        "colorStart": {"red": 0.45, "green": 0.45, "blue": 0.50},
        "colorEnd": {"red": 0.10, "green": 0.10, "blue": 0.12},
        "autoAdaptBackground": false
      }
      """
    let cfg = try JSONDecoder().decode(UserConfig.self, from: Data(json.utf8))
    XCTAssertFalse(cfg.autoAdaptBackground)
  }

  /// OFF must survive encode → decode — that is exactly what ConfigStore's
  /// persist() does on every toggle, and what makes the state outlive a restart.
  func testOffRoundTrips() throws {
    var cfg = UserConfig()
    cfg.autoAdaptBackground = false
    let decoded = try JSONDecoder().decode(UserConfig.self, from: try JSONEncoder().encode(cfg))
    XCTAssertFalse(decoded.autoAdaptBackground)
    XCTAssertEqual(decoded, cfg)
  }

  /// The DE label is contractual (task t_c0a98af1); the EN one must not
  /// degrade into the key-fallback.
  func testAutoAdaptLabels() {
    XCTAssertEqual(L10n.t("auto_adapt", "de"), "Automatische Anpassung an Hintergrundfarbe")
    XCTAssertEqual(L10n.t("auto_adapt", "en"), "Automatically adapt to background colour")
  }

  // MARK: ConfigStore.decodeUserConfig — Härtung (t_e5dcbf1e)

  /// First launch (no blob at all): shipped defaults, no error path taken.
  func testMissingBlobYieldsDefaults() {
    XCTAssertEqual(ConfigStore.decodeUserConfig(nil), UserConfig())
  }

  /// An EXISTING but corrupt blob must fall back to defaults instead of
  /// crashing. The fallback additionally logs one NSLog (value asserted here;
  /// the log line itself is codelesart — NSLog is not capturable in-process).
  func testCorruptBlobFallsBackToDefaults() {
    let cfg = ConfigStore.decodeUserConfig(Data("{ not json".utf8))
    XCTAssertEqual(cfg, UserConfig())
  }

  /// A valid blob decodes exactly like the old inline path did — the
  /// hardening must not change behavior on the happy path.
  func testValidBlobDecodesThroughHardenedPath() throws {
    var cfg = UserConfig()
    cfg.autoAdaptBackground = false
    cfg.languageOverride = "en"
    let decoded = ConfigStore.decodeUserConfig(try JSONEncoder().encode(cfg))
    XCTAssertEqual(decoded, cfg)
  }
}
