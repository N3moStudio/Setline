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
  var rest = 90
  var warmup = 60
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
