import ActivityKit
import AppIntents
import Foundation

// The widget gets one set and a summary. No shared journal, exercise notes or photos.
struct WorkoutAttributes: ActivityAttributes {
  let sessionID: UUID

  struct CurrentSet: Codable, Hashable {
    let exercise: String
    let artwork: String
    let number: Int
    let total: Int
    let values: String
    let completionKey: String?
  }

  struct ContentState: Codable, Hashable {
    let title: String
    let start: Date
    let pausedAt: Date?
    let sets: Int
    let volume: String
    let restUntil: Date?
    let restStartedAt: Date?
    let next: CurrentSet?

    var restKey: String? {
      restUntil.map { String(Int64(($0.timeIntervalSince1970 * 1000).rounded())) }
    }
  }
}

// iOS runs a LiveActivityIntent in the app process. Only the app registers a
// handler, so the extension never opens or rewrites a separate journal.
struct WorkoutControlIntent: LiveActivityIntent {
  enum Action: String { case complete, subtract, add, skip }

  static var title: LocalizedStringResource = "Update Workout"
  static var isDiscoverable: Bool { false }
  @MainActor static var handler: (@MainActor (UUID, Action, String) async -> Void)?

  @Parameter(title: "Workout") var workout: String
  @Parameter(title: "Control") var control: String
  @Parameter(title: "Target") var target: String

  init() {}

  init(_ action: Action, session: UUID, target: String) {
    workout = session.uuidString
    control = action.rawValue
    self.target = target
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: workout), let action = Action(rawValue: control) {
      await Self.handler?(id, action, target)
    }
    return .result()
  }
}
