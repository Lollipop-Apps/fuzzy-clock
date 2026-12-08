import SwiftUI

/// Content of the left-click menu popup (Issue #2): live 24h clock on top,
/// current month calendar below — today in red, ISO week numbers per row.
/// Hosted inside a disabled NSMenuItem, so it renders while the menu is open.
struct CalendarPopupView: View {
  var body: some View {
    // 1-s ticks keep the seconds display (and the rare month rollover) live.
    // The interval starts at the reference date (an exact whole second), not
    // at .now, so ticks land on wall-clock second boundaries — with a
    // launch-time phase the displayed second could lag up to 1 s per open.
    TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1)) {
      context in
      VStack(spacing: 10) {
        Text(Self.timeFormatter.string(from: context.date))
          .font(.system(.title2, design: .monospaced).weight(.semibold))
        MonthCalendar(date: context.date)
        // Issue #24: support section at the very bottom of the popup.
        SupportFooter()
      }
      .padding(14)
      .frame(width: 320)
    }
  }

  /// Always HH:mm:ss (24h), independent of user locale preferences.
  private static let timeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "de_DE")
    f.dateFormat = "HH:mm:ss"
    return f
  }()
}

/// Month grid: title, header (KW + weekday symbols Monday-first), week rows,
/// today in red.
private struct MonthCalendar: View {
  let date: Date
  private var calendar: Calendar { .current }

  var body: some View {
    let grid = FuzzyEngine.monthGrid(for: date, calendar: calendar)
    VStack(alignment: .leading, spacing: 6) {
      Text(date.formatted(.dateTime.month(.wide).year()))
        .font(.headline)
      gridRow {
        Text("KW").gridHeader()
        ForEach(weekdaySymbols, id: \.self) { Text($0).gridHeader() }
      }
      ForEach(Array(grid.rows.enumerated()), id: \.offset) { rowIdx, row in
        gridRow {
          Text("\(grid.weeks[rowIdx])").gridHeader()
          ForEach(Array(row.enumerated()), id: \.offset) { _, day in
            dayCell(day, isToday: day != nil && isToday(day!))
          }
        }
      }
    }
  }

  /// Short weekday symbols rotated to start on Monday, in the user's language.
  private var weekdaySymbols: [String] {
    let syms = calendar.shortStandaloneWeekdaySymbols  // index 0 = Sunday
    return Array(syms[1...] + syms[0...0])
  }

  @ViewBuilder
  private func dayCell(_ day: Int?, isToday: Bool) -> some View {
    Text(day.map(String.init) ?? " ")
      .frame(width: 24, height: 24)
      .background {
        if isToday { Circle().stroke(Color.red, lineWidth: 1.5) }
      }
      .foregroundStyle(isToday ? Color.red : Color.primary)
      .fontWeight(isToday ? .bold : .regular)
  }

  private func isToday(_ day: Int) -> Bool {
    let shown = calendar.dateComponents([.year, .month, .day], from: date)
    let now = calendar.dateComponents([.year, .month, .day], from: Date())
    return shown.year == now.year && shown.month == now.month && day == now.day
  }

  private func gridRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    HStack(spacing: 6) { content() }
  }
}

extension View {
  fileprivate func gridHeader() -> some View {
    font(.caption2)
      .foregroundStyle(.secondary)
      .frame(width: 24, alignment: .center)
  }
}
