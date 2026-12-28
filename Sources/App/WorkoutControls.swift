import SwiftUI

struct ExerciseRest: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var type
  let exercise: Exercise
  @State private var draft: Int?
  @State private var preciseTime: Int?
  @State private var showOptions = false

  private var saved: Int { store.log.rest(for: exercise) }
  private var seconds: Int { draft ?? saved }

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 4) {
        Text("Rest Timer").font(.headline).accessibilityAddTraits(.isHeader)
        Text(exercise.name).font(.subheadline).foregroundStyle(palette.muted)
          .multilineTextAlignment(.center).lineLimit(type.isAccessibilitySize ? 4 : 2)
      }.padding(.horizontal, 48).frame(maxWidth: .infinity, minHeight: 46)
        .overlay(alignment: .topTrailing) {
          Button {
            showOptions = true
          } label: {
            Image(systemName: "slider.horizontal.3").font(.title3)
              .frame(width: 40, height: 40).background(palette.raised, in: Circle())
              .frame(width: 46, height: 46).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel("Timer settings")
            .accessibilityIdentifier("rest-picker-options")
        }
      Spacer(minLength: 0)
      Picker("Rest time", selection: Binding(get: { seconds }, set: { draft = $0 })) {
        ForEach(values, id: \.self) { value in
          Text(label(value)).font(.title3.monospacedDigit()).tag(value)
        }
      }.pickerStyle(.wheel).labelsHidden().frame(height: type.isAccessibilitySize ? 216 : 178)
        .clipped().accessibilityIdentifier("rest-duration")
      Spacer(minLength: 0)
      Button {
        if seconds != saved { store.log.setRest(seconds, for: exercise) }
        dismiss()
      } label: {
        Text("Done").font(.headline).foregroundStyle(palette.onAccent)
          .frame(maxWidth: .infinity, minHeight: 46)
          .background(palette.accent, in: RoundedRectangle(cornerRadius: 10))
      }.buttonStyle(.plain).accessibilityIdentifier("save-exercise-rest")
    }.padding(.horizontal, 16).padding(.top, 23).padding(.bottom, 10)
      .foregroundStyle(palette.text)
      .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(328)])
      .presentationBackground(palette.surface).presentationDragIndicator(.visible)
      .sheet(isPresented: $showOptions) {
        NavigationStack {
          TimerPreferences()
            .safeAreaInset(edge: .top, spacing: 0) { shortcuts }
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                Button("Close", systemImage: "xmark") { showOptions = false }
                  .labelStyle(.iconOnly).accessibilityIdentifier("rest-options-close")
              }
            }
        }
      }
  }

  private var shortcuts: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(exercise.name).font(.headline).lineLimit(2)
      Stepper(
        label(seconds),
        value: Binding(
          get: { seconds },
          set: {
            draft = $0
            preciseTime = $0
          }),
        in: 0...3600, step: 5
      ).monospacedDigit().accessibilityLabel("Adjust rest by five seconds")
        .accessibilityValue(label(seconds))
      HStack(spacing: 8) {
        ForEach([0, 60, 120, 180], id: \.self) { value in
          Button {
            draft = value
          } label: {
            Text(value == 0 ? "Off" : clock(value)).monospacedDigit()
              .lineLimit(1).minimumScaleFactor(0.65)
              .frame(maxWidth: .infinity, minHeight: 44)
              .background(palette.raised, in: RoundedRectangle(cornerRadius: 10))
          }.buttonStyle(.plain).foregroundStyle(seconds == value ? palette.accent : palette.text)
            .accessibilityIdentifier("rest-choice-" + String(value))
            .accessibilityAddTraits(seconds == value ? .isSelected : [])
        }
      }
    }.padding(.horizontal, 20).padding(.vertical, 10).background(palette.canvas)
  }

  private func label(_ value: Int) -> String {
    if value == 0 { return "Off" }
    if value < 60 { return "\(value)s" }
    return "\(value / 60)min \(value % 60)s"
  }

  private var values: [Int] {
    var times = Set(stride(from: 0, through: 120, by: 5))
    times.formUnion(stride(from: 135, through: 900, by: 15))
    times.formUnion(stride(from: 960, through: 3600, by: 60))
    // Keep the wheel stable while scrolling past an imported or fine-tuned time.
    times.insert(saved)
    if let preciseTime { times.insert(preciseTime) }
    return times.sorted()
  }
}

struct EffortPicker: View {
  @Environment(\.palette) private var palette
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var type
  @Binding var entry: Entry
  @State private var rating: Double?
  private var slider: Binding<Double> {
    Binding(get: { rating ?? 1 }, set: { rating = EffortScale.rounded($0) })
  }
  var body: some View {
    VStack(spacing: 12) {
      HStack(alignment: .firstTextBaseline) {
        Text("RPE").font(.headline)
        Spacer()
        Text(rating.map { display($0) } ?? "—")
          .font(.title2.bold().monospacedDigit())
          .foregroundStyle(rating == nil ? palette.muted : palette.text)
          .accessibilityIdentifier("effort-value")
      }.foregroundStyle(palette.text)
      Slider(value: slider, in: 1...10) { Text("Rate of perceived exertion") }
        .labelsHidden().tint(palette.text)
        .frame(minHeight: 50).accessibilityIdentifier("effort-slider")
        .accessibilityValue(rating.map { display($0) + " RPE" } ?? "Not set")
        .accessibilityAdjustableAction { direction in
          if direction == .increment { slider.wrappedValue = (rating ?? 0.5) + 0.5 }
          if direction == .decrement { slider.wrappedValue = (rating ?? 1.5) - 0.5 }
        }
        .sensoryFeedback(.selection, trigger: rating)
      HStack(spacing: 18) {
        Button("Clear") {
          entry.rpe = nil
          dismiss()
        }
        .frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(palette.muted)
        .accessibilityIdentifier("effort-clear")
        Button {
          entry.rpe = rating
          dismiss()
        } label: {
          Label("Done", systemImage: "checkmark").font(.headline)
            .foregroundStyle(palette.canvas).frame(maxWidth: .infinity, minHeight: 46)
            .background(palette.text, in: RoundedRectangle(cornerRadius: 11))
        }.buttonStyle(.plain).accessibilityIdentifier("effort-save")
      }
    }.padding(.horizontal, 24).padding(.top, 14)
      .onAppear { rating = entry.rpe }
      .presentationDetents(type.isAccessibilitySize ? [.medium, .large] : [.height(207)])
      .presentationBackground(palette.surface).presentationDragIndicator(.visible)
  }
}

struct WorkoutMetrics: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let session: Session
  @State private var showMap = false
  var body: some View {
    HStack {
      TimelineView(.periodic(from: .now, by: 1)) { t in
        let elapsed = clock(Int(session.activeSeconds(at: t.date)))
        if session.end == nil && store.log.current?.id == session.id {
          Button {
            store.log.current?.togglePause()
          } label: {
            value(session.pausedAt == nil ? "Duration" : "Resume", elapsed)
              .frame(minHeight: 44).contentShape(Rectangle())
          }.buttonStyle(.plain)
            .accessibilityLabel(session.pausedAt == nil ? "Pause workout" : "Resume workout")
            .accessibilityValue(elapsed).accessibilityIdentifier("pause-workout")
        } else {
          value("Duration", elapsed)
        }
      }
      value(
        "Volume",
        display(store.unit.display(store.log.load(for: session))) + " " + store.unit.rawValue)
      value("Sets", String(session.completed))
      Button {
        showMap = true
      } label: {
        MuscleMap(muscles: session.muscles).frame(width: 58, height: 58)
      }.buttonStyle(.plain).accessibilityLabel("Show muscles worked").accessibilityIdentifier(
        "show-muscles"
      )
      .sheet(isPresented: $showMap) { WorkedMuscles(muscles: session.muscles) }
    }
  }
  private func value(_ label: String, _ amount: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 3) {
        Text(label)
        if session.end == nil && label == "Duration" {
          Image(systemName: "pause.fill").imageScale(.small)
        }
      }.font(.caption).foregroundStyle(palette.muted)
      Text(amount).font(.body.weight(.medium).monospacedDigit()).foregroundStyle(
        ["Duration", "Resume"].contains(label) ? palette.accent : palette.text
      ).lineLimit(1).minimumScaleFactor(0.6)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct PreviousSetButton: View {
  @Environment(\.palette) private var palette
  let previous: Entry?
  @Binding var entry: Entry
  let unit: Unit
  let showBasis: Bool
  @State private var confirmCopy = false
  var body: some View {
    Button {
      guard let previous else { return }
      if previous.countsPerSide != entry.countsPerSide {
        confirmCopy = true
        return
      }
      entry = previous.recalled(id: entry.id, for: entry)
    } label: {
      VStack(spacing: 2) {
        if let previous {
          Text(short(previous)).lineLimit(2).minimumScaleFactor(0.65)
          if let rating = previous.rpe { Text("@ " + display(rating) + " RPE").font(.caption2) }
        } else {
          Text("—")
        }
      }.font(.caption.monospacedDigit()).foregroundStyle(palette.muted).frame(
        maxWidth: .infinity, minHeight: 44)
    }.buttonStyle(.plain).disabled(previous == nil || entry.done || entry.started != nil)
      .accessibilityLabel(
        previous.map {
          "Previous " + $0.summary(unit) + (showBasis && !$0.countsPerSide ? " total" : "")
        } ?? "No previous set"
      )
      .alert("Copy previous reps?", isPresented: $confirmCopy) {
        if let previous {
          Button(previous.countsPerSide ? "Copy per side" : "Copy total") {
            var plan = entry
            plan.repsPerSide = previous.countsPerSide
            plan.repRange = nil
            var copy = previous.recalled(id: entry.id, for: plan)
            copy.repsPerSide = previous.countsPerSide
            entry = copy
          }
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("This changes how reps are counted for this set and removes its rep range.")
      }
  }
  private func short(_ entry: Entry) -> String {
    if entry.reps > 0 && (entry.kg > 0 || entry.zeroLoad == true) {
      return display(unit.display(entry.kg)) + unit.rawValue + " × "
        + String(entry.reps) + (entry.countsPerSide ? "/side" : (showBasis ? " total" : ""))
    }
    var value = entry
    value.type = .normal
    value.rpe = nil
    return value.summary(unit) + (showBasis && !entry.countsPerSide ? " total" : "")
  }
}
