import SwiftUI

private enum EditorRoute: Identifiable {
  case library
  case details(Exercise)
  var id: String {
    if case let .details(e) = self { return e.id }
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
    @Bindable var store = store
    NavigationStack {
      if let session = Binding($store.log.current) {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            TextField("Workout", text: session.name).font(.title.bold()).focused($editing)
            HStack {
              TimelineView(.periodic(from: .now, by: 1)) { time in
                Text(clock(max(0, Int(time.date.timeIntervalSince(session.wrappedValue.start)))))
                  .monospacedDigit()
              }
              Spacer()
              Text("\(session.wrappedValue.completed) sets done")
            }.foregroundStyle(.secondary).font(.subheadline)
            if session.wrappedValue.blocks.isEmpty {
              ContentUnavailableView(
                "No Exercises Yet", systemImage: "dumbbell",
                description: Text("Add exercises to this workout below."))
            }
            ForEach(session.blocks) { $block in
              VStack(alignment: .leading, spacing: 12) {
                HStack {
                  Button {
                    route = .details(block.exercise)
                  } label: {
                    MovementLabel(exercise: block.exercise)
                  }.buttonStyle(.plain)
                  Spacer()
                  Menu("Exercise options", systemImage: "ellipsis.circle") {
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
                ForEach($block.sets) { $entry in
                  SetRow(
                    entry: $entry, block: block.id, metric: block.exercise.metric,
                    number: (block.sets.firstIndex(where: { $0.id == entry.id }) ?? 0) + 1,
                    editing: $editing)
                }
                Button("Add Set", systemImage: "plus") {
                  block.sets.append(block.sets.last?.next() ?? Entry())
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
              }.disabled(session.wrappedValue.completed == 0)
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
      }
    }.confirmationDialog("Save completed sets only?", isPresented: $end, titleVisibility: .visible)
    {
      Button("Save Workout") { if store.log.finish() { dismiss() } }
    }.confirmationDialog("Discard all sets?", isPresented: $discard, titleVisibility: .visible) {
      Button("Discard Workout", role: .destructive) {
        store.log.current = nil
        store.log.restUntil = nil
        dismiss()
      }
    }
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
  var body: some View {
    let unit = store.unit
    HStack(spacing: 8) {
      Menu {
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
      }.disabled(entry.done)
      Button {
        editing.wrappedValue = false
        store.log.mark(block, entry.id)
      } label: {
        Image(systemName: entry.done ? "checkmark.circle.fill" : "checkmark.circle").font(.title2)
          .foregroundStyle(entry.done ? Color.green : Color.secondary).frame(width: 38, height: 44)
      }.accessibilityLabel(entry.done ? "Undo set" : "Complete set").disabled(
        !entry.valid(for: metric) && !entry.done)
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
      .multilineTextAlignment(.center).accessibilityLabel(title)
      Text(title).font(.caption).foregroundStyle(.secondary)
    }.padding(.horizontal, 8).frame(minHeight: 44).background(
      .white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
  }
}
