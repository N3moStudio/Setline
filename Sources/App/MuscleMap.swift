import SwiftUI

/// Each region is drawn once on either side of a figure's sagittal axis.
/// The front and rear use the same pose, with separate muscle groups.
struct MuscleMap: View {
  let muscles: Set<String>
  @Environment(\.colorScheme) var scheme
  var body: some View {
    Canvas { context, size in
      let scale = min(size.width / 228, size.height / 202)
      context.translateBy(x: (size.width - 228 * scale) / 2, y: (size.height - 202 * scale) / 2)
      context.scaleBy(x: scale, y: scale)
      for rear in [false, true] {
        var figure = context
        figure.translateBy(x: rear ? 171 : 57, y: 0)
        let base = scheme == .dark ? Color(white: 0.59) : Color(white: 0.64)
        figure.fill(
          Path(ellipseIn: CGRect(x: -10, y: 1, width: 20, height: 25)), with: .color(base))
        for side: CGFloat in [-1, 1] {
          var half = figure
          half.scaleBy(x: side, y: 1)
          func region(_ groups: [String], _ coords: [CGFloat]) {
            var outline = Path()
            outline.move(to: CGPoint(x: coords[0], y: coords[1]))
            for i in stride(from: 2, to: coords.count, by: 2) {
              outline.addLine(to: CGPoint(x: coords[i], y: coords[i + 1]))
            }
            outline.closeSubpath()
            let active =
              !groups.isEmpty
              && (muscles.contains("Full body") || !muscles.isDisjoint(with: groups))
            let tint = active ? Color(red: 0.12, green: 0.58, blue: 1) : base
            half.fill(
              outline,
              with: .linearGradient(
                Gradient(colors: [tint, tint.opacity(0.68)]), startPoint: .zero,
                endPoint: CGPoint(x: 30, y: 0)))
            half.stroke(
              outline, with: .color(scheme == .dark ? .black.opacity(0.7) : .white.opacity(0.8)),
              lineWidth: 0.8)
          }
          region(["Neck"], [0, 24, 6, 20, 7, 28, 0, 36])
          region(["Traps", "Upper back"], [0, 35, 7, 26, 12, 29, 24, 33, 14, 38, 0, 42])
          region(["Shoulders"], [16, 36, 23, 32, 30, 34, 34, 39, 36, 49, 27, 47, 22, 44])
          region(
            rear ? ["Triceps"] : ["Biceps"],
            [25, 45, 34, 47, 38, 59, 37, 66, 33, 70, 28, 61, 26, 53])
          region(
            ["Grip", "Forearms"], [34, 68, 38, 62, 43, 70, 46, 83, 49, 92, 44, 94, 36, 82, 33, 74])
          region(["Grip"], [44, 93, 49, 91, 54, 98, 53, 105, 47, 106, 43, 101, 41, 99])
          if rear {
            region(["Upper back", "Back", "Traps"], [0, 35, 16, 36, 24, 45, 15, 53, 0, 66])
            region(["Lats", "Back"], [0, 67, 15, 52, 25, 44, 23, 59, 18, 72, 9, 79, 0, 75])
            region(["Lower back", "Back"], [0, 72, 9, 76, 18, 69, 18, 86, 0, 94])
            region(["Glutes"], [0, 91, 12, 84, 18, 85, 22, 93, 22, 103, 11, 109, 1, 104])
          } else {
            region(["Chest"], [0, 37, 14, 35, 21, 40, 25, 46, 21, 54, 12, 58, 2, 56, 0, 53])
            region(["Obliques"], [10, 57, 23, 52, 18, 70, 18, 85, 9, 92, 7, 75])
            for i in 0..<3 {
              let y: CGFloat = 56 + CGFloat(i) * 9
              region(["Abs"], [0, y, 10, y + 1, 9, y + 9, 0, y + 9])
            }
            region(["Abs"], [0, 83, 9, 82, 18, 85, 0, 105])
            region(["Adductors", "Legs"], [0, 105, 18, 85, 10, 115, 5, 130])
          }
          region(
            rear ? ["Hamstrings", "Legs"] : ["Quads", "Legs"],
            rear
              ? [1, 105, 12, 108, 22, 102, 22, 119, 17, 144, 9, 144, 4, 128]
              : [17, 85, 22, 94, 23, 112, 18, 138, 14, 145, 8, 141, 5, 125, 10, 111])
          region(["Legs"], [8, 140, 17, 140, 19, 151, 9, 154])
          region(
            ["Calves", "Legs"],
            [9, 151, 18, 149, 21, 161, 19, 173, 16, 190, 11, 190, 10, 177, 7, 163])
          region([], [11, 189, 16, 189, 19, 194, 24, 197, 23, 200, 10, 199])
        }
      }
    }.accessibilityElement(children: .ignore)
      .accessibilityLabel(
        muscles.isEmpty
          ? "No working sets yet" : "Muscles worked, " + muscles.sorted().joined(separator: ", "))
  }
}
