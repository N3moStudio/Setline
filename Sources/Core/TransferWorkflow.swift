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
