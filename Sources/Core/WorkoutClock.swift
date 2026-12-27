import Foundation

extension Session {
  var activeStart: Date { start.addingTimeInterval(pausedSeconds ?? 0) }

  func activeSeconds(at now: Date) -> TimeInterval {
    max(0, (end ?? pausedAt ?? now).timeIntervalSince(activeStart))
  }

  mutating func togglePause(at now: Date = .now) {
    guard end == nil, now >= start else { return }
    guard let since = pausedAt else {
      pausedAt = now
      return
    }
    let gap = max(0, now.timeIntervalSince(since))
    pausedSeconds = (pausedSeconds ?? 0) + gap
    pausedAt = nil
    for i in blocks.indices {
      for j in blocks[i].sets.indices {
        if let running = blocks[i].sets[j].started {
          blocks[i].sets[j].started = running.addingTimeInterval(gap)
        }
      }
    }
  }

  mutating func finalizeTime(at date: Date) {
    // Existing files and exports represent duration as an interval from the original start.
    end = start.addingTimeInterval(activeSeconds(at: date))
    pausedAt = nil
    pausedSeconds = nil
  }
}

struct RemovedSet: Identifiable {
  let sessionID: UUID
  let blockID: UUID
  let index: Int
  let entry: Entry
  var id: UUID { entry.id }

  init?(session: Session, block: UUID, set: UUID) {
    guard let item = session.blocks.first(where: { $0.id == block }),
      let offset = item.sets.firstIndex(where: { $0.id == set })
    else { return nil }
    sessionID = session.id
    blockID = block
    index = offset
    entry = item.sets[offset]
  }

  func restore(in log: inout Journal) {
    guard var active = log.current, active.id == sessionID,
      let i = active.blocks.firstIndex(where: { $0.id == blockID }),
      !active.blocks[i].sets.contains(where: { $0.id == id })
    else { return }
    active.blocks[i].sets.insert(entry, at: min(index, active.blocks[i].sets.count))
    log.current = active
  }
}
