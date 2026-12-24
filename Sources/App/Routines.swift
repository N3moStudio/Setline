import SwiftUI

struct RoutineHome: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var editor: Routine?
  @State private var removing: Routine?
  @State private var workout = false
  @State private var sharing: Routine?
  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 16) {
        Button {
          if store.log.current == nil { store.log.current = Session() }
          workout = true
        } label: {
          Label(
            store.log.current == nil ? "Start Empty Workout" : "Resume Workout",
            systemImage: store.log.current == nil ? "plus" : "play.fill"
          )
          .frame(maxWidth: .infinity).blueButton()
        }.accessibilityIdentifier("empty-workout")
        HStack(spacing: 12) {
          Button {
            editor = Routine()
          } label: {
            action("New Routine", "doc.badge.plus")
          }.accessibilityIdentifier("new-routine")
          NavigationLink {
            ExploreRoutines()
          } label: {
            action("Explore Routines", "magnifyingglass")
          }.accessibilityIdentifier("explore-routines")
        }.buttonStyle(.plain)
        Text("My Routines").font(.headline).padding(.top, 8)
        if store.log.routines.isEmpty {
          ContentUnavailableView(
            "No Routines Yet", systemImage: "list.clipboard",
            description: Text("Create a routine, explore examples or import a file."))
        }
        ForEach(store.log.routines) { r in
          VStack(alignment: .leading, spacing: 12) {
            HStack {
              Button {
                editor = r
              } label: {
                SectionLink(label: r.name)
              }.buttonStyle(.plain)
              Spacer()
              Menu("Routine options", systemImage: "ellipsis.circle") {
                Button("Edit", systemImage: "pencil") { editor = r }
                Button("Duplicate", systemImage: "plus.square.on.square") {
                  var copy = r
                  copy.id = UUID()
                  copy.name += " Copy"
                  editor = copy
                }
                Button("Export", systemImage: "square.and.arrow.up") { sharing = r }
                Button("Delete", systemImage: "trash", role: .destructive) { removing = r }
              }.labelStyle(.iconOnly)
            }
            Text(r.blocks.map { store.exercise($0.exercise).name }.joined(separator: ", "))
              .lineLimit(2).font(.subheadline).foregroundStyle(palette.muted)
            HStack {
              HStack(spacing: -9) {
                ForEach(r.blocks.prefix(3)) { b in
                  Art(exercise: store.exercise(b.exercise), size: 32).overlay(
                    Circle().stroke(palette.surface, lineWidth: 2))
                }
              }
              Text("\(r.setCount) sets").font(.footnote).foregroundStyle(palette.muted)
              Spacer()
              Button("Start Routine") { if store.log.start(r) { workout = true } }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(palette.accent)
                .disabled(store.log.current != nil).accessibilityIdentifier("start-" + r.name)
            }
          }.card()
        }
      }.padding().padding(.bottom, 68)
    }.pageSurface().navigationTitle("Routines")
      .toolbar {
        NavigationLink {
          TransferView()
        } label: {
          Label("Import & Export", systemImage: "arrow.up.arrow.down")
        }
      }
      .sheet(isPresented: $workout) { WorkoutSheet() }
      .sheet(item: $editor) { RoutineEditor(draft: $0) }
      .sheet(item: $sharing) { r in
        NavigationStack {
          TransferView(singleRoutine: r).toolbar {
            ToolbarItem(placement: .cancellationAction) { Close() }
          }
        }
      }
      .confirmationDialog(
        "Delete this routine? Completed workouts will stay in your history.",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        titleVisibility: .visible, presenting: removing
      ) { item in
        Button("Delete Routine", role: .destructive) {
          store.log.routines.removeAll { $0.id == item.id }
        }
      }
  }
  private func action(_ title: String, _ symbol: String) -> some View {
    VStack(spacing: 10) {
      Image(systemName: symbol).font(.title2).foregroundStyle(palette.accent)
      Text(title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
    }.frame(maxWidth: .infinity, minHeight: 70).card(padding: 12)
  }
}

struct ExploreRoutines: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State private var items = [DiscoverRoutine]()
  @State private var category = "All"
  @State private var query = ""
  @State private var selection: Routine?
  private var results: [DiscoverRoutine] {
    items.filter { item in
      (category == "All" || item.category == category)
        && (query.isEmpty || item.routine.name.localizedCaseInsensitiveContains(query)
          || item.routine.blocks.contains { $0.exercise.matches(query) })
    }
  }
  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 14) {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            ForEach(["All"] + Set(items.map(\.category)).sorted(), id: \.self) { name in
              Button(name) { category = name }.buttonStyle(.borderedProminent).buttonBorderShape(
                .capsule
              )
              .tint(category == name ? palette.accent : palette.raised)
            }
          }
        }
        Text("Pick a session to customize and save to My Routines.").font(.subheadline)
          .foregroundStyle(palette.muted)
        if results.isEmpty { ContentUnavailableView.search(text: query) }
        ForEach(results) { item in
          Button {
            selection = item.routine
          } label: {
            HStack(spacing: 14) {
              if let first = item.routine.blocks.first { Art(exercise: first.exercise, size: 60) }
              VStack(alignment: .leading, spacing: 5) {
                Text(item.category.uppercased()).font(.caption2.bold()).foregroundStyle(
                  palette.accent)
                Text(item.routine.name).font(.headline)
                Text("\(item.routine.blocks.count) exercises · \(item.routine.setCount) sets")
                  .foregroundStyle(palette.muted).font(.footnote)
              }
              Spacer()
              Image(systemName: "chevron.right").foregroundStyle(palette.muted)
            }.multilineTextAlignment(.leading).card()
          }.buttonStyle(.plain)
        }
      }.padding().padding(.bottom, 60)
    }.pageSurface().navigationTitle("Explore Routines").navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, prompt: "Routine, exercise or equipment")
      .onAppear { if items.isEmpty { items = DiscoverRoutine.library(store.base) } }
      .sheet(item: $selection) { routine in RoutineEditor(draft: routine, onSaved: { dismiss() }) }
  }
}

struct RoutineEditor: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State var draft: Routine
  var onSaved: (() -> Void)? = nil
  @State private var adding = false
  private var existing: Bool { store.log.routines.contains { $0.id == draft.id } }
  private var conflict: Bool {
    store.log.routines.contains { $0.id != draft.id && $0.name.matchKey == draft.name.matchKey }
  }
  var body: some View {
    NavigationStack {
      List {
        Section {
          TextField("Routine title", text: $draft.name).font(.title3.bold())
            .accessibilityIdentifier("routine-title")
          if conflict {
            Text("There’s already a routine with this name. Choose another.").font(.footnote)
              .foregroundStyle(.orange)
          }
          TextField(
            "Routine instructions",
            text: Binding(get: { draft.instructions ?? "" }, set: { draft.instructions = $0 }),
            axis: .vertical)
        }.listRowBackground(palette.surface)
        Section {
          ForEach($draft.blocks) { $block in
            RoutineBlock(block: $block)
          }.onDelete { draft.blocks.remove(atOffsets: $0) }.onMove {
            draft.blocks.move(fromOffsets: $0, toOffset: $1)
          }
        } header: {
          if !draft.blocks.isEmpty {
            Text("\(draft.blocks.count) exercises · \(draft.setCount) sets")
          }
        } footer: {
          if !draft.blocks.isEmpty {
            Text("Tap a set to change its target. Swipe left on an exercise to remove it.")
          }
        }.listRowBackground(palette.surface)
        if draft.blocks.isEmpty {
          ContentUnavailableView(
            "Add your first exercise", systemImage: "dumbbell",
            description: Text("Choose exercises in workout order, then set your targets.")
          )
          .listRowBackground(Color.clear)
        }
      }.pageSurface().scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
          Button {
            adding = true
          } label: {
            Label("Add Exercise", systemImage: "plus").frame(maxWidth: .infinity).blueButton()
          }.padding().accessibilityIdentifier("routine-add")
        }
        .navigationTitle(existing ? "Edit Routine" : "New Routine").navigationBarTitleDisplayMode(
          .inline
        )
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItemGroup(placement: .primaryAction) {
            if draft.blocks.count > 1 { EditButton() }
            Button("Save") {
              draft.name = draft.name.nonBlank ?? ""
              draft.instructions = draft.instructions?.nonBlank
              var updated = store.log.routines
              if let i = updated.firstIndex(where: { $0.id == draft.id }) {
                updated[i] = draft
              } else {
                updated.insert(draft, at: 0)
              }
              store.log.routines = updated
              dismiss()
              onSaved?()
            }.disabled(!draft.valid || conflict).accessibilityIdentifier("save-routine")
          }
        }
        .sheet(isPresented: $adding) {
          Library { selection in
            for e in selection {
              let previous =
                store.log.settings.options.autofillPrevious
                ? store.log.previous(for: e, before: .now)?.sets : nil
              let targets = previous?.map { $0.next() } ?? (0..<3).map { _ in Entry() }
              draft.blocks.append(Block(exercise: e, sets: targets))
            }
          }
        }
    }
  }
}

private struct RoutineBlock: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Binding var block: Block
  @State private var target: Entry?
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      MovementLabel(exercise: store.exercise(block.exercise))
      if let last = store.log.previous(for: block.exercise) {
        Text(
          "Previous · \(last.sets.count) working sets · "
            + last.date.formatted(date: .abbreviated, time: .omitted)
        )
        .font(.footnote).foregroundStyle(palette.muted)
      }
      ForEach(block.sets) { entry in
        Button {
          target = entry
        } label: {
          let text = entry.summary(store.unit)
          HStack {
            Text("Set \((block.sets.firstIndex(of:entry) ?? 0)+1)").foregroundStyle(palette.muted)
            Spacer()
            Text(text.isEmpty ? "Set target" : text)
            Image(systemName: "chevron.right").font(.caption)
          }.font(.subheadline)
        }.buttonStyle(.borderless)
      }
      Stepper(
        "\(block.sets.count) sets",
        onIncrement: {
          block.sets.append(block.sets.last?.next() ?? Entry())
        }, onDecrement: block.sets.count > 1 ? { block.sets.removeLast() } : nil)
    }.padding(.vertical, 6)
      .sheet(item: $target) { entry in
        AdjustSet(
          entry: Binding(
            get: { block.sets.first { $0.id == entry.id } ?? entry },
            set: { new in
              if let i = block.sets.firstIndex(where: { $0.id == entry.id }) { block.sets[i] = new }
            }), metric: block.exercise.metric)
      }
  }
}
