// Based on Elsepin by N3mo Studio. See Resources/Credits.
#if os(iOS)
  import SwiftUI

  /// Supply a stable, unique ordered set of steps. Keep the editable values in the parent.
  /// All pages are mounted during the transition. Gate focus and any side effects on isCurrent.
  @available(iOS 17, *)
  struct N3moPagePush<ID: Hashable & Sendable, Page: View>: View {
    let steps: [ID]
    @Binding var current: ID
    let theme: SetlinePalette
    let title: (ID) -> String
    let actionTitle: String
    let canAdvance: Bool
    let onFirstBack: (() -> Void)?
    let beforeMove: () -> Void
    let onFinish: () -> Void
    let page: (_ id: ID, _ isCurrent: Bool) -> Page

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var headingFocus: ID?
    @ScaledMetric(relativeTo: .largeTitle) private var headingSize: CGFloat = 38
    @State private var moving = false
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.18)))
    private var backDrag: CGFloat = 0

    init(
      steps: [ID], current: Binding<ID>, theme: SetlinePalette,
      title: @escaping (ID) -> String, actionTitle: String,
      canAdvance: Bool = true, onFirstBack: (() -> Void)? = nil,
      beforeMove: @escaping () -> Void = {}, onFinish: @escaping () -> Void,
      @ViewBuilder page: @escaping (_ id: ID, _ isCurrent: Bool) -> Page
    ) {
      self.steps = steps
      _current = current
      self.theme = theme
      self.title = title
      self.actionTitle = actionTitle
      self.canAdvance = canAdvance
      self.onFirstBack = onFirstBack
      self.beforeMove = beforeMove
      self.onFinish = onFinish
      self.page = page
    }

    private var accent: Color { theme.color(.accent, in: scheme) }
    private var paper: Color { theme.color(.canvas, in: scheme) }
    private var ink: Color { theme.color(.text, in: scheme) }

    var body: some View {
      if let index = steps.firstIndex(of: current) {
        VStack(spacing: 0) {
          navigation(index)
          GeometryReader { proxy in
            ZStack {
              ForEach(steps, id: \.self) { id in
                let active = current == id
                let position = steps.firstIndex(of: id) ?? index
                ScrollView {
                  VStack(alignment: .leading, spacing: 24) {
                    Text(title(id))
                      .font(.system(size: headingSize, weight: .bold))
                      .tracking(-0.9)
                      .fixedSize(horizontal: false, vertical: true)
                      .accessibilityAddTraits(.isHeader)
                      .accessibilityFocused($headingFocus, equals: id)
                    page(id, active)
                  }
                  .padding(.vertical, 24)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.horizontal, 26)
                  .frame(maxWidth: 560)
                  .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollIndicators(.hidden)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Rectangle())
                .simultaneousGesture(backSwipe(from: id, width: proxy.size.width))
                .offset(
                  x: N3moPageMotion.offset(
                    index: position, current: index,
                    width: proxy.size.width) + (moving ? 0 : backDrag)
                )
                .accessibilityHidden(!active)
                .allowsHitTesting(active && !moving)
              }
            }.clipped()
          }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
          Button {
            guard !moving, canAdvance else { return }
            if index == steps.count - 1 {
              beforeMove()
              onFinish()
            } else {
              move(1)
            }
          } label: {
            Text(actionTitle).font(.headline)
              .multilineTextAlignment(.center)
              .padding(.vertical, 12)
              .frame(maxWidth: .infinity, minHeight: 54)
          }
          .accessibilityIdentifier("setup-continue")
          .buttonStyle(
            N3moContinueStyle(
              accent: accent, ink: theme.color(.onAccent, in: scheme),
              radius: theme.style == .bloom ? 28 : CGFloat(theme.cornerRadius))
          )
          .disabled(!canAdvance)
          .padding(.horizontal, 24)
          .padding(.vertical, 10)
          .frame(maxWidth: 560)
          .frame(maxWidth: .infinity)
          .background(paper)
        }
        .allowsHitTesting(!moving)
        .foregroundStyle(ink)
        .tint(accent)
        .background(paper.ignoresSafeArea())
      }
    }

    private func backSwipe(from id: ID, width: CGFloat) -> some Gesture {
      DragGesture(minimumDistance: 18, coordinateSpace: .global)
        .updating($backDrag) { value, distance, _ in
          guard !moving, !reduceMotion, id == current, id != steps.first else { return }
          distance = N3moPageMotion.backDistance(value.translation, width: width)
        }
        .onEnded { value in
          guard !moving, id == current, id != steps.first,
            N3moPageMotion.completesBack(
              value.translation, predicted: value.predictedEndTranslation, width: width)
          else { return }
          move(-1)
        }
    }

    private func navigation(_ index: Int) -> some View {
      ZStack {
        if steps.count > 1 {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
              ForEach(steps.indices, id: \.self) { i in
                Capsule().fill(i <= index ? accent : ink.opacity(0.16)).frame(width: 24, height: 4)
              }
            }.fixedSize()
            Text("\(index + 1) / \(steps.count)").font(.subheadline).monospacedDigit()
          }
          .padding(.horizontal, 48)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("Step \(index + 1) of \(steps.count)")
        }
        if index > 0 || onFirstBack != nil {
          HStack {
            Button {
              guard !moving else { return }
              if index > 0 {
                move(-1)
              } else {
                beforeMove()
                onFirstBack?()
              }
            } label: {
              Image(systemName: "chevron.backward")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Back")
            Spacer()
          }
        }
      }
      .frame(minHeight: 44)
      .padding(.horizontal, 16)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
      .padding(.top, 4)
    }

    private func move(_ delta: Int) {
      guard let index = steps.firstIndex(of: current),
        let next = N3moPageMotion.destination(
          from: index, by: delta, count: steps.count,
          moving: moving)
      else { return }
      let target = steps[next]
      beforeMove()
      headingFocus = nil
      if reduceMotion {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { current = target }
        headingFocus = target
        return
      }
      moving = true
      withAnimation(
        .timingCurve(1.0 / 3, 0, 2.0 / 3, 1, duration: N3moPageMotion.seconds),
        completionCriteria: .removed
      ) {
        current = target
      } completion: {
        moving = false
        if current == target { headingFocus = target }
      }
    }
  }

  @available(iOS 17, *)
  private struct N3moContinueStyle: ButtonStyle {
    let accent: Color
    let ink: Color
    let radius: CGFloat
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
      let down = enabled && configuration.isPressed
      let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
      configuration.label
        .foregroundStyle(ink)
        .background(accent, in: shape)
        .contentShape(shape)
        .opacity(enabled ? 1 : 0.4)
        .animation(
          down || reduceMotion || !enabled ? nil : .spring(response: 0.24, dampingFraction: 1)
        ) { content in
          content.opacity(down ? 0.78 : 1).scaleEffect(down && !reduceMotion ? 0.975 : 1)
        }
    }
  }
#endif
