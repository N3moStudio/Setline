import SwiftUI

private enum EditorRoute: Identifiable {
  case library
  case warmUp(Block)
  case reorder(Session)
  case replace(Block)
  case details(Exercise)
  case previous(Exercise, PreviousPerformance)
  case calculator(Double)
  case rest(Exercise)
  var id: String {
    if case .warmUp = self { return "warmup" }
    if case .reorder = self { return "reorder" }
    if case let .details(e) = self { return e.id }
    if case let .replace(block) = self { return "replace-" + block.id.uuidString }
    if case let .previous(e, _) = self { return "previous-" + e.id }
    if case .calculator = self { return "calculator" }
    if case .rest = self { return "timer" }
    return "picker"
  }
}
struct WorkoutSheet: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @Environment(\.dynamicTypeSize) private var type
  @State private var route: EditorRoute?
  @State private var focusSearchOnOpen = false
  @State private var end = false
  @State private var routineUpdate: Routine?
  @State private var removing: Block?
  @State private var completed: Session?
  @State private var removedSet: RemovedSet?
  @State private var record: WorkoutRecord?
  @State private var saveFailed = false
  @State private var discard = false
  @FocusState private var editing: Bool
  @FocusState private var noteFocus: NoteCursor?
  @State private var showingWorkoutNote = false
  var body: some View {
    NavigationStack {
      if let completed {
        WorkoutRecap(session: completed) { dismiss() }
      } else if let session = store.log.current {
        let sessionCursor = NoteCursor(block: nil, note: session.id)
        ScrollView {
          VStack(alignment: .leading, spacing: 15) {
            if showingWorkoutNote || noteFocus == sessionCursor || session.note?.nonBlank != nil {
              HStack(alignment: .firstTextBaseline) {
                Image(systemName: "note.text").foregroundStyle(palette.muted)
                TextField(
                  "Note for the whole workout",
                  text: Binding(
                    get: { store.log.current?.note ?? "" },
                    set: { store.log.setSessionNote($0, sessionID: session.id) }), axis: .vertical
                )
                .focused($noteFocus, equals: sessionCursor)
                .font(.body).accessibilityIdentifier("workout-note")
                .onAppear {
                  if showingWorkoutNote { noteFocus = sessionCursor }
                }
                .onChange(of: noteFocus) { previous, next in
                  if previous == sessionCursor, next != sessionCursor { showingWorkoutNote = false }
                }
              }
            }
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
              if block.id != session.blocks.first?.id { Divider() }
              workoutBlock(block, session: session).id(block.id)
            }
            Button {
              editing = false
              focusSearchOnOpen = false
              route = .library
            } label: {
              Label("Add Exercise", systemImage: "plus").font(.body.weight(.semibold))
                .foregroundStyle(palette.accent).frame(maxWidth: .infinity, minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(palette.text.opacity(0.18)))
            }.accessibilityIdentifier("add-exercise").frame(maxWidth: .infinity)
            Button("Discard Workout", role: .destructive) {
              editing = false
              noteFocus = nil
              discard = true
            }.font(.subheadline)
              .foregroundStyle(.red).frame(maxWidth: .infinity, minHeight: 44)
          }.padding(.horizontal, 16).padding(.vertical, 12)
            .disabled(session.pausedAt != nil)
        }.modifier(FollowSuperset(session: session))
          .pageSurface().scrollDismissesKeyboard(.interactively)
          .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 2) {
              WorkoutMetrics(session: session).padding(.horizontal, 16)
              if session.pausedAt != nil {
                Label("Workout paused", systemImage: "pause.fill").font(.subheadline)
              } else if let record {
                RecordBadge(record: record).padding(.horizontal)
                  .task(id: record) {
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    self.record = nil
                  }
              }
              Divider()
            }.background(palette.canvas)
          }
          .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
              if let removedSet {
                HStack {
                  Text("Set deleted")
                  Spacer()
                  Button("Undo") {
                    removedSet.restore(in: &store.log)
                    self.removedSet = nil
                  }.frame(minHeight: 44).accessibilityIdentifier("undo-remove-set")
                }.padding(.horizontal).background(palette.raised)
                  .task(id: removedSet.id) {
                    do { try await Task.sleep(for: .seconds(8)) } catch { return }
                    self.removedSet = nil
                  }
              }
              if let target = store.log.restUntil, store.log.settings.timer {
                RestBanner(target: target)
              }
            }
          }.navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button("Minimize", systemImage: "chevron.down") { dismiss() }.labelStyle(.iconOnly)
            }
            ToolbarItem(placement: .principal) {
              TextField(
                "Workout",
                text: Binding(
                  get: { store.log.current?.name ?? session.name },
                  set: { if store.log.current?.id == session.id { store.log.current?.name = $0 } })
              )
              .focused($editing).font(.headline).lineLimit(1).multilineTextAlignment(.leading)
              .accessibilityLabel("Workout title")
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
              Button(
                "Workout note",
                systemImage: session.note?.nonBlank == nil ? "note.text.badge.plus" : "note.text"
              ) {
                if noteFocus == sessionCursor {
                  noteFocus = nil
                } else if session.note?.nonBlank != nil {
                  noteFocus = sessionCursor
                } else {
                  showingWorkoutNote = true
                }
              }.accessibilityIdentifier("edit-workout-note")

              Menu("Rest timers", systemImage: "timer") {
                ForEach(timerExercises(session)) { item in
                  let seconds = store.log.rest(for: item)
                  Button(item.name + " · " + (seconds == 0 ? "Off" : clock(seconds))) {
                    route = .rest(item)
                  }
                }
              }.disabled(session.blocks.isEmpty)
            }
            ToolbarItem(placement: .confirmationAction) {
              Button("Finish") {
                editing = false
                noteFocus = nil
                routineUpdate = store.log.pendingRoutineUpdate
                end = true
              }.disabled(session.completed == 0).accessibilityIdentifier(
                "finish-workout")
            }
            ToolbarItemGroup(placement: .keyboard) {
              Spacer()
              Button("Done") {
                editing = false
                noteFocus = nil
              }
            }
          }
      }
    }
    .onChange(of: store.log.current) { before, after in
      guard let before, let after else { return }
      if after.completed < before.completed || after.pausedAt != nil { record = nil }
      guard after.completed > before.completed, store.log.settings.options.liveRecords != false
      else { return }
      let prior = Set(before.blocks.flatMap(\.completedSets).map(\.id))
      if let change = after.blocks.first(where: {
        $0.completedSets.contains { !prior.contains($0.id) }
      }) {
        record = store.log.newRecord(in: after, versus: before, for: change.exercise.id)
      }
    }
    .onChange(of: store.addFromActivity, initial: true) { _, requested in
      guard let requested else { return }
      store.addFromActivity = nil
      if requested == store.log.current?.id, route == nil {
        editing = false
        noteFocus = nil
        focusSearchOnOpen = true
        route = .library
      }
    }
    .sheet(item: $route) { r in
      switch r {
      case .reorder(let session):
        WorkoutOrder(blocks: blocksBinding(session))
      case .warmUp(let block):
        WarmUpCalculator(block: block) { sets in
          guard var current = store.log.current,
            let i = current.blocks.firstIndex(where: { $0.id == block.id })
          else { return }
          current.rememberRoutineSets()
          current.blocks[i].applyWarmUps(sets)
          store.log.current = current
        }
      case .library:
        Library(focusSearchOnOpen: focusSearchOnOpen) { selected in
          let blocks = selected.map { store.log.newBlock($0) }
          store.log.current?.blocks.append(contentsOf: blocks)
        }
      case .replace(let old):
        Library(replacing: old) { selection in
          if let item = selection.first { store.log.replaceExercise(old.id, with: item) }
        }
      case .rest(let item): ExerciseRest(exercise: item)
      case .details(let item): ExerciseDetails(item: item)
      case .previous(let exercise, let last):
        NavigationStack {
          ScrollView {
            VStack(alignment: .leading, spacing: 16) {
              MovementLabel(exercise: exercise)
              Text(last.date.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline).foregroundStyle(palette.muted)
              LoggedSets(
                block: Block(exercise: exercise, sets: last.sets),
                unit: store.log.settings.weightUnit(for: exercise))
            }.padding()
          }.pageSurface().navigationTitle("Previous workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Close() } }
        }.presentationDetents([.medium, .large])
      case .calculator(let kg):
        NavigationStack {
          PlateCalculator(initialKg: kg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        }
      }
    }
    .alert(
      routineUpdate.map { "Update “\($0.name)”?" } ?? "Finish workout?", isPresented: $end,
      presenting: store.log.current
    ) { _ in
      Button("Cancel", role: .cancel) {}
      if routineUpdate != nil {
        Button("Update Routine & Save") { save(updatingRoutine: true) }
        Button("Keep Routine & Save") { save() }
      } else {
        Button("Save Workout") { save() }
      }
    } message: { workout in
      let count = workout.unfinished
      if let routineUpdate {
        let warning =
          workout.blocks.contains { $0.sets.isEmpty }
          ? "Exercises with no sets will be removed.\n" : ""
        Text("\(routineUpdate.countSummary)\n\(warning)Only completed sets go into history.")
      } else if count == 0 {
        Text("Save \(setCountLabel(workout.completed)) to your history?")
      } else {
        let omitted = count == 1 ? "1 unfinished set" : "\(count) unfinished sets"
        Text(
          "Save \(setCountLabel(workout.completed)) to your history? \(omitted) will be left out.")
      }
    }
    .alert(
      "Remove exercise?",
      isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
      presenting: removing
    ) { block in
      Button("Cancel", role: .cancel) {}
      Button("Remove Exercise", role: .destructive) {
        removeBlock(block.id)
      }
    } message: { block in
      Text(
        "This removes \(block.exercise.name), its sets and its notes from this workout. Pinned notes will stay."
      )
    }
    .alert("Couldn’t save workout", isPresented: $saveFailed) {
      Button("OK") {}
    } message: {
      Text("Your workout is still open. Check your available storage and try again.")
    }
    .discardWorkoutAlert(isPresented: $discard) { dismiss() }
  }
  private func save(updatingRoutine: Bool = false) {
    var journal = store.log
    guard journal.finish(updatingRoutine: updatingRoutine) else {
      saveFailed = true
      return
    }
    do {
      try store.replaceJournal(journal)
      completed = journal.history.first
      if let completed { store.health.send(HealthExport(completed)) }
    } catch {
      saveFailed = true
    }
  }
  private func timerExercises(_ session: Session) -> [Exercise] {
    var seen = Set<String>()
    return session.blocks.map { store.exercise($0.exercise) }.filter { seen.insert($0.id).inserted }
  }
  private func workoutBlock(_ block: Block, session: Session) -> some View {
    let last = store.log.previousColumn(for: block.exercise, in: session)
    let previous = last?.sets ?? []
    let offset = store.log.workingOffset(of: block, in: session)
    let commonRange = block.commonRepRange
    return VStack(alignment: .leading, spacing: 4) {
      SupersetLabel(block: block, blocks: session.blocks)
      HStack(spacing: 12) {
        Button {
          route = .details(block.exercise)
        } label: {
          HStack(spacing: 10) {
            Art(exercise: store.exercise(block.exercise), size: 40)
            Text(store.exercise(block.exercise).name).font(.headline).foregroundStyle(
              palette.accent
            )
            .multilineTextAlignment(.leading)
          }.frame(minHeight: 44)
        }.buttonStyle(.plain)
        Spacer(minLength: 0)
        Menu("Exercise options", systemImage: "ellipsis") {
          Button("Replace Exercise", systemImage: "arrow.triangle.2.circlepath") {
            editing = false
            noteFocus = nil
            route = .replace(block)
          }
          if let last {
            Button("Previous workout", systemImage: "clock.arrow.circlepath") {
              editing = false
              noteFocus = nil
              route = .previous(block.exercise, last)
            }
          }
          if session.blocks.count > 1 {
            Button("Reorder Exercises", systemImage: "arrow.up.arrow.down") {
              editing = false
              noteFocus = nil
              route = .reorder(session)
            }
            SupersetMenu(block: block, blocks: blocksBinding(session))
          }
          if WarmUpPlan.supports(block.exercise) {
            Button("Add Warm-up Sets", systemImage: "flame") {
              editing = false
              noteFocus = nil
              route = .warmUp(block)
            }
          }
          if block.exercise.equipment == "Barbell" {
            Button("Plate Calculator", systemImage: "dumbbell.fill") {
              let next = block.sets.first { !$0.done && $0.kg > 0 }
              route = .calculator(next?.kg ?? block.sets.last?.kg ?? 0)
            }
          }
          Button("Move up", systemImage: "arrow.up") { move(block.id, by: -1) }
            .disabled(block.id == session.blocks.first?.id)
          Button("Move down", systemImage: "arrow.down") { move(block.id, by: 1) }
            .disabled(block.id == session.blocks.last?.id)
          Button("Remove", systemImage: "trash", role: .destructive) {
            if block.hasLoggedData {
              removing = block
            } else {
              removeBlock(block.id)
            }
          }
        }.labelStyle(.iconOnly).tint(palette.text).frame(minWidth: 44, minHeight: 44)
          .accessibilityIdentifier("exercise-options")
      }
      ExerciseNotes(session: session.id, block: block, focus: $noteFocus) {
        route = .rest(block.exercise)
      }
      if block.exercise.resistance == .assisted {
        Text("Enter assistance in " + store.log.settings.weightUnit(for: block.exercise).rawValue)
          .font(.caption).foregroundStyle(palette.muted)
      }
      if block.hasPerSideReps || block.exercise.usesPerSideReps {
        RepCountingHint(block: block)
      }
      if let commonRange {
        WorkoutRangeLabel(range: commonRange, cue: store.log.progression(for: block, in: session))
      }
      if !type.isAccessibilitySize {
        SetHeading(exercise: block.exercise, repColumn: block.repColumn) {
          editing = false
          noteFocus = nil
        }.padding(.top, block.exercise.metric.weight ? 0 : 7)
      } else if block.exercise.metric.weight {
        LabeledContent("Weight unit") {
          ExerciseUnitMenu(exercise: block.exercise) {
            editing = false
            noteFocus = nil
          }
        }
      }
      ForEach(block.sets) { entry in
        let index = block.sets.prefix { $0.id != entry.id }.filter { !$0.warmup }.count
        if commonRange == nil, !entry.warmup, let goal = entry.repRange {
          Text("Set \(index + 1) · \(goal.label) reps" + (entry.countsPerSide ? "/side" : ""))
            .font(.caption).foregroundStyle(palette.muted)
        }
        SetRow(
          entry: entryBinding(entry, block: block.id, session: session.id), block: block.id,
          exercise: block.exercise, mixedCounts: block.mixedRepCounts,
          number: index + 1,
          previous: !entry.warmup && previous.indices.contains(offset + index)
            ? previous[offset + index] : nil,
          editing: $editing, remove: { delete(entry: entry, block: block.id) }
        )
        .modifier(SwipeSet(remove: { delete(entry: entry, block: block.id) }))
      }
      Button {
        store.log.addSet(to: block.id)
      } label: {
        Label("Add Set", systemImage: "plus").frame(maxWidth: .infinity)
      }.buttonStyle(LogButtonStyle()).padding(.top, 4)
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
  private func blocksBinding(_ session: Session) -> Binding<[Block]> {
    Binding(
      get: { store.log.current?.blocks ?? session.blocks },
      set: { if store.log.current?.id == session.id { store.log.current?.blocks = $0 } })
  }
  private func delete(entry: Entry, block: UUID) {
    guard let session = store.log.current, session.pausedAt == nil,
      let snapshot = RemovedSet(session: session, block: block, set: entry.id)
    else { return }
    editing = false
    record = nil
    removedSet = snapshot
    store.log.removeSet(entry.id, from: block)
  }
  private func removeBlock(_ id: UUID) {
    if removedSet?.blockID == id { removedSet = nil }
    guard var session = store.log.current else { return }
    session.blocks.removeAll { $0.id == id }
    session.blocks.clearOrphanedLinks()
    store.log.current = session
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

extension View {
  func discardWorkoutAlert(isPresented: Binding<Bool>, onDiscard: @escaping () -> Void = {})
    -> some View
  {
    modifier(DiscardWorkoutAlert(isPresented: isPresented, onDiscard: onDiscard))
  }
}

private struct DiscardWorkoutAlert: ViewModifier {
  @Environment(Store.self) private var store
  @Binding var isPresented: Bool
  let onDiscard: () -> Void
  func body(content: Content) -> some View {
    content.alert("Discard workout?", isPresented: $isPresented) {
      Button("Cancel", role: .cancel) {}
      Button("Discard Workout", role: .destructive) {
        var journal = store.log
        journal.current = nil
        journal.skipRest()
        store.log = journal
        onDiscard()
      }
    } message: {
      Text("This workout and its sets won’t be saved to history.")
    }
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
              store.log.adjustRest(by: -15)
            } label: {
              Text("−15s").frame(maxWidth: .infinity)
            }.disabled(diff <= 0)
            Button {
              store.log.adjustRest(by: 15)
            } label: {
              Text("+15s").frame(maxWidth: .infinity)
            }
            Button {
              store.log.skipRest()
            } label: {
              Text("Skip").frame(maxWidth: .infinity)
            }.foregroundStyle(palette.accent)
          }.buttonStyle(LogButtonStyle())
        }.padding(.horizontal).padding(.vertical, 8).background(palette.canvas).overlay(
          alignment: .top
        ) {
          GeometryReader { proxy in
            let start = store.log.restStartedAt ?? target
            let total = target.timeIntervalSince(start)
            let remaining = max(0, target.timeIntervalSince(time.date))
            let fraction = total > 0 ? min(1, remaining / total) : (remaining > 0 ? 1.0 : 0.0)
            ZStack(alignment: .leading) {
              Rectangle().fill(palette.surface)
              Rectangle().fill(palette.accent).frame(width: proxy.size.width * fraction)
            }
          }.frame(height: 3).accessibilityHidden(true)
        }
      }
    }
  }
}
/// Changes display and entry units for this movement, never the underlying load.
struct ExerciseUnitMenu: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  let exercise: Exercise
  var endEditing: () -> Void = {}

  private var unit: Unit { store.log.settings.weightUnit(for: exercise) }
  private var preference: Unit? { store.log.settings.preferredWeightUnit(for: exercise) }

  var body: some View {
    Menu {
      choice(nil, title: "Use default (" + store.unit.rawValue + ")")
      choice(.lb, title: "Pounds (lb)")
      choice(.kg, title: "Kilograms (kg)")
    } label: {
      HStack(spacing: 3) {
        Text(unit.rawValue.uppercased())
        Image(systemName: "chevron.down").imageScale(.small)
      }.foregroundStyle(palette.accent)
        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    .accessibilityLabel("Weight unit for " + store.libraryName(exercise))
    .accessibilityValue(
      (unit == .kg ? "Kilograms" : "Pounds") + (preference == nil ? ", default" : "")
    )
    .accessibilityIdentifier("weight-unit-" + exercise.id)
  }

  private func choice(_ value: Unit?, title: String) -> some View {
    Button {
      endEditing()
      store.log.settings.setWeightUnit(value, for: exercise)
    } label: {
      if preference == value {
        Label(title, systemImage: "checkmark")
      } else {
        Text(title)
      }
    }.accessibilityIdentifier("exercise-unit-" + (value?.rawValue ?? "default"))
  }
}

private struct RepCountingHint: View {
  @Environment(\.palette) private var palette
  let block: Block
  @State private var explaining = false

  private var hint: String {
    if !block.hasPerSideReps { return "Enter total reps. These sets count once." }
    if block.mixedRepCounts { return "Only reps marked per side count twice." }
    let work = block.sets.filter { !$0.warmup }
    guard
      let set = work.first(where: { !$0.done && $0.reps > 0 }) ?? work.last(where: { $0.reps > 0 })
    else { return "Log one side. Setline counts both." }
    let prefix = work.count > 1 ? "Set \((work.firstIndex(of: set) ?? 0) + 1) · " : ""
    return prefix + "\(set.reps) per side = \(set.totalReps) total reps"
  }

  var body: some View {
    Button {
      explaining = true
    } label: {
      HStack(spacing: 6) {
        Image(systemName: "info.circle").accessibilityHidden(true)
        Text(hint).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
      }.font(.footnote).foregroundStyle(palette.muted).frame(minHeight: 44)
        .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityHint("How rep counting works")
      .accessibilityIdentifier("rep-count-hint")
      .alert("Counting reps", isPresented: $explaining) {
        Button("OK", role: .cancel) {}
      } message: {
        Text(
          "Enter reps for one side. Setline counts both sides for total reps and volume, and uses one side for strength records.\n\nTrained one side or did uneven reps? Tap the set number, choose Adjust Values, then select Total and enter the reps you did."
        )
      }
  }
}

private struct SetHeading: View {
  @Environment(\.palette) private var palette
  let exercise: Exercise
  let repColumn: String
  let endEditing: () -> Void
  var body: some View {
    let metric = exercise.metric
    HStack(spacing: 6) {
      Text("SET").frame(width: 44)
      Text("PREVIOUS").frame(width: 80)
      if metric.weight {
        ExerciseUnitMenu(exercise: exercise, endEditing: endEditing).frame(maxWidth: .infinity)
      }
      if metric.distance { Text("M").frame(maxWidth: .infinity) }
      if metric.repsRequired {
        Text(repColumn.uppercased()).lineLimit(2).multilineTextAlignment(.center).frame(
          maxWidth: .infinity)
      }
      if metric.timeRequired { Text("SEC").frame(maxWidth: .infinity) }
      Text("RPE").frame(width: 44)
      Image(systemName: "checkmark").frame(width: 44)
    }.font(.caption.weight(.medium)).frame(minHeight: 24).lineLimit(1).minimumScaleFactor(0.65)
      .foregroundStyle(
        palette.muted)
  }
}
private struct SwipeSet: ViewModifier {
  @Environment(\.layoutDirection) private var direction
  @GestureState private var slide: CGFloat = 0
  let remove: () -> Void
  func body(content: Content) -> some View {
    let sign: CGFloat = direction == .rightToLeft ? 1 : -1
    content
      .offset(x: sign * slide)
      .background(alignment: .trailing) {
        if slide > 0 {
          Image(systemName: "trash.fill").foregroundStyle(.white)
            .frame(width: slide).frame(maxHeight: .infinity)
            .background(.red, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
        }
      }.contentShape(Rectangle())
      .simultaneousGesture(
        DragGesture(minimumDistance: 22, coordinateSpace: .global)
          .updating($slide) { value, state, _ in
            if sign * value.translation.width > abs(value.translation.height) * 2 {
              state = min(108, sign * value.translation.width)
            }
          }
          .onEnded { value in
            let travel = sign * value.translation.width
            if travel > 90 && travel > abs(value.translation.height) * 2 { remove() }
          }
      )
      .accessibilityAction(named: "Remove set", remove)
  }
}

extension SetType {
  fileprivate var pickerTitle: String {
    switch self {
    case .warmup: "Warm-up Set"
    case .normal: "Normal Set"
    case .failure: "Failure Set"
    case .dropset: "Drop Set"
    }
  }

  fileprivate var explanation: String {
    switch self {
    case .warmup:
      "A lighter set to prepare for the exercise. It stays separate from your working sets."
    case .normal: "A working set at your planned weight and reps."
    case .failure: "You tried another rep but couldn’t finish it. Log only the reps you completed."
    case .dropset:
      "Reduce the weight and continue with little or no rest. Log the lighter weight and its reps here."
    }
  }

  fileprivate func badge(_ number: Int, text: Color, light: Bool) -> some View {
    let color: Color =
      switch self {
      case .normal: text
      case .warmup: light ? Color(red: 0.58, green: 0.34, blue: 0) : .yellow
      case .failure: light ? Color(red: 0.76, green: 0.10, blue: 0.12) : .red
      case .dropset: light ? Color(red: 0, green: 0.34, blue: 0.74) : .cyan
      }
    return Text(self == .normal ? String(number) : String(title.prefix(1)))
      .font(.body.weight(.semibold)).foregroundStyle(color)
  }
}

struct SetTypeButton: View {
  @Environment(\.palette) private var palette
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dynamicTypeSize) private var size
  @Binding var kind: SetType
  let number: Int
  var completed = false
  var planning = false
  var beforeOpen: () -> Void = {}
  var adjust: (() -> Void)?
  var zeroTitle: String?
  var toggleZero: (() -> Void)?
  var remove: (() -> Void)?
  @State private var presented = false
  @State private var afterDismiss: (() -> Void)?

  var body: some View {
    Button {
      beforeOpen()
      presented = true
    } label: {
      if size.isAccessibilitySize {
        Text("Set \(number) · " + kind.title).foregroundStyle(palette.text).logCell(
          filled: !completed)
      } else {
        kind.badge(number, text: palette.text, light: scheme == .light).logCell(filled: !completed)
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Set \(number), " + kind.pickerTitle)
    .accessibilityHint("Choose a set type or view set options.")
    .accessibilityIdentifier(planning ? "routine-set-options" : "set-options")
    .sheet(
      isPresented: $presented,
      onDismiss: {
        let action = afterDismiss
        afterDismiss = nil
        action?()
      }
    ) {
      SetTypeSheet(
        kind: $kind, number: number, adjust: adjust, zeroTitle: zeroTitle, toggleZero: toggleZero,
        remove: remove
      ) { action in
        afterDismiss = action
        presented = false
      }
    }
  }
}

private struct SetTypeSheet: View {
  @Environment(\.palette) private var palette
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dynamicTypeSize) private var size
  @Binding var kind: SetType
  let number: Int
  let adjust: (() -> Void)?
  let zeroTitle: String?
  let toggleZero: (() -> Void)?
  let remove: (() -> Void)?
  let close: ((() -> Void)?) -> Void
  @State private var help: SetType?
  @AccessibilityFocusState private var readingHelp: Bool

  var body: some View {
    VStack(spacing: 0) {
      Text("Select Set Type").font(.headline).padding(.top, 25).padding(.bottom, 15)
        .accessibilityAddTraits(.isHeader)
      Divider()
      ScrollView {
        VStack(spacing: 0) {
          ForEach([SetType.warmup, .normal, .failure, .dropset], id: \.self) { option in
            HStack(spacing: 0) {
              Button {
                kind = option
                close(nil)
              } label: {
                HStack(spacing: 10) {
                  option.badge(number, text: palette.text, light: scheme == .light).frame(
                    minWidth: 28)
                  Text(option.pickerTitle).multilineTextAlignment(.leading)
                  Spacer(minLength: 2)
                }.padding(.leading, 12).frame(minHeight: 54).contentShape(Rectangle())
              }
              .accessibilityLabel(option.pickerTitle)
              .accessibilityIdentifier("choose-" + option.rawValue)
              .accessibilityAddTraits(kind == option ? .isSelected : [])
              Button {
                help = option
              } label: {
                Image(systemName: "questionmark.circle").foregroundStyle(palette.muted)
                  .frame(minWidth: 52, minHeight: 54).contentShape(Rectangle())
              }.accessibilityLabel("About " + option.pickerTitle)
                .accessibilityIdentifier("explain-" + option.rawValue)
            }
            Divider().padding(.leading, 50)
          }
          if let remove {
            actionRow("Remove set", icon: "xmark", color: .red, action: remove)
          }
        }.background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        if let adjust {
          actionRow(
            "Adjust Values", icon: "slider.horizontal.3", color: palette.accent, action: adjust)
        }
        if let zeroTitle, let toggleZero {
          actionRow(zeroTitle, icon: "scalemass", color: palette.accent, action: toggleZero)
        }
      }.contentMargins(.horizontal, 16).contentMargins(.top, 12)
    }
    .foregroundStyle(palette.text).background(palette.canvas)
    .buttonStyle(.plain)
    .presentationDragIndicator(.visible)
    .presentationDetents(
      size.isAccessibilitySize
        ? [.large] : [.height(adjust == nil ? 370 : (zeroTitle == nil ? 424 : 478)), .large]
    )
    .accessibilityHidden(help != nil)
    .overlay {
      if let help {
        ZStack {
          Color.black.opacity(0.55).ignoresSafeArea()
            .onTapGesture { self.help = nil }.accessibilityHidden(true)
          VStack(spacing: 16) {
            Text(help.pickerTitle).font(.headline).accessibilityFocused($readingHelp)
            ViewThatFits(in: .vertical) {
              Text(help.explanation).fixedSize(horizontal: false, vertical: true)
              ScrollView { Text(help.explanation) }
            }.multilineTextAlignment(.center)
            Button {
              self.help = nil
            } label: {
              Text("OK").frame(maxWidth: .infinity, minHeight: 44)
            }.buttonStyle(.borderedProminent).tint(palette.accent)
              .accessibilityIdentifier("dismiss-set-help")
          }.foregroundStyle(palette.text)
            .padding(20).frame(maxWidth: 340)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 19))
            .padding(20).onAppear { readingHelp = true }
            .accessibilityAction(.escape) { self.help = nil }
        }
      }
    }
  }

  private func actionRow(_ title: String, icon: String, color: Color, action: @escaping () -> Void)
    -> some View
  {
    Button {
      close(action)
    } label: {
      HStack(spacing: 10) {
        Image(systemName: icon).frame(minWidth: 28).foregroundStyle(color)
        Text(title)
        Spacer()
      }.padding(.leading, 12).frame(minHeight: 54).contentShape(Rectangle())
    }.accessibilityLabel(Text(title))
  }
}

private struct SetRow: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dynamicTypeSize) private var type
  @Binding var entry: Entry
  let block: UUID
  let exercise: Exercise
  private var metric: Metric { exercise.metric }
  let mixedCounts: Bool
  let number: Int
  let previous: Entry?
  @State private var effort = false
  var editing: FocusState<Bool>.Binding
  let remove: () -> Void
  @State private var adjusting = false
  var body: some View {
    let unit = store.log.settings.weightUnit(for: exercise)
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
      : AnyLayout(HStackLayout(spacing: 6))
    layout {
      SetTypeButton(
        kind: $entry.type, number: number, completed: entry.done,
        beforeOpen: { editing.wrappedValue = false },
        adjust: !entry.done && entry.started == nil ? { adjusting = true } : nil,
        zeroTitle: metric.weight && entry.kg == 0 && !entry.done
          ? (entry.zeroLoad == true ? "Require weight" : "Log zero weight") : nil,
        toggleZero: { entry.zeroLoad = entry.zeroLoad == true ? nil : true },
        remove: remove)
      PreviousSetButton(
        previous: previous, entry: $entry, unit: unit,
        showBasis: exercise.usesPerSideReps || mixedCounts
      ).frame(
        width: type.isAccessibilitySize ? nil : 80)
      Group {
        if metric.weight {
          field(
            unit.rawValue,
            Binding(
              get: { unit.display(entry.kg) },
              set: { entry.setWeight($0, in: unit) })
          ).id(unit)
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
        }.foregroundStyle(entry.rpe == nil ? palette.muted : palette.text)
          .logCell(filled: !entry.done)
      }.buttonStyle(.plain).accessibilityLabel("Select RPE")
        .accessibilityValue(entry.rpe.map { display($0) } ?? "Not set")
      Button {
        editing.wrappedValue = false
        store.log.mark(block, entry.id)
      } label: {
        Image(systemName: "checkmark").font(.body.weight(entry.done ? .bold : .medium))
          .foregroundStyle(entry.done ? palette.canvas : palette.muted)
          .logCell(filled: true, selected: entry.done)
      }.buttonStyle(.plain).accessibilityLabel(entry.done ? "Undo set" : "Complete set")
        .disabled(!entry.valid(for: metric) && !entry.done)
    }
    .sheet(isPresented: $effort) { EffortPicker(entry: $entry) }
    .sheet(isPresented: $adjusting) {
      AdjustSet(entry: $entry, exercise: exercise)
    }
    if metric.timeRequired && !entry.done {
      TimedSet(entry: $entry)
    }
  }
  private func field(_ title: String, _ value: Binding<Double>, integer: Bool = false) -> some View
  {
    HStack(spacing: 2) {
      let label =
        title != "reps"
        ? title
        : (entry.countsPerSide
          ? "Reps per side" : (mixedCounts || exercise.usesPerSideReps ? "Total reps" : "Reps"))
      if type.isAccessibilitySize { Text(label).foregroundStyle(palette.muted) }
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
      .multilineTextAlignment(.center).accessibilityLabel(label).accessibilityIdentifier(
        "set-input-" + title
      )
      .font(.body.monospacedDigit().weight(.medium)).minimumScaleFactor(0.65)
      .foregroundStyle(palette.text)
      if mixedCounts && title == "reps" && !type.isAccessibilitySize {
        Text(entry.countsPerSide ? "/side" : "total").font(.caption2)
          .foregroundStyle(palette.muted).lineLimit(1).minimumScaleFactor(0.7).accessibilityHidden(
            true)
      }
    }.padding(.horizontal, 3).frame(minHeight: 36)
      .overlay(
        RoundedRectangle(cornerRadius: 7).stroke(
          entry.done ? .clear : palette.text.opacity(0.19), lineWidth: 1)
      )
      .frame(minHeight: 44)
  }
}

struct AdjustSet: View {
  @Environment(\.dynamicTypeSize) private var type
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @Binding var entry: Entry
  let exercise: Exercise
  private var metric: Metric { exercise.metric }
  var planning = false
  var body: some View {
    let options = store.log.settings.options
    NavigationStack {
      Form {
        Picker("Set type", selection: $entry.type) {
          ForEach(SetType.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if metric.weight {
          SetWeightControl(entry: $entry, exercise: exercise, step: options.weightStep)
        }
        if metric.repsRequired {
          if exercise.usesPerSideReps || entry.repsPerSide != nil {
            Section {
              Picker(
                "Count reps",
                selection: Binding(
                  get: { entry.countsPerSide },
                  set: { entry.repsPerSide = $0 }
                )
              ) {
                Text("Per side").tag(true)
                Text("Total").tag(false)
              }.pickerStyle(.segmented).accessibilityIdentifier("rep-basis")
            } footer: {
              Text(
                entry.countsPerSide
                  ? (entry.reps > 0
                    ? "\(entry.reps) per side = \(entry.totalReps) total reps"
                    : "Enter reps for one side. Setline counts both.")
                  : "Enter the total reps you did, even if you trained just one side.")
            }
          }
          if planning {
            RepTargetFields(entry: $entry)
          } else {
            Stepper("Reps   \(entry.reps)", value: $entry.reps, in: 0...9_999_999)
          }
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
      }.pageSurface().navigationTitle(planning ? "Set Target" : "Adjust Values")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }.presentationDetents(planning || type.isAccessibilitySize ? [.large] : [.medium, .large])
  }
}

private struct SetWeightControl: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.locale) private var locale
  @Binding var entry: Entry
  @Environment(Store.self) private var store
  let exercise: Exercise
  let step: Double
  @FocusState private var editing: Bool
  @State private var draft: WeightDraft?
  private var unit: Unit { store.log.settings.weightUnit(for: exercise) }

  private var amount: Double { unit.display(entry.kg) }
  private var unitName: String { unit == .kg ? "kilograms" : "pounds" }
  private var input: Binding<String> {
    Binding(
      get: {
        if let draft { return draft.text }
        if amount == 0 && entry.zeroLoad != true { return "" }
        return amount.formatted(
          .number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
      },
      set: { text in
        guard let edit = WeightDraft(text, locale: locale) else { return }
        draft = edit
        entry.setWeight(edit.value, in: unit)
      })
  }

  var body: some View {
    let stacked = type >= .xxLarge
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
      : AnyLayout(HStackLayout(spacing: 12))
    let controlLayout =
      type >= .accessibility3
      ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 6))
      : AnyLayout(HStackLayout(spacing: 12))
    layout {
      Text("Weight").accessibilityHidden(true)
      controlLayout {
        HStack(spacing: 5) {
          TextField("0", text: input)
            .textFieldStyle(.plain).keyboardType(.decimalPad).focused($editing)
            .onChange(of: editing) { _, focused in
              if !focused { draft = nil }
            }
            .font(.body.monospacedDigit()).multilineTextAlignment(.trailing)
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityLabel("Weight in " + unitName).accessibilityIdentifier("adjust-weight")
            .id(unit)
          ExerciseUnitMenu(exercise: exercise) {
            draft = nil
            editing = false
          }
          .font(.subheadline.weight(.medium)).buttonStyle(.borderless)
        }
        .padding(.leading, 10).padding(.trailing, 4)
        .background(palette.text.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
          RoundedRectangle(cornerRadius: 10)
            .stroke(editing ? palette.accent : palette.text.opacity(0.12), lineWidth: 1)
            .allowsHitTesting(false)
        }
        HStack(spacing: 0) {
          stepButton(increase: false)
          Divider().frame(height: 20)
          stepButton(increase: true)
        }.background(palette.text.opacity(0.09), in: Capsule())
      }
    }
  }

  private func stepButton(increase: Bool) -> some View {
    let description =
      (increase ? "Increase" : "Decrease") + " weight by "
      + display(step) + " " + unitName
    return Button {
      var updated = entry
      if let draft { updated.setWeight(draft.value, in: unit) }
      updated.stepWeight(by: increase ? step : -step, in: unit)
      entry = updated
      draft = nil
      editing = false
    } label: {
      Image(systemName: increase ? "plus" : "minus")
        .font(.body.weight(.medium)).frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }.buttonStyle(.plain)
      .disabled(increase ? amount >= 9_999_999 : amount <= 0)
      .accessibilityLabel(description)
      .accessibilityValue(display(amount) + " " + unitName)
      .accessibilityIdentifier(increase ? "adjust-weight-plus" : "adjust-weight-minus")
  }
}

private struct RepTargetFields: View {
  @Binding var entry: Entry
  private var rangeMode: Binding<Bool> {
    Binding(
      get: { entry.repRange != nil },
      set: { enabled in
        let start = min(9_999_998, max(1, entry.reps == 0 ? 8 : entry.reps))
        entry.repRange = enabled ? RepRange(low: start, high: min(start + 4, 9_999_999)) : nil
        if enabled { entry.reps = start }
      })
  }
  var body: some View {
    Section {
      Picker("Reps", selection: rangeMode) {
        Text("Exact reps").tag(false)
        Text("Rep range").tag(true)
      }.pickerStyle(.segmented).accessibilityIdentifier("target-mode")
      if let goal = entry.repRange {
        Stepper(
          "Minimum   \(goal.low)",
          value: Binding(
            get: { entry.repRange?.low ?? goal.low },
            set: { value in
              entry.repRange?.low = value
              entry.reps = value
            }
          ), in: 1...max(1, goal.high - 1))
        Stepper(
          "Maximum   \(goal.high)",
          value: Binding(
            get: { entry.repRange?.high ?? goal.high },
            set: { entry.repRange?.high = $0 }
          ), in: min(goal.low + 1, 9_999_999)...9_999_999)
      } else {
        Stepper("Reps   \(entry.reps)", value: $entry.reps, in: 0...9_999_999)
      }
    }
  }
}

private struct WorkoutRangeLabel: View {
  @Environment(\.palette) private var palette
  let range: RepRange
  let cue: ProgressionCue?
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 10) { labels }
      VStack(alignment: .leading, spacing: 4) { labels }
    }.font(.subheadline).padding(.vertical, 4)
  }
  @ViewBuilder private var labels: some View {
    Text("Target · \(range.label) reps").foregroundStyle(palette.muted)
    if let cue {
      Label(cue.title, systemImage: cue.increase ? "arrow.up" : "arrow.down")
        .fontWeight(.medium).foregroundStyle(palette.accent)
        .accessibilityIdentifier("progression-hint")
    }
  }
}

private struct TimedSet: View {
  @Environment(Store.self) var store
  @Binding var entry: Entry
  var body: some View {
    let cap = store.log.settings.options.stopAtTarget
    if let start = entry.started {
      TimelineView(.periodic(from: start, by: 1)) { time in
        let elapsed = entry.elapsed(at: store.log.current?.pausedAt ?? time.date)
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
        store.log.skipRest()
      }.font(.subheadline).frame(maxWidth: .infinity)
    }
  }
}

private struct LogCell: ViewModifier {
  @Environment(\.palette) private var palette
  let filled: Bool
  let selected: Bool
  func body(content: Content) -> some View {
    let fill = selected ? palette.text : (filled ? palette.text.opacity(0.105) : Color.clear)
    content.frame(minWidth: 36, minHeight: 36).background(
      fill, in: RoundedRectangle(cornerRadius: 7)
    )
    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
  }
}
extension View {
  fileprivate func logCell(filled: Bool, selected: Bool = false) -> some View {
    modifier(LogCell(filled: filled, selected: selected))
  }
}

struct SupersetLabel: View {
  @Environment(\.palette) private var palette
  let block: Block
  let blocks: [Block]

  var body: some View {
    if let text = blocks.groupLabel(for: block) {
      Label(text, systemImage: "link")
        .font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
        .accessibilityIdentifier("superset-order")
    }
  }
}

struct SupersetMenu: View {
  @Environment(Store.self) private var store
  let block: Block
  @Binding var blocks: [Block]

  private var choices: [Block] {
    var groups = Set<UUID>()
    return blocks.filter { candidate in
      guard candidate.id != block.id else { return false }
      guard let group = candidate.supersetID else { return true }
      return group != block.supersetID && groups.insert(group).inserted
    }
  }
  var body: some View {
    Menu(block.supersetID == nil ? "Add to Superset" : "Edit Superset", systemImage: "link") {
      ForEach(choices) { item in
        Button {
          blocks.link(block.id, with: item.id)
        } label: {
          if let group = item.supersetID {
            Text(
              blocks.filter { $0.supersetID == group }.map { store.exercise($0.exercise).name }
                .joined(separator: " + "))
          } else {
            Text(store.exercise(item.exercise).name)
          }
        }.accessibilityIdentifier("superset-with-" + item.exercise.id)
      }
      if block.supersetID != nil {
        Button("Remove from Superset", role: .destructive) { blocks.unlink(block.id) }
      }
    }.accessibilityIdentifier("superset-menu")
  }
}

private struct FollowSuperset: ViewModifier {
  @Environment(Store.self) private var store
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let session: Session

  private var completed: [UUID] {
    session.blocks.flatMap { $0.sets.filter(\.done).map(\.id) }
  }

  func body(content: Content) -> some View {
    ScrollViewReader { proxy in
      content.onChange(of: completed) { old, new in
        guard store.log.settings.options.smartScrolling,
          new.count == old.count + 1, let id = new.first(where: { !old.contains($0) }),
          let block = session.blocks.first(where: { $0.sets.contains { $0.id == id } }),
          let next = session.nextSupersetBlock(after: block.id)
        else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
          proxy.scrollTo(next, anchor: .top)
        }
      }
    }
  }
}
