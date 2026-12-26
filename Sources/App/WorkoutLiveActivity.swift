import ActivityKit
import SwiftUI

extension View {
  func workoutLiveActivity() -> some View {
    modifier(WorkoutActivitySync())
  }
}

private struct WorkoutActivitySync: ViewModifier {
  @Environment(Store.self) private var store
  @Environment(\.scenePhase) private var phase
  @AppStorage("setline.liveActivities") private var enabled = true
  @AppStorage("setline.liveWorkoutID") private var lastStarted = ""

  private typealias Live = Activity<WorkoutAttributes>
  private struct Snapshot: Equatable {
    let sessionID: UUID
    let state: WorkoutAttributes.ContentState
    let foreground: Bool
  }

  private var snapshot: Snapshot? {
    guard enabled, let session = store.log.current else { return nil }
    let rest = store.log.settings.timer ? store.log.restUntil : nil
    let volume = display(store.unit.display(session.load)) + " " + store.unit.rawValue
    return Snapshot(
      sessionID: session.id,
      state: .init(
        title: String(session.displayName.unicodeScalars.prefix(80)),
        start: session.start, sets: session.completed, volume: volume,
        restUntil: rest.flatMap { $0 > .now ? $0 : nil }),
      foreground: phase == .active)
  }

  func body(content: Content) -> some View {
    let workout = snapshot
    return content.task(id: workout) {
      #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["SETLINE_TEST_JOURNAL"] != nil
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
    guard let desired, !Task.isCancelled else { return }
    // The widget automatically returns to elapsed time at the end of a rest, even
    // while iOS suspends the app. Neither clock needs once-per-second updates.
    let content = ActivityContent(state: desired.state, staleDate: desired.state.restUntil)
    if let current {
      if current.content.state != desired.state {
        await current.update(content)
      }
      return
    }

    // Respect a swipe to dismiss for the remainder of this workout. Switching
    // Live Activities off and back on also clears that choice.
    guard desired.foreground, lastStarted != desired.sessionID.uuidString else { return }
    do {
      _ = try Live.request(
        attributes: WorkoutAttributes(sessionID: desired.sessionID),
        content: content, pushType: nil)
      lastStarted = desired.sessionID.uuidString
    } catch {
      // ActivityKit can reject a request when iOS reaches its activity limit.
      // A later foreground transition can retry without interrupting the workout.
    }
  }
}
