import Foundation

extension Exercise {
  enum Resistance {
    case external, bodyweight, weighted, assisted

    /// Keep the logged number untouched. Only volume uses the weight moved.
    func volume(_ entry: Entry, bodyweight: Double?) -> Double {
      let body = bodyweight ?? 0
      let kg: Double
      switch self {
      case .external: kg = entry.kg
      case .bodyweight: kg = body
      case .weighted: kg = body + entry.kg
      case .assisted: kg = max(0, body - entry.kg)
      }
      return kg * Double(entry.totalReps)
    }
  }

  // Only known full-body movements qualify. An exercise's title, aliases,
  // artwork and equipment can all change without changing its identity.
  var resistance: Resistance {
    switch metric {
    case .weightReps:
      switch id {
      case "machine-assisted-chest-dip", "machine-assisted-chin-up", "machine-assisted-pull-up",
        "local-4ec0e564-ab39-5c88-8789-3c9f1bca1854":  // Triceps Dip (Assisted)
        return .assisted
      case "weighted-chest-dip", "weighted-underhand-chin-up", "weighted-overhand-pull-up",
        "local-d2513ad9-e123-5363-ae98-8d844f0ec524":  // Triceps Dip (Weighted)
        return .weighted
      default: return .external
      }
    case .reps:
      switch id {
      case "overhand-bodyweight-pull-up", "underhand-bodyweight-chin-up",
        "bodyweight-parallel-bar-dip", "forward-leaning-chest-dip", "gymnastic-ring-dip",
        "gymnastic-ring-pull-up", "wide-grip-bodyweight-pull-up", "neutral-grip-bodyweight-pull-up",
        "close-grip-bodyweight-pull-up", "chest-to-bar-pull-up", "eccentric-pull-up",
        "scapular-pull-up", "wall-supported-handstand-push-up",
        "local-73da4710-5174-5afd-9ace-bdcffb0090d4",  // Handstand Push Up
        "local-d45c966a-cde7-56d0-afa5-c590222ee922",  // Kipping Pull Up
        "local-1579bacf-28e7-5277-977e-40a883634bf4":  // Sternum Pull Up
        return .bodyweight
      default: return .external
      }
    default: return .external
    }
  }

  var estimatesMax: Bool { metric == .weightReps && resistance == .external }
  var tracksWeightRecords: Bool { metric.weight && resistance != .assisted }
}

/// Look up the most recent measurement available when each workout finished.
/// Measurements are stored in kg. Never backfill older workouts with today's weight.
struct BodyweightHistory {
  private let entries: [Measurement]
  init(_ measurements: [Measurement]) {
    entries = measurements.filter { $0.isBodyweight }.sorted { $0.when > $1.when }
  }

  func weight(for session: Session) -> Double? {
    let date = session.end ?? session.start
    var low = 0
    var high = entries.count
    while low < high {
      let mid = (low + high) / 2
      if entries[mid].when > date { low = mid + 1 } else { high = mid }
    }
    return low < entries.count ? entries[low].value : nil
  }
}

extension Measurement {
  fileprivate var isBodyweight: Bool { kind == "Body Weight" && value.isFinite && value > 0 }
}

extension Session {
  var duration: TimeInterval { max(0, (end ?? start).timeIntervalSince(start)) }
  var working: [Entry] { blocks.flatMap(\.work) }
  var load: Double { load(bodyweight: nil) }
  func load(bodyweight: Double?) -> Double {
    blocks.reduce(0.0) { total, block in
      guard block.exercise.metric.repsRequired else { return total }
      let resistance = block.exercise.resistance
      return block.work.reduce(total) { $0 + resistance.volume($1, bodyweight: bodyweight) }
    }
  }
  var totalReps: Int { working.reduce(0) { $0 + $1.totalReps } }
  var muscles: Set<String> {
    Set(
      blocks.filter { !$0.work.isEmpty }.flatMap {
        [$0.exercise.target] + ($0.exercise.secondary ?? [])
      })
  }
}

enum GraphValue: String, CaseIterable {
  case duration = "Duration"
  case load = "Volume"
  case reps = "Reps"
  case sets = "Sets"
  func value(_ session: Session, _ unit: Unit, bodyweight: Double? = nil) -> Double {
    switch self {
    case .duration: session.duration / 3600
    case .load: unit.display(session.load(bodyweight: bodyweight))
    case .reps: Double(session.totalReps)
    case .sets: Double(session.working.count)
    }
  }
}
enum GraphRange: String, CaseIterable {
  case quarter = "3 months"
  case year = "Year"
  case all = "All time"
}

extension Journal {
  func bodyweight(for session: Session) -> Double? {
    let date = session.end ?? (current?.id == session.id ? Date.now : session.start)
    return measurements.lazy.filter { $0.isBodyweight && $0.when <= date }
      .max { $0.when < $1.when }?.value
  }

  func load(for session: Session) -> Double {
    session.load(bodyweight: bodyweight(for: session))
  }

  func graph(_ type: GraphValue, range: GraphRange, calendar: Calendar, now: Date = .now) -> [Point]
  {
    let period: Period = range == .quarter ? .week : .month
    let this = period.start(now, calendar: calendar)
    let floor = calendar.date(byAdding: .month, value: -1200, to: this) ?? this
    let first = max(floor, history.map(\.start).min() ?? this)
    let start: Date
    switch range {
    case .quarter: start = calendar.date(byAdding: .weekOfYear, value: -12, to: this) ?? this
    case .year: start = calendar.date(byAdding: .month, value: -11, to: this) ?? this
    case .all: start = period.start(min(first, now), calendar: calendar)
    }
    let weights = BodyweightHistory(type == .load ? measurements : [])
    var values = [Date: Double]()
    for session in history where session.start >= start && session.start <= now {
      values[period.start(session.start, calendar: calendar), default: 0] += type.value(
        session, settings.unit, bodyweight: weights.weight(for: session))
    }
    var points = [Point]()
    var date = start
    while date <= this {
      points.append(Point(date: date, value: values[date, default: 0]))
      guard
        let next = calendar.date(
          byAdding: period == .week ? .weekOfYear : .month, value: 1, to: date), next > date
      else { break }
      date = next
    }
    return points
  }

  func monthStats(_ date: Date, calendar: Calendar, now: Date = .now) -> (workouts: Int, rest: Int)
  {
    guard let month = calendar.dateInterval(of: .month, for: date), month.start <= now else {
      return (0, 0)
    }
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
    let end = min(month.end, tomorrow)
    let days = calendar.dateComponents([.day], from: month.start, to: end).day ?? 0
    let sessions = history.filter { $0.start >= month.start && $0.start < end }
    let active = Set(sessions.map { calendar.startOfDay(for: $0.start) })
    return (sessions.count, max(0, days - active.count))
  }
}

struct DiscoverRoutine: Identifiable {
  var category: String
  var routine: Routine
  var id: String { routine.name }
  // These editable templates are original, single-session examples. No split
  // applies automatic progressions, max percentages or a multi-week schedule.
  static func library(_ catalog: [Exercise]) -> [Self] {
    let aliases = [
      "bench": "flat-barbell-bench-press", "row": "overhand-bent-over-barbell-row",
      "squat": "high-bar-barbell-back-squat",
      "press": "standing-barbell-overhead-press", "dead": "conventional-barbell-deadlift",
      "rdl": "barbell-romanian-deadlift",
      "pull": "overhand-bodyweight-pull-up", "lat": "wide-grip-cable-lat-pulldown",
      "push": "standard-floor-push-up",
      "fly": "flat-dumbbell-chest-fly", "raise": "standing-dumbbell-lateral-raise",
      "curl": "standing-dumbbell-biceps-curl",
      "tri": "rope-cable-triceps-pushdown", "plank": "forearm-front-plank",
      "abs": "alternating-bodyweight-dead-bug",
      "legs": "bodyweight-air-squat", "bridge": "bodyweight-floor-glute-bridge",
      "lunge": "alternating-bodyweight-forward-lunge",
      "calf": "seated-machine-calf-raise", "quad": "horizontal-seated-leg-press",
      "ham": "seated-machine-leg-curl",
      "incline": "incline-dumbbell-bench-press", "dbrow": "chest-supported-dumbbell-row",
      "dbsquat": "dumbbell-goblet-squat",
      "dbrdl": "dumbbell-romanian-deadlift", "dbpress": "standing-dumbbell-shoulder-press",
      "dbbench": "flat-dumbbell-bench-press",
      "cable": "close-grip-seated-cable-row", "front": "barbell-front-squat",
      "side": "forearm-side-plank",
    ]
    let data = [
      ("At home", "Living Room Strength", "legs push lunge bridge plank"),
      ("At home", "Core & Glutes", "abs bridge side alternating-bodyweight-reverse-lunge"),
      ("Travel", "Hotel Room Circuit", "legs kneeling-floor-push-up lunge abs"),
      (
        "Travel", "No Equipment Express",
        "legs floor-pike-push-up bridge bodyweight-standing-calf-raise"
      ),
      ("Dumbbells", "Dumbbell Full Body", "dbsquat dbbench dbrow dbrdl dbpress"),
      ("Dumbbells", "Upper Body Pairings", "incline dbrow dbpress raise curl"),
      (
        "Dumbbells", "Dumbbell Lower Body",
        "dbsquat dbrdl dumbbell-bulgarian-split-squat standing-dumbbell-calf-raise"
      ),
      (
        "Suspension", "Ring Strength",
        "suspension-ring-row suspension-ring-chest-fly suspension-ring-biceps-curl plank"
      ),
      (
        "Bands", "Resistance Band Circuit",
        "banded-bodyweight-squat standing-resistance-band-chest-press bent-over-resistance-band-row lateral-mini-band-walk"
      ),
      (
        "Bands", "Band Upper Body",
        "resistance-band-pull-apart resistance-band-lateral-raise kneeling-resistance-band-lat-pulldown standing-resistance-band-chest-press"
      ),
      ("Cardio & HIIT", "Bike & Row", "stationary-bike-intervals steady-rowing-machine-session"),
      (
        "Cardio & HIIT", "Mixed Intervals",
        "air-bike-ride alternating-battle-rope-waves full-burpee-with-push-up"
      ),
      ("Bodyweight", "Bodyweight Basics", "legs push pull plank"),
      ("Bodyweight", "Lower Body & Core", "lunge bridge bodyweight-wall-sit abs side"),
      ("Gym", "Push Day", "bench incline press raise tri"),
      ("Gym", "Pull Day", "pull row lat cable curl"),
      ("Gym", "Leg Day", "squat rdl quad ham calf"),
      ("Gym", "Lower Day", "front rdl ham calf abs"),
      (
        "Kettlebells", "Kettlebell Full Body",
        "kettlebell-goblet-squat two-hand-kettlebell-swing standing-single-arm-kettlebell-press single-arm-kettlebell-clean"
      ),
      ("Strength", "5×5 · Day A", "squat bench row"),
      ("Strength", "5×5 · Day B", "squat press dead"),
      ("Strength", "5/3/1 · Bench Day", "bench dbrow incline tri"),
      ("Strength", "5/3/1 · Squat Day", "squat front ham abs"),
      ("Strength", "5/3/1 · Deadlift Day", "dead lat rdl plank"),
      ("Strength", "5/3/1 · Press Day", "press pull dbpress raise"),
      ("Strength", "Texas Method · Volume", "squat bench dead"),
      ("Strength", "Fierce 5 · Day A", "squat bench row calf tri"),
      ("Strength", "Greyskull · Day A", "bench row squat"),
      ("Strength", "GZCLP · Day A", "squat bench lat"),
      ("Strength", "Arnold Split · Chest & Back", "bench incline fly pull row"),
      ("Strength", "Upper / Lower · Upper", "bench press row lat curl tri"),
      ("Strength", "Upper / Lower · Lower", "squat rdl quad ham calf"),
      ("Strength", "PHUL · Upper Power", "bench incline row lat press curl tri"),
      ("Strength", "PHAT · Lower Power", "squat dead quad ham calf"),
      ("Strength", "Smolov Jr. · Bench", "bench"), ("Strength", "Smolov Jr. · Squat", "squat"),
      ("Strength", "Operator · Day A", "squat bench pull"),
    ]
    let items = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
    return data.compactMap { category, name, ids in
      let movements = ids.split(separator: " ")
      let blocks = movements.compactMap { part -> Block? in
        guard let e = items[aliases[String(part)] ?? String(part)] else { return nil }
        let five = name.hasPrefix("5×5")
        return Block(
          exercise: e,
          sets: (0..<(five ? 5 : 3)).map { _ in
            e.newSet(reps: e.metric.repsRequired ? (five ? 5 : 0) : 0)
          })
      }
      // A partial template can silently change the intended workout.
      guard blocks.count == movements.count else { return nil }
      return Self(category: category, routine: Routine(name: name, blocks: blocks))
    }
  }
}
