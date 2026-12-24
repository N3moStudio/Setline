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
            "Paste this prompt in your workout chat and ask for the dates you want."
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
            "You can check dates and notes before saving."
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
            "Include a date and the sets you completed. Use Import File for a library or routine.")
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
  let workout: Session
  @State var start: Date
  let confirm: (Date) -> Void

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          DatePicker(
            "Date & time", selection: $start, displayedComponents: [.date, .hourAndMinute]
          )
          .datePickerStyle(.compact).card()
          if let note = workout.note?.nonBlank {
            Label(note, systemImage: "note.text").accessibilityLabel("Workout note, " + note)
          }
          ForEach(workout.blocks) { block in
            VStack(alignment: .leading, spacing: 10) {
              MovementLabel(exercise: block.exercise)
              LoggedSets(block: block, unit: workout.loggedUnit ?? .kg)
              ForEach(block.note?.items ?? []) { item in
                Label(item.text, systemImage: "doc").accessibilityLabel(
                  "Exercise note, " + item.text)
              }
              ForEach(block.pinnedAtFinish?.items ?? []) { item in
                Label(item.text, systemImage: "pin").accessibilityLabel("Pinned note, " + item.text)
              }
            }.card()
          }
        }.padding()
      }.pageSurface().navigationTitle(workout.name).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") {
              confirm(start)
              dismiss()
            }.accessibilityIdentifier("save-dates")
          }
        }
    }
  }
}

struct WorkoutChoices: View {
  @Environment(\.palette) private var palette
  let workouts: [Session]
  @Binding var selection: HistorySelection
  @State private var inspecting: Session?
  var body: some View {
    Section {
      ForEach(workouts) { workout in
        let included = !selection.excluded.contains(workout.id)
        HStack(spacing: 6) {
          Button {
            if included {
              selection.excluded.insert(workout.id)
            } else {
              selection.excluded.remove(workout.id)
            }
          } label: {
            Image(systemName: included ? "checkmark.circle.fill" : "circle")
              .font(.title2).foregroundStyle(included ? palette.accent : palette.muted)
              .frame(width: 44, height: 48).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel("Include " + workout.name)
            .accessibilityAddTraits(included ? .isSelected : [])
            .accessibilityIdentifier("select-history-" + workout.name)
          Button {
            inspecting = workout
          } label: {
            HStack {
              VStack(alignment: .leading, spacing: 6) {
                Text(workout.name).font(.headline)
                  .foregroundStyle(included ? palette.text : palette.muted)
                let date = selection.starts[workout.id] ?? workout.start
                let count = workout.completed
                Text(
                  date.formatted(date: .abbreviated, time: .omitted)
                    + "  ·  \(count) " + (count == 1 ? "set" : "sets")
                )
                .font(.subheadline).foregroundStyle(palette.muted)
              }
              Spacer()
              Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
            }.multilineTextAlignment(.leading).contentShape(Rectangle()).padding(.vertical, 10)
          }.buttonStyle(.plain).accessibilityHint("Review sets and notes or change the date")
            .accessibilityIdentifier("history-details-" + workout.name)
        }.listRowInsets(EdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 18))
      }
    } header: {
      HStack {
        Text("\(workouts.count - selection.excluded.count) of \(workouts.count) selected")
        Spacer()
        if workouts.count > 1 {
          Button(selection.excluded.isEmpty ? "Deselect All" : "Select All") {
            selection.excluded = selection.excluded.isEmpty ? Set(workouts.map(\.id)) : []
          }.foregroundStyle(palette.accent)
        }
      }.textCase(nil).font(.subheadline.weight(.medium)).frame(minHeight: 44)
    } footer: {
      Text("Tap a workout to check sets, notes or dates.")
    }.listRowBackground(palette.surface)
      .sheet(item: $inspecting) { item in
        WorkoutDateReview(workout: item, start: selection.starts[item.id] ?? item.start) { date in
          selection.starts[item.id] = date
        }
      }
  }
}
