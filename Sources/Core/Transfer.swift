import Foundation

struct TransferError: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

/// Shareable subsets of a journal. Settings, body measurements, photos and
/// in-progress workouts never enter these files.
struct SetlinePack: Codable, Equatable {
  var format = "Setline"
  var version = 1
  var exercises = [Exercise]()
  var routines = [Routine]()
  var workouts = [Session]()
  var cues = [String: NoteList]()

  static func export(
    _ journal: Journal, exercises: [Exercise] = [], routines: [Routine] = [],
    workouts: [Session] = [], includeNotes: Bool = false
  ) -> Self {
    var pack = Self()
    pack.routines = routines
    pack.workouts = workouts
    var ids = Set<String>()
    let shared = exercises + routines.flatMap { $0.blocks.map(\.exercise) }
    for item in shared + workouts.flatMap({ $0.blocks.map(\.exercise) })
    where ids.insert(item.id).inserted {
      pack.exercises.append(journal.overrides[item.id] ?? item)
    }
    if includeNotes {
      let allowed = Set(shared.map(\.id))
      pack.cues = journal.notes.filter { allowed.contains($0.key) && $0.value.nonBlank != nil }
    } else {
      for i in pack.routines.indices { pack.routines[i].instructions = nil }
      for i in pack.workouts.indices {
        pack.workouts[i].note = nil
        for j in pack.workouts[i].blocks.indices {
          pack.workouts[i].blocks[j].note = nil
          pack.workouts[i].blocks[j].pinnedAtFinish = nil
        }
      }
    }
    return pack
  }

  /// Keep a routine transfer independent of workout history and unrelated library data.
  func routineSubset(into journal: Journal, excluding: Set<UUID> = []) -> Self {
    var ids = Set(journal.routines.map(\.id))
    var names = Set(journal.routines.map { $0.name.matchKey })
    let chosen = routines.filter { routine in
      guard !excluding.contains(routine.id), !ids.contains(routine.id),
        !names.contains(routine.name.matchKey)
      else { return false }
      ids.insert(routine.id)
      names.insert(routine.name.matchKey)
      return true
    }
    let needed = Set(chosen.flatMap { $0.blocks.map(\.exercise.id) })
    var subset = self
    subset.routines = chosen
    subset.workouts = []
    subset.exercises = exercises.filter { needed.contains($0.id) }
    subset.cues = cues.filter { needed.contains($0.key) }
    return subset
  }

  func encoded() throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(self)
  }

  static func read(_ data: Data, library: [Exercise]) throws -> Self {
    guard data.count <= 32 * 1024 * 1024 else {
      throw TransferError("Choose a file of 32 MB or less, or split it into smaller exports.")
    }
    guard
      var text = String(data: data, encoding: .utf8)?.trimmingCharacters(
        in: CharacterSet(charactersIn: "\u{feff}")
      ).nonBlank
    else {
      throw TransferError("Choose a nonempty UTF-8 CSV or Setline JSON file.")
    }
    if text.hasPrefix("```") && text.hasSuffix("```"),
      let breakAt = text.firstIndex(where: \.isNewline)
    {
      text = String(text[breakAt...].dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    if text.first == "{" || text.first == "[" {
      let bytes = Data(text.utf8)
      let package: SetlinePack
      if let full = try? JSONDecoder().decode(Self.self, from: bytes) {
        package = full
      } else {
        let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any]
        if object?["journal"] != nil {
          throw TransferError(
            "That’s a full journal backup. Open Backup and Restore in Settings to restore it.")
        }
        if object?["routines"] != nil, object?["format"] == nil {
          guard object?.count == 1 else {
            throw TransferError("Keep routines in their own JSON file. Use the routines example.")
          }
          package = try RoutineImport.decode(bytes, library: library)
        } else if object?["workouts"] != nil, object?["format"] == nil {
          package = try ChatHistory.decode(bytes, library: library)
        } else {
          throw TransferError("Use Setline JSON or the routines or workout history example.")
        }
      }
      try package.validate()
      return package
    }
    let package = try SetlineCSV.parse(text, library: library)
    try package.validate()
    return package
  }

  func validate() throws {
    guard format == "Setline", version == 1 else {
      throw TransferError("Unsupported Setline file version.")
    }
    guard !exercises.isEmpty || !workouts.isEmpty || !routines.isEmpty else {
      throw TransferError("The file has no items to import.")
    }
    let ids = Set(exercises.map(\.id))
    guard ids.count == exercises.count, exercises.allSatisfy(\.isPortable),
      Set(cues.keys).isSubset(of: ids)
    else {
      throw TransferError("Check for duplicate exercise IDs, missing fields or invalid categories.")
    }
    let items = Journal(history: workouts, savedRoutines: routines)
    guard items.validForRestore,
      (workouts.flatMap(\.blocks) + routines.flatMap(\.blocks)).allSatisfy({
        ids.contains($0.exercise.id)
      })
    else {
      throw TransferError(
        "Some exercises, routines or sets are missing or invalid. No data was imported.")
    }
    for workout in workouts {
      guard workout.pausedAt == nil, workout.pausedSeconds == nil,
        let end = workout.end, end >= workout.start,
        abs(end.timeIntervalSince1970) < 253_402_300_800,
        abs(workout.start.timeIntervalSince1970) < 253_402_300_800,
        !workout.blocks.isEmpty,
        workout.blocks.allSatisfy({ !$0.sets.isEmpty && $0.sets.allSatisfy(\.done) })
      else {
        throw TransferError("Only completed workouts with valid dates and sets can be imported.")
      }
    }
  }
}

struct ImportPlan {
  var exercises = [Exercise]()
  var edited = [Exercise]()
  var routines = [Routine]()
  var workouts = [Session]()
  var cues = [String: NoteList]()
  var matched = 0
  var skipped = 0
  var pinnedCount: Int { cues.values.reduce(0) { $0 + $1.items.count } }
  var workoutNotes: Int { workouts.filter { $0.note?.nonBlank != nil }.count }
  var exerciseNotes: Int {
    workouts.flatMap(\.blocks).reduce(0) { $0 + ($1.note?.nonBlank?.items.count ?? 0) }
  }
  var changes: Int {
    exercises.count + edited.count + routines.count + workouts.count + pinnedCount
  }

  init(
    _ incoming: SetlinePack, into journal: Journal, catalog: [Exercise],
    updateMatches: Bool = false,
    selection: HistorySelection = HistorySelection()
  ) throws {
    try incoming.validate()
    let package = selection.selected(from: incoming)
    let library = journal.library(catalog)
    var byID = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
    var names = Dictionary(
      library.map { ($0.name.matchKey, $0.id) }, uniquingKeysWith: { a, _ in a })
    var mapped = [String: Exercise]()
    for incoming in package.exercises {
      var item = incoming
      if let existing = byID[item.id] {
        if existing != item && updateMatches {
          if let other = names[item.name.matchKey], other != item.id {
            throw TransferError(
              "Another exercise already uses “\(item.name)”. Turn off updates or change the name.")
          }
          if existing.name != item.name && !item.aliases.contains(existing.name) {
            item.aliases.append(existing.name)
          }
          names[existing.name.matchKey] = nil
          names[item.name.matchKey] = item.id
          byID[item.id] = item
          if existing != item { edited.append(item) } else { matched += 1 }
        } else {
          item = existing
          matched += 1
        }
      } else if let id = names[item.name.matchKey], let existing = byID[id] {
        if existing.metric != item.metric {
          throw TransferError(
            "“\(item.name)” already exists with a different tracking mode. Rename it before importing."
          )
        }
        item = existing
        matched += 1
      } else {
        if item.artwork == nil && !catalog.contains(where: { $0.id == item.id }) {
          item.artwork =
            catalog.first { $0.category == item.category && $0.equipment == item.equipment }?.id
            ?? catalog.first { $0.category == item.category }?.id
        }
        byID[item.id] = item
        names[item.name.matchKey] = item.id
        exercises.append(item)
      }
      if let rest = incoming.restSeconds, item.restSeconds == nil {
        item.restSeconds = rest
        byID[item.id] = item
        edited.append(item)
      }
      mapped[incoming.id] = item
      if selection.keepPins, let cue = package.cues[incoming.id]?.nonBlank,
        journal.notes[item.id]?.nonBlank == nil, cues[item.id] == nil
      {
        cues[item.id] = cue
      }
    }
    var routineIDs = Set(journal.routines.map(\.id))
    var routineNames = Dictionary(
      journal.routines.map { ($0.name.matchKey, $0.id) }, uniquingKeysWith: { a, _ in a })
    var routineMapping = [UUID: UUID]()
    for var routine in package.routines {
      if routineIDs.contains(routine.id) {
        skipped += 1
        continue
      }
      if let existing = routineNames[routine.name.matchKey] {
        routineMapping[routine.id] = existing
        skipped += 1
        continue
      }
      for i in routine.blocks.indices {
        let e = routine.blocks[i].exercise
        guard let local = mapped[e.id], e.metric == local.metric else {
          throw TransferError(
            "The tracking mode for “\(e.name)” doesn’t match the routine. Check this exercise before importing."
          )
        }
        routine.blocks[i].exercise = local
      }
      routineIDs.insert(routine.id)
      routineNames[routine.name.matchKey] = routine.id
      routines.append(routine)
    }
    var existing = Set(
      (journal.history + journal.scheduled + [journal.current].compactMap { $0 }).map(\.id))
    var dates = Set(journal.history.map { $0.name.matchKey + "|" + $0.start.ISO8601Format() })
    for var workout in package.workouts {
      let stamp = workout.name.matchKey + "|" + workout.start.ISO8601Format()
      if !existing.insert(workout.id).inserted || !dates.insert(stamp).inserted {
        skipped += 1
        continue
      }
      if let id = workout.routineID, let local = routineMapping[id] { workout.routineID = local }
      for i in workout.blocks.indices {
        let id = workout.blocks[i].exercise.id
        if let target = mapped[id] { workout.blocks[i].exercise.id = target.id }
      }
      workouts.append(workout)
    }
    if selection.keepPins {
      // Only promote notes from workouts actually being added. Historical
      // snapshots are retained even if the user opts out of future reminders.
      var seen = [String: Set<String>]()
      for workout in workouts.sorted(by: { $0.start > $1.start }) {
        for block in workout.blocks {
          guard let pins = block.pinnedAtFinish?.nonBlank else { continue }
          let id = block.exercise.id
          if seen[id] == nil {
            seen[id] = Set((journal.notes[id]?.nonBlank?.texts ?? []) + (cues[id]?.texts ?? []))
          }
          for text in pins.texts where seen[id, default: []].insert(text).inserted {
            _ = cues[id, default: NoteList()].add(.init(text))
          }
        }
      }
    }
  }

  func applying(to journal: Journal) -> Journal {
    var result = journal
    for item in exercises + edited { result.saveExercise(item) }
    result.notes.merge(cues) { current, next in next.appendingTo(current.nonBlank) }
    result.routines.append(contentsOf: routines)
    if !workouts.isEmpty {
      result.history.append(contentsOf: workouts)
      result.history.sort { $0.start > $1.start }
    }
    return result
  }
}
