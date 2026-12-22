import SwiftUI

struct ExerciseNotes: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  let session: UUID
  let block: Block
  @State var pinned: Bool
  var body: some View {
    NavigationStack {
      Form {
        Section("Note type") {
          choice(
            "Pinned Exercise Note", icon: "pin", detail: "Appears whenever you log this exercise.",
            isPin: true)
          choice(
            "Workout Note", icon: "doc", detail: "Applies to this exercise in this workout only.",
            isPin: false)
        }.listRowBackground(palette.surface)
        Section {
          TextField(
            pinned ? "Targets, form or setup…" : "How did these sets feel?", text: note,
            axis: .vertical
          ).lineLimit(3...8)
          if !note.wrappedValue.isEmpty {
            Button("Delete Note", systemImage: "trash", role: .destructive) {
              note.wrappedValue = ""
            }
          }
        }.listRowBackground(palette.surface)
      }.pageSurface().navigationTitle(block.exercise.name).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }.presentationDetents([.medium, .large])
  }
  private var note: Binding<String> {
    if pinned {
      return Binding(
        get: { store.log.notes[block.exercise.id] ?? "" },
        set: { store.log.notes[block.exercise.id] = $0 })
    }
    return Binding(
      get: { store.log.current?.blocks.first { $0.id == block.id }?.note ?? "" },
      set: { store.log.setSessionNote($0, sessionID: session, blockID: block.id) })
  }
  private func choice(_ title: String, icon: String, detail: String, isPin: Bool) -> some View {
    Button {
      pinned = isPin
    } label: {
      HStack {
        Image(systemName: icon)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.subheadline.bold())
          Text(detail).foregroundStyle(palette.muted).font(.caption)
        }
        Spacer()
        if isPin == pinned { Image(systemName: "checkmark").foregroundStyle(palette.accent) }
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(isPin == pinned ? .isSelected : [])
  }
}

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
  @Environment(\.dismiss) var dismiss
  @Binding var entry: Entry
  @Environment(\.dynamicTypeSize) private var type
  @State private var rating = 0.0
  var body: some View {
    ScrollView {
      VStack(spacing: 14) {
        Text(rating == 0 ? "–" : display(rating)).font(
          .system(size: 49, weight: .bold, design: .rounded)
        ).monospacedDigit()
        Text("Select RPE").font(.headline)
        Text("Slide or tap to rate your effort").foregroundStyle(palette.muted).font(.subheadline)
        Slider(value: $rating, in: 0...10, step: 0.5).onChange(of: rating) { _, n in
          if n == 0.5 { rating = 1 }
        }
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(minimum: 44), spacing: 4),
            count: type.isAccessibilitySize ? 2 : 4), spacing: 4
        ) {
          ForEach([6.0, 7, 7.5, 8, 8.5, 9, 9.5, 10], id: \.self) { score in
            Button {
              rating = score
            } label: {
              Text(display(score)).font(.subheadline.weight(.medium)).minimumScaleFactor(0.7).frame(
                maxWidth: .infinity, minHeight: 44
              )
              .foregroundStyle(rating == score ? palette.onAccent : palette.text)
              .background(
                rating == score ? palette.accent : palette.raised,
                in: RoundedRectangle(cornerRadius: 9))
            }.buttonStyle(.plain).accessibilityIdentifier("effort-" + String(score))
          }
        }
        HStack {
          Button("Clear") {
            entry.rpe = nil
            dismiss()
          }.padding(.horizontal)
          Button {
            entry.rpe = rating == 0 ? nil : rating
            dismiss()
          } label: {
            Label("Done", systemImage: "checkmark").font(.headline).frame(
              maxWidth: .infinity, minHeight: 48
            ).background(Color.green, in: Capsule())
          }.buttonStyle(.plain).accessibilityIdentifier("effort-save")
        }
      }.padding()
    }.pageSurface().onAppear { rating = entry.rpe ?? 0 }.presentationDetents([.height(430), .large])
      .presentationDragIndicator(.visible)
  }
}

struct WorkoutMetrics: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let session: Session
  var body: some View {
    HStack {
      TimelineView(.periodic(from: .now, by: 1)) { t in
        value(
          "Duration", clock(max(0, Int((session.end ?? t.date).timeIntervalSince(session.start)))))
      }
      value("Volume", display(store.unit.display(session.load)) + " " + store.unit.rawValue)
      value("Sets", String(session.completed))
      MuscleMap(muscles: session.muscles).frame(width: 67, height: 60)
    }
  }
  private func value(_ label: String, _ amount: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(label).font(.caption).foregroundStyle(palette.muted)
      Text(amount).font(.subheadline.bold().monospacedDigit()).foregroundStyle(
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
      let effort = entry.rpe
      entry = previous.target(id: entry.id)
      entry.type = type
      entry.rpe = effort
    } label: {
      VStack(spacing: 2) {
        if let previous {
          Text(short(previous)).lineLimit(2).minimumScaleFactor(0.65)
          if let rating = previous.rpe { Text("@ " + display(rating)).font(.caption2) }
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
      return display(store.unit.display(entry.kg)) + "×" + String(entry.reps)
    }
    var value = entry
    value.type = .normal
    value.rpe = nil
    return value.summary(store.unit)
  }
}
