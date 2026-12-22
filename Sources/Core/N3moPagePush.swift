// Based on Elsepin by N3mo Studio. See Credits.
// The host supplies all step IDs, titles, content, decisions and persistence.
import Foundation

enum N3moPageMotion {
  static let seconds: Double = 0.34
  static let otherSeconds: Double = 0.18
  static func offset(index: Int, current: Int, width: CGFloat) -> CGFloat {
    CGFloat(index - current) * width
  }
  static func destination(from index: Int, by step: Int, count: Int, moving: Bool) -> Int? {
    guard !moving, (0..<max(0, count)).contains(index), step == -1 || step == 1 else { return nil }
    let next = index + step
    return (0..<count).contains(next) ? next : nil
  }
}
