import Foundation

enum TransferTarget: String, CaseIterable {
  case setline = "Setline"
  case hevy = "Hevy"
  case strong = "Strong CSV for Hevy"
  case codex = "Codex"
  case chat = "ChatGPT"
  case csv = "Spreadsheet"

  var parts: [TransferPart] {
    switch self {
    case .setline: return [.routines, .history, .changes, .library, .all]
    case .hevy, .chat: return [.routines, .history]
    case .strong, .codex: return [.history]
    case .csv: return [.history, .changes, .library]
    }
  }
}

enum TransferPart: String {
  case routines = "Routines"
  case history = "Workout history"
  case changes = "Custom & edited exercises"
  case library = "Exercise library"
  case all = "Library, routines & workouts"

  var noun: String {
    switch self {
    case .routines: return "routine"
    case .history: return "workout"
    case .changes, .library: return "exercise"
    case .all: return "item"
    }
  }

  func count(_ number: Int) -> String {
    "\(number) " + noun + (number == 1 ? "" : "s")
  }
}

/// A snapshot of the items being reviewed. Later changes to the journal cannot
/// enlarge a transfer, even if another workout finishes while Files is open.
struct TransferBatch {
  let part: TransferPart
  var routines: [Routine] = []
  var workouts: [Session] = []
  var exercises: [Exercise] = []
  var selected = Set<UUID>()
  var includeNotes = false

  init(
    _ part: TransferPart, routines: [Routine] = [], workouts: [Session] = [],
    exercises: [Exercise] = [], selectAll: Bool = false
  ) {
    self.part = part
    self.routines = (part == .routines || part == .all) ? routines : []
    self.workouts =
      (part == .history || part == .all) ? workouts.sorted { $0.start > $1.start } : []
    self.exercises = (part == .library || part == .changes || part == .all) ? exercises : []
    if selectAll || part == .all {
      selected = Set(self.routines.map(\.id) + self.workouts.map(\.id))
    }
  }

  var chosenRoutines: [Routine] { routines.filter { selected.contains($0.id) } }
  var chosenWorkouts: [Session] { workouts.filter { selected.contains($0.id) } }
  var count: Int { chosenRoutines.count + chosenWorkouts.count + exercises.count }
  var summary: String { part.count(count) }

  func visibleWorkouts(days: Int, now: Date = .now, calendar: Calendar = .current) -> [Session] {
    guard days > 0,
      let first = calendar.date(byAdding: .day, value: 1 - days, to: calendar.startOfDay(for: now))
    else { return workouts }
    return workouts.filter { $0.start >= first && $0.start <= now }
  }

  mutating func toggle(_ ids: Set<UUID>) {
    if ids.isSubset(of: selected) { selected.subtract(ids) } else { selected.formUnion(ids) }
    includeNotes = false
  }

  func pack(_ journal: Journal) -> SetlinePack {
    SetlinePack.export(
      journal, exercises: exercises, routines: chosenRoutines, workouts: chosenWorkouts,
      includeNotes: includeNotes)
  }

  func markdown(_ journal: Journal) -> String {
    if part == .routines {
      var lines = ["# Setline routines"]
      for routine in chosenRoutines {
        lines += ["", "## " + routine.name]
        if includeNotes, let instructions = routine.instructions?.nonBlank {
          lines.append(instructions)
        }
        for block in routine.blocks {
          let targets = block.sets.map {
            $0.summary(block.loggedWeightUnit ?? journal.settings.unit)
          }
          lines.append("- " + block.exercise.name + " — " + targets.joined(separator: ", "))
        }
      }
      return lines.joined(separator: "\n")
    }
    // Never let comparisons pull an unselected session into a report.
    return journal.report(for: chosenWorkouts, includeNotes: includeNotes, compare: false)
  }

  func file(
    _ target: TransferTarget, journal: Journal,
    exerciseName: (Exercise) -> String = { $0.name }
  ) throws -> TransferFile {
    guard count > 0, target.parts.contains(part) else {
      throw TransferError("Choose items for this export.")
    }
    switch target {
    case .hevy: throw TransferError("Use the Hevy connection to send these items.")
    case .setline:
      return TransferFile("Setline " + part.rawValue + ".json", try pack(journal).encoded())
    case .csv:
      let text =
        part == .history
        ? SetlineCSV.workouts(chosenWorkouts, includeNotes: includeNotes)
        : SetlineCSV.library(pack(journal))
      return TransferFile("Setline " + part.rawValue + ".csv", Data(text.utf8))
    case .strong:
      let text = try SetlineCSV.strongWorkouts(
        chosenWorkouts, includeNotes: includeNotes, exerciseName: exerciseName)
      return TransferFile("Setline Strong CSV - Combined reps.csv", Data(text.utf8))
    case .codex, .chat:
      let filename = part == .routines ? "Setline-routines.md" : "Setline-history.md"
      return TransferFile(filename, Data(markdown(journal).utf8))
    }
  }
}

struct TransferFile {
  let filename: String
  let data: Data
  init(_ filename: String, _ data: Data) {
    self.filename = filename
    self.data = data
  }
}

enum TransferFollowUp {
  case exportHistory(TransferTarget)
  case importHistory
  case codex

  var title: String {
    switch self {
    case .exportHistory: return "Export all workout history?"
    case .importHistory: return "Import workout history?"
    case .codex: return "Prepare this history for Codex?"
    }
  }
}

/// Construct only after a successful Files save, journal write or Hevy response.
struct TransferReceipt {
  let target: TransferTarget
  let incoming: Bool
  let summary: String
  let routines: Int
  let workouts: [Session]

  func next(hasHistory: Bool) -> TransferFollowUp? {
    if target == .codex { return nil }
    if !workouts.isEmpty { return .codex }
    guard routines > 0 else { return nil }
    if incoming { return .importHistory }
    guard hasHistory, target.parts.contains(.history) else { return nil }
    return .exportHistory(target)
  }

  func codexBatch() -> TransferBatch {
    TransferBatch(.history, workouts: workouts, selectAll: true)
  }
}

extension SetlinePack {
  /// Isolate the second step of a mixed-file import, including only its referenced exercises.
  func onlyWorkouts() -> Self {
    let required = Set(workouts.flatMap { $0.blocks.map(\.exercise.id) })
    var result = self
    result.routines = []
    result.exercises = exercises.filter { required.contains($0.id) }
    result.cues = cues.filter { required.contains($0.key) }
    return result
  }
}

/// Stage the entire selection before building a single review. No journal writes here.
struct ImportFiles {
  static let byteLimit = 32 * 1024 * 1024
  let files: [TransferFile]

  init(urls: [URL], limit: Int = Self.byteLimit) throws {
    guard !urls.isEmpty else { throw TransferError("Choose at least one file.") }
    var remaining = limit
    var staged = [TransferFile]()
    for url in urls {
      let name = url.lastPathComponent
      do {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while let chunk = try handle.read(upToCount: min(256 * 1024, remaining + 1)), !chunk.isEmpty
        {
          guard chunk.count <= remaining else {
            throw TransferError("Choose up to 32 MB at a time.")
          }
          data.append(chunk)
          remaining -= chunk.count
        }
        guard !data.isEmpty else { throw TransferError("This file is empty.") }
        staged.append(TransferFile(name, data))
      } catch {
        throw TransferError("\(name) — \(error.localizedDescription)")
      }
    }
    files = staged
  }

  var strongIndices: [Int] {
    files.indices.filter {
      SetlineCSV.isStrong(String(decoding: files[$0].data.prefix(2048), as: UTF8.self))
    }
  }

  // A CSV exercise library can define aliases used in other selected files.
  // Read it first regardless of the selection order in Files.
  private func priority(_ index: Int) -> Int {
    let prefix = String(decoding: files[index].data.prefix(4096), as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{feff}")))
    if prefix.first == "{" || prefix.first == "[" || prefix.hasPrefix("```") { return 1 }
    let keys = Set(
      prefix.prefix { !$0.isNewline }.split { $0 == "," || $0 == "\t" }.map { String($0).matchKey })
    return keys.isDisjoint(with: ["date", "start", "start time", "set order"]) ? 0 : 2
  }

  func combined(library: [Exercise], units: [Int: Unit] = [:]) throws -> SetlinePack {
    var result = SetlinePack()
    var definitions = [String: Int]()
    var routines = [UUID: Int]()
    var workouts = [UUID: Int]()
    var available = library
    let local = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var known = Set(local.keys)
    let order = files.indices.map { ($0, priority($0)) }.sorted { $0.1 < $1.1 }
    let strong = Set(strongIndices)
    for (index, _) in order {
      let file = files[index]
      do {
        let part: SetlinePack
        if strong.contains(index) {
          guard let unit = units[index], let text = String(data: file.data, encoding: .utf8) else {
            throw TransferError("Select the weight unit for this UTF-8 Strong CSV.")
          }
          part = try SetlineCSV.parseStrong(text, library: available, unit: unit)
          try part.validate()
        } else {
          part = try SetlinePack.read(file.data, library: available)
        }
        if files.count == 1 { return part }
        for exercise in part.exercises {
          if let i = definitions[exercise.id] {
            let prior = result.exercises[i]
            guard prior.metric == exercise.metric, prior.name.matchKey == exercise.name.matchKey
            else {
              throw TransferError(
                "Conflicting definitions for \(exercise.name). Import these files separately.")
            }
            // History can inherit the local timer during decoding. Only two
            // distinct incoming overrides are a conflict. ImportPlan controls
            // whether to replace a manually configured timer.
            let saved = local[exercise.id]?.restSeconds
            if let rest = exercise.restSeconds, rest != saved {
              guard
                prior.restSeconds == nil || prior.restSeconds == saved || prior.restSeconds == rest
              else {
                throw TransferError(
                  "Different rest timers for \(exercise.name). Import these files separately.")
              }
              result.exercises[i].restSeconds = rest
            }
          } else {
            definitions[exercise.id] = result.exercises.count
            result.exercises.append(exercise)
            if known.insert(exercise.id).inserted { available.append(exercise) }
          }
        }
        for (id, notes) in part.cues { result.cues[id] = notes.appendingTo(result.cues[id]) }
        for routine in part.routines {
          if let i = routines[routine.id] {
            guard result.routines[i] == routine else {
              throw TransferError("Two versions of \(routine.name). Choose only one.")
            }
          } else {
            routines[routine.id] = result.routines.count
            result.routines.append(routine)
          }
        }
        for workout in part.workouts {
          if let i = workouts[workout.id] {
            guard result.workouts[i] == workout else {
              throw TransferError("Two versions of \(workout.displayName). Choose only one.")
            }
          } else {
            workouts[workout.id] = result.workouts.count
            result.workouts.append(workout)
          }
        }
      } catch {
        throw TransferError("\(file.filename) — \(error.localizedDescription)")
      }
    }
    try result.validate()
    return result
  }
}
