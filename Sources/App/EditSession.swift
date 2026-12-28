import SwiftUI

struct EditSession: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dismiss) private var dismiss
  private let initial: SessionEdit
  private let onSave: (Date) -> Void
  @State private var draft: SessionEdit
  @State private var adding = false
  @State private var replacing: Block?
  @State private var confirmDiscard = false
  @State private var problem: String?

  init(_ edit: SessionEdit, onSave: @escaping (Date) -> Void = { _ in }) {
    initial = edit
    _draft = State(initialValue: edit)
    self.onSave = onSave
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Workout name", text: $draft.session.name, axis: .vertical)
            .font(.headline).accessibilityIdentifier("history-name")
          DatePicker(
            "Start", selection: $draft.session.start, in: ...max(initial.session.start, .now)
          )
          .accessibilityIdentifier("history-start")
          SessionDuration(duration: $draft.duration)
          TextField(
            "Workout note",
            text: Binding(
              get: { draft.session.note ?? "" }, set: { draft.session.note = $0 }),
            axis: .vertical)
        }.listRowBackground(palette.surface)

        ForEach($draft.session.blocks) { $block in
          HistoryBlockEditor(
            block: $block, blocks: $draft.session.blocks,
            unit: block.loggedWeightUnit ?? draft.session.loggedUnit ?? store.unit,
            replace: { replacing = block })
        }
        Section {
          Button("Add Exercise", systemImage: "plus") { adding = true }
            .frame(minHeight: 44).accessibilityIdentifier("history-add-exercise")
        }.listRowBackground(palette.surface)
      }
      .pageSurface().scrollDismissesKeyboard(.interactively)
      .navigationTitle(initial.isNew ? "Log Workout" : "Edit Workout")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            if draft == initial { dismiss() } else { confirmDiscard = true }
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", action: save)
            .disabled(draft.session.blocks.isEmpty)
            .accessibilityIdentifier("history-save")
        }
      }
      .sheet(isPresented: $adding) {
        Library { selection in
          for exercise in selection { draft.add(exercise, settings: store.log.settings) }
        }
      }
      .sheet(item: $replacing) { old in
        Library(replacing: old) { selection in
          if let exercise = selection.first {
            draft.add(exercise, settings: store.log.settings, replacing: old.id)
          }
        }
      }
      .interactiveDismissDisabled(initial != draft)
      .alert("Discard changes?", isPresented: $confirmDiscard) {
        Button("Keep Editing", role: .cancel) {}
        Button("Discard", role: .destructive) { dismiss() }
      }
      .alert(
        "Couldn’t save workout",
        isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
      ) {
        Button("OK", role: .cancel) {}
      } message: {
        Text(problem ?? "")
      }
    }
  }

  private func save() {
    do {
      let updated = try draft.applying(to: store.log)
      try store.replaceJournal(updated)
      if let saved = updated.history.first(where: { $0.id == draft.id }) {
        store.health.send(HealthExport(saved))
      }
      onSave(draft.session.start)
      dismiss()
    } catch {
      problem = error.localizedDescription
    }
  }
}

private struct SessionDuration: View {
  @Environment(\.dynamicTypeSize) private var type
  @Binding var duration: TimeInterval

  var body: some View {
    let seconds = Int(duration)
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
    layout {
      // A value on the container also overrides both editable fields for VoiceOver.
      Text("Duration").accessibilityValue(clock(seconds))
      Spacer(minLength: 4)
      CountField(
        title: "Minutes",
        count: Binding(
          get: { Int(duration) / 60 }, set: { duration = Double(60 * $0 + Int(duration) % 60) })
      )
      .frame(maxWidth: 96)
      CountField(
        title: "Seconds",
        count: Binding(
          get: { Int(duration) % 60 }, set: { duration = Double(Int(duration) / 60 * 60 + $0) }),
        upperBound: 59
      )
      .frame(maxWidth: 96)
    }
  }
}

private struct HistoryBlockEditor: View {
  @Environment(\.palette) private var palette
  @Binding var block: Block
  @Binding var blocks: [Block]
  let unit: Unit
  let replace: () -> Void
  @FocusState private var focusedNote: UUID?

  var body: some View {
    Section {
      VStack(alignment: .leading) {
        SupersetLabel(block: block, blocks: blocks)
        HStack {
          MovementLabel(exercise: block.exercise)
          Spacer(minLength: 0)
          Menu {
            Button("Replace Exercise", systemImage: "arrow.triangle.2.circlepath", action: replace)
            if blocks.count > 1 {
              SupersetMenu(block: block, blocks: $blocks)
              if blocks.first?.id != block.id {
                Button("Move Up", systemImage: "arrow.up") { move(-1) }
              }
              if blocks.last?.id != block.id {
                Button("Move Down", systemImage: "arrow.down") { move(1) }
              }
            }
            Button("Remove Exercise", systemImage: "trash", role: .destructive) {
              blocks.removeAll { $0.id == block.id }
              blocks.clearOrphanedLinks()
            }
          } label: {
            Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
          }.accessibilityLabel("Options for " + block.exercise.name)
        }
      }
      ForEach($block.sets) { $entry in
        let index = block.sets.firstIndex { $0.id == entry.id } ?? 0
        HistorySetEditor(
          entry: $entry, number: index + 1, exercise: block.exercise, unit: unit,
          remove: { block.sets.removeAll { $0.id == entry.id } }
        )
        .swipeActions {
          Button("Remove Set", systemImage: "trash", role: .destructive) {
            block.sets.removeAll { $0.id == entry.id }
          }
        }
      }
      ForEach(block.note?.items ?? []) { note in
        TextField(
          "Exercise note",
          text: Binding(
            get: { block.note?.items.first { $0.id == note.id }?.text ?? note.text },
            set: { block.note?.update(note.id, text: $0) }),
          axis: .vertical
        ).focused($focusedNote, equals: note.id)
          .swipeActions {
            Button("Remove Note", systemImage: "trash", role: .destructive) {
              block.note?.remove(note.id)
            }
          }
      }
      HStack {
        Button("Add Set", systemImage: "plus") {
          let next =
            block.sets.last?.nextForLogging(block.exercise, sameBlock: true)
            ?? block.exercise.newSet()
          block.sets.append(next)
        }.accessibilityIdentifier("history-add-set")
        Spacer()
        Button("Note", systemImage: "doc.badge.plus") {
          if block.note == nil { block.note = NoteList() }
          focusedNote = block.note?.add()
        }
      }.buttonStyle(.borderless).frame(minHeight: 44)
    }.listRowBackground(palette.surface)
  }

  private func move(_ offset: Int) {
    guard let index = blocks.firstIndex(where: { $0.id == block.id }),
      blocks.indices.contains(index + offset)
    else { return }
    blocks.swapAt(index, index + offset)
  }
}

private struct HistorySetEditor: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  @Binding var entry: Entry
  let number: Int
  let exercise: Exercise
  let unit: Unit
  let remove: () -> Void
  @State private var rating = false
  private var canChooseCounting: Bool {
    exercise.metric.repsRequired && (exercise.usesPerSideReps || entry.repsPerSide != nil)
  }

  private var repsTitle: String {
    guard canChooseCounting else { return "Reps" }
    return entry.countsPerSide ? "Reps per side" : "Total reps"
  }

  var body: some View {
    let metric = exercise.metric
    let layout =
      type >= .xxLarge
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
      : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
    layout {
      Menu {
        Picker("Set type", selection: $entry.type) {
          ForEach(SetType.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if canChooseCounting {
          Picker(
            "Count reps",
            selection: Binding(
              get: { entry.countsPerSide }, set: { entry.repsPerSide = $0 })
          ) {
            if entry.reps > 0 {
              Text("\(entry.reps) per side · \(entry.reps * 2) total").tag(true)
              Text("\(entry.reps) total").tag(false)
            } else {
              Text("Per side").tag(true)
              Text("Total").tag(false)
            }
          }
        }
        Button("Remove Set", systemImage: "trash", role: .destructive, action: remove)
      } label: {
        VStack(spacing: 4) {
          Text("Set").font(.caption).foregroundStyle(palette.muted)
          Text(entry.type == .normal ? "\(number)" : String(entry.type.title.prefix(1)))
            .frame(minWidth: 44, minHeight: 44)
        }
      }.accessibilityLabel("Set \(number), " + entry.type.title)
        .accessibilityHint(canChooseCounting ? "Change the set type or how reps are counted." : "")
      if metric.weight {
        let label = exercise.resistance == .assisted ? "Assist " + unit.rawValue : unit.rawValue
        DecimalField(
          title: label,
          value: Binding(
            get: { unit.display(entry.kg) }, set: { entry.setWeight($0, in: unit) }),
          explicitZero: $entry.zeroLoad)
      }
      if metric.distance {
        DecimalField(title: "Meters", value: $entry.meters, explicitZero: .constant(nil))
      }
      if metric.repsRequired {
        CountField(title: repsTitle, count: $entry.reps)
      }
      if metric.timeRequired { CountField(title: "Seconds", count: $entry.seconds) }
      Button {
        rating = true
      } label: {
        VStack(spacing: 4) {
          Text("RPE").font(.caption).foregroundStyle(palette.muted)
          Text(entry.rpe.map(display) ?? "—").frame(minWidth: 44, minHeight: 44)
        }
      }.buttonStyle(.borderless).accessibilityLabel("Set \(number) RPE")
        .accessibilityValue(entry.rpe.map(display) ?? "Not set")
    }.sheet(isPresented: $rating) { EffortPicker(entry: $entry) }
  }
}

private struct CountField: View {
  let title: String
  @Binding var count: Int
  var upperBound = 9_999_999
  var body: some View {
    HistoryInput(
      title: title,
      text: Binding(
        get: { count == 0 ? "" : String(count) },
        set: { text in
          if text.isEmpty {
            count = 0
          } else if text.allSatisfy(\.isNumber), let value = Int(text), value <= upperBound {
            count = value
          }
        }), decimal: false)
  }
}

/// Keep temporary punctuation and fractional input local to the field, never
/// round a stored measurement just because the user opens the editor.
private struct DecimalField: View {
  @Environment(\.locale) private var locale
  let title: String
  @Binding var value: Double
  @Binding var explicitZero: Bool?
  @State private var input: String?

  var body: some View {
    HistoryInput(
      title: title,
      text: Binding(
        get: {
          if let input { return input }
          if value == 0 && explicitZero != true { return "" }
          return value.formatted(
            .number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
        },
        set: { text in
          guard let draft = WeightDraft(text, locale: locale) else { return }
          input = text
          value = draft.value
          explicitZero = draft.value == 0 && text.contains(where: \.isNumber) ? true : nil
        }), decimal: true)
  }
}

private struct HistoryInput: View {
  @Environment(\.palette) private var palette
  let title: String
  @Binding var text: String
  let decimal: Bool

  var body: some View {
    VStack(spacing: 4) {
      Text(title).font(.caption).foregroundStyle(palette.muted).multilineTextAlignment(.center)
        .accessibilityHidden(true)
      TextField("0", text: $text)
        .textFieldStyle(.plain).keyboardType(decimal ? .decimalPad : .numberPad)
        .multilineTextAlignment(.center).monospacedDigit()
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(palette.text.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
        .accessibilityLabel(title).accessibilityIdentifier("history-input-" + title)
    }
  }
}
