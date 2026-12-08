import Foundation

/// Shared lookup for files shipped via `.copy("Resources")` (Issue #24).
/// Two layout quirks make a plain `Bundle.module.url(...)` insufficient:
/// the copy nests one level deep (`Resources/Resources/…`), and a packaged
/// .app carries the SwiftPM bundle inside `Contents/Resources` instead of
/// next to the executable. ConfigStore (fuzzy JSON) and Support (QR PNG)
/// both resolve through here — single source of truth for the search order.
enum AppResources {
  /// Bundle candidates: SPM's Bundle.module, the resource bundle next to the
  /// executable (covers the standalone .build/debug copy and ad-hoc runs),
  /// and the one inside a real .app's Contents/Resources (see make-app.sh).
  nonisolated static var searchBundles: [Bundle] {
    var candidates: [URL] = []
    if let exe = Bundle.main.executableURL {
      candidates.append(
        exe.deletingLastPathComponent()
          .appendingPathComponent("FuzzyClock_FuzzyClock.bundle"))
    }
    if let res = Bundle.main.resourceURL {
      candidates.append(
        res
          .appendingPathComponent("FuzzyClock_FuzzyClock.bundle"))
    }
    var bundles: [Bundle] = [.module]
    for candidate in candidates where FileManager.default.fileExists(atPath: candidate.path) {
      if let b = Bundle(url: candidate) {
        bundles.append(b)
      }
    }
    return bundles
  }

  /// `.copy("Resources")` nests one level deep (Contents/Resources/Resources/),
  /// so every lookup checks the bundle root AND the "Resources" subdirectory.
  nonisolated static let subdirectories: [String?] = [nil, "Resources"]

  /// First hit across all bundle candidates and both directory levels.
  nonisolated static func url(resource: String, ext: String) -> URL? {
    for bundle in searchBundles {
      for sub in subdirectories {
        if let url = bundle.url(forResource: resource, withExtension: ext, subdirectory: sub) {
          return url
        }
      }
    }
    return nil
  }
}
