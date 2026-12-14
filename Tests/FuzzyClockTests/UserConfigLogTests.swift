import Foundation
import XCTest

@testable import FuzzyClock

/// Pinned log behavior of `ConfigStore.decodeUserConfig` (ANMERKUNG 1 from
/// giovanni's review of PR #34, task t_3f4c4ed3): mutation tests showed the
/// value-only tests pass even when the NSLog is removed or moved into the
/// nil-path. NSLog DOES reach stderr in-process (giovanni disproved the old
/// "not capturable" comment with this dup2 capture) — so the log line itself
/// is now under test, not just codelesart.
final class UserConfigLogTests: XCTestCase {

  /// Redirects fd 2 into a temp file around `body()` and returns what was
  /// written. dup/dup2 on STDERR_FILENO is the documented capture path.
  private func captureStderr(_ body: () -> Void) -> String {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(
      "stderr-capture-\(UUID().uuidString).txt")
    FileManager.default.createFile(atPath: tmp.path, contents: nil)
    // Sicher: die Datei wurde gerade mit createFile angelegt, der Handle
    // darf hier nicht nil sein (gleiche Invariante wie in giovannis Probe).
    let fh = FileHandle(forWritingAtPath: tmp.path)!
    fflush(stderr)
    let saved = dup(STDERR_FILENO)
    dup2(fh.fileDescriptor, STDERR_FILENO)
    body()
    fflush(stderr)
    dup2(saved, STDERR_FILENO)
    close(saved)
    fh.closeFile()
    let out = (try? Data(contentsOf: tmp)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    try? FileManager.default.removeItem(at: tmp)
    return out
  }

  private func countOccurrences(_ haystack: String, _ needle: String) -> Int {
    haystack.components(separatedBy: needle).count - 1
  }

  /// Corrupt blob: EXACTLY one NSLog containing the UserDefaults key and the
  /// decoding error — the hardening's whole point.
  func testCorruptBlobLogsExactlyOnceWithKeyAndError() {
    let out = captureStderr { _ = ConfigStore.decodeUserConfig(Data("{ not json".utf8)) }
    XCTAssertEqual(countOccurrences(out, "FuzzyClock: user config"), 1, "stderr: \(out)")
    XCTAssertTrue(out.contains("fuzzyclock.userconfig.v1"), "Key fehlt: \(out)")
    XCTAssertTrue(out.contains("DecodingError"), "Fehler fehlt: \(out)")
  }

  /// First launch (raw == nil): not an error — zero log output, period.
  func testFirstLaunchDoesNotLog() {
    let out = captureStderr { _ = ConfigStore.decodeUserConfig(nil) }
    XCTAssertEqual(countOccurrences(out, "FuzzyClock: user config"), 0, "stderr: \(out)")
    XCTAssertEqual(out, "", "jede stderr-Ausgabe ist hier ein Fehler: \(out)")
  }

  /// Valid blob: happy path stays silent.
  func testValidBlobDoesNotLog() throws {
    var cfg = UserConfig()
    cfg.languageOverride = "de"
    let data = try JSONEncoder().encode(cfg)
    let out = captureStderr { _ = ConfigStore.decodeUserConfig(data) }
    XCTAssertEqual(countOccurrences(out, "FuzzyClock: user config"), 0, "stderr: \(out)")
  }
}
