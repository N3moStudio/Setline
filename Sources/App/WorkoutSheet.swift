import SwiftUI

private enum EditorRoute: Identifiable {
  case library
  case details(Exercise)
  case calculator(Double)
  case rest(Exercise?)
  case notes(UUID, Block, Bool)
  var id: String {
    if case let .details(e) = self { return e.id }
    if case .calculator = self { return "calculator" }
    if case .rest = self { return "timer" }
    if case .notes = self { return "notes" }
    return "picker"
  }
}
struct WorkoutSheet: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @Environment(\.dynamicTypeSize) private var type
  @State private var route: EditorRoute?
  @State private var end = false
  @State private var discard = false
  @FocusState private var editing: Bool
  var body: some View {
    NavigationStack {
      if let session = store.log.current {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            TextField(
              "Workout",
              text: Binding(
                get: { store.log.current?.name ?? session.name },
                set: { if store.log.current?.id == session.id { store.log.current?.name = $0 } }
              )
            ).font(.title.bold()).focused($editing)
            WorkoutMetrics(session: session)
            TextField(
              "Workout note",
              text: Binding(
                get: { store.log.current?.note ?? "" },
                set: { store.log.setSessionNote($0, sessionID: session.id) }), axis: .vertical
            )
            .focused($editing).font(.subheadline).accessibilityIdentifier("workout-note")
            if let id = session.routineID,
              let text = store.log.routines.first(where: { $0.id == id })?.instructions?.nonBlank
            {
              Text(text).font(.footnote).foregroundStyle(palette.muted)
            }
            if session.blocks.isEmpty {
              ContentUnavailableView(
                "No Exercises Yet", systemImage: "dumbbell",
                description: Text("Add exercises to this workout below."))
            }
            ForEach(session.blocks) { block in
              workoutBlock(block, session: session)
            }
            Button {
              editing = false
              route = .library
            } label: {
              Label("Add Exercise", systemImage: "plus").blueButton()
            }.accessibilityIdentifier("add-exercise").frame(maxWidth: .infinity)
            Button("Discard Workout", role: .destructive) { discard = true }.padding().frame(
              maxWidth: .infinity)
          }.padding()
        }.pageSurface().scrollDismissesKeyboard(.interactively)
          .safeAreaInset(edge: .bottom) {
            if let target = store.log.restUntil, store.log.settings.timer {
              RestBanner(target: target)
            }
          }.navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button("Minimize", systemImage: "chevron.down") { dismiss() }.labelStyle(.iconOnly)
            }
            ToolbarItem(placement: .topBarTrailing) {
              Button("Rest Timer", systemImage: "timer") { route = .rest(nil) }
            }
            ToolbarItem(placement: .confirmationAction) {
              Button("Finish") {
                editing = false
                end = true
              }.disabled(session.completed == 0).accessibilityIdentifier(
                "finish-workout")
            }
            ToolbarItemGroup(placement: .keyboard) {
              Spacer()
              Button("Done") { editing = false }
            }
          }
      }
    }
    .sheet(item: $route) { r in
      switch r {
      case .library:
        Library { selected in
          let blocks = selected.map { store.log.newBlock($0) }
          store.log.current?.blocks.append(contentsOf: blocks)
        }
      case .rest(let item): ExerciseRest(exercise: item)
      case .notes(let id, let block, let pinned):
        ExerciseNotes(session: id, block: block, pinned: pinned)
      case .details(let item): ExerciseDetails(item: item)
      case .calculator(let kg):
        NavigationStack {
          PlateCalculator(initialKg: kg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        }
      }
    }.confirmationDialog("Save completed sets only?", isPresented: $end, titleVisibility: .visible)
    {
      Button("Save Workout") {
        var journal = store.log
        guard journal.finish() else { return }
        store.log = journal
        dismiss()
      }
    }.confirmationDialog("Discard all sets?", isPresented: $discard, titleVisibility: .visible) {
      Button("Discard Workout", role: .destructive) {
        store.log.current = nil
        store.log.restUntil = nil
        dismiss()
      }
    }
  }
  private func workoutBlock(_ block: Block, session: Session) -> some View {
    let last = store.log.previous(for: block.exercise, before: session.start)
    let previous = last?.sets ?? []
    let seconds = store.log.rest(for: block.exercise)
    let rest =
      store.log.settings.timer && store.log.settings.startRest && seconds > 0
      ? clock(seconds) : "Off"
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Button {
          route = .details(block.exercise)
        } label: {
          MovementLabel(exercise: block.exercise)
        }.buttonStyle(.plain)
        Spacer()
        Menu("Exercise options", systemImage: "ellipsis.circle") {
          Button("Plate Calculator", systemImage: "dumbbell.fill") {
            let next = block.sets.first { !$0.done && $0.kg > 0 }
            route = .calculator(next?.kg ?? block.sets.last?.kg ?? 0)
          }
          Button("Move up", systemImage: "arrow.up") { move(block.id, by: -1) }
          Button("Move down", systemImage: "arrow.down") { move(block.id, by: 1) }
          Button("Remove", systemImage: "trash", role: .destructive) {
            store.log.current?.blocks.removeAll { $0.id == block.id }
          }
        }.labelStyle(.iconOnly)
      }
      HStack {
        Button("Rest · " + rest, systemImage: "timer") { route = .rest(block.exercise) }
        Button("Note", systemImage: "note.text.badge.plus") {
          route = .notes(session.id, block, false)
        }.accessibilityIdentifier("exercise-note")
      }.buttonStyle(.bordered).controlSize(.regular)
      if store.log.settings.showNotes {
        if let cue = store.log.notes[block.exercise.id]?.nonBlank {
          Button {
            route = .notes(session.id, block, true)
          } label: {
            Label(cue, systemImage: "pin.fill")
          }.buttonStyle(.plain)
            .multilineTextAlignment(.leading).font(.subheadline).foregroundStyle(palette.muted)
        }
        if let note = block.note?.nonBlank {
          Button {
            route = .notes(session.id, block, false)
          } label: {
            Label(note, systemImage: "doc")
          }.buttonStyle(.plain)
            .multilineTextAlignment(.leading).font(.subheadline).foregroundStyle(palette.muted)
        }
      }
      if let last {
        DisclosureGroup("Previous · \(previous.count) working sets") {
          VStack(alignment: .leading, spacing: 6) {
            Text(last.date.formatted(date: .abbreviated, time: .omitted)).foregroundStyle(
              palette.muted)
            ForEach(previous) { old in Text(old.summary(store.unit)) }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.font(.caption)
      }
      if !type.isAccessibilitySize { SetHeading(metric: block.exercise.metric) }
      ForEach(block.sets) { entry in
        let index = block.sets.prefix { $0.id != entry.id }.filter { !$0.warmup }.count
        SetRow(
          entry: entryBinding(entry, block: block.id, session: session.id), block: block.id,
          metric: block.exercise.metric,
          number: index + 1,
          previous: !entry.warmup && previous.indices.contains(index) ? previous[index] : nil,
          editing: $editing)
        if store.log.settings.options.showPlates && block.exercise.equipment == "Barbell"
          && entry.kg > 0 && block.sets.first(where: { !$0.done })?.id == entry.id
        {
          PlateChips(gym: store.log.settings.gym, kg: entry.kg)
        }
      }
      Button {
        store.log.addSet(to: block.id)
      } label: {
        Label("Add Set", systemImage: "plus").frame(maxWidth: .infinity)
      }.buttonStyle(.bordered)
    }.card(palette.surface, padding: 12)
  }
  // SwiftUI can still ask a text field for its value during dismissal. Keep
  // its last value available and never recreate a finished or removed set.
  private func entryBinding(_ entry: Entry, block: UUID, session: UUID) -> Binding<Entry> {
    Binding(
      get: {
        guard let current = store.log.current, current.id == session else { return entry }
        return current.blocks.first { $0.id == block }?.sets.first { $0.id == entry.id } ?? entry
      },
      set: { updated in
        guard var current = store.log.current, current.id == session,
          let i = current.blocks.firstIndex(where: { $0.id == block }),
          let j = current.blocks[i].sets.firstIndex(where: { $0.id == entry.id })
        else { return }
        current.blocks[i].sets[j] = updated
        store.log.current = current
      })
  }
  private func move(_ id: UUID, by offset: Int) {
    guard var session = store.log.current,
      let i = session.blocks.firstIndex(where: { $0.id == id }),
      session.blocks.indices.contains(i + offset)
    else { return }
    session.blocks.swapAt(i, i + offset)
    store.log.current = session
  }
}

private struct RestBanner: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let target: Date
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { time in
      let diff = Int(ceil(target.timeIntervalSince(time.date)))
      if diff > 0 || !store.log.settings.autoClose {
        VStack(spacing: 6) {
          Text((diff > 0 ? "" : "+") + clock(abs(diff))).font(
            .system(size: 35, weight: .medium, design: .rounded)
          ).monospacedDigit()
          HStack {
            Button {
              store.log.restUntil = diff > 15 ? target.addingTimeInterval(-15) : nil
            } label: {
              Text("−15s").frame(maxWidth: .infinity)
            }.disabled(diff <= 0)
            Button {
              store.log.restUntil = max(.now, target).addingTimeInterval(15)
            } label: {
              Text("+15s").frame(maxWidth: .infinity)
            }
            Button {
              store.log.restUntil = nil
            } label: {
              Text("Skip").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent)
          }.buttonStyle(.bordered)
        }.padding(.horizontal).padding(.vertical, 10).background(.regularMaterial).overlay(
          alignment: .top
        ) { palette.accent.frame(height: 2) }
      }
    }
  }
}
private struct SetHeading: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let metric: Metric
  var body: some View {
    HStack(spacing: 4) {
      Text("SET").frame(width: 44)
      Text("PREVIOUS").frame(width: 58)
      if metric.weight { Text(store.unit.rawValue.uppercased()).frame(maxWidth: .infinity) }
      if metric.distance { Text("M").frame(maxWidth: .infinity) }
      if metric.repsRequired { Text("REPS").frame(maxWidth: .infinity) }
      if metric.timeRequired { Text("SEC").frame(maxWidth: .infinity) }
      Text("RPE").frame(width: 44)
      Image(systemName: "checkmark").frame(width: 44)
    }.font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(
      palette.muted)
  }
}
private struct SetRow: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dynamicTypeSize) private var type
  @Binding var entry: Entry
  let block: UUID
  let metric: Metric
  let number: Int
  let previous: Entry?
  @State private var effort = false
  var editing: FocusState<Bool>.Binding
  @State private var adjusting = false
  var body: some View {
    let unit = store.unit
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
      : AnyLayout(HStackLayout(spacing: 4))
    layout {
      Menu {
        if !entry.done && entry.started == nil {
          Button("Adjust Values", systemImage: "slider.horizontal.3") {
            editing.wrappedValue = false
            adjusting = true
          }
        }
        Picker("Set type", selection: $entry.type) {
          ForEach(SetType.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if metric.weight && entry.kg == 0 && !entry.done {
          Button(entry.zeroLoad == true ? "Require weight" : "Log zero weight") {
            entry.zeroLoad = entry.zeroLoad == true ? nil : true
          }
        }
        Button("Remove set", role: .destructive) {
          if let i = store.log.current?.blocks.firstIndex(where: { $0.id == block }) {
            store.log.current?.blocks[i].sets.removeAll { $0.id == entry.id }
          }
        }
      } label: {
        Text(
          type.isAccessibilitySize
            ? "Set \(number) · " + entry.type.title
            : (entry.type == .normal ? String(number) : String(entry.type.title.prefix(1)))
        )
        .font(.subheadline.bold()).frame(minWidth: 44, minHeight: 44).background(
          palette.raised, in: RoundedRectangle(cornerRadius: 7))
      }
      PreviousSetButton(previous: previous, entry: $entry).frame(
        width: type.isAccessibilitySize ? nil : 58)
      Group {
        if metric.weight {
          field(
            unit.rawValue,
            Binding(
              get: { unit.display(entry.kg) },
              set: {
                if (0...9_999_999).contains($0) {
                  entry.kg = unit.kilos($0)
                  entry.zeroLoad = nil
                }
              }))
        }
        if metric.distance { field("m", $entry.meters) }
        if metric.repsRequired {
          field(
            "reps", Binding(get: { Double(entry.reps) }, set: { entry.reps = Int($0) }),
            integer: true)
        }
        if metric.timeRequired {
          field(
            "sec", Binding(get: { Double(entry.seconds) }, set: { entry.seconds = Int($0) }),
            integer: true)
        }
      }.disabled(entry.done || entry.started != nil)
      Button {
        editing.wrappedValue = false
        effort = true
      } label: {
        Group {
          if let rating = entry.rpe {
            Text(display(rating)).font(.caption.bold())
          } else {
            Image(systemName: "gauge.with.needle").font(.callout)
          }
        }.frame(minWidth: 44, minHeight: 44).background(
          palette.raised, in: RoundedRectangle(cornerRadius: 8))
      }.buttonStyle(.plain).accessibilityLabel("Select RPE")
      Button {
        editing.wrappedValue = false
        store.log.mark(block, entry.id)
      } label: {
        Image(systemName: entry.done ? "checkmark.circle.fill" : "checkmark.circle").font(.title2)
          .foregroundStyle(entry.done ? Color.green : palette.muted).frame(width: 44, height: 44)
      }.accessibilityLabel(entry.done ? "Undo set" : "Complete set").disabled(
        !entry.valid(for: metric) && !entry.done)
    }.background(
      entry.done ? Color.green.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 9)
    )
    .sheet(isPresented: $effort) { EffortPicker(entry: $entry) }
    .sheet(isPresented: $adjusting) {
      AdjustSet(entry: $entry, metric: metric)
    }
    if metric.timeRequired && !entry.done {
      TimedSet(entry: $entry)
    }
  }
  private func field(_ title: String, _ value: Binding<Double>, integer: Bool = false) -> some View
  {
    HStack(spacing: 2) {
      if type.isAccessibilitySize { Text(title).foregroundStyle(palette.muted) }
      TextField(
        "0",
        value: Binding<Double?>(
          get: { value.wrappedValue == 0 ? nil : value.wrappedValue },
          set: { new in
            guard let number = new else {
              value.wrappedValue = 0
              return
            }
            if number.isFinite && (0...9_999_999).contains(number) { value.wrappedValue = number }
          }), format: .number.precision(.fractionLength(0...2))
      )
      .keyboardType(integer ? .numberPad : .decimalPad).focused(editing)
      .multilineTextAlignment(.center).accessibilityLabel(title).accessibilityIdentifier(
        "set-input-" + title
      )
      .font(.subheadline.monospacedDigit()).minimumScaleFactor(0.65)
    }.padding(.horizontal, 2).frame(minHeight: 44).background(
      palette.text.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
  }
}

struct AdjustSet: View {
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @Binding var entry: Entry
  let metric: Metric
  var body: some View {
    let unit = store.unit
    let options = store.log.settings.options
    NavigationStack {
      Form {
        Picker("Set type", selection: $entry.type) {
          ForEach(SetType.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if metric.weight {
          let weight = Binding<Double>(
            get: { unit.display(entry.kg) },
            set: {
              if (0...9_999_999).contains($0) {
                entry.kg = unit.kilos($0)
                entry.zeroLoad = nil
              }
            })
          TextField(
            "Weight in " + unit.rawValue, value: weight,
            format: .number.precision(.fractionLength(0...2))
          ).keyboardType(.decimalPad)
          Stepper(
            "Weight   " + display(weight.wrappedValue) + " " + unit.rawValue,
            value: weight, in: 0...9_999_999, step: options.weightStep)
        }
        if metric.repsRequired {
          Stepper("Reps   \(entry.reps)", value: $entry.reps, in: 0...9_999_999)
        }
        if metric.timeRequired {
          Stepper(
            "Time   " + clock(entry.seconds), value: $entry.seconds, in: 0...9_999_999,
            step: options.timeStep)
        }
        if metric.distance {
          Stepper(
            "Distance   " + display(entry.meters) + " m", value: $entry.meters, in: 0...9_999_999,
            step: 1)
        }
      }.pageSurface().navigationTitle("Adjust Values").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }.presentationDetents([.medium])
  }
}

private struct TimedSet: View {
  @Environment(Store.self) var store
  @Binding var entry: Entry
  var body: some View {
    let cap = store.log.settings.options.stopAtTarget
    if let start = entry.started {
      TimelineView(.periodic(from: start, by: 1)) { time in
        let elapsed = entry.elapsed(at: time.date)
        let left = entry.seconds - elapsed
        let finished = cap && entry.seconds > 0 && left <= 0
        HStack {
          Image(systemName: "timer")
          if entry.seconds == 0 {
            Text(clock(elapsed))
          } else {
            Text(left >= 0 ? clock(left) + " left" : clock(-left) + " over")
          }
          Spacer()
          Button("Stop") { entry.stop(at: .now, cap: cap) }
            .buttonStyle(.bordered)
        }.monospacedDigit()
          .onChange(of: finished, initial: true) { _, complete in
            if complete && entry.started == start { entry.stop(at: time.date, cap: true) }
          }
      }
    } else {
      Button("Start Timer", systemImage: "play.fill") {
        entry.started = .now
        store.log.restUntil = nil
      }.font(.subheadline).frame(maxWidth: .infinity)
    }
  }
}
