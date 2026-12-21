import Foundation

struct Entry: Identifiable, Codable, Equatable {
  var id = UUID()
  var kg = 0.0
  var reps = 0
  var seconds = 0
  var meters = 0.0
  var done = false
  var warmup = false

  func valid(for metric: Metric) -> Bool {
    kg.isFinite && meters.isFinite && kg >= 0 && reps >= 0 && seconds >= 0 && meters >= 0
      && (!metric.repsRequired || reps > 0)
      && (!metric.timeRequired || seconds > 0)
      && (!metric.distance || meters > 0)
      && (!metric.weight || kg > 0)
  }
  func next() -> Self {
    var copy = self
    copy.id = UUID()
    copy.done = false
    return copy
  }
  var estimatedMax: Double {
    reps <= 1 ? kg : kg * (1 + Double(reps) / 30)
  }
}

struct Block: Identifiable, Codable, Equatable {
  var id = UUID()
  var exercise: Exercise
  var sets = [Entry()]
  var work: [Entry] { sets.filter { $0.done && !$0.warmup && $0.valid(for: exercise.metric) } }
}
struct Session: Identifiable, Codable, Equatable {
  var id = UUID()
  var start = Date()
  var end: Date?
  var name = "Quick Workout"
  var blocks = [Block]()
  var completed: Int { blocks.flatMap(\.sets).filter(\.done).count }
  func repeated(at date: Date) -> Self {
    var copy = Session(start: date, name: name)
    copy.blocks = blocks.map { Block(exercise: $0.exercise, sets: $0.sets.map { $0.next() }) }
    return copy
  }
}
struct Measurement: Identifiable, Codable, Equatable {
  var id = UUID()
  var when = Date()
  var kind: String
  var value: Double
  static let kinds = [
    "Body Weight", "Body Fat %", "Neck", "Chest", "Waist", "Hips", "Left Arm", "Right Arm",
    "Left Thigh", "Right Thigh", "Left Calf", "Right Calf",
  ]
}

struct Journal: Codable, Equatable {
  var history = [Session]()
  var current: Session?
  var settings = Settings()
  var measurements = [Measurement]()
  var overrides = [String: Exercise]()
  var notes = [String: String]()
  var photos = [String]()
  var restUntil: Date?
  var scheduled = [Session]()
  func library(_ bundled: [Exercise]) -> [Exercise] {
    let base = bundled.filter { overrides[$0.id] == nil }
    return (base + Array(overrides.values)).sorted {
      $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
  }
  mutating func saveExercise(_ exercise: Exercise) {
    overrides[exercise.id] = exercise
  }
  mutating func mark(_ block: UUID, _ id: UUID, now: Date = .now) {
    guard var session = current, let i = session.blocks.firstIndex(where: { $0.id == block }),
      let j = session.blocks[i].sets.firstIndex(where: { $0.id == id })
    else { return }
    let entry = session.blocks[i].sets[j]
    guard entry.valid(for: session.blocks[i].exercise.metric) || entry.done else { return }
    session.blocks[i].sets[j].done.toggle()
    current = session
    restUntil =
      !entry.done && settings.timer && settings.startRest
      ? now.addingTimeInterval(Double(entry.warmup ? settings.warmup : settings.rest)) : nil
  }
  @discardableResult mutating func finish(at end: Date = .now) -> Bool {
    guard var session = current else { return false }
    session.blocks = session.blocks.compactMap { item in
      var block = item
      block.sets = item.sets.filter { $0.done && $0.valid(for: item.exercise.metric) }
      return block.sets.isEmpty ? nil : block
    }
    guard !session.blocks.isEmpty else { return false }
    session.end = end
    history.insert(session, at: 0)
    current = nil
    restUntil = nil
    return true
  }
  func weekStats(now: Date = .now, calendar: Calendar = .current) -> (count: Int, streak: Int) {
    guard let today = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return (0, 0) }
    let weeks = history.compactMap { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start }
    let seen = Set(weeks)
    var currentWeek = today
    if !seen.contains(today), let last = calendar.date(byAdding: .weekOfYear, value: -1, to: today)
    {
      currentWeek = last
    }
    var streak = 0
    while seen.contains(currentWeek) {
      streak += 1
      guard let older = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeek) else {
        break
      }
      currentWeek = older
    }
    return (weeks.filter { $0 == today }.count, streak)
  }
  func bests(_ id: String) -> [Int: Double] {
    var best = [Int: Double]()
    for item in history.flatMap(\.blocks)
    where item.exercise.id == id && item.exercise.metric == .weightReps {
      for s in item.work { best[s.reps] = max(best[s.reps, default: 0], s.kg) }
    }
    return best
  }
  func weightStats(_ id: String) -> (estimated: Double, top: Double, count: Int) {
    let sessions = history.filter { $0.blocks.contains { $0.exercise.id == id } }
    let entries = sessions.flatMap(\.blocks).filter {
      $0.exercise.id == id && $0.exercise.metric == .weightReps
    }.flatMap(\.work)
    return (entries.map(\.estimatedMax).max() ?? 0, entries.map(\.kg).max() ?? 0, sessions.count)
  }
  var csv: String {
    func escape(_ text: String) -> String {
      let safe =
        ["=", "+", "-", "@"].contains(
          String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)))
        ? "'" + text : text
      return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
    var rows = ["Start,Workout,Exercise,Set,Warmup,kg,Reps,Seconds,Meters"]
    for session in history {
      for block in session.blocks {
        for (n, s) in block.sets.enumerated() {
          let fields = [
            session.start.ISO8601Format(), escape(session.name), escape(block.exercise.name),
            String(n + 1), String(s.warmup), String(s.kg), String(s.reps), String(s.seconds),
            String(s.meters),
          ]
          rows.append(fields.joined(separator: ","))
        }
      }
    }
    return rows.joined(separator: "\r\n") + "\r\n"
  }
}

struct PlateLoad {
  var plates = [Double: Int]()
  var unloaded = 0.0
  static func calculate(total: Double, bar: Double, unit: Unit) -> Self? {
    guard bar >= 0, total >= bar, total <= 1_000_000 else { return nil }
    let sizes: [Double] = unit == .kg ? [25, 20, 15, 10, 5, 2.5, 1.25] : [45, 35, 25, 10, 5, 2.5]
    var left = (total - bar) / 2
    var result = Self()
    for size in sizes where size <= left {
      result.plates[size] = Int(left / size)
      left = left.truncatingRemainder(dividingBy: size)
    }
    result.unloaded = left * 2
    return result
  }
}
