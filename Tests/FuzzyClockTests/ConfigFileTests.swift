import XCTest
@testable import FuzzyClock

/// The external user JSON is the value source of truth: naming, round-trip,
/// re-read after edit, and missing-file behaviour (nil → caller falls back to
/// the bundled resource).
final class ConfigFileTests: XCTestCase {
    private func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()

    func testUserFileNamingAndRoundTrip() throws {
        let dir = try tempDir()
        let cfg = LanguageConfig(
            language: "xx",
            hourWords: (1...12).map { "w\($0)" },
            slots: [MinuteSlot(minutes: 0, template: "%s", hourRef: .current)],
            presets: nil)
        let url = ConfigStore.userFileURL("xx", dir: dir)
        XCTAssertEqual(url.lastPathComponent, "fuzzy.xx.json")

        try encoder.encode(cfg).write(to: url)
        var read = try XCTUnwrap(ConfigStore.loadUserFile("xx", dir: dir))
        XCTAssertEqual(read.hourWords.first, "w1")

        // external edit (the no-rebuild workflow) must be visible on next read
        var edited = cfg
        edited.hourWords[0] = "uno"
        try encoder.encode(edited).write(to: url, options: .atomic)
        read = try XCTUnwrap(ConfigStore.loadUserFile("xx", dir: dir))
        XCTAssertEqual(read.hourWords.first, "uno")

        XCTAssertNil(ConfigStore.loadUserFile("zz", dir: dir))
    }
}
