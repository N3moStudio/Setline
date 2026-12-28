import Foundation

enum Metric: String, Codable, CaseIterable, Identifiable {
  case weightReps, reps, time, distanceTime, weightTime, weightDistance
  var id: Self { self }
  var title: String {
    switch self {
    case .weightReps: "Weight + Reps"
    case .reps: "Reps"
    case .time: "Time"
    case .distanceTime: "Distance + Time"
    case .weightTime: "Weight + Time"
    case .weightDistance: "Weight + Distance"
    }
  }
  var weight: Bool { self == .weightReps || self == .weightTime || self == .weightDistance }
  var repsRequired: Bool { self == .reps || self == .weightReps }
  var timeRequired: Bool { self == .time || self == .distanceTime || self == .weightTime }
  var distance: Bool { self == .weightDistance || self == .distanceTime }
}

struct Exercise: Identifiable, Codable, Hashable {
  var id: String
  var name: String
  var category: String
  var equipment: String
  var target: String
  var metric: Metric
  var aliases: [String]
  var artwork: String?
  var secondary: [String]?
  var restSeconds: Int?
  var perSideOverride: Bool?

  func newSet(reps: Int = 0, warmup: Bool = false) -> Entry {
    Entry(reps: reps, warmup: warmup, repsPerSide: usesPerSideReps ? true : nil)
  }
  static let muscles = [
    "Abs", "Adductors", "Back", "Biceps", "Calves", "Chest", "Forearms", "Full body", "Glutes",
    "Grip", "Hamstrings", "Lats", "Legs", "Lower back", "Neck", "Obliques", "Quads", "Shoulders",
    "Traps", "Triceps", "Upper back",
  ]
  static let groups = ["Push", "Pull", "Legs", "Core", "Conditioning"]

  static func tokens(_ string: String) -> [String] {
    string.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
      .lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
  }
  var search: String {
    Self.tokens(
      ([name, target, equipment, category] + aliases + (secondary ?? [])).joined(separator: " ")
    ).joined(
      separator: " ")
  }
  func matches(_ query: String) -> Bool {
    let haystack = search
    return Self.tokens(query).allSatisfy { token in
      haystack.contains(token) || haystack.replacingOccurrences(of: " ", with: "").contains(token)
    }
  }
}

enum Unit: String, Codable, CaseIterable {
  case lb, kg
  func kilos(_ weight: Double) -> Double { self == .lb ? weight * 0.45359237 : weight }
  func display(_ kg: Double) -> Double { self == .lb ? kg / 0.45359237 : kg }
}

enum SectionKind: String, Codable, CaseIterable, Identifiable {
  case max = "Estimated 1RM"
  case volume = "Volume"
  case balance = "Muscle Balance"
  case records = "Rep PRs"
  case body = "Body"
  case photos = "Photos"
  var id: Self { self }
}

struct Settings: Codable, Equatable {
  var unit: Unit = .lb
  // A nil preference follows the global setting, even when it changes later.
  private(set) var exerciseWeightUnits: [String: Unit]?

  func preferredWeightUnit(for exercise: Exercise) -> Unit? {
    exercise.metric.weight ? exerciseWeightUnits?[exercise.id] : nil
  }

  func weightUnit(for exercise: Exercise) -> Unit {
    preferredWeightUnit(for: exercise) ?? unit
  }

  mutating func setWeightUnit(_ choice: Unit?, for exercise: Exercise) {
    guard exercise.metric.weight, !exercise.id.isEmpty else { return }
    if let choice {
      if exerciseWeightUnits == nil { exerciseWeightUnits = [:] }
      exerciseWeightUnits?[exercise.id] = choice
    } else {
      exerciseWeightUnits?.removeValue(forKey: exercise.id)
      if exerciseWeightUnits?.isEmpty == true { exerciseWeightUnits = nil }
    }
  }

  var timer = true
  var startRest = true
  var autoClose = true
  var showNotes = true
  var sections = SectionKind.allCases
  var hidden: Set<SectionKind> = []
  var monday = false
  var training: TrainingOptions? = nil
  var options: TrainingOptions {
    get { training ?? TrainingOptions(firstDay: monday ? 2 : 0) }
    set { training = newValue }
  }
  var gym: Gym {
    options.gyms.first { $0.id == options.selectedGym } ?? Gym.standard(unit)
  }
}

struct TrainingOptions: Codable, Equatable {
  var warmUpPlan: WarmUpPlan?
  var liveRecords: Bool?
  var firstDay = 0
  var inches = true
  var weightStep = 2.5
  var timeStep = 15
  var stopAtTarget = false
  // Older builds require this key when opening a journal or restoring a backup.
  var showPlates = false
  var previousSetPreference: Bool? = nil
  var sameRoutinePrevious: Bool?
  var followSuperset: Bool?
  var compareSameRoutine: Bool {
    get { sameRoutinePrevious ?? false }
    set { sameRoutinePrevious = newValue ? true : nil }
  }
  var smartScrolling: Bool {
    get { followSuperset ?? true }
    set { followSuperset = newValue }
  }
  var autofillPrevious: Bool {
    get { previousSetPreference ?? true }
    set { previousSetPreference = newValue }
  }
  var gyms = [Gym]()
  var selectedGym: UUID?
  var restAlert = false
  var reminders = false
  var minutesBefore = 15

  func measurementUnit(_ kind: String, weight: Unit) -> String {
    if kind == "Body Weight" || kind == "Lean Body Mass" { return weight.rawValue }
    if kind == "Body Fat %" { return "%" }
    return inches ? "in" : "cm"
  }
  func storedValue(_ value: Double, kind: String, weight: Unit) -> Double {
    if kind == "Body Weight" || kind == "Lean Body Mass" { return weight.kilos(value) }
    if kind == "Body Fat %" { return value }
    return inches ? value * 2.54 : value
  }
  func displayed(_ item: Measurement, weight: Unit) -> Double {
    if item.kind == "Body Weight" || item.kind == "Lean Body Mass" {
      return weight.display(item.value)
    }
    if item.kind == "Body Fat %" { return item.value }
    return inches ? item.value / 2.54 : item.value
  }
}

struct Gym: Identifiable, Codable, Equatable {
  var id = UUID()
  var name: String
  var unit: Unit
  var bar: Double
  var plates: [Double]

  static func standard(_ unit: Unit) -> Self {
    Self(
      id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
      name: "Default", unit: unit, bar: unit == .kg ? 20 : 45,
      plates: unit == .kg ? [25, 20, 15, 10, 5, 2.5, 1.25] : [45, 35, 25, 10, 5, 2.5])
  }
  func load(kg: Double) -> PlateLoad? {
    PlateLoad.calculate(total: unit.display(kg), bar: bar, unit: unit, available: plates)
  }
}

/// Build the searchable text and local usage counts once when the library opens.
struct ExerciseSearch {
  private struct IndexEntry {
    let title, target, equipment, category: String
    let displayTitle: String?
    let aliases: Set<String>
    let primary: [String]
    let metadata: [String]
    let compact: [String]
    let sessions: Int
    let last: Date
    let common: Int
  }
  // A curated starting order for common lifts. No network or crowd data.
  private static let basics = [
    "flat-barbell-bench-press", "flat-dumbbell-bench-press", "incline-barbell-bench-press-30",
    "incline-dumbbell-bench-press", "high-bar-barbell-back-squat", "conventional-barbell-deadlift",
    "barbell-romanian-deadlift", "standing-barbell-overhead-press",
    "standing-dumbbell-shoulder-press",
    "overhand-bent-over-barbell-row", "chest-supported-dumbbell-row", "close-grip-seated-cable-row",
    "wide-grip-cable-lat-pulldown", "overhand-bodyweight-pull-up", "standard-floor-push-up",
    "standing-dumbbell-biceps-curl", "standing-barbell-biceps-curl",
    "standing-dumbbell-lateral-raise",
    "rope-cable-triceps-pushdown", "dumbbell-goblet-squat", "45-sled-leg-press",
    "bodyweight-air-squat", "low-bar-barbell-back-squat", "barbell-front-squat",
    "dumbbell-bulgarian-split-squat",
    "seated-machine-leg-extension", "lying-machine-leg-curl", "seated-machine-leg-curl",
    "sled-machine-hack-squat",
    "forearm-front-plank", "seated-machine-chest-press", "flat-smith-machine-bench-press",
    "close-grip-barbell-bench-press", "decline-barbell-bench-press", "decline-dumbbell-bench-press",
    "two-hand-kettlebell-swing", "kettlebell-goblet-squat", "kettlebell-clean-and-press",
    "single-kettlebell-deadlift", "sumo-barbell-deadlift", "dumbbell-romanian-deadlift",
    "high-handle-trap-bar-deadlift", "high-plank-hold", "forearm-side-plank",
    "bodyweight-floor-crunch", "alternating-bicycle-crunch", "bodyweight-floor-sit-up",
    "kneeling-cable-crunch",
    "alternating-bodyweight-dead-bug", "hanging-bent-knee-raise", "seated-bodyweight-russian-twist",
    "underhand-bodyweight-chin-up", "neutral-grip-bodyweight-pull-up",
    "wide-grip-bodyweight-pull-up",
    "bodyweight-parallel-bar-dip", "bodyweight-bench-dip", "straight-arm-dead-hang",
    "kneeling-floor-push-up", "diamond-push-up", "wide-grip-push-up",
    "bench-supported-barbell-hip-thrust", "bodyweight-floor-glute-bridge",
    "standing-cable-glute-kickback",
    "bodyweight-standing-calf-raise", "standing-machine-calf-raise", "seated-machine-calf-raise",
    "alternating-bodyweight-forward-lunge", "alternating-bodyweight-reverse-lunge",
    "dumbbell-walking-lunge",
    "bodyweight-box-step-up", "bodyweight-wall-sit", "45-bench-back-extension",
    "standing-mid-cable-chest-fly", "flat-dumbbell-chest-fly", "seated-pec-deck-chest-fly",
    "rope-cable-face-pull", "seated-machine-row", "bench-supported-single-arm-dumbbell-row",
    "alternating-dumbbell-hammer-curl", "standing-cable-biceps-curl", "ez-bar-preacher-curl",
    "lying-ez-bar-skull-crusher", "overhead-rope-cable-triceps-extension",
    "standing-dumbbell-shrug",
    "standing-barbell-shrug", "standing-cable-hip-abduction", "seated-machine-hip-adduction",
    "seated-machine-hip-abduction", "resistance-band-pull-apart", "standing-resistance-band-row",
    "resistance-band-face-pull", "standing-resistance-band-chest-press",
    "resistance-band-lateral-raise",
    "two-dumbbell-farmers-walk", "barbell-power-clean-from-floor", "barbell-clean-and-jerk",
    "outdoor-easy-run", "outdoor-distance-run", "treadmill-distance-run", "outdoor-walking-session",
    "flat-treadmill-walk", "steady-stationary-bike-ride", "outdoor-road-cycling", "air-bike-ride",
    "steady-rowing-machine-session", "stair-climber-machine-session", "freestyle-lap-swim",
    "bodyweight-jumping-jacks", "bodyweight-burpee-intervals", "alternating-mountain-climber",
    "alternating-foot-jump-rope", "alternating-battle-rope-waves", "weighted-sled-push",
  ]
  private static let order = Dictionary(uniqueKeysWithValues: basics.enumerated().map { ($1, $0) })
  private static let equivalents = [
    "bb": "barbell", "db": "dumbbell", "kb": "kettlebell", "bw": "bodyweight",
    "cardio": "conditioning",
    "dumbbells": "dumbbell", "barbells": "barbell", "kettlebells": "kettlebell", "cables": "cable",
    "machines": "machine", "bands": "band", "presses": "press", "flyes": "fly", "flies": "fly",
    "pushups": "pushup", "pullups": "pullup", "chinups": "chinup", "situps": "situp",
    "squats": "squat", "rows": "row", "curls": "curl", "lunges": "lunge", "deadlifts": "deadlift",
    "swings": "swing", "ups": "up",
    "raises": "raise", "extensions": "extension", "dips": "dip", "crunches": "crunch",
    "planks": "plank",
    "running": "run", "swimming": "swim", "walking": "walk", "biking": "bike",
  ]
  let items: [Exercise]
  private let entries: [IndexEntry]
  let recentIDs: [String]

  init(items: [Exercise] = [], history: [Session] = [], displayNames: [String: String] = [:]) {
    var uses = [String: Int]()
    var latest = [String: Date]()
    var ordered = [String]()
    for session in history.sorted(by: { $0.start > $1.start }) {
      var seen = Set<String>()
      for block in session.blocks where !block.completedSets.isEmpty {
        let id = block.exercise.id
        guard seen.insert(id).inserted else { continue }
        if latest[id] == nil { ordered.append(id) }
        uses[id, default: 0] += 1
        latest[id] = max(latest[id] ?? .distantPast, session.start)
      }
    }
    recentIDs = ordered
    self.items = items
    entries = items.map { item in
      let names = ([item.name] + item.aliases).map(Exercise.tokens)
      let tags = [item.target, item.equipment, item.category] + (item.secondary ?? [])
      // Only join from word boundaries within one name. "Pushup" matches "Push-Up",
      // while "RDL" can't be formed from the middle of "Forward Lunge".
      let compact = names.flatMap { words in words.indices.map { words[$0...].joined() } }
      return IndexEntry(
        title: item.name.matchKey, target: item.target.matchKey,
        equipment: Self.equivalents[item.equipment.matchKey] ?? item.equipment.matchKey,
        category: item.category.matchKey,
        displayTitle: displayNames[item.id]?.matchKey,
        aliases: Set(names.dropFirst().filter { $0.count >= 3 }.map { $0.joined(separator: " ") }),
        primary: names.flatMap { $0 }, metadata: tags.flatMap(Exercise.tokens), compact: compact,
        sessions: uses[item.id] ?? 0,
        last: latest[item.id] ?? .distantPast,
        common: Self.order[item.id] ?? Int.max)
    }
  }

  func results(for query: String) -> [Exercise] {
    let raw = Exercise.tokens(query)
    guard !raw.isEmpty else { return items }
    let words = raw.map { Self.equivalents[$0] ?? $0 }
    let phrase = words.joined(separator: " ")
    let title = raw.joined(separator: " ")
    var matches: [(index: Int, quality: Int)] = []
    for (index, entry) in entries.enumerated() {
      if entry.title == title || entry.displayTitle == title {
        matches.append((index, 0))
        continue
      }
      if entry.aliases.contains(title) || entry.target == phrase || entry.equipment == phrase
        || entry.category == phrase
      {
        matches.append((index, 1))
        continue
      }
      var quality = 2
      for (n, word) in words.enumerated() {
        let literal = raw[n]
        if entry.primary.contains(where: { $0.hasPrefix(word) || $0.hasPrefix(literal) })
          || (word.count > 2 && entry.compact.contains(where: { $0.hasPrefix(word) }))
        {
          continue
        }
        if entry.metadata.contains(where: { $0.hasPrefix(word) || $0.hasPrefix(literal) }) {
          quality = max(quality, 3)
        } else if word.count > 2 && entry.primary.contains(where: { $0.contains(word) }) {
          quality = 4
        } else {
          quality = 5
          break
        }
      }
      if quality < 5 { matches.append((index, quality)) }
    }
    matches.sort { a, b in
      let x = entries[a.index]
      let y = entries[b.index]
      if a.quality != b.quality { return a.quality < b.quality }
      if x.sessions != y.sessions { return x.sessions > y.sessions }
      if x.last != y.last { return x.last > y.last }
      if x.common != y.common { return x.common < y.common }
      if x.title.count != y.title.count { return x.title.count < y.title.count }
      return a.index < b.index
    }
    return matches.map { items[$0.index] }
  }
}

/// Each family lists related movements in preference order. A movement can
/// appear in several families, starting with its closest variations. No links
/// are inferred from a shared muscle, word, or piece of equipment alone.
enum ExerciseAlternatives {
  static let families: [[String]] = {
    guard
      let url = Bundle.main.url(
        forResource: "Alternatives", withExtension: "json", subdirectory: "Art"),
      let data = try? Data(contentsOf: url)
    else { return [] }
    return (try? JSONDecoder().decode([[String]].self, from: data)) ?? []
  }()

  /// Return the ordered IDs before filters. Use the full ranking so filtering
  /// out the top choices can surface other suitable movements.
  static func rankedIDs(
    for exercise: Exercise, among items: [Exercise], catalog: [Exercise],
    collection: ExerciseCollection?, families: [[String]] = ExerciseAlternatives.families
  ) -> [String] {
    guard let collection else { return [] }
    let originals = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
    func title(_ item: Exercise) -> String? {
      // A personal photo, rest time or note is harmless. A renamed or
      // repurposed exercise should not be treated as its former movement.
      guard let original = originals[item.id], original.name == item.name,
        original.metric == item.metric, original.equipment == item.equipment,
        original.target == item.target, original.category == item.category
      else { return nil }
      return collection.byID[item.id]?.name
    }
    guard let source = title(exercise) else { return [] }
    var available = [String: Exercise]()
    for item in items where item.id != exercise.id {
      if let name = title(item) { available[name] = item }
    }
    var result = [String]()
    for family in families where family.contains(source) {
      let matches = family.compactMap { available.removeValue(forKey: $0) }
      // Stable sorting preserves the curated order when the preferences tie.
      let ranked = matches.sorted { a, b in
        if (a.target == exercise.target) != (b.target == exercise.target) {
          return a.target == exercise.target
        }
        if (a.equipment == exercise.equipment) != (b.equipment == exercise.equipment) {
          return a.equipment != exercise.equipment
        }
        return a.metric == exercise.metric && b.metric != exercise.metric
      }
      result.append(contentsOf: ranked.map(\.id))
    }
    return result
  }
}
