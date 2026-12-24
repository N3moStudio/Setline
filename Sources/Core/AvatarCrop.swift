import Foundation

/// Offsets are fractions of the shorter source edge, independent of the editor's size.
struct AvatarCrop: Codable, Equatable {
  static let range: ClosedRange<CGFloat> = 1...5
  private(set) var zoom: CGFloat = 1
  private(set) var x: CGFloat = 0
  private(set) var y: CGFloat = 0

  func adjusted(for image: CGSize, zoom requested: CGFloat, pan: CGSize = .zero) -> Self {
    let side = min(image.width, image.height)
    guard side > 0, requested.isFinite else { return Self() }
    let scale = min(Self.range.upperBound, max(Self.range.lowerBound, requested))
    func limit(_ value: CGFloat, length: CGFloat) -> CGFloat {
      let bound = max(0, (length / side - 1 / scale) / 2)
      return min(bound, max(-bound, value))
    }
    return Self(
      zoom: scale, x: limit(x + pan.width / scale, length: image.width),
      y: limit(y + pan.height / scale, length: image.height))
  }

  /// The preview and the saved portrait draw from exactly the same rectangle.
  func rect(for image: CGSize, side: CGFloat) -> CGRect {
    let shortest = min(image.width, image.height)
    guard side > 0, shortest > 0 else { return .zero }
    let bounded = adjusted(for: image, zoom: zoom)
    let length = side * bounded.zoom
    let width = image.width / shortest * length
    let height = image.height / shortest * length
    return CGRect(
      x: (side - width) / 2 + bounded.x * length, y: (side - height) / 2 + bounded.y * length,
      width: width, height: height)
  }
}
