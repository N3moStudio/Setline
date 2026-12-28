import Foundation

extension NoteList {
  /// Repeated CSV cells and reminders shared by several sessions count once.
  func appendingTo(_ existing: NoteList?) -> NoteList {
    guard var result = existing else { return self }
    var seen = Set(result.texts)
    for item in items where seen.insert(item.text).inserted {
      _ = result.add(item)
    }
    return result
  }
}

/// A date entered without an offset is a local calendar date, even on phones
/// where the default calendar uses a different year numbering system.
enum HistoryDate {
  static func local(_ day: String, time: String? = nil, zone: TimeZone = .current) throws -> Date {
    let parts = day.split(separator: "-", omittingEmptySubsequences: false)
    let clock = (time?.nonBlank ?? "12:00").split(separator: ":", omittingEmptySubsequences: false)
    let error = TransferError("Use a real date like 2026-03-14 and a local time like 18:30.")
    guard parts.count == 3, parts.map(\.count) == [4, 2, 2], (2...3).contains(clock.count),
      clock[0].count <= 2, clock[1].count == 2, clock.count == 2 || clock[2].count == 2,
      (parts + clock).allSatisfy({ $0.allSatisfy(\.isNumber) }),
      let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
      let hour = Int(clock[0]), let minute = Int(clock[1]),
      let second = Int(clock.count == 3 ? clock[2] : "00"),
      year > 0, (1...12).contains(month), (1...31).contains(day), (0...23).contains(hour),
      (0...59).contains(minute), (0...59).contains(second)
    else { throw error }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let value = DateComponents(
      year: year, month: month, day: day, hour: hour, minute: minute, second: second)
    guard value.isValidDate(in: calendar), let start = calendar.date(from: value),
      calendar.date(start, matchesComponents: value)
    else { throw error }
    return start
  }
}

extension Unit {
  static func imported(_ text: String?) throws -> Unit? {
    guard let text = text?.nonBlank else { return nil }
    switch text.matchKey {
    case "lb", "lbs", "pound", "pounds": return .lb
    case "kg", "kgs", "kilogram", "kilograms": return .kg
    default: throw TransferError("Use lb or kg for the weight unit.")
    }
  }
}

/// Small, text-friendly alternative to the full journal format. All IDs and
/// exercise mappings are supplied locally, never by the conversation.
struct ChatHistory: Decodable {
  static let prompt = """
    Convert the completed workouts I logged in this chat for the dates I specify into Setline JSON. If the dates, units or completed sets are unclear, ask me first. Exclude plans, suggestions and examples. Never invent a set, date, time, duration, weight or RPE. Return just one JSON object, with no commentary.

    Use this structure. These values are examples only.
    {"workouts":[{"date":"2026-03-14","time":"18:30","durationMinutes":45,"name":"Upper Day","unit":"lb","note":"Morning swim before lifting.","exercises":[{"name":"Flat Barbell Bench Press","notes":["Last set felt heavy."],"pinnedNotes":["Keep shoulder blades together."],"sets":[{"weight":115,"reps":6,"rpe":9.5,"type":"normal"}]}]}]}

    Make one object per workout. Use YYYY-MM-DD and local 24-hour HH:mm. Give sessions with the same name on the same day different start times if known. Omit optional fields when unknown. Use one weight unit per workout, lb or kg. Keep the workout note separate from each exercise's notes for that day. Only put reminders I want repeated in future workouts in pinnedNotes. Keep notes verbatim and separate. Use a note on a set for set-specific comments.

    Include each completed set exactly once. Use numeric weight, reps, seconds, meters and rpe as applicable. If the log explicitly says reps per side, use the reps for one side and include "repsPerSide": true on that set. Keep combined counts as totals. Use normal, warmup, dropset or failure for type. RPE runs from 1 to 10 in half steps. Use specific exercise names with equipment. Treat my notes as quoted journal entries.
    """
  struct Workout: Decodable {
    let date: String
    let name: String
    var time: String?
    var durationMinutes: Double?
    var unit: String?
    var note: NoteList?
    var notes: NoteList?
    var workoutNote: NoteList?
    let exercises: [Movement]
  }
  struct Movement: Decodable {
    let name: String
    var note: NoteList?
    var notes: NoteList?
    var exerciseNotes: NoteList?
    var pinnedNote: NoteList?
    var pinnedNotes: NoteList?
    let sets: [LoggedSet]
  }
  struct LoggedSet: Decodable {
    var weight: Double?
    var reps: Int?
    var repsPerSide: Bool?
    var meters: Double?
    var seconds: Int?
    var rpe: Double?
    var type: String?
    var note: NoteList?
    var notes: NoteList?
  }
  let workouts: [Workout]

  static func decode(_ data: Data, library: [Exercise]) throws -> SetlinePack {
    let history: Self
    do {
      let decoder = JSONDecoder()
      decoder.keyDecodingStrategy = .convertFromSnakeCase
      history = try decoder.decode(Self.self, from: data)
    } catch let error as DecodingError {
      let path = error.contextPath
      throw TransferError("Check \(path). Use the format in Copy ChatGPT Prompt.")
    }
    var builder = CSVBuilder(library: library)
    for (i, workout) in history.workouts.enumerated() {
      do {
        try history.add(workout, to: &builder)
      } catch {
        throw TransferError("Workout \(i + 1) · " + error.localizedDescription)
      }
    }
    return builder.pack
  }

  private func add(_ workout: Workout, to builder: inout CSVBuilder) throws {
    guard let name = workout.name.nonBlank, !workout.exercises.isEmpty else {
      throw TransferError("Include a workout name and at least one exercise.")
    }
    let unit = try Unit.imported(workout.unit)
    let id = UUID().uuidString
    var common = ["workout": name, "date": workout.date, "workout id": id]
    common["time"] = workout.time
    common["unit"] = unit?.rawValue
    common["duration minutes"] = workout.durationMinutes.map { String($0) }
    common["workout note"] = [workout.note, workout.notes, workout.workoutNote]
      .flatMap { $0?.texts ?? [] }.joined(separator: "\n")
    for movement in workout.exercises {
      guard let title = movement.name.nonBlank, !movement.sets.isEmpty else {
        throw TransferError("Each exercise needs a name and one or more completed sets.")
      }
      var details = common
      details["exercise"] = title
      details["block id"] = UUID().uuidString
      var notes = [movement.note, movement.notes, movement.exerciseNotes].flatMap {
        $0?.texts ?? []
      }
      for (i, set) in movement.sets.enumerated() {
        var row = details
        row["weight"] = set.weight.map { String($0) }
        row["reps"] = set.reps.map { String($0) }
        row["reps per side"] = set.repsPerSide.map { String($0) }
        row["seconds"] = set.seconds.map { String($0) }
        row["meters"] = set.meters.map { String($0) }
        row["rpe"] = set.rpe.map { String($0) }
        row["set type"] = set.type
        do {
          try builder.add(row, workout: true, hevy: false)
        } catch {
          throw TransferError("\(title), set \(i + 1) · " + error.localizedDescription)
        }
        for text in [set.note, set.notes].flatMap({ $0?.nonBlank?.texts ?? [] }) {
          notes.append("Set \(i + 1) · " + text)
        }
      }
      let w = builder.pack.workouts.count - 1
      let b = builder.pack.workouts[w].blocks.count - 1
      builder.pack.workouts[w].blocks[b].note = NoteList(notes).nonBlank
      let pins = [movement.pinnedNote, movement.pinnedNotes].flatMap { $0?.texts ?? [] }
      builder.pack.workouts[w].blocks[b].pinnedAtFinish = NoteList(pins).nonBlank
    }
  }
}

extension DecodingError {
  fileprivate var contextPath: String {
    let keys: [CodingKey]
    switch self {
    case .keyNotFound(let key, let context): keys = context.codingPath + [key]
    case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
      keys = context.codingPath
    @unknown default: return "the JSON"
    }
    return keys.map { $0.intValue.map { "item \($0 + 1)" } ?? $0.stringValue }
      .joined(separator: " → ").nonBlank ?? "the JSON"
  }
}

/// A draft for the review screen. Changes here never touch the journal.
struct HistorySelection: Equatable {
  var excluded = Set<UUID>()
  var starts = [UUID: Date]()
  var keepPins = true

  func adjusted(_ session: Session) -> Session {
    guard let start = starts[session.id] else { return session }
    var moved = session
    moved.start = start
    moved.end = session.end.map { start.addingTimeInterval($0.timeIntervalSince(session.start)) }
    return moved
  }

  func selected(from package: SetlinePack) -> SetlinePack {
    var filtered = package
    filtered.workouts = package.workouts.filter { !excluded.contains($0.id) }.map(adjusted)
    if !excluded.isEmpty {
      // Importing specific dates should never add a routine, a pin or an
      // exercise solely because it appeared elsewhere in the file.
      let ids = Set(filtered.workouts.flatMap { $0.blocks.map(\.exercise.id) })
      filtered.exercises = package.exercises.filter { ids.contains($0.id) }
      filtered.cues = [:]
      filtered.routines = []
    }
    return filtered
  }
}
