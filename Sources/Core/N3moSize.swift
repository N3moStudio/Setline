// Sizing adapted from Elsepin by N3mo Studio. See Credits for the MIT notice.
import Foundation

enum N3moSize: Int, CaseIterable, Sendable {
  case ultraCompact = -2
  case extraCompact = -1
  case compact = 0
  case small, standard, large, largest
  static let defaultSize = Self.ultraCompact
  static func read(_ raw: Int) -> Self { Self(rawValue: raw) ?? defaultSize }

  var title: String {
    switch self {
    case .ultraCompact: return "Ultra compact"
    case .extraCompact: return "Extra compact"
    case .compact: return "Compact"
    case .small: return "Small"
    case .standard: return "Standard"
    case .large: return "Large"
    case .largest: return "Largest"
    }
  }

  // Elsepin Standard is one category below the system. Never reduce accessibility sizes.
  func category(_ index: Int, accessibility: Bool) -> Int {
    guard !accessibility, (0...6).contains(index) else { return index }
    return min(6, max(0, index + rawValue - 3))
  }
  var compactSteps: Int { max(0, -rawValue) }
  var extraTextSpacing: CGFloat {
    CGFloat(max(0, Self.standard.rawValue - max(0, rawValue) - compactSteps)) * 2
  }
  func metric(regular: CGFloat, compact: CGFloat, step: CGFloat = 1, accessibility: Bool) -> CGFloat
  {
    guard rawValue <= 0, !accessibility else { return regular }
    return max(0, compact - CGFloat(compactSteps) * step)
  }
  func adjusted(by step: Int) -> Self? {
    guard step == -1 || step == 1 else { return nil }
    return Self(rawValue: rawValue + step)
  }
}

// Each app supplies only fixed directory titles and synonyms. No personal contents are indexed.
#if os(iOS)
  import SwiftUI

  extension N3moSize {
    func relative(to original: DynamicTypeSize) -> DynamicTypeSize {
      let types: [DynamicTypeSize] = [
        .xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
      ]
      guard !original.isAccessibilitySize, let index = types.firstIndex(of: original) else {
        return original
      }
      return types[category(index, accessibility: false)]
    }
  }

  private struct N3moScaleKey: EnvironmentKey { static let defaultValue = N3moSize.defaultSize }
  private struct N3moOriginalKey: EnvironmentKey { static let defaultValue: DynamicTypeSize? = nil }

  extension EnvironmentValues {
    var n3moSize: N3moSize {
      get { self[N3moScaleKey.self] }
      set { self[N3moScaleKey.self] = newValue }
    }
    fileprivate var n3moOriginal: DynamicTypeSize? {
      get { self[N3moOriginalKey.self] }
      set { self[N3moOriginalKey.self] = newValue }
    }
  }

  struct N3moPresentation: ViewModifier {
    let scale: N3moSize
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.n3moOriginal) private var original
    func body(content: Content) -> some View {
      let base = original ?? size
      content.fontDesign(.rounded)
        .dynamicTypeSize(scale.relative(to: base))
        .environment(\.n3moOriginal, base)
        .environment(\.n3moSize, scale)
    }
  }

  struct N3moSizeSection: View {
    @Binding var scale: N3moSize
    @Environment(\.dynamicTypeSize) private var type
    var surface: Color
    var symbolColor: Color
    private var selection: Binding<Double> {
      Binding(
        get: { Double(scale.rawValue) },
        set: { newValue in
          if let value = N3moSize(rawValue: Int(newValue.rounded())) { scale = value }
        })
    }
    private func change(_ step: Int, icon: String, title: LocalizedStringKey) -> some View {
      let next = scale.adjusted(by: step)
      return Button {
        if let next { scale = next }
      } label: {
        Image(systemName: icon).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }
      .buttonStyle(.borderless)
      .accessibilityLabel(Text(title))
      .accessibilityIdentifier(step < 0 ? "appearance.decrease" : "appearance.increase")
      .disabled(next == nil)
    }
    var body: some View {
      Section {
        VStack(alignment: .leading, spacing: 8) {
          let header =
            type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 8))
          header {
            Text("Interface size")
            if !type.isAccessibilitySize { Spacer(minLength: 0) }
            Text(scale.title).foregroundStyle(.secondary)
              .accessibilityIdentifier("appearance.scaleTitle")
          }
          HStack(spacing: 4) {
            change(-1, icon: "textformat.size.smaller", title: "Decrease interface size")
            Slider(value: selection, in: -2...4, step: 1) { Text("Interface size") }
              .labelsHidden().frame(minHeight: 44)
              .accessibilityValue(Text(scale.title))
              .accessibilityIdentifier("appearance.interfaceScale")
            change(1, icon: "textformat.size.larger", title: "Increase interface size")
          }
        }.padding(.vertical, 4)
        if scale != .defaultSize {
          Button {
            scale = .defaultSize
          } label: {
            HStack(spacing: 14) {
              Image(systemName: "arrow.counterclockwise").foregroundStyle(symbolColor)
                .accessibilityHidden(true)
              Text("Reset to Ultra compact").multilineTextAlignment(.leading)
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(
              Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("appearance.resetScale")
        }
      } header: {
        Text("Text & spacing").font(.headline).textCase(nil).padding(.bottom, 8)
      }
      .listRowBackground(surface)
      .listRowSeparatorTint(Color.primary.opacity(0.10))
    }
  }
#endif
