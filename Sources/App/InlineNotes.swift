import SwiftUI

struct NoteCursor: Hashable {
  var block: UUID?
  var note: UUID
}

/// A single pinned note can appear on two copies of an exercise. Include the
/// active block in the cursor so the keyboard opens on the copy that was tapped.
private struct NoteFields: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  let location: NoteLocation
  let block: UUID?
  var focus: FocusState<NoteCursor?>.Binding
  var choose: ((UUID) -> Void)?
  var body: some View {
    ForEach(store.log[location].items) { item in
      let cursor = NoteCursor(block: block, note: item.id)
      let active = focus.wrappedValue == cursor
      HStack(alignment: .top, spacing: 4) {
        if let choose {
          Button {
            choose(item.id)
          } label: {
            Image(systemName: location.kind.symbol).frame(width: 34, height: 44).contentShape(
              Rectangle())
          }.buttonStyle(.plain).accessibilityLabel("Change note type, " + location.kind.title)
            .accessibilityIdentifier("note-kind-" + location.kind.rawValue)
        } else {
          Image(systemName: location.kind.symbol).frame(width: 28, height: 44).accessibilityHidden(
            true)
        }
        TextField(
          location.kind == .pinned ? "Add a pinned note" : "Add a workout note",
          text: Binding(
            get: { store.log[location].items.first { $0.id == item.id }?.text ?? item.text },
            set: { value in
              store.log[location].update(item.id, text: value)
            }), axis: .vertical
        )
        .textFieldStyle(.plain).lineLimit(1...).fixedSize(horizontal: false, vertical: true)
        .focused(focus, equals: cursor)
        .font(.body).foregroundStyle(active ? palette.text : palette.muted)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityIdentifier("note-box-" + location.kind.rawValue)
        .accessibilityLabel(location.kind.title)
        .onChange(of: active) { wasActive, isActive in
          if wasActive && !isActive
            && store.log[location].items.contains(where: {
              $0.id == item.id && $0.text.nonBlank == nil
            })
          {
            remove(item.id)
          }
        }
        if active {
          Button("Delete Note", systemImage: "trash", role: .destructive) { remove(item.id) }
            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(palette.muted).frame(
              width: 44, height: 44)
        }
      }
      .font(.body).foregroundStyle(palette.text)
      .overlay(alignment: .bottom) { if active { Divider() } }
      .contextMenu {
        if let choose {
          Button("Change Note Type", systemImage: "arrow.left.arrow.right") { choose(item.id) }
        }
        Button("Delete Note", systemImage: "trash", role: .destructive) { remove(item.id) }
      }
    }
  }
  private func remove(_ id: UUID) {
    if focus.wrappedValue?.note == id { focus.wrappedValue = nil }
    store.log[location].remove(id)
  }
}

/// Exercise details and completed workouts edit just one kind of note.
struct SavedNoteFields: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @FocusState private var focus: NoteCursor?
  let location: NoteLocation
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      NoteFields(location: location, block: nil, focus: $focus, choose: nil)
      Button {
        let id = store.log[location].add()
        focus = NoteCursor(block: nil, note: id)
      } label: {
        Label(
          location.kind == .pinned ? "Add Pinned Note" : "Add Workout Note", systemImage: "plus"
        )
        .font(.subheadline).frame(minHeight: 44)
      }
      if focus != nil { Button("Done") { focus = nil }.frame(minHeight: 44) }
    }
  }
}

struct ExerciseNotes: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let session: UUID
  let block: Block
  var focus: FocusState<NoteCursor?>.Binding
  let restAction: () -> Void
  @State private var choosing = false
  @State private var selected: NoteKind?
  @State private var editingID: UUID?
  @State private var next: NoteCursor?
  @State private var reveal = false
  private var timer: String {
    let seconds = store.log.rest(for: block.exercise)
    guard store.log.settings.timer, store.log.settings.startRest, seconds > 0 else { return "Off" }
    return seconds < 60 ? "\(seconds)s" : clock(seconds)
  }
  private func location(_ kind: NoteKind) -> NoteLocation {
    kind == .pinned
      ? .pinned(exercise: block.exercise.id) : .workout(session: session, block: block.id)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      let row =
        type.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 8))
      row {
        Button(action: restAction) { Label("Rest · " + timer, systemImage: "timer") }
          .accessibilityIdentifier("exercise-rest")
        Button {
          focus.wrappedValue = nil
          selected = nil
          editingID = nil
          choosing = true
        } label: {
          Label("Note", systemImage: "doc.badge.plus")
        }
        .accessibilityIdentifier("exercise-note")
      }.buttonStyle(LogButtonStyle())
      if store.log.settings.showNotes || reveal {
        ForEach(NoteKind.allCases) { kind in
          NoteFields(location: location(kind), block: block.id, focus: focus) { id in
            selected = kind
            editingID = id
            focus.wrappedValue = nil
            choosing = true
          }
        }
      }
    }.sheet(
      isPresented: $choosing,
      onDismiss: {
        if let next {
          focus.wrappedValue = next
          self.next = nil
        }
      }
    ) {
      VStack(spacing: 8) {
        Text("Note type").font(.headline).padding(.vertical, 12)
        Divider()
        ForEach(NoteKind.allCases) { kind in
          Button {
            choose(kind)
          } label: {
            HStack(spacing: 14) {
              Image(systemName: kind.symbol).font(.title3).frame(width: 26)
              VStack(alignment: .leading, spacing: 5) {
                Text(kind.title).font(.body.weight(.medium))
                Text(
                  kind == .pinned
                    ? "Appears every time you log this exercise."
                    : "Stays with this exercise in this workout."
                )
                .font(.subheadline).foregroundStyle(palette.muted)
              }
              Spacer()
              if selected == kind { Image(systemName: "checkmark").foregroundStyle(palette.accent) }
            }.multilineTextAlignment(.leading).padding(.vertical, 10).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityIdentifier("choose-" + kind.rawValue)
          if kind == .pinned { Divider() }
        }
      }.padding(.horizontal, 22).padding(.vertical, 14).frame(maxWidth: .infinity)
        .foregroundStyle(palette.text)
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(254), .medium])
        .presentationDragIndicator(.visible).presentationBackground(palette.surface)
    }
  }
  private func choose(_ kind: NoteKind) {
    let target = location(kind)
    let id: UUID?
    if let editingID, let selected {
      id = store.log.moveNote(editingID, from: location(selected), to: target)
    } else if let empty = store.log[target].items.first(where: { $0.text.nonBlank == nil }) {
      id = empty.id
    } else {
      id = store.log[target].add()
    }
    reveal = true
    if let id { next = NoteCursor(block: block.id, note: id) }
    choosing = false
  }
}

/// Preserve a generous tap area around the short, neutral controls.
struct LogButtonStyle: ButtonStyle {
  @Environment(\.palette) private var palette
  @Environment(\.colorScheme) private var scheme
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.body.weight(.medium)).foregroundStyle(palette.text)
      .padding(.horizontal, 11).padding(.vertical, 7)
      .background(
        palette.text.opacity(scheme == .dark ? 0.105 : 0.065), in: RoundedRectangle(cornerRadius: 8)
      )
      .opacity(configuration.isPressed ? 0.54 : 1)
      .frame(minHeight: 44).contentShape(Rectangle())
  }
}
