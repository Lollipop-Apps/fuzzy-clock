import AppKit
import SwiftUI

@main
struct FuzzyClockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: StatusController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--selftest") { Self.selfTest(); exit(0) }
        NSApp.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
        controller = StatusController(store: .shared)
    }

    /// Proves that bundle resources and the engine work in the real runtime.
    /// Prints to stdout and exits; used by CI and by `FuzzyClock --selftest`.
    static func selfTest() {
        let langs = ConfigStore.scanLanguages()
        print("languages: \(langs)")
        print("user dir: \(ConfigStore.userDir.path)")
        guard let de = ConfigStore.loadResource("de") else {
            print("RESOURCE LOAD FAILED: fuzzy.de.json not found in bundle")
            return
        }
        print("hourWords: \(de.hourWords.count), slots: \(de.slots.count), presets: \(de.presets?.keys.sorted() ?? [])")
        let cal = Calendar(identifier: .gregorian)
        let probe = cal.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 20, minute: 15))!
        print("probe 20:15 West: \(FuzzyEngine.text(for: probe, config: de, calendar: cal))")
        var ost = de
        ost.slots = de.presets?["Ost"] ?? de.slots
        print("probe 20:15 Ost:  \(FuzzyEngine.text(for: probe, config: ost, calendar: cal))")
        print("selftest \(de.hourWords.count == 12 && de.slots.count == 12 ? "OK" : "INCOMPLETE")")
    }
}
