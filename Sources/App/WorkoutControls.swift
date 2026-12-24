import SwiftUI

struct ExerciseRest: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  var exercise: Exercise?
  @State private var seconds = 90
  var body: some View {
    NavigationStack {
      VStack(spacing: 14) {
        Text(exercise?.name ?? "Start a countdown").foregroundStyle(palette.muted)
          .multilineTextAlignment(.center)
        Picker("Time", selection: $seconds) {
          if exercise != nil {
            Text("Default · " + clock(store.log.settings.rest)).tag(-1)
            Text("Off").tag(0)
          }
          ForEach(values, id: \.self) { time in Text(clock(time)).monospacedDigit().tag(time) }
        }.pickerStyle(.wheel).frame(height: 156).clipped()
        Button {
          if var item = exercise {
            item = store.exercise(item)
            item.restSeconds = seconds < 0 ? nil : seconds
            store.log.saveExercise(item)
            if seconds != 0 {
              store.log.settings.timer = true
              store.log.settings.startRest = true
            }
          } else {
            store.log.settings.timer = true
            store.log.restUntil = Date.now.addingTimeInterval(Double(seconds))
          }
          dismiss()
        } label: {
          Text(exercise == nil ? "Start Timer" : "Done").frame(maxWidth: .infinity).blueButton()
        }
      }.padding().navigationTitle("Rest Timer").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        .onAppear {
          if let exercise {
            seconds = store.exercise(exercise).restSeconds ?? -1
          } else {
            seconds = store.log.settings.rest
          }
        }
    }.presentationDetents([.medium, .large])
  }
  private var values: [Int] {
    var times = Set(stride(from: 5, through: 300, by: 5))
    times.formUnion(stride(from: 315, through: 900, by: 15))
    times.formUnion(stride(from: 960, through: 3600, by: 60))
    if seconds > 0 { times.insert(seconds) }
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
        value(
          "Duration", clock(max(0, Int((session.end ?? t.date).timeIntervalSince(session.start)))))
      }
      value("Volume", display(store.unit.display(session.load)) + " " + store.unit.rawValue)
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
      Text(label).font(.caption).foregroundStyle(palette.muted)
      Text(amount).font(.body.weight(.medium).monospacedDigit()).foregroundStyle(
        label == "Duration" ? palette.accent : palette.text
      ).lineLimit(1).minimumScaleFactor(0.6)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct PreviousSetButton: View {
  @Environment(\.palette) private var palette
  let previous: Entry?
  @Binding var entry: Entry
  @Environment(Store.self) var store
  var body: some View {
    Button {
      guard let previous else { return }
      let type = entry.type
      entry = previous.target(id: entry.id)
      entry.type = type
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
        previous.map { "Previous " + $0.summary(store.unit) } ?? "No previous set")
  }
  private func short(_ entry: Entry) -> String {
    if entry.reps > 0 && (entry.kg > 0 || entry.zeroLoad == true) {
      return display(store.unit.display(entry.kg)) + store.unit.rawValue + " × "
        + String(entry.reps)
    }
    var value = entry
    value.type = .normal
    value.rpe = nil
    return value.summary(store.unit)
  }
}
