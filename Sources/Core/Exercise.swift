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
  static let groups = ["Push", "Pull", "Legs", "Core", "Conditioning"]

  static func tokens(_ string: String) -> [String] {
    string.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
      .lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
  }
  var search: String {
    Self.tokens(([name, target, equipment, category] + aliases).joined(separator: " ")).joined(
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
}
