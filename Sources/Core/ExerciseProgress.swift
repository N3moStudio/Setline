import Foundation

/// A set of alternatives within each filter. Both filters must match.
struct ExerciseFilters: Equatable {
  var equipment: Set<String> = []
  var muscles: Set<String> = []
  var isEmpty: Bool { equipment.isEmpty && muscles.isEmpty }

  func matches(_ exercise: Exercise) -> Bool {
    (equipment.isEmpty || equipment.contains(exercise.equipment))
      && (muscles.isEmpty || muscles.contains(exercise.target)
        || !muscles.isDisjoint(with: exercise.secondary ?? []))
  }

  /// Recent exercises are shortcuts into the full catalog. When selecting exercises,
  /// show just one selectable row per ID across both sections.
  static func sections(
    _ matches: [Exercise], recentIDs: [String], limit: Int = 15, forPicker: Bool = false
  ) -> (recent: [Exercise], results: [Exercise]) {
    guard !recentIDs.isEmpty, limit > 0 else { return ([], matches) }
    let byID = Dictionary(matches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var recent = [Exercise]()
    var ids = Set<String>()
    for id in recentIDs {
      guard let item = byID[id], ids.insert(id).inserted else { continue }
      recent.append(item)
      if recent.count == limit { break }
    }
    guard forPicker else { return (recent, matches) }
    return (recent, matches.filter { !ids.contains($0.id) })
  }
}

enum ExerciseMeasure: String, CaseIterable, Identifiable {
  case heaviest = "Heaviest Weight"
  case max = "Estimated 1RM"
  case setVolume = "Best Set Volume"
  case volume = "Session Volume"
  case reps = "Most Reps"
  case totalReps = "Session Reps"
  case duration = "Longest Set"
  case totalTime = "Session Time"
  case distance = "Longest Distance"
  case totalDistance = "Session Distance"
  var id: Self { self }

  static func choices(for exercise: Exercise) -> [Self] {
    switch exercise.resistance {
    case .assisted, .bodyweight: [.reps, .totalReps]
    case .weighted: [.heaviest, .setVolume]
    case .external: choices(for: exercise.metric)
    }
  }

  static func choices(for metric: Metric) -> [Self] {
    switch metric {
    case .weightReps: [.heaviest, .max, .setVolume, .volume, .reps, .totalReps]
    case .reps: [.reps, .totalReps]
    case .time: [.duration, .totalTime]
    case .distanceTime: [.distance, .totalDistance, .duration, .totalTime]
    case .weightTime: [.heaviest, .duration, .totalTime]
    case .weightDistance: [.heaviest, .distance, .totalDistance]
    }
  }

  var dependsOnRepBasis: Bool { self == .max || self == .reps }

  func value(
    _ entries: [Entry], resistance: Exercise.Resistance = .external, bodyweight: Double? = nil
  ) -> Double {
    switch self {
    case .heaviest: entries.map(\.kg).max() ?? 0
    case .max: entries.map(\.estimatedMax).max() ?? 0
    case .setVolume: entries.map { resistance.volume($0, bodyweight: bodyweight) }.max() ?? 0
    case .volume: entries.reduce(0) { $0 + resistance.volume($1, bodyweight: bodyweight) }
    case .reps: Double(entries.map(\.reps).max() ?? 0)
    case .totalReps: entries.reduce(0) { $0 + Double($1.totalReps) }
    case .duration: Double(entries.map(\.seconds).max() ?? 0)
    case .totalTime: entries.reduce(0) { $0 + Double($1.seconds) }
    case .distance: entries.map(\.meters).max() ?? 0
    case .totalDistance: entries.reduce(0) { $0 + $1.meters }
    }
  }

  func displayValue(_ value: Double, unit: Unit) -> Double {
    switch self {
    case .heaviest, .max, .volume, .setVolume: unit.display(value)
    default: value
    }
  }
}

struct ExerciseProgress {
  struct Result: Identifiable {
    let id: UUID
    let date: Date
    let entries: [Entry]
    let resistance: Exercise.Resistance
    let bodyweight: Double?
    var perSideRecords = false

    func value(_ measure: ExerciseMeasure) -> Double {
      let comparable =
        perSideRecords && measure.dependsOnRepBasis ? entries.filter(\.countsPerSide) : entries
      return measure.value(comparable, resistance: resistance, bodyweight: bodyweight)
    }
  }

  let resistance: Exercise.Resistance
  let sessions: [Session]
  let hasPerSideReps: Bool
  let results: [Result]
  let measures: [ExerciseMeasure]
  let calendar: Calendar

  init(
    exercise: Exercise, history: [Session], measurements: [Measurement] = [],
    calendar: Calendar = .current
  ) {
    self.calendar = calendar
    resistance = exercise.resistance
    let weights = BodyweightHistory(resistance == .external ? [] : measurements)
    measures = ExerciseMeasure.choices(for: exercise)
    sessions = history.filter {
      $0.blocks.contains { $0.exercise.id == exercise.id && !$0.completedSets.isEmpty }
    }.sorted { $0.start > $1.start }
    // Combined reps and a single side measure different efforts. Preserve all
    // volume, but compare single-side strength only against other single sides.
    let perSide = sessions.contains { session in
      session.blocks.contains {
        $0.exercise.id == exercise.id && $0.exercise.metric == exercise.metric
          && $0.work.contains(where: \.countsPerSide)
      }
    }
    hasPerSideReps = perSide
    // Keep historical sets visible after a change of tracking type, but don't
    // mix their numbers into a different metric's graph or records.
    results = sessions.reversed().compactMap { session in
      let work = session.blocks.filter {
        $0.exercise.id == exercise.id && $0.exercise.metric == exercise.metric
      }.flatMap(\.work)
      guard !work.isEmpty else { return nil }
      return Result(
        id: session.id, date: session.start, entries: work,
        resistance: exercise.resistance, bodyweight: weights.weight(for: session),
        perSideRecords: perSide)
    }
  }

  func series(for range: GraphRange, now: Date = .now) -> [Result] {
    let start =
      range == .all
      ? Date.distantPast
      : calendar.date(
        byAdding: .month, value: range == .year ? -12 : -3,
        to: calendar.startOfDay(for: now)) ?? .distantPast
    return results.filter { $0.date >= start && $0.date <= now }
  }

  struct Records: Identifiable {
    let year: Int?
    var id: Int? { year }
    let values: [ExerciseMeasure: Double]
    let bestByReps: [Int: Double]
    let bestVolumeSet: Entry?
  }

  var records: [Records] {
    guard !results.isEmpty else { return [] }
    func best(_ list: [Result], year: Int?) -> Records {
      var values: [ExerciseMeasure: Double] = [:]
      var bestByReps: [Int: Double] = [:]
      var set: Entry?
      for result in list {
        for key in measures {
          if hasPerSideReps && key.dependsOnRepBasis
            && !result.entries.contains(where: \.countsPerSide)
          {
            continue
          }
          let value = result.value(key)
          if key == .setVolume && value > (values[key] ?? 0) {
            set = result.entries.max {
              resistance.volume($0, bodyweight: result.bodyweight)
                < resistance.volume($1, bodyweight: result.bodyweight)
            }
          }
          values[key] = max(values[key] ?? 0, value)
        }
        if measures.contains(.setVolume) {
          for entry in result.entries where entry.kg > 0 && (!hasPerSideReps || entry.countsPerSide)
          {
            bestByReps[entry.reps] = max(bestByReps[entry.reps] ?? 0, entry.kg)
          }
        }
      }
      return Records(year: year, values: values, bestByReps: bestByReps, bestVolumeSet: set)
    }
    let groups = Dictionary(grouping: results) { calendar.component(.year, from: $0.date) }
    return [best(results, year: nil)]
      + groups.keys.sorted(by: >).map {
        best(groups[$0] ?? [], year: $0)
      }
  }
}
