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
  var firstDay = 0
  var inches = true
  var weightStep = 2.5
  var timeStep = 15
  var stopAtTarget = false
  var showPlates = true
  var previousSetPreference: Bool? = nil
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
    if kind == "Body Weight" { return weight.rawValue }
    if kind == "Body Fat %" { return "%" }
    return inches ? "in" : "cm"
  }
  func storedValue(_ value: Double, kind: String, weight: Unit) -> Double {
    if kind == "Body Weight" { return weight.kilos(value) }
    if kind == "Body Fat %" { return value }
    return inches ? value * 2.54 : value
  }
  func displayed(_ item: Measurement, weight: Unit) -> Double {
    if item.kind == "Body Weight" { return weight.display(item.value) }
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
    let title, nameAndAliases, all, joined: String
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
    "machine-belt-squat", "seated-machine-leg-extension", "lying-machine-leg-curl",
    "forearm-front-plank", "seated-machine-chest-press", "flat-smith-machine-bench-press",
    "close-grip-barbell-bench-press", "decline-barbell-bench-press", "decline-dumbbell-bench-press",
  ]
  let items: [Exercise]
  private let entries: [IndexEntry]

  init(items: [Exercise] = [], history: [Session] = []) {
    var uses = [String: Int]()
    var latest = [String: Date]()
    for session in history {
      let ids = Set(session.blocks.filter { !$0.completedSets.isEmpty }.map(\.exercise.id))
      for id in ids {
        uses[id, default: 0] += 1
        latest[id] = max(latest[id] ?? .distantPast, session.start)
      }
    }
    self.items = items
    entries = items.map { item in
      let all = item.search
      return IndexEntry(
        title: item.name.matchKey,
        nameAndAliases: ([item.name] + item.aliases).joined(separator: " ").matchKey,
        all: all, joined: all.replacingOccurrences(of: " ", with: ""), sessions: uses[item.id] ?? 0,
        last: latest[item.id] ?? .distantPast,
        common: Self.basics.firstIndex(of: item.id) ?? Int.max)
    }
  }

  func results(for query: String) -> [Exercise] {
    let words = Exercise.tokens(query)
    guard !words.isEmpty else { return items }
    let phrase = words.joined(separator: " ")
    var matches: [(index: Int, quality: Int)] = []
    for (index, entry) in entries.enumerated() {
      guard words.allSatisfy({ entry.all.contains($0) || entry.joined.contains($0) }) else {
        continue
      }
      let direct = words.allSatisfy { entry.nameAndAliases.contains($0) }
      let quality = entry.title == phrase ? 0 : (direct ? 1 : 2)
      matches.append((index, quality))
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
