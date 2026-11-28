import XCTest
@testable import FuzzyClock

/// Kalender-Logik für Issue #2 (KW-Berechnung, Monatsraster).
final class CalendarTests: XCTestCase {

    private func utcCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    /// Mittag UTC, damit Tagesgrenzen nie zimperlich sind.
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        utcCalendar().date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testISOWeekAnchors() {
        XCTAssertEqual(FuzzyEngine.isoWeek(for: day(2026, 1, 1)), 1)    // Do → KW 1
        XCTAssertEqual(FuzzyEngine.isoWeek(for: day(2025, 12, 29)), 1)  // Mo → KW 1/2026
        XCTAssertEqual(FuzzyEngine.isoWeek(for: day(2021, 1, 1)), 53)   // Fr → KW 53/2020
        XCTAssertEqual(FuzzyEngine.isoWeek(for: day(2026, 11, 26)), 48) // Do → KW 48
    }

    func testMonthGridNovember2026() {
        // 1. Nov 2026 = Sonntag → Montagstart: 6 Lücken, dann der 1.
        let grid = FuzzyEngine.monthGrid(for: day(2026, 11, 17),
                                         calendar: utcCalendar())
        XCTAssertEqual(grid.year, 2026)
        XCTAssertEqual(grid.month, 11)
        XCTAssertEqual(grid.rows.count, 6)
        XCTAssertTrue(grid.rows.allSatisfy { $0.count == 7 })
        XCTAssertEqual(grid.rows[0], [nil, nil, nil, nil, nil, nil, 1])
        XCTAssertEqual(grid.rows[1], [2, 3, 4, 5, 6, 7, 8])
        XCTAssertEqual(grid.rows[5], [30, nil, nil, nil, nil, nil, nil])
        // KW der Reihen: Do 29.10. = KW 44 … Do 3.12. = KW 49
        XCTAssertEqual(grid.weeks, [44, 45, 46, 47, 48, 49])
    }

    func testMonthGridMondayStart() {
        // 1. Sep 2025 = Montag → kein Padding vorne, 5 Reihen.
        let grid = FuzzyEngine.monthGrid(for: day(2025, 9, 15),
                                         calendar: utcCalendar())
        XCTAssertEqual(grid.rows.count, 5)
        XCTAssertEqual(grid.rows[0], [1, 2, 3, 4, 5, 6, 7])
        // Do 4.9.2025 = KW 36
        XCTAssertEqual(grid.weeks.first, 36)
    }
}
