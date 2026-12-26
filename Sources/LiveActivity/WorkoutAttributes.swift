import ActivityKit
import Foundation

// The widget gets only a small summary. No shared journal, exercise notes or photos.
struct WorkoutAttributes: ActivityAttributes {
  let sessionID: UUID

  struct ContentState: Codable, Hashable {
    let title: String
    let start: Date
    let sets: Int
    let volume: String
    let restUntil: Date?
  }
}
