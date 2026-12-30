import Foundation

// Wire fields follow https://developers.hevy.com/openapi.json. In particular,
// workout responses and routine responses have different creation envelopes.
struct HevyRecord: Decodable {
  struct ExerciseData: Decodable {
    struct Note: Decodable { let content: String }
    struct SetData: Decodable {
      struct Range: Decodable { let start, end: Int? }
      let index: Int?
      let type: SetType
      let weight_kg, distance_meters, rpe, custom_metric: Double?
      let reps, duration_seconds: Int?
      let rep_range: Range?

      func entry(_ item: Exercise, planned: Bool) throws -> Entry {
        guard custom_metric == nil,
          item.metric.weight || (weight_kg ?? 0) == 0,
          item.metric.distance || (distance_meters ?? 0) == 0,
          item.metric.repsRequired || (reps ?? 0) == 0,
          item.metric.timeRequired || (duration_seconds ?? 0) == 0
        else {
          throw TransferError(
            "“\(item.name)” includes a metric Setline cannot track in that exercise.")
        }
        // A Hevy rep count is already the total. Never apply the catalog's
        // per-side default to an imported number.
        var entry = Entry(
          kg: weight_kg ?? 0, reps: reps ?? 0, seconds: duration_seconds ?? 0,
          meters: distance_meters ?? 0, done: !planned, rpe: rpe)
        entry.type = type
        if item.metric.weight && entry.kg == 0 && (!planned || weight_kg == 0) {
          entry.zeroLoad = true
        }
        if let range = rep_range, range.start != nil || range.end != nil {
          guard planned, let low = range.start, let high = range.end, high > low else {
            throw TransferError("Check the rep range for “\(item.name)” in Hevy.")
          }
          entry.repRange = RepRange(low: low, high: high)
        }
        guard entry.inRange, planned || entry.valid(for: item.metric) else {
          throw TransferError("Check the set values for “\(item.name)” in Hevy.")
        }
        return entry
      }
    }
    let index: Int?
    let exercise_template_id: String
    let superset_id, rest_seconds: Int?
    let notes: String?
    let pinned_notes: [Note]?
    let sets: [SetData]

    var noteList: NoteList? {
      let separate = pinned_notes?.compactMap { $0.content.nonBlank } ?? []
      return NoteList(separate.isEmpty ? [notes?.nonBlank].compactMap { $0 } : separate).nonBlank
    }
  }

  let id: String
  let title: String
  let notes, description, start_time, end_time, routine_id: String?
  let exercises: [ExerciseData]

  struct Identity: Hashable {
    let title: String
    let start: String?
    init(_ name: String, _ date: Date? = nil) {
      title = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      start = date?.ISO8601Format()
    }
  }
  struct Transfer {
    let identity: Identity
    let title: String
    let blocks: [Block]
    let note: String?
    var workoutID: UUID?
    var end: Date?
  }
  static func transfers(from pack: SetlinePack) -> [Transfer] {
    pack.routines.map {
      Transfer(
        identity: Identity($0.name), title: $0.name, blocks: $0.blocks, note: $0.instructions)
    }
      + pack.workouts.map {
        Transfer(
          identity: Identity($0.displayName, $0.start), title: $0.displayName, blocks: $0.blocks,
          note: $0.note, workoutID: $0.id, end: $0.end)
      }
  }
  func date(_ raw: String?) throws -> Date {
    guard let raw,
      let date = (try? Date(raw, strategy: .iso8601))
        ?? (try? Date(raw, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    else { throw TransferError("Check the date of “\(title)” in Hevy.") }
    return date
  }
  func identity(_ scope: HevyClient.Scope) throws -> Identity {
    try Identity(title, scope == .workouts ? date(start_time) : nil)
  }
  static func confirmed(_ data: Data, scope: HevyClient.Scope) -> Bool {
    struct Created: Decodable { let id: String }
    struct Response: Decodable {
      let routine: Created?
      let workout: [Created]?
    }
    guard let receipt = try? JSONDecoder().decode(Response.self, from: data) else { return false }
    if scope == .routines { return receipt.routine?.id.nonBlank != nil }
    return receipt.workout?.count == 1 && receipt.workout?.first?.id.nonBlank != nil
  }
}

struct HevyTemplate: Decodable {
  let id, title, type: String
  let equipment, primary_muscle_group: String?
  let is_custom: Bool?

  var metric: Metric? {
    switch type {
    case "weight_reps", "bodyweight_reps", "bodyweight_assisted_reps": return .weightReps
    case "reps_only": return .reps
    case "duration": return .time
    case "weight_duration": return .weightTime
    case "distance_duration": return .distanceTime
    case "short_distance_weight": return .weightDistance
    default: return nil
    }
  }
  func accepts(_ mode: Metric) -> Bool {
    mode == metric || (type == "bodyweight_reps" && mode == .reps)
  }

  // The API returns account-specific IDs for custom exercises. Reuse those IDs
  // on subsequent transfers instead of matching against the changed display name.
  var localID: String { "hevy-" + id }

  func customExercise() throws -> Exercise {
    guard let metric, title.nonBlank != nil else {
      throw TransferError("Hevy’s “\(title)” tracking type isn’t supported.")
    }
    var item = Exercise.fromTitle(title, metric: metric)
    item.name = title
    item.id = localID
    if let key = primary_muscle_group {
      let muscle =
        [
          "quadriceps": "Quads", "abdominals": "Abs", "cardio": "Full body",
          "other": "Full body",
        ][key] ?? key.replacingOccurrences(of: "_", with: " ").capitalized
      if let label = Exercise.muscles.first(where: { $0.matchKey == muscle.matchKey }) {
        item.target = label
      }
      switch key {
      case "quadriceps", "hamstrings", "calves", "glutes", "abductors", "adductors":
        item.category = "Legs"
      case "biceps", "forearms", "lats", "upper_back", "traps", "lower_back": item.category = "Pull"
      case "abdominals": item.category = "Core"
      case "cardio": item.category = "Conditioning"
      default: break
      }
    }
    if let equipment, equipment != "other" {
      item.equipment =
        equipment == "none"
        ? "Bodyweight" : equipment.replacingOccurrences(of: "_", with: " ").capitalized
    }
    guard item.isPortable else { throw TransferError("Check the Hevy template for “\(title)”.") }
    return item
  }
}

struct HevyMapping {
  private let templates: [String: HevyTemplate]
  private let library: [String: Exercise]
  private let byTitle: [String: [HevyTemplate]]
  private let byAlias: [String: [Exercise]]

  init(templates: [HevyTemplate], library: [Exercise]) throws {
    self.templates = Dictionary(templates.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    guard self.templates.count == templates.count else {
      throw TransferError("Hevy returned duplicate exercise IDs. Refresh the list and try again.")
    }
    self.library = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    byTitle = Dictionary(grouping: templates, by: { $0.title.matchKey })
    var aliases = [String: [Exercise]]()
    for item in library {
      for key in Set(([item.name] + item.aliases).map(\.matchKey)) where !key.isEmpty {
        aliases[key, default: []].append(item)
      }
    }
    byAlias = aliases
  }

  // The bundled 451-movement collection carries the corresponding Hevy name
  // in the name or aliases. Never fuzzy-match a different piece of equipment.
  private func resolvedID(_ remote: HevyTemplate) throws -> String? {
    if let item = library[remote.localID], remote.accepts(item.metric) { return item.id }
    let key = remote.title.matchKey
    let candidates = (byAlias[key] ?? []).filter { remote.accepts($0.metric) }
    if let one = candidates.first, candidates.count == 1 { return one.id }
    if candidates.count > 1 {
      if key == "goblet squat",
        let dumbbell = candidates.first(where: { $0.id == "dumbbell-goblet-squat" })
      {
        return dumbbell.id
      }
      let exact = candidates.filter { $0.name.matchKey == key }
      if exact.count == 1 { return exact[0].id }
      throw TransferError("Several exercises match “\(remote.title)”. Give them distinct names.")
    }
    if remote.is_custom != true, let known = Exercise.foreignID(remote.title),
      let item = library[known], remote.accepts(item.metric)
    {
      return known
    }
    return nil
  }

  private func template(for item: Exercise) throws -> HevyTemplate {
    if item.id.hasPrefix("hevy-"), let remote = templates[String(item.id.dropFirst(5))],
      remote.accepts(item.metric)
    {
      return remote
    }
    let current = library[item.id] ?? item
    let names = Set(([current.name, item.name] + current.aliases + item.aliases).map(\.matchKey))
    let choices = try names.flatMap { byTitle[$0] ?? [] }.filter { remote in
      guard remote.accepts(item.metric) else { return false }
      if let local = try resolvedID(remote) { return local == item.id }
      return remote.title.matchKey == item.name.matchKey
    }
    guard choices.count == 1, let choice = choices.first else {
      let issue = choices.isEmpty ? "No exact Hevy match" : "Multiple Hevy matches"
      throw TransferError(
        "\(issue) for “\(item.name)”. Check the exercise name and tracking type or leave out that item."
      )
    }
    return choice
  }

  func unpack(_ records: [HevyRecord], scope: HevyClient.Scope) throws -> SetlinePack {
    let planned = scope == .routines
    var pack = SetlinePack()
    var exercises = [String: Exercise]()
    for record in records {
      guard !record.exercises.isEmpty else {
        throw TransferError("“\(record.title)” has no exercises.")
      }
      var groups = [Int: UUID]()
      var blocks = [Block]()
      for source in record.exercises {
        guard let remote = templates[source.exercise_template_id] else {
          throw TransferError("An exercise in “\(record.title)” is no longer in your Hevy library.")
        }
        let localID = try resolvedID(remote)
        var item = try localID.flatMap { library[$0] } ?? remote.customExercise()
        if let saved = exercises[item.id] { item = saved }
        if planned, let rest = source.rest_seconds, (1...3600).contains(rest),
          item.restSeconds == nil
        {
          item.restSeconds = rest
        }
        exercises[item.id] = item
        var group: UUID?
        if let key = source.superset_id {
          group = groups[key] ?? UUID()
          groups[key] = group
        }
        let sets = try source.sets.map { try $0.entry(item, planned: planned) }
        guard !sets.isEmpty else {
          throw TransferError("“\(item.name)” has no sets in “\(record.title)”.")
        }
        if planned, let notes = source.noteList {
          var combined = pack.cues[item.id] ?? NoteList()
          for text in notes.texts where !combined.texts.contains(text) {
            _ = combined.add(.init(text))
          }
          pack.cues[item.id] = combined
        }
        blocks.append(
          Block(
            exercise: item, sets: sets, note: planned ? nil : source.noteList, supersetID: group))
      }
      let id = UUID(uuidString: record.id) ?? UUID()
      if planned {
        pack.routines.append(
          Routine(id: id, name: record.title, blocks: blocks, instructions: record.notes?.nonBlank))
      } else {
        pack.workouts.append(
          Session(
            id: id, start: try record.date(record.start_time),
            end: try record.date(record.end_time), name: record.title, blocks: blocks,
            note: record.description?.nonBlank,
            routineID: record.routine_id.flatMap(UUID.init(uuidString:))))
      }
    }
    pack.exercises = exercises.values.sorted { $0.id < $1.id }
    try pack.validate()
    return pack
  }

  private func setPayload(_ entry: Entry, exercise: Exercise, planned: Bool) throws -> [String: Any]
  {
    let metric = exercise.metric
    guard entry.meters.rounded() == entry.meters else {
      throw TransferError("Hevy requires whole meters for “\(exercise.name)”.")
    }
    var set: [String: Any] = [
      "type": entry.type.rawValue, "weight_kg": NSNull(), "reps": NSNull(),
      "distance_meters": NSNull(), "duration_seconds": NSNull(), "custom_metric": NSNull(),
    ]
    if metric.weight, entry.kg > 0 || entry.zeroLoad == true { set["weight_kg"] = entry.kg }
    if metric.distance, entry.meters > 0 { set["distance_meters"] = Int(entry.meters) }
    if metric.timeRequired, entry.seconds > 0 { set["duration_seconds"] = entry.seconds }
    if planned, let range = entry.repRange {
      let factor = entry.countsPerSide ? 2 : 1
      set["rep_range"] = ["start": range.low * factor, "end": range.high * factor]
    } else if metric.repsRequired, entry.reps > 0 {
      set["reps"] = entry.totalReps
    }
    if !planned, let rpe = entry.rpe {
      guard [6.0, 7, 7.5, 8, 8.5, 9, 9.5, 10].contains(rpe) else {
        throw TransferError(
          "Hevy doesn’t support RPE \(rpe) for “\(exercise.name)”. Use a Setline file to keep it.")
      }
      set["rpe"] = rpe
    }
    return set
  }

  func encode(_ item: HevyRecord.Transfer) throws -> Data {
    let planned = item.workoutID == nil
    var groups = [UUID: Int]()
    let exercises: [[String: Any]] = try item.blocks.map { block in
      let remote = try template(for: block.exercise)
      var exercise: [String: Any] = [
        "exercise_template_id": remote.id, "superset_id": NSNull(),
        "sets": try block.sets.map {
          try setPayload($0, exercise: block.exercise, planned: planned)
        },
      ]
      if let id = block.supersetID {
        if groups[id] == nil { groups[id] = groups.count }
        exercise["superset_id"] = groups[id]
      }
      if planned {
        let rest = (library[block.exercise.id] ?? block.exercise).restSeconds
        exercise["rest_seconds"] = rest as Any? ?? NSNull()
      } else if let notes = block.note?.nonBlank {
        guard notes.texts.allSatisfy({ $0.utf16.count <= 10_000 }) else {
          throw TransferError(
            "Shorten the notes for “\(block.exercise.name)” before sending to Hevy.")
        }
        exercise["pinned_notes"] = notes.texts.map { ["content": $0] }
      }
      return exercise
    }
    var body: [String: Any] = ["title": item.title, "exercises": exercises]
    if planned {
      body["folder_id"] = NSNull()
      body["notes"] = item.note?.nonBlank ?? ""
    } else {
      guard let start = item.identity.start, let end = item.end else {
        throw TransferError("Complete “\(item.title)” before exporting.")
      }
      body["is_private"] = true
      body["start_time"] = start
      body["end_time"] = end.ISO8601Format()
      body["description"] = item.note?.nonBlank ?? ""
    }
    return try JSONSerialization.data(withJSONObject: [planned ? "routine" : "workout": body])
  }
}
