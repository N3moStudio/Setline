import SwiftUI

struct PasteWorkoutHistory: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.palette) private var palette
  @Binding var text: String
  let accept: (SetlinePack) -> Void
  @State private var issue: String?
  @State private var copied = false
  @State private var reading = false
  @FocusState private var editing: Bool

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Text(
            "In the chat where you logged your workouts, paste this prompt and tell ChatGPT which dates to include."
          )
          Button {
            UIPasteboard.general.string = ChatHistory.prompt
            copied = true
          } label: {
            Label(
              copied ? "Prompt Copied" : "Copy ChatGPT Prompt",
              systemImage: copied ? "checkmark" : "doc.on.doc")
          }.accessibilityIdentifier("copy-history-prompt")
        } header: {
          Text("Get your history")
        }
        .listRowBackground(palette.surface)
        Section {
          TextEditor(text: $text)
            .font(.system(.callout, design: .monospaced))
            .scrollContentBackground(.hidden)
            .autocorrectionDisabled().textInputAutocapitalization(.never)
            .focused($editing).frame(minHeight: 160)
            .accessibilityLabel("Workout history").accessibilityIdentifier("history-text")
            .overlay(alignment: .topLeading) {
              if text.isEmpty {
                Text("Paste the JSON reply or a workout CSV here").foregroundStyle(palette.muted)
                  .padding(.horizontal, 5).padding(.vertical, 8).allowsHitTesting(false)
              }
            }
          if let issue { Text(issue).foregroundStyle(.red).font(.callout) }
          if reading { ProgressView("Reading workouts…") }
        } header: {
          Text("Paste workouts")
        } footer: {
          Text(
            "Setline reads this on your iPhone. You can choose the workouts, check notes and change dates before saving."
          )
        }.listRowBackground(palette.surface)
      }.pageSurface().navigationTitle("Paste Workout History").navigationBarTitleDisplayMode(
        .inline
      )
      .scrollDismissesKeyboard(.interactively)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(reading)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Review") { read() }.disabled(text.nonBlank == nil || reading)
            .accessibilityIdentifier("review-history")
        }
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("Done") { editing = false }
        }
      }.interactiveDismissDisabled(reading)
    }
  }
  private func read() {
    editing = false
    issue = nil
    reading = true
    let data = Data(text.utf8)
    let library = store.library
    Task {
      defer { reading = false }
      do {
        let pack = try await Task.detached(priority: .userInitiated) {
          try SetlinePack.read(data, library: library)
        }.value
        guard !pack.workouts.isEmpty else {
          throw TransferError(
            "Include a date and the sets you completed. Use Choose File for a library or routine.")
        }
        accept(pack)
        dismiss()
      } catch { issue = error.localizedDescription }
    }
  }
}

struct WorkoutDateReview: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.palette) private var palette
  let workouts: [Session]
  let confirm: (HistorySelection) -> Void
  @State private var draft: HistorySelection

  init(
    workouts: [Session], initial: HistorySelection, confirm: @escaping (HistorySelection) -> Void
  ) {
    self.workouts = workouts.sorted { $0.start > $1.start }
    self.confirm = confirm
    _draft = State(initialValue: initial)
  }

  var body: some View {
    NavigationStack {
      List {
        Section {
          Button(draft.excluded.isEmpty ? "Deselect All" : "Select All") {
            draft.excluded = draft.excluded.isEmpty ? Set(workouts.map(\.id)) : []
          }
        } header: {
          Text("\(workouts.count - draft.excluded.count) of \(workouts.count) selected")
        } footer: {
          Text(
            "Tap a date to change it. Times are local. Dates without a time use noon and a missing duration adds no training minutes. Choosing a subset imports only those workouts and their exercises."
          )
        }.listRowBackground(palette.surface)
        ForEach(workouts) { workout in
          Section {
            let included = !draft.excluded.contains(workout.id)
            Button {
              if included {
                draft.excluded.insert(workout.id)
              } else {
                draft.excluded.remove(workout.id)
              }
            } label: {
              HStack(spacing: 12) {
                Image(systemName: included ? "checkmark.circle.fill" : "circle")
                  .font(.title3).foregroundStyle(included ? palette.accent : palette.muted)
                Text(workout.name).font(.headline).foregroundStyle(palette.text)
                Spacer()
              }.frame(minHeight: 36).contentShape(Rectangle())
            }.accessibilityAddTraits(included ? .isSelected : [])
              .accessibilityIdentifier("select-history-" + workout.name)
            DatePicker(
              "Date",
              selection: Binding(
                get: { draft.starts[workout.id] ?? workout.start },
                set: { draft.starts[workout.id] = $0 }
              ), displayedComponents: [.date, .hourAndMinute])
            DisclosureGroup {
              HistoryNotePreview(workout: workout)
            } label: {
              Text("\(workout.completed) sets · Review notes")
                .foregroundStyle(palette.muted)
            }.accessibilityIdentifier("history-details-" + workout.name)
          }.listRowBackground(palette.surface)
        }
      }.pageSurface().navigationTitle("Workouts & Dates").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") {
              confirm(draft)
              dismiss()
            }
            .disabled(draft.excluded.count == workouts.count)
            .accessibilityIdentifier("save-dates")
          }
        }
    }
  }
}

private struct HistoryNotePreview: View {
  let workout: Session
  @Environment(\.palette) private var palette
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let note = workout.note?.nonBlank {
        Label(note, systemImage: "note.text").accessibilityLabel("Workout note, " + note)
      }
      ForEach(workout.blocks) { block in
        Divider()
        Text(block.exercise.name).font(.subheadline.bold())
        ForEach(block.sets) { entry in
          Text(entry.summary(workout.loggedUnit ?? .kg)).monospacedDigit().foregroundStyle(
            palette.muted)
        }
        ForEach(block.note?.items ?? []) { item in
          Label(item.text, systemImage: "doc").accessibilityLabel("Exercise note, " + item.text)
        }
        ForEach(block.pinnedAtFinish?.items ?? []) { item in
          Label(item.text, systemImage: "pin").accessibilityLabel("Pinned note, " + item.text)
        }
      }
    }.font(.subheadline).padding(.vertical, 6)
  }
}
