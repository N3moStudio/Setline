import ActivityKit
import SwiftUI
import WidgetKit

private let sky = Color(red: 0.4, green: 0.79, blue: 1)
private typealias WorkoutContext = ActivityViewContext<WorkoutAttributes>

@main
struct SetlineLive: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutAttributes.self) { context in
      WorkoutSummary(context: context)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .activityBackgroundTint(Color.black.opacity(0.92))
        .activitySystemActionForegroundColor(sky)
        .widgetURL(context.resumeURL)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.bottom) {
          WorkoutSummary(context: context)
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
      } compactLeading: {
        WorkoutSymbol(resting: context.restEnd != nil)
      } compactTrailing: {
        WorkoutClock(start: context.state.start, until: context.restEnd)
          .font(.caption.bold())
          .frame(width: 56)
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
    .multilineTextAlignment(.trailing)
  }
}

private struct WorkoutSummary: View {
  let context: WorkoutContext

  var body: some View {
    let state = context.state
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        WorkoutSymbol(resting: false)
        Text(state.title)
          .lineLimit(1)
          .truncationMode(.tail)
          .privacySensitive()
        Spacer(minLength: 0)
        WorkoutClock(start: state.start)
          .frame(width: 92)
          .accessibilityLabel("Duration")
      }
      .font(.headline)
      HStack(spacing: 8) {
        Text(state.sets == 1 ? "1 set" : "\(state.sets) sets")
        Text("·").accessibilityHidden(true)
        Text(state.volume).privacySensitive()
        Spacer(minLength: 0)
        if let end = context.restEnd {
          HStack(spacing: 0) {
            Text("Rest").foregroundStyle(sky)
            WorkoutClock(start: state.start, until: end)
              .frame(width: 62)
          }
          .fontWeight(.semibold)
          .accessibilityElement(children: .combine)
        }
      }
      .font(.subheadline)
      .foregroundStyle(.white.opacity(0.8))
      .lineLimit(1)
      .minimumScaleFactor(0.8)
    }
    .foregroundStyle(.white)
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
  }
}
