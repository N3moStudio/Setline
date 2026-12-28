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
  // One axis must use one unit. Only a chart for a single movement can
  // follow its preference, even if a muscle or category has the same name.
  func seriesUnit(grouping: Grouping, target: String) -> Unit {
    guard grouping == .exercise else { return settings.unit }
    if let exercise = overrides[target] { return settings.weightUnit(for: exercise) }
    return settings.exerciseWeightUnits?[target] ?? settings.unit
  }

  func series(
    grouping: Grouping = .exercise, target: String, period: Period, calendar: Calendar,
    measure: VolumeMeasure? = nil
  ) -> [Point] {
    let unit = seriesUnit(grouping: grouping, target: target)
    var totals = [Date: Double]()
    let weights = BodyweightHistory(measure == .load ? measurements : [])
    var perSideRecords = Set<String>()
    if measure == nil {
      for session in history {
        for block in session.blocks where block.work.contains(where: \.countsPerSide) {
          perSideRecords.insert(block.exercise.id)
        }
      }
    }
    for s in history {
      let bodyweight = weights.weight(for: s)
      let periodStart = period.start(s.start, calendar: calendar)
      for block in s.blocks {
        let e = block.exercise
        let match = grouping == .exercise ? e.id : (grouping == .muscle ? e.target : e.category)
        guard match == target else { continue }
        for entry in block.work {
          switch measure {
          case .load:
            guard e.metric.repsRequired else { continue }
            let volume = e.resistance.volume(entry, bodyweight: bodyweight)
            if volume > 0 { totals[periodStart, default: 0] += unit.display(volume) }
          case .reps:
            if e.metric.repsRequired { totals[periodStart, default: 0] += Double(entry.totalReps) }
          case .sets: totals[periodStart, default: 0] += 1
          case nil:
            if e.estimatesMax && entry.kg > 0
              && (entry.countsPerSide || !perSideRecords.contains(e.id))
            {
              totals[periodStart] = max(
                totals[periodStart, default: 0], unit.display(entry.estimatedMax))
            }
          }
        }
      }
    }
    return totals.map { Point(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
  }
}

/// For the body map, a set can train several regions. Count each set once per
/// region even when both "Back" and "Lats" describe the same set.
struct MuscleHeat {
  private var targets = [Set<String>: Int]()
  private(set) var muscles = Set<String>()

  init(_ sessions: [Session]) {
    for session in sessions {
      for block in session.blocks {
        let count = block.work.count
        guard count > 0 else { continue }
        let group = Set([block.exercise.target] + (block.exercise.secondary ?? []))
        targets[group, default: 0] += count
        muscles.formUnion(group)
      }
    }
  }

  func sets(for region: Set<String>) -> Int {
    targets.reduce(0) { total, group in
      let matches = group.key.contains("Full body") || !group.key.isDisjoint(with: region)
      return total + (matches ? group.value : 0)
    }
  }
}

/// The radar uses the same scale for both weeks and keeps each set on one axis.
/// The ungrouped data remains available in the table below it.
struct MuscleComparison {
  struct Axis: Identifiable {
    let title: String
    var id: String { title }
    let selected: Int
    let previous: Int
  }

  let axes: [Axis]
  var maximum: Int { axes.reduce(0) { max($0, $1.selected, $1.previous) } }

  init(selected: [String: Int], previous: [String: Int]) {
    func areas(_ counts: [String: Int]) -> [String: Int] {
      var result = [String: Int]()
      for (key, count) in counts {
        let area: String =
          switch key {
          case "Chest", "Shoulders", "Full body": key
          case "Biceps", "Triceps", "Forearms", "Grip": "Arms"
          case "Abs", "Obliques": "Core"
          case "Legs", "Hamstrings", "Quads", "Calves", "Adductors", "Glutes": "Legs"
          case "Back", "Upper back", "Lower back", "Lats", "Traps": "Back"
          default: "Other"
          }
        result[area, default: 0] += count
      }
      return result
    }
    let current = areas(selected)
    let prior = areas(previous)
    var names = ["Chest", "Arms", "Core", "Legs", "Back", "Shoulders"]
    names += ["Full body", "Other"].filter { current[$0] != nil || prior[$0] != nil }
    axes = names.map { Axis(title: $0, selected: current[$0] ?? 0, previous: prior[$0] ?? 0) }
  }
}

struct ExerciseRank: Identifiable {
  let exercise: Exercise
  var id: String { exercise.id }
  var count = 0
  var heaviest = 0.0
  var mostReps = 0
  var repsPerSide = false
}

extension Journal {
  /// Count workouts, not exercise blocks. A warm-up or draft alone isn't a workout.
  var exerciseRanks: [ExerciseRank] {
    var ranks = [String: ExerciseRank]()
    for session in history {
      var seen = Set<String>()
      for block in session.blocks {
        let entries = block.work
        guard !entries.isEmpty else { continue }
        let id = block.exercise.id
        var rank = ranks[id] ?? ExerciseRank(exercise: overrides[id] ?? block.exercise)
        if seen.insert(id).inserted { rank.count += 1 }
        if rank.exercise.metric == block.exercise.metric {
          if rank.exercise.tracksWeightRecords {
            rank.heaviest = max(rank.heaviest, entries.map(\.kg).max() ?? 0)
          } else if rank.exercise.metric.repsRequired {
            for entry in entries {
              if entry.countsPerSide && !rank.repsPerSide {
                rank.repsPerSide = true
                rank.mostReps = 0
              }
              if entry.countsPerSide == rank.repsPerSide {
                rank.mostReps = max(rank.mostReps, entry.reps)
              }
            }
          }
        }
        ranks[id] = rank
      }
    }
    return ranks.values.sorted {
      if $0.count != $1.count { return $0.count > $1.count }
      if $0.exercise.name != $1.exercise.name { return $0.exercise.name < $1.exercise.name }
      return $0.id < $1.id
    }
  }

  func completedSessions(
    in period: Period, containing date: Date, calendar: Calendar, now: Date = .now
  ) -> [Session] {
    let start = period.start(date, calendar: calendar)
    let component: Calendar.Component =
      period == .week ? .weekOfYear : (period == .year ? .year : .month)
    guard let end = calendar.date(byAdding: component, value: period == .quarter ? 3 : 1, to: start)
    else { return [] }
    return history.filter { $0.start >= start && $0.start < end && $0.start <= now }
      .sorted { $0.start > $1.start }
  }
}
