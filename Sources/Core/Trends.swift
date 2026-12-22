import Foundation

enum VolumeMeasure: String, CaseIterable {
  case load = "Load"
  case sets = "Sets"
  case reps = "Reps"
}
enum Grouping: String, CaseIterable {
  case exercise = "Exercise"
  case muscle = "Muscle"
  case category = "Category"
}
enum Period: String, CaseIterable {
  case week = "Weekly"
  case month = "Monthly"
  case quarter = "Quarterly"
  case year = "Annual"
  func start(_ date: Date, calendar: Calendar) -> Date {
    if self == .quarter {
      var parts = calendar.dateComponents([.year, .month], from: date)
      parts.month = 1 + 3 * (((parts.month ?? 1) - 1) / 3)
      return calendar.date(from: parts) ?? date
    }
    let component: Calendar.Component =
      self == .week ? .weekOfYear : (self == .month ? .month : .year)
    return calendar.dateInterval(of: component, for: date)?.start ?? date
  }
}
struct Point: Identifiable {
  let date: Date
  let value: Double
  var id: Date { date }
}

extension Journal {
  var tracked: [Exercise] {
    var ids = Set<String>()
    return history.flatMap(\.blocks).filter {
      !$0.work.isEmpty && ids.insert($0.exercise.id).inserted
    }
    .map { overrides[$0.exercise.id] ?? $0.exercise }.sorted { $0.name < $1.name }
  }
  func muscleSets(since: Date) -> [(key: String, value: Int)] {
    var totals = [String: Int]()
    for session in history where session.start >= since {
      for block in session.blocks where !block.work.isEmpty {
        totals[block.exercise.target, default: 0] += block.work.count
      }
    }
    return totals.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
  }
  func series(
    grouping: Grouping = .exercise, target: String, period: Period, calendar: Calendar,
    measure: VolumeMeasure? = nil
  ) -> [Point] {
    var totals = [Date: Double]()
    for s in history {
      let periodStart = period.start(s.start, calendar: calendar)
      for block in s.blocks {
        let e = block.exercise
        let match = grouping == .exercise ? e.id : (grouping == .muscle ? e.target : e.category)
        guard match == target else { continue }
        for entry in block.work {
          switch measure {
          case .load:
            if e.metric == .weightReps && entry.kg > 0 {
              totals[periodStart, default: 0] +=
                settings.unit.display(entry.kg) * Double(entry.reps)
            }
          case .reps:
            if e.metric.repsRequired { totals[periodStart, default: 0] += Double(entry.reps) }
          case .sets: totals[periodStart, default: 0] += 1
          case nil:
            if e.metric == .weightReps && entry.kg > 0 {
              totals[periodStart] = max(
                totals[periodStart, default: 0], settings.unit.display(entry.estimatedMax))
            }
          }
        }
      }
    }
    return totals.map { Point(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
  }
}
