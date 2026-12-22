import SwiftUI

struct Art: View {
  let exercise: Exercise
  var size: CGFloat = 44
  var body: some View {
    let path = "Art/" + (exercise.artwork ?? exercise.id) + ".png"
    Group {
      if let file = Bundle.main.resourceURL?.appendingPathComponent(path),
        let image = UIImage(contentsOfFile: file.path)
      {
        Image(uiImage: image).resizable().scaledToFit()
      } else {
        Image(systemName: "dumbbell.fill").frame(width: size, height: size).background(
          .blue.opacity(0.25), in: Circle())
      }
    }.frame(width: size, height: size).clipShape(Circle()).accessibilityHidden(true)
  }
}
struct MovementLabel: View {
  @Environment(\.palette) private var palette
  @Environment(\.n3moSize) var spacing
  let exercise: Exercise
  var body: some View {
    HStack(spacing: 12) {
      Art(exercise: exercise)
      VStack(alignment: .leading, spacing: 2 + spacing.extraTextSpacing) {
        Text(exercise.name).font(.body.weight(.medium)).foregroundStyle(palette.text)
        Text(exercise.category + " · " + exercise.equipment).font(.footnote).foregroundStyle(
          palette.muted)
      }.multilineTextAlignment(.leading)
    }
  }
}
struct Library: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  var onAdd: (([Exercise]) -> Void)? = nil
  @State private var filter = ""
  @State private var group = "All"
  @State private var equipment = "All"
  @State private var target = "All"
  @State private var muscleFilter = false
  @State private var equipmentFilter = false
  @State private var selected = [Exercise]()
  @State private var sheet: Destination?
  @State private var items = [Exercise]()
  enum Destination: Identifiable {
    case detail(Exercise)
    case add
    var id: String {
      if case let .detail(item) = self { return item.id }
      return "new"
    }
  }
  var results: [Exercise] {
    items.filter {
      (group == "All" || $0.category == group) && (equipment == "All" || $0.equipment == equipment)
        && (target == "All" || $0.target == target || $0.secondary?.contains(target) == true)
        && (filter.isEmpty || $0.matches(filter))
    }
  }
  var filtered: Bool { group != "All" || equipment != "All" || target != "All" }
  var body: some View {
    NavigationStack {
      let found = results
      List {
        HStack(spacing: 10) {
          Button(equipment == "All" ? "All Equipment" : equipment) { equipmentFilter = true }
            .frame(maxWidth: .infinity, minHeight: 44).background(
              palette.raised, in: RoundedRectangle(cornerRadius: 12))
          Button(target == "All" ? "All Muscles" : target) { muscleFilter = true }
            .frame(maxWidth: .infinity, minHeight: 44).background(
              palette.raised, in: RoundedRectangle(cornerRadius: 12))
        }.font(.subheadline.bold()).buttonStyle(.borderless).listRowInsets(EdgeInsets())
          .listRowBackground(Color.clear)
        if filtered {
          Button("Clear filters · \(found.count) results") {
            group = "All"
            equipment = "All"
            target = "All"
          }
        }
        ForEach(found) { item in
          HStack {
            Button {
              if onAdd == nil {
                sheet = .detail(item)
              } else if let i = selected.firstIndex(of: item) {
                selected.remove(at: i)
              } else {
                selected.append(item)
              }
            } label: {
              HStack {
                MovementLabel(exercise: item)
                Spacer()
                if onAdd != nil {
                  Image(systemName: selected.contains(item) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected.contains(item) ? palette.accent : palette.muted)
                } else {
                  Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
                }
              }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("pick-" + item.id)
            if onAdd != nil {
              Button("Details", systemImage: "info.circle") { sheet = .detail(item) }.labelStyle(
                .iconOnly
              ).buttonStyle(.borderless)
            }
          }.padding(.vertical, 3)
        }.listRowBackground(palette.raised)
      }.pageSurface().contentMargins(.top, 10, for: .scrollContent)
        .overlay { if found.isEmpty && !filtered { ContentUnavailableView.search(text: filter) } }
        .navigationTitle(onAdd == nil ? "Exercises" : "Pick Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
          text: $filter, placement: .navigationBarDrawer(displayMode: .always),
          prompt: "Search \(items.count) exercises"
        )
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItemGroup(placement: .primaryAction) {
            Menu(
              "Filters",
              systemImage: filtered
                ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease"
            ) {
              Picker("Category", selection: $group) {
                ForEach(["All"] + Exercise.groups, id: \.self) { Text($0) }
              }.pickerStyle(.menu)
              Picker("Equipment", selection: $equipment) {
                ForEach(["All"] + Set(items.map(\.equipment)).sorted(), id: \.self) { Text($0) }
              }.pickerStyle(.menu)
              Picker("Target", selection: $target) {
                ForEach(["All"] + Set(items.map(\.target)).sorted(), id: \.self) { Text($0) }
              }.pickerStyle(.menu)
            }
            Button("Create") { sheet = .add }
          }
        }
        .safeAreaInset(edge: .bottom) {
          if let add = onAdd, !selected.isEmpty {
            Button {
              add(selected.map { store.exercise($0) })
              dismiss()
            } label: {
              Text("Add \(selected.count) selected").blueButton()
            }.accessibilityIdentifier("add-selected").padding()
          }
        }
        .sheet(isPresented: $muscleFilter) {
          FilterSheet(title: "All Muscles", items: items, selected: $target, muscles: true)
        }
        .sheet(isPresented: $equipmentFilter) {
          FilterSheet(title: "All Equipment", items: items, selected: $equipment, muscles: false)
        }
        .sheet(item: $sheet, onDismiss: { items = store.library }) { destination in
          switch destination {
          case .detail(let exercise): ExerciseDetails(item: exercise)
          case .add:
            EditExercise(
              item: Exercise(
                id: UUID().uuidString, name: "", category: "Push", equipment: "Bodyweight",
                target: "Chest", metric: .reps, aliases: [])
            ) { item in
              filter = item.name
              group = "All"
              equipment = "All"
              target = "All"
            }
          }
        }
        .onAppear { items = store.library }
    }
  }
}

struct EditExercise: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State var item: Exercise
  var saved: ((Exercise) -> Void)?
  var body: some View {
    NavigationStack {
      let options = store.base
      let title = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
      let taken = store.library.contains {
        $0.id != item.id && $0.name.caseInsensitiveCompare(title) == .orderedSame
      }
      Form {
        Section {
          TextField("Exercise name", text: $item.name)
          if taken { Text("This name is already in your library.").foregroundStyle(.orange) }
          Picker("Category", selection: $item.category) {
            ForEach(Exercise.groups, id: \.self) { Text($0) }
          }
          Picker("Primary Muscle Group", selection: $item.target) {
            ForEach(Set(Exercise.muscles + [item.target]).sorted(), id: \.self) { Text($0) }
          }
          Picker("Equipment", selection: $item.equipment) {
            ForEach(Set(options.map(\.equipment)).sorted(), id: \.self) { Text($0) }
          }
          NavigationLink {
            List {
              ForEach(Exercise.muscles.filter { $0 != item.target }, id: \.self) { name in
                Button {
                  var chosen = Set(item.secondary ?? [])
                  if chosen.contains(name) { chosen.remove(name) } else { chosen.insert(name) }
                  item.secondary = chosen.sorted()
                } label: {
                  HStack {
                    Text(name)
                    Spacer()
                    if item.secondary?.contains(name) == true { Image(systemName: "checkmark") }
                  }
                }
              }
            }.pageSurface().navigationTitle("Other Muscles")
          } label: {
            LabeledContent(
              "Other Muscles", value: item.secondary?.joined(separator: ", ").nonBlank ?? "Optional"
            )
          }
          Picker("Exercise Type", selection: $item.metric) {
            ForEach(Metric.allCases) { Text($0.title).tag($0) }
          }
        }.listRowBackground(palette.surface)
        Section("Illustration") {
          let choices = options.filter { $0.category == item.category }
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 54))]) {
            ForEach(choices) { choice in
              Button {
                item.artwork = choice.id
              } label: {
                Art(exercise: choice).padding(4).overlay(
                  Circle().stroke(
                    (item.artwork ?? item.id) == choice.id ? palette.accent : .clear, lineWidth: 2))
              }.buttonStyle(.plain).accessibilityLabel(choice.name)
            }
          }
        }
      }.pageSurface().navigationTitle(saved == nil ? "Edit Exercise" : "New Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              item.name = title
              item.secondary?.removeAll { $0 == item.target }
              if let previous = store.library.first(where: { $0.id == item.id }),
                previous.name != title
              {
                item.aliases.append(previous.name)
              }
              if saved != nil && item.artwork == nil {
                item.artwork =
                  options.first(where: {
                    $0.category == item.category && $0.equipment == item.equipment
                  })?.id ?? options.first(where: { $0.category == item.category })?.id
              }
              store.log.saveExercise(item)
              saved?(item)
              dismiss()
            }.disabled(title.isEmpty || taken)
          }
        }
    }
  }
}

struct ExerciseDetails: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var item: Exercise
  @State private var edit = false
  @State private var rest = false
  var body: some View {
    let ex = store.exercise(item)
    let stats = store.log.weightStats(item.id)
    let sessions = store.log.history.filter {
      $0.blocks.contains(where: { $0.exercise.id == item.id })
    }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 17) {
          HStack {
            Art(exercise: ex, size: 58)
            VStack(alignment: .leading) {
              Text(ex.name).font(.title3.bold())
              Text(ex.category + " · " + ex.target).font(.subheadline).foregroundStyle(
                palette.muted)
            }
          }
          HStack {
            if ex.metric == .weightReps {
              Counter(
                title: "Best e1RM (\(store.unit.rawValue))",
                value: stats.top > 0 ? display(store.unit.display(stats.estimated)) : "–",
                color: palette.raised)
              Counter(
                title: "Heaviest Set",
                value: stats.top > 0 ? display(store.unit.display(stats.top)) : "–",
                color: palette.raised)
            }
            Counter(title: "Workouts", value: String(stats.count), color: palette.raised)
          }
          Text("Pinned Exercise Note").font(.headline)
          TextField(
            "Seat height, grip, cues…",
            text: Binding(
              get: { store.log.notes[ex.id] ?? "" }, set: { store.log.notes[ex.id] = $0 }),
            axis: .vertical
          ).lineLimit(3...6).card(palette.raised)
          Text("Defaults").font(.headline)
          VStack {
            LabeledContent("Track", value: ex.metric.title)
            Divider()
            LabeledContent("Equipment", value: ex.equipment)
            if let others = ex.secondary, !others.isEmpty {
              LabeledContent("Other muscles", value: others.joined(separator: ", "))
            }
            Button {
              rest = true
            } label: {
              LabeledContent("Rest timer", value: clock(store.log.rest(for: ex)))
            }
          }.card(palette.raised)
          NavigationLink {
            TransferView(singleExercise: ex)
          } label: {
            Label("Export Exercise", systemImage: "square.and.arrow.up")
          }
          Text("History").font(.headline)
          if sessions.isEmpty {
            Text("You haven’t logged this exercise yet.").foregroundStyle(palette.muted).card(
              palette.raised)
          }
          ForEach(sessions) { session in
            NavigationLink {
              SessionSummary(session: session)
            } label: {
              LabeledContent(
                session.name, value: session.start.formatted(date: .abbreviated, time: .omitted)
              ).card(palette.raised)
            }
          }
        }.padding()
      }.pageSurface().navigationTitle("Exercise Details").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .primaryAction) {
            Button("Edit", systemImage: "pencil") { edit = true }
          }
        }.sheet(isPresented: $rest) { ExerciseRest(exercise: ex) }.sheet(isPresented: $edit) {
          EditExercise(item: ex)
        }
    }
  }
}
#Preview { Library().environment(Store(preview: true)).preferredColorScheme(.dark) }

private struct FilterSheet: View {
  @Environment(\.dismiss) var dismiss
  let title: String
  let items: [Exercise]
  @Binding var selected: String
  let muscles: Bool
  private var groups: [String] {
    let keys = items.flatMap { muscles ? [$0.target] + ($0.secondary ?? []) : [$0.equipment] }
    return Set(keys).sorted()
  }
  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 146))], spacing: 10) {
          ForEach(groups, id: \.self) { group in
            Button {
              selected = group
              dismiss()
            } label: {
              HStack(spacing: 8) {
                if let item = items.first(where: {
                  muscles
                    ? $0.target == group || $0.secondary?.contains(group) == true
                    : $0.equipment == group
                }) {
                  Art(exercise: item, size: 38)
                }
                Text(group).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                if group == selected { Image(systemName: "checkmark") }
              }.frame(minHeight: 44).card(padding: 10)
            }.buttonStyle(.plain)
          }
        }.padding()
      }.pageSurface().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .confirmationAction) {
            Button("Clear") {
              selected = "All"
              dismiss()
            }
          }
        }
    }
  }
}
