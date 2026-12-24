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

extension N3moPageMotion {
  static func backDistance(_ delta: CGSize, width: CGFloat) -> CGFloat {
    guard width > 0, delta.width > abs(delta.height) * 1.4 else { return 0 }
    return min(delta.width, width)
  }

  static func completesBack(_ delta: CGSize, predicted: CGSize, width: CGFloat) -> Bool {
    let distance = backDistance(delta, width: width)
    guard distance >= 32 else { return false }
    return distance >= min(120, width * 0.28)
      || (predicted.width >= width * 0.48 && predicted.width > distance)
  }
}
