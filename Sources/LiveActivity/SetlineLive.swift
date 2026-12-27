import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

private let sky = Color(red: 0.4, green: 0.79, blue: 1)
private typealias WorkoutContext = ActivityViewContext<WorkoutAttributes>

@main
struct SetlineLive: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutAttributes.self) { context in
      VStack(spacing: 6) {
        HStack {
          WorkoutTitle(state: context.state)
          Spacer(minLength: 8)
          WorkoutDuration(start: context.state.start, pausedAt: context.state.pausedAt)
        }
        WorkoutSummary(context: context)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 10)
      .activityBackgroundTint(Color.black.opacity(0.92))
      .activitySystemActionForegroundColor(sky)
      .widgetURL(context.resumeURL)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          WorkoutTitle(state: context.state).padding(.leading, 5)
        }
        DynamicIslandExpandedRegion(.trailing) {
          WorkoutDuration(start: context.state.start, pausedAt: context.state.pausedAt).padding(
            .trailing, 5)
        }
        DynamicIslandExpandedRegion(.bottom) {
          WorkoutSummary(context: context)
            .padding(.horizontal, 6)
            .padding(.bottom, 4)
        }
      } compactLeading: {
        WorkoutSymbol(resting: context.restEnd != nil)
      } compactTrailing: {
        if context.state.pausedAt != nil {
          Image(systemName: "pause.fill").accessibilityLabel("Paused")
        } else if context.restEnd == nil, let next = context.state.next {
          Text("\(next.number)/\(next.total)")
            .font(.caption.bold().monospacedDigit())
            .lineLimit(1).minimumScaleFactor(0.75)
            .accessibilityLabel("Set \(next.number) of \(next.total)")
        } else {
          WorkoutClock(start: context.state.start, until: context.restEnd)
            .font(.caption.bold())
            .frame(width: 56)
        }
      } minimal: {
        WorkoutSymbol(resting: context.restEnd != nil)
      }
      .keylineTint(sky)
      .widgetURL(context.resumeURL)
    }
  }
}

extension ActivityViewContext where Attributes == WorkoutAttributes {
  fileprivate var resumeURL: URL? {
    URL(string: "setline://workout/" + attributes.sessionID.uuidString)
  }
  fileprivate var restEnd: Date? {
    guard !isStale, let end = state.restUntil, end > .now else { return nil }
    return end
  }
}

private struct WorkoutSymbol: View {
  let resting: Bool
  var body: some View {
    Image(systemName: resting ? "timer" : "dumbbell.fill")
      .foregroundStyle(sky)
      .accessibilityLabel(resting ? "Rest" : "Workout")
  }
}

private struct WorkoutTitle: View {
  let state: WorkoutAttributes.ContentState
  var body: some View {
    HStack(spacing: 6) {
      WorkoutSymbol(resting: false)
      Text(state.title).lineLimit(1).privacySensitive()
    }
    .foregroundStyle(.white.opacity(0.7))
    .font(.caption.weight(.medium))
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
  }
}

private struct WorkoutDuration: View {
  let start: Date
  let pausedAt: Date?
  var body: some View {
    Group {
      if let pausedAt {
        let seconds = max(0, Int(pausedAt.timeIntervalSince(start)))
        Text(String(format: "%d:%02d", seconds / 60, seconds % 60)).monospacedDigit()
      } else {
        WorkoutClock(start: start)
      }
    }
    .font(.caption)
    .frame(width: 78)
    .accessibilityLabel("Workout duration")
  }
}

private struct WorkoutClock: View {
  let start: Date
  var until: Date?

  var body: some View {
    Group {
      if let until {
        Text(timerInterval: min(start, until)...until, countsDown: true)
          .foregroundStyle(sky)
      } else {
        Text(start, style: .timer)
          .foregroundStyle(.white)
      }
    }
    .monospacedDigit()
    .lineLimit(1)
    .minimumScaleFactor(0.75)
    .multilineTextAlignment(until == nil ? .trailing : .center)
  }
}

private struct WorkoutSummary: View {
  let context: WorkoutContext

  var body: some View {
    let state = context.state
    let end = context.restEnd
    VStack(spacing: 6) {
      if state.pausedAt != nil {
        Label("Workout paused", systemImage: "pause.fill").frame(minHeight: 44)
      } else if let next = state.next {
        HStack(spacing: 9) {
          ExerciseArt(key: next.artwork)
          VStack(alignment: .leading, spacing: 2) {
            Text(next.exercise).font(.subheadline.weight(.medium))
              .lineLimit(1).minimumScaleFactor(0.8)
            Text("Set \(next.number) of \(next.total)")
              .font(.caption).foregroundStyle(.white.opacity(0.68))
          }
          Spacer(minLength: 0)
        }
        .privacySensitive()
        if end == nil {
          HStack(spacing: 8) {
            Text(next.values).font(.title3.weight(.medium))
              .lineLimit(1).minimumScaleFactor(0.7).privacySensitive()
            Spacer(minLength: 0)
            if let key = next.completionKey {
              // The intent-backed toggle gives immediate on-state feedback.
              // A new set key resets the control. A second tap on the old
              // target cannot undo a completed set.
              Toggle(
                isOn: false,
                intent: WorkoutControlIntent(
                  .complete, session: context.attributes.sessionID, target: key)
              ) {
                Image(systemName: "checkmark").font(.headline.bold())
                  .foregroundStyle(.white)
                  .frame(minWidth: 26, minHeight: 28)
              }
              .toggleStyle(.button)
              .buttonBorderShape(.roundedRectangle(radius: 12))
              .tint(.green)
              .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
              .frame(minWidth: 44, minHeight: 44)
              .accessibilityLabel("Complete set")
              .id(key)
            } else if let url = context.resumeURL {
              Link(destination: url) {
                Image(systemName: "pencil").font(.headline)
                  .frame(width: 44, height: 44)
                  .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
              }.accessibilityLabel("Edit set in Setline")
            }
          }
        }
      } else if let add = context.resumeURL?.appendingPathComponent("add") {
        Link(destination: add) {
          Label("Add an exercise", systemImage: "plus").font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 44)
        }
      }
      if let end, let key = state.restKey {
        RestControls(
          session: context.attributes.sessionID,
          start: state.restStartedAt ?? state.start, end: end, target: key)
      }
    }
    .foregroundStyle(.white)
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
  }
}

private struct ExerciseArt: View {
  let key: String
  var body: some View {
    Group {
      if key.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }),
        let path = Bundle.main.url(forResource: key, withExtension: "png", subdirectory: "Art"),
        let image = UIImage(contentsOfFile: path.path)
      {
        Image(uiImage: image).resizable().scaledToFit()
      } else {
        WorkoutSymbol(resting: false)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(sky.opacity(0.18))
      }
    }.frame(width: 40, height: 40).clipShape(Circle()).accessibilityHidden(true)
  }
}

private struct RestControls: View {
  let session: UUID
  let start: Date
  let end: Date
  let target: String

  var body: some View {
    VStack(spacing: 1) {
      ProgressView(timerInterval: min(start, end)...end, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .progressViewStyle(.linear).tint(sky).accessibilityHidden(true)
      HStack(spacing: 6) {
        control(.subtract, "−15s", "Subtract 15 seconds")
        WorkoutClock(start: start, until: end).font(.headline)
          .frame(maxWidth: .infinity)
          .accessibilityLabel("Rest remaining")
        control(.add, "+15s", "Add 15 seconds")
        control(.skip, "Skip", "Skip rest")
      }
    }
  }

  private func control(_ action: WorkoutControlIntent.Action, _ text: String, _ label: String)
    -> some View
  {
    Button(intent: WorkoutControlIntent(action, session: session, target: target)) {
      Text(text)
        .font(.subheadline.weight(.medium))
        .foregroundStyle(action == .skip ? Color.black : .white)
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(width: 58, height: 34)
        .background(action == .skip ? sky : Color.white.opacity(0.16), in: Capsule())
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }
}
