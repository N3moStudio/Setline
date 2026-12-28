import Foundation

/// An isolated draft for a completed session. No live workout, rest timer or routine
/// is created or changed while entering past sets.
struct SessionEdit: Identifiable, Equatable {
  private let original: Session?
  var session: Session
  var duration: TimeInterval
  var id: UUID { session.id }
  var isNew: Bool { original == nil }

  init(editing workout: Session) {
    original = workout
    session = workout
    duration = workout.duration
  }

  init(on day: Date, unit: Unit, calendar: Calendar, now: Date = .now) {
    original = nil
    // Match a date-only history import. Today, suggest the current time if it's before noon.
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    let start = calendar.isDate(day, inSameDayAs: now) ? min(noon, now) : noon
    session = Session(start: start, name: "", loggedUnit: unit)
    duration = 0
  }

  mutating func add(_ exercise: Exercise, settings: Settings, replacing id: UUID? = nil) {
    let weight = settings.weightUnit(for: exercise)
    var block = Block(
      exercise: exercise, sets: [exercise.newSet()],
      loggedWeightUnit: exercise.metric.weight && weight != session.loggedUnit ? weight : nil)
    if let id {
      guard let i = session.blocks.firstIndex(where: { $0.id == id }) else { return }
      block.supersetID = session.blocks[i].supersetID
      session.blocks[i] = block
    } else {
      session.blocks.append(block)
    }
  }

  enum Issue: LocalizedError, Equatable {
    case changed, duplicate, badTime, missingSets
    case invalidSet(String, Int)
    case invalidData

    var errorDescription: String? {
      switch self {
      case .changed: "This workout changed. Reopen it to edit the latest version."
      case .duplicate: "A workout with this name and start time already exists."
      case .badTime: "Check the start time and duration. The workout must end by now."
      case .missingSets: "Add at least one set to each exercise before saving."
      case .invalidSet(let name, let index):
        "Check set \(index) of \(name). Fill in all required values."
      case .invalidData: "Check the exercises and sets in this workout."
      }
    }
  }

  /// Merge only the changed session into the latest journal. Never resurrect a
  /// deleted workout or overwrite concurrent edits to this workout.
  func applying(to journal: Journal, now: Date = .now) throws -> Journal {
    guard original?.id == nil || original?.id == id,
      journal.history.first(where: { $0.id == id }) == original,
      journal.current?.id != id, !journal.scheduled.contains(where: { $0.id == id })
    else { throw Issue.changed }
    guard !session.blocks.isEmpty else { throw Issue.missingSets }
    var saved = session
    saved.name = session.displayName
    saved.note = session.note?.nonBlank
    let end = session.start.addingTimeInterval(duration)
    guard duration >= 0, duration.isFinite,
      abs(session.start.timeIntervalSince1970) < 253_402_300_800,
      abs(end.timeIntervalSince1970) < 253_402_300_800,
      end <= now || (original?.start == saved.start && original?.duration == duration)
    else { throw Issue.badTime }
    // Keep the original subsecond end time on unrelated edits.
    if original?.start != saved.start || original?.duration != duration || saved.end == nil {
      saved.end = end
    }
    let stamp = saved.start.ISO8601Format()
    if original?.name.matchKey != saved.name.matchKey || original?.start.ISO8601Format() != stamp {
      guard
        !journal.history.contains(where: {
          $0.id != id && $0.start.ISO8601Format() == stamp
            && $0.name.matchKey == saved.name.matchKey
        })
      else { throw Issue.duplicate }
    }

    for i in saved.blocks.indices {
      var block = saved.blocks[i]
      guard !block.sets.isEmpty else { throw Issue.missingSets }
      for j in block.sets.indices {
        guard block.sets[j].inRange, block.sets[j].valid(for: block.exercise.metric) else {
          throw Issue.invalidSet(block.exercise.name, j + 1)
        }
        block.sets[j].done = true
      }
      block.note = block.note?.nonBlank
      saved.blocks[i] = block
    }
    saved.blocks.clearOrphanedLinks()
    guard Journal(history: [saved]).validForRestore else { throw Issue.invalidData }
    var result = journal
    if let index = result.history.firstIndex(where: { $0.id == id }) {
      result.history[index] = saved
    } else {
      result.history.append(saved)
    }
    result.history.sort { $0.start > $1.start }
    return result
  }
}
