import SwiftUI

private enum EditorRoute: Identifiable {
  case library
  case details(Exercise)
  case calculator(Double)
  var id: String {
    if case let .details(e) = self { return e.id }
    if case .calculator = self { return "calculator" }
    return "picker"
  }
}
struct WorkoutSheet: View {
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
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
            HStack {
              TimelineView(.periodic(from: .now, by: 1)) { time in
                Text(clock(max(0, Int(time.date.timeIntervalSince(session.start)))))
                  .monospacedDigit()
              }
              Spacer()
              Text(session.completed == 1 ? "1 set done" : "\(session.completed) sets done")
            }.foregroundStyle(.secondary).font(.subheadline)
            if session.blocks.isEmpty {
              ContentUnavailableView(
                "No Exercises Yet", systemImage: "dumbbell",
                description: Text("Add exercises to this workout below."))
            }
            ForEach(session.blocks) { block in
              VStack(alignment: .leading, spacing: 12) {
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
                if store.log.settings.showNotes, let notes = store.log.notes[block.exercise.id],
                  !notes.isEmpty
                {
                  Text(notes).font(.callout).foregroundStyle(.secondary)
                }
                ForEach(block.sets) { entry in
                  SetRow(
                    entry: entryBinding(entry, block: block.id, session: session.id),
                    block: block.id, metric: block.exercise.metric,
                    number: (block.sets.firstIndex(where: { $0.id == entry.id }) ?? 0) + 1,
                    editing: $editing)
                  if store.log.settings.options.showPlates && block.exercise.equipment == "Barbell"
                    && entry.kg > 0 && block.sets.first(where: { !$0.done })?.id == entry.id
                  {
                    PlateChips(gym: store.log.settings.gym, kg: entry.kg)
                  }
                }
                Button("Add Set", systemImage: "plus") {
                  if let index = store.log.current?.blocks.firstIndex(where: { $0.id == block.id })
                  {
                    store.log.current?.blocks[index].sets.append(block.sets.last?.next() ?? Entry())
                  }
                }.buttonStyle(.bordered).frame(maxWidth: .infinity)
              }.card(.raised)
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
        }.scrollDismissesKeyboard(.interactively)
          .safeAreaInset(edge: .bottom) {
            if let target = store.log.restUntil, store.log.settings.timer {
              RestBanner(target: target)
            }
          }.navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button("Minimize", systemImage: "chevron.down") { dismiss() }.labelStyle(.iconOnly)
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
          store.log.current?.blocks.append(contentsOf: selected.map { Block(exercise: $0) })
        }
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
  @Environment(Store.self) var store
  let target: Date
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { time in
      let diff = Int(ceil(target.timeIntervalSince(time.date)))
      if diff > 0 || !store.log.settings.autoClose {
        HStack {
          Label((diff > 0 ? "Rest  " : "Over  ") + clock(abs(diff)), systemImage: "timer").font(
            .headline.monospacedDigit())
          Spacer()
          Button("+15s") { store.log.restUntil = max(.now, target).addingTimeInterval(15) }
          Button("Skip") { store.log.restUntil = nil }
        }.padding().background(.regularMaterial, in: Capsule()).padding(.horizontal)
      }
    }
  }
}
private struct SetRow: View {
  @Environment(Store.self) var store
  @Binding var entry: Entry
  let block: UUID
  let metric: Metric
  let number: Int
  var editing: FocusState<Bool>.Binding
  @State private var adjusting = false
  var body: some View {
    let unit = store.unit
    HStack(spacing: 8) {
      Menu {
        if !entry.done && entry.started == nil {
          Button("Adjust Values", systemImage: "slider.horizontal.3") {
            editing.wrappedValue = false
            adjusting = true
          }
        }
        Button(entry.warmup ? "Working set" : "Warm-up") { entry.warmup.toggle() }
        Button("Remove set", role: .destructive) {
          if let i = store.log.current?.blocks.firstIndex(where: { $0.id == block }) {
            store.log.current?.blocks[i].sets.removeAll { $0.id == entry.id }
          }
        }
      } label: {
        Text(entry.warmup ? "W" : String(number)).frame(minWidth: 25, minHeight: 42)
          .monospacedDigit()
      }
      Group {
        if metric.weight {
          field(
            unit.rawValue,
            Binding(get: { unit.display(entry.kg) }, set: { entry.kg = unit.kilos($0) }))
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
        store.log.mark(block, entry.id)
      } label: {
        Image(systemName: entry.done ? "checkmark.circle.fill" : "checkmark.circle").font(.title2)
          .foregroundStyle(entry.done ? Color.green : Color.secondary).frame(width: 38, height: 44)
      }.accessibilityLabel(entry.done ? "Undo set" : "Complete set").disabled(
        !entry.valid(for: metric) && !entry.done)
    }.sheet(isPresented: $adjusting) {
      AdjustSet(entry: $entry, metric: metric)
    }
    if metric.timeRequired && !entry.done {
      TimedSet(entry: $entry)
    }
  }
  private func field(_ title: String, _ value: Binding<Double>, integer: Bool = false) -> some View
  {
    HStack(spacing: 2) {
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
        "set-input-" + title)
      Text(title).font(.caption).foregroundStyle(.secondary)
    }.padding(.horizontal, 8).frame(minHeight: 44).background(
      .white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
  }
}

private struct AdjustSet: View {
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @Binding var entry: Entry
  let metric: Metric
  var body: some View {
    let unit = store.unit
    let options = store.log.settings.options
    NavigationStack {
      Form {
        if metric.weight {
          let weight = Binding<Double>(
            get: { unit.display(entry.kg) }, set: { entry.kg = unit.kilos($0) })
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
      }.navigationTitle("Adjust Values").navigationBarTitleDisplayMode(.inline)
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
