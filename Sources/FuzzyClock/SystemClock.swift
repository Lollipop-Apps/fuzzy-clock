import AppKit

/// Issue #4: replace or hide the system clock? Neither is possible — empirically
/// verified on macOS 27.2 and matching published measurements on 26.x: the real
/// visibility state lives in ControlCenter's protected group container, and
/// legacy plist writes (e.g. "NSStatusItem Visible Clock") are stored but ignored.
///
/// The only Apple-sanctioned knobs live in com.apple.menuextra.clock and apply
/// after a ControlCenter restart:
///   IsAnalog = 1   → dial instead of digits (~44 pt)
///   ShowDate = 0   → drop the date part
/// Together the system clock shrinks to a small, glance-unreadable dial. The
/// original values are backed up once and restored when the mode is turned off.
enum SystemClock {
  private static let backupAnalogKey = "fuzzyclock.systemclock.backup.IsAnalog"
  private static let backupDateKey = "fuzzyclock.systemclock.backup.ShowDate"

  static var isDialMode: Bool {
    let d = clockDefaults()
    return d.bool(forKey: "IsAnalog") && d.integer(forKey: "ShowDate") == 0
  }

  static func setDialMode(_ on: Bool) {
    let d = clockDefaults()
    let std = UserDefaults.standard
    if on {
      if std.object(forKey: backupAnalogKey) == nil {
        std.set(d.object(forKey: "IsAnalog") ?? false, forKey: backupAnalogKey)
        std.set(d.object(forKey: "ShowDate") ?? 2, forKey: backupDateKey)
      }
      d.set(true, forKey: "IsAnalog")
      d.set(0, forKey: "ShowDate")
    } else {
      d.set(std.object(forKey: backupAnalogKey) as? Bool ?? false, forKey: "IsAnalog")
      d.set(std.object(forKey: backupDateKey) as? Int ?? 2, forKey: "ShowDate")
      std.removeObject(forKey: backupAnalogKey)
      std.removeObject(forKey: backupDateKey)
    }
    restartControlCenter()
  }

  static func openClockSettings() {
    if let url = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")
    {
      NSWorkspace.shared.open(url)
    }
  }

  private static func clockDefaults() -> UserDefaults {
    // Sicher: nil nur bei ungültigem Suite-Namen; com.apple.menuextra.clock ist
    // eine gültige Reverse-Domain und existiert als Domäne aller macOS-Versionen.
    UserDefaults(suiteName: "com.apple.menuextra.clock")!
  }

  private static func restartControlCenter() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
    p.arguments = ["ControlCenter"]
    try? p.run()
  }
}
