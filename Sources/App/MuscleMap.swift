import SwiftUI

/// Coordinates are in the illustration's 1254 pt square. The two halves of
/// each region follow the same contours around the front and rear midlines.
private enum Anatomy {
  struct Region {
    let muscles: Set<String>
    let shape: Path
  }
  typealias Curve = (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
  static func pair(_ axis: CGFloat, _ x: CGFloat, _ y: CGFloat, _ curves: [Curve]) -> Path {
    var left = Path()
    left.move(to: CGPoint(x: x, y: y))
    for (x1, y1, x2, y2, endX, endY) in curves {
      left.addCurve(
        to: CGPoint(x: endX, y: endY), control1: CGPoint(x: x1, y: y1),
        control2: CGPoint(x: x2, y: y2))
    }
    left.closeSubpath()
    var both = left
    both.addPath(left, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: axis * 2, ty: 0))
    return both
  }
  static func front(_ x: CGFloat, _ y: CGFloat, _ curves: [Curve]) -> Path {
    pair(336, x, y, curves)
  }
  static func back(_ x: CGFloat, _ y: CGFloat, _ curves: [Curve]) -> Path {
    pair(916, x, y, curves)
  }

  // The silhouettes also clip the halo around the edges of the illustration.
  static let silhouette: Path = {
    var outline = front(
      336, 14,
      [
        (297, 14, 284, 43, 287, 81), (275, 74, 281, 111, 293, 118),
        (295, 135, 301, 167, 289, 177), (263, 194, 231, 210, 208, 217),
        (173, 226, 155, 265, 161, 315), (137, 352, 150, 374, 137, 403),
        (96, 440, 99, 547, 83, 581), (77, 619, 64, 664, 83, 684),
        (99, 706, 130, 723, 121, 698), (110, 678, 101, 658, 114, 631),
        (119, 633, 119, 679, 136, 659), (130, 634, 142, 617, 118, 587),
        (130, 510, 182, 533, 185, 430), (193, 412, 211, 398, 221, 355),
        (234, 388, 255, 409, 249, 450), (245, 492, 233, 545, 226, 574),
        (200, 642, 192, 710, 216, 785), (222, 805, 210, 843, 212, 864),
        (163, 958, 206, 995, 195, 1119), (201, 1162, 155, 1181, 170, 1204),
        (187, 1223, 241, 1226, 240, 1193), (260, 1172, 231, 1156, 247, 1128),
        (242, 1087, 256, 1020, 267, 995), (298, 953, 275, 908, 279, 864),
        (293, 841, 300, 788, 310, 729), (329, 690, 331, 650, 333, 620),
        (334, 620, 335, 621, 336, 622),
      ])
    outline.addPath(
      back(
        916, 14,
        [
          (883, 13, 861, 41, 865, 78), (850, 76, 862, 119, 873, 118),
          (875, 146, 880, 169, 868, 178), (843, 192, 808, 211, 784, 218),
          (747, 229, 732, 274, 740, 319), (718, 346, 727, 375, 715, 404),
          (676, 438, 681, 525, 662, 580), (661, 620, 643, 657, 667, 687),
          (684, 705, 709, 726, 700, 698), (689, 677, 683, 652, 691, 636),
          (693, 670, 713, 676, 710, 649), (707, 628, 714, 610, 697, 591),
          (711, 532, 754, 538, 766, 433), (771, 406, 792, 395, 799, 349),
          (813, 389, 838, 408, 827, 451), (817, 519, 805, 563, 793, 614),
          (775, 670, 781, 740, 799, 790), (803, 815, 794, 852, 792, 868),
          (752, 938, 764, 984, 784, 1021), (791, 1056, 771, 1102, 771, 1138),
          (767, 1169, 753, 1169, 738, 1183), (727, 1206, 802, 1222, 820, 1205),
          (827, 1183, 816, 1134, 823, 1117), (816, 1087, 824, 1027, 838, 996),
          (875, 958, 861, 920, 859, 873), (871, 840, 878, 785, 892, 730),
          (907, 683, 911, 668, 912, 621), (913, 622, 914, 622, 916, 622),
        ]))
    return outline
  }()

  static let regions: [Region] = [
    Region(
      muscles: ["Chest"],
      shape: front(
        333, 240,
        [
          (326, 219, 303, 223, 274, 225), (249, 237, 230, 262, 217, 289),
          (228, 310, 243, 342, 287, 334), (328, 328, 341, 324, 333, 240),
        ])),
    Region(
      muscles: ["Shoulders"],
      shape: front(
        269, 225,
        [
          (220, 198, 148, 229, 161, 310), (163, 321, 169, 329, 173, 338),
          (180, 304, 202, 303, 218, 286), (234, 261, 247, 240, 269, 225),
        ])),
    Region(
      muscles: ["Shoulders"],
      shape: back(
        797, 216,
        [
          (757, 218, 728, 267, 741, 318), (752, 303, 814, 270, 851, 237),
          (836, 228, 817, 224, 797, 216),
        ])),
    Region(
      muscles: ["Biceps"],
      shape: front(
        217, 292,
        [
          (187, 306, 159, 366, 163, 417), (188, 437, 232, 344, 224, 311),
          (223, 303, 220, 296, 217, 292),
        ])),
    Region(
      muscles: ["Triceps"],
      shape: back(
        786, 290,
        [
          (748, 306, 721, 353, 725, 394), (735, 371, 747, 365, 758, 363),
          (789, 358, 811, 364, 786, 290),
        ])),
    Region(
      muscles: ["Triceps"],
      shape: front(
        162, 317,
        [
          (146, 346, 144, 382, 142, 400), (158, 386, 161, 356, 172, 334),
          (167, 329, 165, 323, 162, 317),
        ])),
    Region(
      muscles: ["Grip", "Forearms"],
      shape: front(
        151, 386,
        [
          (101, 428, 102, 514, 86, 575), (95, 571, 103, 569, 118, 575),
          (141, 514, 179, 521, 184, 428), (158, 454, 148, 440, 151, 386),
        ])),
    Region(
      muscles: ["Grip", "Forearms"],
      shape: back(
        722, 394,
        [
          (687, 439, 681, 511, 664, 577), (676, 583, 686, 581, 697, 583),
          (715, 539, 750, 509, 762, 442), (737, 463, 718, 454, 722, 394),
        ])),
    Region(
      muscles: ["Abs"],
      shape: front(
        336, 323,
        [
          (311, 330, 294, 332, 278, 334), (291, 359, 286, 378, 290, 408),
          (291, 467, 305, 507, 316, 546), (321, 560, 329, 565, 336, 568),
        ])),
    Region(
      muscles: ["Obliques"],
      shape: front(
        249, 329,
        [
          (244, 367, 256, 394, 249, 439), (240, 483, 253, 492, 308, 545),
          (296, 491, 282, 425, 283, 373), (275, 349, 259, 336, 249, 329),
        ])),
    Region(
      muscles: ["Neck"],
      shape: front(
        296, 133,
        [
          (303, 150, 327, 156, 336, 156), (335, 188, 336, 213, 336, 228),
          (315, 215, 287, 214, 273, 217), (301, 190, 296, 169, 296, 133),
        ])),
    Region(
      muscles: ["Neck"],
      shape: back(
        875, 113,
        [
          (891, 110, 901, 107, 916, 107), (916, 132, 915, 144, 916, 163),
          (903, 168, 886, 175, 871, 179), (878, 167, 875, 132, 875, 113),
        ])),
    Region(
      muscles: ["Upper back", "Back", "Traps"],
      shape: back(
        916, 144,
        [
          (901, 174, 851, 189, 806, 214), (841, 234, 851, 225, 862, 251),
          (868, 343, 902, 303, 916, 418),
        ])),
    Region(
      muscles: ["Upper back", "Back"],
      shape: back(
        853, 239,
        [
          (836, 247, 810, 267, 788, 289), (813, 321, 842, 322, 872, 303),
          (864, 280, 867, 251, 853, 239),
        ])),
    Region(
      muscles: ["Lats", "Back"],
      shape: back(
        791, 295,
        [
          (798, 385, 837, 408, 873, 459), (881, 413, 915, 386, 902, 350),
          (894, 327, 879, 320, 871, 301), (856, 323, 815, 320, 791, 295),
        ])),
    Region(
      muscles: ["Lower back", "Back"],
      shape: back(
        916, 416,
        [
          (910, 390, 907, 369, 903, 367), (866, 434, 876, 466, 879, 494),
          (895, 500, 909, 521, 916, 538),
        ])),
    Region(
      muscles: ["Glutes"],
      shape: back(
        915, 553,
        [
          (906, 508, 863, 492, 821, 517), (810, 555, 821, 594, 799, 669),
          (827, 633, 881, 651, 911, 626), (918, 610, 915, 568, 915, 553),
        ])),
    Region(
      muscles: ["Legs", "Quads"],
      shape: front(
        267, 518,
        [
          (224, 570, 185, 694, 215, 766), (231, 805, 239, 784, 247, 748),
          (254, 784, 269, 814, 280, 831), (311, 786, 299, 716, 281, 647),
          (272, 607, 287, 577, 267, 518),
        ])),
    Region(
      muscles: ["Legs", "Adductors"],
      shape: front(
        270, 522,
        [
          (295, 548, 302, 581, 330, 620), (329, 671, 323, 704, 308, 739),
          (305, 654, 279, 597, 270, 522),
        ])),
    Region(
      muscles: ["Legs", "Hamstrings"],
      shape: back(
        797, 674,
        [
          (801, 648, 839, 640, 906, 638), (906, 696, 881, 752, 872, 837),
          (854, 840, 851, 808, 840, 778), (827, 823, 820, 832, 801, 849),
          (802, 777, 769, 710, 797, 674),
        ])),
    Region(
      muscles: ["Legs", "Calves"],
      shape: back(
        791, 871,
        [
          (736, 963, 777, 1010, 796, 1011), (809, 996, 811, 981, 816, 964),
          (839, 1035, 886, 975, 853, 878), (839, 844, 815, 846, 791, 871),
        ])),
    Region(
      muscles: ["Legs", "Calves"],
      shape: front(
        219, 867,
        [
          (173, 939, 197, 979, 207, 1008), (214, 953, 230, 905, 219, 867),
        ])),
    Region(
      muscles: ["Legs", "Calves"],
      shape: front(
        274, 872,
        [
          (249, 912, 243, 978, 256, 1013), (285, 975, 286, 917, 274, 872),
        ])),
  ]
}

struct MuscleMap: View {
  let muscles: Set<String>
  var heat: MuscleHeat? = nil
  var body: some View {
    Canvas { context, size in
      let side = min(size.width, size.height)
      context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
      context.scaleBy(x: side / 1254, y: side / 1254)
      context.clip(to: Anatomy.silhouette)
      context.draw(Image("Anatomy"), in: CGRect(x: 0, y: 0, width: 1254, height: 1254))
      let blue = Color(red: 0.13, green: 0.60, blue: 1)
      context.blendMode = .multiply
      if let heat {
        let counts = Anatomy.regions.map { heat.sets(for: $0.muscles) }
        let peak = Double(max(1, counts.max() ?? 0))
        for (region, count) in zip(Anatomy.regions, counts) where count > 0 {
          let opacity = 0.35 + 0.65 * Double(count) / peak
          context.fill(region.shape, with: .color(blue.opacity(opacity)))
        }
      } else {
        let all = muscles.contains("Full body")
        var highlighted = Path()
        for region in Anatomy.regions where all || !region.muscles.isDisjoint(with: muscles) {
          highlighted.addPath(region.shape)
        }
        context.fill(highlighted, with: .color(blue))
      }
    }.accessibilityElement(children: .ignore)
      .accessibilityLabel(
        muscles.isEmpty
          ? "No working sets yet" : "Muscles worked, " + muscles.sorted().joined(separator: ", "))
  }
}

struct WorkedMuscles: View {
  @Environment(\.palette) private var palette
  let muscles: Set<String>
  var heat: MuscleHeat? = nil
  @State private var side: AnatomySide?
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          MuscleMap(muscles: muscles, heat: heat).aspectRatio(1, contentMode: .fit)
            .overlay {
              HStack(spacing: 0) {
                ForEach(AnatomySide.allCases) { face in
                  Button {
                    side = face
                  } label: {
                    Color.clear.contentShape(Rectangle())
                  }.buttonStyle(.plain)
                    .accessibilityLabel("Enlarge " + face.rawValue.lowercased())
                    .accessibilityIdentifier("enlarge-" + face.rawValue)
                }
              }
            }
          Label("Tap either figure to enlarge", systemImage: "plus.magnifyingglass")
            .font(.subheadline).foregroundStyle(palette.accent).accessibilityHidden(true)
          Text(
            muscles.isEmpty
              ? "Complete a working set to highlight the muscles you trained."
              : muscles.sorted().joined(separator: " · ")
          ).multilineTextAlignment(.center).foregroundStyle(palette.muted)
        }.padding(22)
      }.pageSurface().navigationTitle("Muscles Worked").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Close() } }
    }.presentationDetents([.large])
      .fullScreenCover(item: $side) { face in
        AnatomyDetail(muscles: muscles, heat: heat, face: face)
      }
  }
}

private enum AnatomySide: String, Identifiable, CaseIterable {
  case front = "Front"
  case back = "Back"
  var id: Self { self }
  // The axes of the two silhouettes in the source illustration.
  var center: CGFloat { self == .front ? 336 : 916 }
}

private struct AnatomyDetail: View {
  @Environment(\.palette) private var palette
  @Environment(\.dismiss) private var dismiss
  let muscles: Set<String>
  let heat: MuscleHeat?
  @State var face: AnatomySide
  @State private var scale: CGFloat = 1
  @GestureState private var pinch: CGFloat = 1
  @State private var offset: CGSize = .zero
  @GestureState private var drag: CGSize = .zero

  var body: some View {
    NavigationStack {
      VStack(spacing: 12) {
        Picker("Body view", selection: $face) {
          ForEach(AnatomySide.allCases) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented).padding(.horizontal)
        GeometryReader { proxy in
          let size = proxy.size
          let height = min(size.width * 2.22, size.height)
          let zoom = min(3, max(1, scale * pinch))
          let shift = bounded(drag, zoom: zoom, in: size, height: height)
          MuscleMap(muscles: muscles, heat: heat)
            .frame(width: height, height: height)
            .offset(x: (0.5 - face.center / 1254) * height)
            .frame(width: height * 0.45, height: height)
            .clipped()
            .scaleEffect(zoom)
            .offset(shift)
            .frame(width: size.width, height: size.height)
            .clipped().contentShape(Rectangle())
            .gesture(
              MagnifyGesture()
                .updating($pinch) { value, state, _ in state = value.magnification }
                .onEnded { value in
                  scale = min(3, max(1, scale * value.magnification))
                  offset = bounded(.zero, zoom: scale, in: size, height: height)
                }
            )
            .simultaneousGesture(
              DragGesture()
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { offset = bounded($0.translation, zoom: scale, in: size, height: height) }
            )
            .onTapGesture(count: 2) { toggleZoom() }
        }
        Button(
          scale > 1 ? "Fit to Screen" : "Zoom In",
          systemImage: scale > 1 ? "minus.magnifyingglass" : "plus.magnifyingglass"
        ) {
          toggleZoom()
        }.frame(minHeight: 44).accessibilityIdentifier("anatomy-zoom")
      }.pageSurface().navigationTitle("Muscles Worked").navigationBarTitleDisplayMode(.inline)
        .onChange(of: face) { _, _ in
          offset = .zero
          scale = 1
        }
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }.accessibilityIdentifier("anatomy-done")
          }
        }
    }
  }
  private func toggleZoom() {
    offset = .zero
    scale = scale > 1 ? 1 : 2
  }
  private func bounded(_ delta: CGSize, zoom: CGFloat, in size: CGSize, height: CGFloat) -> CGSize {
    let x = max(0, (height * 0.45 * zoom - size.width) / 2)
    let y = max(0, (height * zoom - size.height) / 2)
    return CGSize(
      width: min(x, max(-x, offset.width + delta.width)),
      height: min(y, max(-y, offset.height + delta.height)))
  }
}
