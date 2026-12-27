import Foundation

extension Session {
  var duration: TimeInterval { max(0, (end ?? start).timeIntervalSince(start)) }
  var working: [Entry] { blocks.flatMap(\.work) }
  var load: Double { working.reduce(0) { $0 + $1.kg * Double($1.reps) } }
  var totalReps: Int { working.reduce(0) { $0 + $1.reps } }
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
  func value(_ session: Session, _ unit: Unit) -> Double {
    switch self {
    case .duration: session.duration / 3600
    case .load: unit.display(session.load)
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
    var values = [Date: Double]()
    for session in history where session.start >= start && session.start <= now {
      values[period.start(session.start, calendar: calendar), default: 0] += type.value(
        session, settings.unit)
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
            Entry(reps: e.metric.repsRequired ? (five ? 5 : 0) : 0)
          })
      }
      // A partial template can silently change the intended workout.
      guard blocks.count == movements.count else { return nil }
      return Self(category: category, routine: Routine(name: name, blocks: blocks))
    }
  }
}
