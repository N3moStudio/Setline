import SwiftUI
import UIKit

enum DisplayChoice: String, CaseIterable {
  case suggested = "Theme default"
  case system = "System"
  case light = "Light"
  case dark = "Dark"
  func scheme(for style: N3moTheme?) -> ColorScheme? {
    switch self {
    case .suggested:
      if let style { return style.suggestedScheme }
      return .dark
    case .system: return nil
    case .light: return .light
    case .dark: return .dark
    }
  }
}

struct SetlinePalette {
  var style: N3moTheme?
  var scheme: ColorScheme = .dark
  var cornerRadius: Double { style?.cornerRadius ?? 18 }
  var accent: Color { color(.accent, in: scheme) }
  var onAccent: Color { color(.onAccent, in: scheme) }
  var secondary: Color { color(.secondary, in: scheme) }
  var text: Color { color(.text, in: scheme) }
  var muted: Color { color(.muted, in: scheme) }
  var surface: Color { color(.surface, in: scheme) }
  var canvas: Color { color(.canvas, in: scheme) }
  var raised: Color { style == nil && scheme == .dark ? Color.raised : surface }
  func color(_ ink: N3moTheme.Ink, in mode: ColorScheme) -> Color {
    if let style { return style.color(ink, in: mode) }
    switch ink {
    case .accent: return mode == .dark ? .sky : Color(red: 0.04, green: 0.38, blue: 0.62)
    case .onAccent: return .white
    case .secondary: return mode == .dark ? .sky : .blue
    case .canvas: return mode == .dark ? .black : Color(uiColor: .systemGroupedBackground)
    case .surface: return mode == .dark ? .tile : .white
    case .text: return mode == .dark ? .white : .black
    case .muted: return mode == .dark ? Color(white: 0.66) : Color(white: 0.36)
    }
  }
}

private struct PaletteKey: EnvironmentKey {
  static let defaultValue = SetlinePalette()
}
extension EnvironmentValues {
  var palette: SetlinePalette {
    get { self[PaletteKey.self] }
    set { self[PaletteKey.self] = newValue }
  }
}

struct AppearanceHost: View {
  @AppStorage("setline.theme") private var style = "setline"
  @AppStorage("setline.display") private var display = DisplayChoice.suggested
  @AppStorage("setline.interfaceSize") private var size = N3moSize.defaultSize
  @Environment(\.colorScheme) private var system
  var body: some View {
    let theme = N3moTheme(rawValue: style)
    let preferred = display.scheme(for: theme)
    let palette = SetlinePalette(style: theme, scheme: preferred ?? system)
    Root().workoutLiveActivity().modifier(N3moPresentation(scale: size))
      .environment(\.palette, palette)
      .tint(palette.accent)
      .environment(\.colorScheme, palette.scheme)
      .background {
        WindowMode(scheme: preferred).frame(width: 0, height: 0).accessibilityHidden(true)
      }
  }
}

// Change the presenting window as well as SwiftUI's colors. In particular,
// a Settings sheet can stay open while the app returns to the system scheme.
private struct WindowMode: UIViewRepresentable {
  let scheme: ColorScheme?
  func makeUIView(context: Context) -> Anchor {
    let view = Anchor()
    view.isUserInteractionEnabled = false
    return view
  }
  func updateUIView(_ view: Anchor, context: Context) {
    switch scheme {
    case .light: view.mode = .light
    case .dark: view.mode = .dark
    default: view.mode = .unspecified
    }
    view.apply()
  }
  final class Anchor: UIView {
    var mode: UIUserInterfaceStyle = .unspecified
    override func didMoveToWindow() {
      super.didMoveToWindow()
      apply()
    }
    func apply() {
      guard let window, window.overrideUserInterfaceStyle != mode else { return }
      window.overrideUserInterfaceStyle = mode
    }
  }
}

struct AppearanceView: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  @AppStorage("setline.theme") private var selected = "setline"
  @AppStorage("setline.interfaceSize") private var size = N3moSize.defaultSize
  @AppStorage("setline.display") private var display = DisplayChoice.suggested

  var body: some View {
    Form {
      Section {
        let columns =
          type >= .xxLarge
          ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 142), spacing: 10)]
        LazyVGrid(columns: columns, spacing: 10) {
          themeButton(nil)
          ForEach(N3moTheme.allCases) { themeButton($0) }
        }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
      } header: {
        SettingsHeading("Theme")
      }
      Section {
        Picker("Mode", selection: $display) {
          ForEach(DisplayChoice.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.accessibilityIdentifier("display-mode")
      } header: {
        SettingsHeading("Display")
      }.listRowBackground(palette.surface)
      N3moSizeSection(scale: $size, surface: palette.surface, symbolColor: palette.secondary)
        .tint(palette.accent)
    }.settingsPage("Appearance")
  }

  private func themeButton(_ theme: N3moTheme?) -> some View {
    let key = theme?.rawValue ?? "setline"
    let name = theme?.title ?? "Setline"
    let active = selected == key
    let sample = SetlinePalette(style: theme)
    let shape = RoundedRectangle(cornerRadius: min(16, palette.cornerRadius), style: .continuous)
    return Button {
      selected = key
    } label: {
      HStack(spacing: 9) {
        LinearGradient(
          stops: [
            .init(color: sample.color(.accent, in: .dark), location: 0.5),
            .init(color: sample.color(.accent, in: .light), location: 0.5),
          ], startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .frame(width: 28, height: 28).clipShape(Circle())
        .overlay(Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 1))
        Text(name).font(.subheadline.weight(.medium)).foregroundStyle(palette.text)
          .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if active {
          Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.accent)
        }
      }.padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .background(palette.surface, in: shape)
        .overlay { if active { shape.strokeBorder(palette.accent, lineWidth: 1.5) } }
        .contentShape(shape)
    }.buttonStyle(.plain).accessibilityLabel(name)
      .accessibilityValue(theme?.detail ?? "Sky blue and black")
      .accessibilityAddTraits(active ? .isSelected : [])
      .accessibilityIdentifier("appearance.theme." + key)
  }
}

struct ThemeChoices: View {
  @AppStorage("setline.theme") private var selected = "setline"
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    choice(nil)
    ForEach(N3moTheme.allCases) { theme in choice(theme) }
  }
  private func choice(_ theme: N3moTheme?) -> some View {
    let key = theme?.rawValue ?? "setline"
    let active = selected == key
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
    return Button {
      selected = key
    } label: {
      layout {
        HStack(spacing: 10) {
          Image(systemName: active ? "checkmark.circle.fill" : "circle").foregroundStyle(
            active ? palette.accent : palette.muted)
          VStack(alignment: .leading, spacing: 3) {
            Text(theme?.title ?? "Setline").font(.headline).foregroundStyle(palette.text)
            Text(theme?.detail ?? "Original · Sky blue & black").font(.caption).foregroundStyle(
              palette.muted)
          }
        }
        if !type.isAccessibilitySize { Spacer(minLength: 4) }
        HStack(spacing: 4) {
          swatch(theme, .light)
          swatch(theme, .dark)
        }.accessibilityHidden(true)
      }.frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      .accessibilityIdentifier("theme-" + key)
  }
  private func swatch(_ theme: N3moTheme?, _ scheme: ColorScheme) -> some View {
    let sample = SetlinePalette(style: theme, scheme: scheme)
    return HStack(spacing: 4) {
      Text("Aa").font(.system(size: 13, weight: .bold)).foregroundStyle(sample.text)
      Circle().fill(sample.accent).frame(width: 16, height: 16)
        .overlay(Circle().fill(sample.onAccent).frame(width: 5, height: 5))
    }.padding(5).background(sample.surface, in: RoundedRectangle(cornerRadius: 6))
      .padding(4).background(sample.canvas, in: RoundedRectangle(cornerRadius: 9))
      .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.gray.opacity(0.25)))
  }
}

private struct PageSurface: ViewModifier {
  @Environment(\.palette) var palette
  func body(content: Content) -> some View {
    content.scrollContentBackground(.hidden).background(palette.canvas.ignoresSafeArea())
      .foregroundStyle(palette.text)
  }
}
private struct CardSurface: ViewModifier {
  @Environment(\.palette) var palette
  @Environment(\.n3moSize) var size
  @Environment(\.dynamicTypeSize) var type
  var color: Color?
  var padding: CGFloat
  func body(content: Content) -> some View {
    let inset = size.metric(
      regular: padding, compact: padding - 2, accessibility: type.isAccessibilitySize)
    content.padding(inset).frame(maxWidth: .infinity, alignment: .leading)
      .background(
        color ?? palette.surface,
        in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
  }
}
private struct PrimaryLabel: ViewModifier {
  @Environment(\.palette) var palette
  func body(content: Content) -> some View {
    let radius = palette.style == .bloom || palette.style == nil ? 28 : palette.cornerRadius
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    content.font(.body.weight(.medium)).foregroundStyle(palette.onAccent).padding(.horizontal, 22)
      .frame(minHeight: 51).background(
        LinearGradient(
          colors: [palette.accent, palette.accent.opacity(palette.style == nil ? 0.8 : 1)],
          startPoint: .topLeading, endPoint: .bottomTrailing), in: shape
      )
      .overlay(shape.stroke(.white.opacity(palette.style == nil ? 0.25 : 0)))
  }
}
extension View {
  func card(_ color: Color? = nil, padding: CGFloat = 16) -> some View {
    modifier(CardSurface(color: color, padding: padding))
  }
  func blueButton() -> some View { modifier(PrimaryLabel()) }
  func pageSurface() -> some View { modifier(PageSurface()) }
}

struct DesignNotices: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        Text("Presentation components based on Elsepin by N3mo Studio.").font(.headline)
        ForEach(["Elsepin-MIT", "Elsepin-Source-License"], id: \.self) { name in
          if let url = Bundle.main.url(
            forResource: name, withExtension: "txt", subdirectory: "Credits"),
            let text = try? String(contentsOf: url, encoding: .utf8)
          {
            Text(text).font(.footnote)
          }
        }
      }.padding()
    }.pageSurface().navigationTitle("Credits")
  }
}
