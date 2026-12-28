import ActivityKit
import SwiftUI

extension View {
  func workoutLiveActivity() -> some View {
    modifier(WorkoutActivitySync())
  }
}

private typealias Live = Activity<WorkoutAttributes>

// Resolve the current set the same way for rendering and handling a tap.
// A running timer takes priority, then follow the workout's exercise order.
private struct NextSet {
  let blockID: UUID
  let entryID: UUID
  let card: WorkoutAttributes.CurrentSet

  init?(_ session: Session, settings: Settings) {
    let timed = session.blocks.first { $0.sets.contains { !$0.done && $0.started != nil } }
    guard let block = timed ?? session.nextBlock,
      let index = block.sets.firstIndex(where: { !$0.done && (timed == nil || $0.started != nil) })
    else { return nil }
    let entry = block.sets[index]
    let exercise = block.exercise
    let unit = settings.weightUnit(for: exercise)
    let metric = exercise.metric
    let artwork = exercise.artwork ?? exercise.id
    let valid = entry.valid(for: metric)
    var values = [String]()
    if metric.weight && (entry.kg > 0 || entry.zeroLoad == true) {
      values.append(display(unit.display(entry.kg)) + " " + unit.rawValue)
    }
    if metric.repsRequired && entry.reps > 0 {
      let reps = entry.reps == 1 ? "1 rep" : "\(entry.reps) reps"
      if entry.countsPerSide {
        values.append(reps + " per side")
      } else if exercise.usesPerSideReps {
        values.append(reps + " total")
      } else {
        values.append(reps)
      }
    }
    if metric.distance && entry.meters > 0 { values.append(display(entry.meters) + " m") }
    if metric.timeRequired && entry.seconds > 0 { values.append(clock(entry.seconds)) }
    let details = values.joined(separator: " × ")
    let prompt = entry.started != nil ? "Timer running" : "Enter set details"
    // A button from an older render must never complete changed values or
    // toggle the next set. Include the exact target and values in its key.
    let baseKey = [
      block.id.uuidString, entry.id.uuidString, metric.rawValue, unit.rawValue,
      String(index), String(entry.reps), String(entry.kg), String(entry.meters),
      String(entry.seconds), String(exercise.id.unicodeScalars.prefix(128)), entry.type.rawValue,
      entry.rpe.map { String($0) } ?? "",
    ].joined(separator: "/")
    let key = entry.countsPerSide ? baseKey + "/per-side" : baseKey
    blockID = block.id
    entryID = entry.id
    card = .init(
      exercise: String(exercise.name.unicodeScalars.prefix(96)),
      artwork: String(artwork.unicodeScalars.prefix(128)), number: index + 1,
      total: block.sets.count,
      values: entry.started == nil && !details.isEmpty ? details : prompt,
      completionKey: valid ? key : nil)
  }
}

private struct Snapshot: Equatable {
  let sessionID: UUID
  let state: WorkoutAttributes.ContentState
  let foreground: Bool

  init?(_ journal: Journal, foreground: Bool, now: Date = .now) {
    guard let session = journal.current else { return nil }
    let rest = journal.settings.timer ? journal.restUntil.flatMap { $0 > now ? $0 : nil } : nil
    let unit = journal.settings.unit
    let volume = display(unit.display(journal.load(for: session))) + " " + unit.rawValue
    self.foreground = foreground
    sessionID = session.id
    state = .init(
      title: String(session.displayName.unicodeScalars.prefix(80)),
      start: session.activeStart, pausedAt: session.pausedAt, sets: session.completed,
      volume: volume,
      restUntil: rest, restStartedAt: rest == nil ? nil : journal.restStartedAt,
      next: NextSet(session, settings: journal.settings)?.card)
  }

  var content: ActivityContent<WorkoutAttributes.ContentState> {
    ActivityContent(state: state, staleDate: state.restUntil)
  }
}

@MainActor
enum WorkoutActivityActions {
  static weak var alerts: Alerts?
  fileprivate static var confirming: UUID?

  private static var enabled: Bool {
    var defaults = UserDefaults.standard
    #if DEBUG
      if let key = ProcessInfo.processInfo.environment["SETLINE_TEST_JOURNAL"],
        UUID(uuidString: key) != nil, let suite = UserDefaults(suiteName: "UITests-" + key)
      {
        defaults = suite
      }
    #endif
    return defaults.object(forKey: "setline.liveActivities") as? Bool != false
  }

  static func register(store: Store) {
    WorkoutControlIntent.handler = { [weak store] id, action, target in
      guard let store, enabled, confirming != id,
        let activity = Live.activities.first(where: { $0.attributes.sessionID == id }),
        store.log.current?.id == id, ActivityAuthorizationInfo().areActivitiesEnabled
      else { return }

      var updated = store.log
      if apply(action, target: target, to: &updated, now: .now) {
        do {
          try store.replaceJournal(updated)
          alerts?.refresh(updated.alerts)
          if action == .complete {
            // Leave the green check visible briefly. The set, rest deadline
            // and notification are already committed before this delay.
            confirming = id
            try? await Task.sleep(for: .milliseconds(420))
            confirming = nil
          }
        } catch {
          store.message = "Could not save this set or timer change. Open Setline and try again."
        }
      }

      // Background intents cannot rely on a foreground SwiftUI observation
      // pass. Refresh even on a rejected tap so stale controls are replaced.
      if enabled, let snapshot = Snapshot(store.log, foreground: false), snapshot.sessionID == id {
        await activity.update(snapshot.content)
      }
      await alerts?.flush()
    }
  }

  static func apply(
    _ action: WorkoutControlIntent.Action, target: String, to journal: inout Journal, now: Date
  ) -> Bool {
    guard let session = journal.current,
      let snapshot = Snapshot(journal, foreground: false, now: now)
    else { return false }
    switch action {
    case .complete:
      guard session.pausedAt == nil, snapshot.state.restUntil == nil,
        let next = NextSet(session, settings: journal.settings),
        next.card.completionKey == target
      else { return false }
      journal.mark(next.blockID, next.entryID, now: now)
    case .subtract, .add, .skip:
      guard snapshot.state.restKey == target else { return false }
      if action == .skip {
        journal.skipRest()
      } else {
        journal.adjustRest(by: action == .add ? 15 : -15, now: now)
      }
    }
    return true
  }
}

private struct WorkoutActivitySync: ViewModifier {
  @Environment(Store.self) private var store
  @Environment(\.scenePhase) private var phase
  @AppStorage("setline.liveActivities") private var enabled = true
  @AppStorage("setline.liveWorkoutID") private var lastStarted = ""

  func body(content: Content) -> some View {
    let workout = enabled ? Snapshot(store.log, foreground: phase == .active) : nil
    return content.task(id: workout) {
      #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if (environment["SETLINE_TEST_JOURNAL"] != nil
          && environment["SETLINE_TEST_ACTIVITY"] != "1")
          || environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        {
          return
        }
      #endif
      await sync(workout)
    }
  }

  @MainActor
  private func sync(_ workout: Snapshot?) async {
    guard !Task.isCancelled else { return }
    let desired = ActivityAuthorizationInfo().areActivitiesEnabled ? workout : nil
    let activities = Live.activities
    let current = activities.first { $0.attributes.sessionID == desired?.sessionID }
    // Reconcile against ActivityKit after a relaunch, including abandoned workouts.
    if desired == nil { lastStarted = "" }
    for activity in activities where activity.id != current?.id {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
    guard let desired, !Task.isCancelled,
      WorkoutActivityActions.confirming != desired.sessionID
    else { return }
    // ActivityKit switches back to the next set at the end of a rest, even while
    // iOS suspends the app. Neither clock needs once-per-second updates.
    if let current {
      if current.content.state != desired.state {
        await current.update(desired.content)
      }
      return
    }

    // Respect a swipe to dismiss for the remainder of this workout. Switching
    // Live Activities off and back on also clears that choice.
    guard desired.foreground, lastStarted != desired.sessionID.uuidString else { return }
    do {
      _ = try Live.request(
        attributes: WorkoutAttributes(sessionID: desired.sessionID),
        content: desired.content, pushType: nil)
      lastStarted = desired.sessionID.uuidString
    } catch {
      // ActivityKit can reject a request when iOS reaches its activity limit.
      // A later foreground transition can retry without interrupting the workout.
    }
  }
}
