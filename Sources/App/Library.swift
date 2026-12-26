import PhotosUI
import SwiftUI

struct Art: View {
  @Environment(Store.self) private var store
  let exercise: Exercise
  var size: CGFloat = 44
  var original = false
  var neutral = false
  var body: some View {
    let path = "Art/" + (exercise.artwork ?? exercise.id) + ".png"
    Group {
      if !original, let photo = store.displayPhoto(exercise) {
        Image(uiImage: photo).resizable().scaledToFill()
      } else if let file = Bundle.main.resourceURL?.appendingPathComponent(path),
        let image = UIImage(contentsOfFile: file.path)
      {
        Image(uiImage: image).resizable().scaledToFit()
          .saturation(neutral ? 0 : 1).contrast(neutral ? 1.28 : 1)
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
  var showMuscle = false
  var displayName: String?
  var body: some View {
    HStack(spacing: 12) {
      Art(exercise: exercise)
      VStack(alignment: .leading, spacing: 2 + spacing.extraTextSpacing) {
        Text(displayName ?? exercise.name).font(.body.weight(.medium)).foregroundStyle(palette.text)
        Text(showMuscle ? exercise.target : exercise.category + " · " + exercise.equipment)
          .font(.footnote).foregroundStyle(
            palette.muted)
      }.multilineTextAlignment(.leading)
    }
  }
}

// An exercise can appear twice in one list. Keep both rows independently addressable.
extension Exercise {
  fileprivate var recentRowID: String { "recent-pick-" + id }
  fileprivate var catalogRowID: String { "pick-" + id }
}

struct Library: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  var replacing: Block? = nil
  var focusSearchOnOpen = false
  var onAdd: (([Exercise]) -> Void)? = nil
  @State private var searching = false
  @State private var didFocusSearch = false
  @State private var confirmReplace = false
  @State private var filter = ""
  @State private var group = "All"
  @State private var filters = ExerciseFilters()
  @State private var addAfterDetails = false
  @State private var withVideo = false
  @State private var filterSheet: FilterKind?
  @State private var selected = [Exercise]()
  @State private var sheet: Destination?
  @State private var search = ExerciseSearch()
  @State private var choosingCollection = false
  @State private var removingCollection = false
  @AppStorage("showExerciseCollection") private var showCollection = true
  private var collectionOnly: Bool {
    onAdd == nil && showCollection && store.collection != nil
  }
  private var items: [Exercise] { search.items }
  private var title: String {
    if replacing != nil { return "Replace Exercise" }
    if onAdd == nil { return "Exercises" }
    return focusSearchOnOpen ? "Add Exercise" : "Pick Exercise"
  }
  private func refresh() {
    let full = store.library
    let visible = store.collection?.filterLibrary(full, onlyCollection: collectionOnly) ?? full
    search = ExerciseSearch(items: visible, history: store.log.history)
  }
  enum Destination: Identifiable {
    case detail(Exercise)
    case add
    var id: String {
      if case let .detail(item) = self { return item.id }
      return "new"
    }
  }
  private var candidates: [Exercise] {
    search.results(for: filter).filter {
      $0.id != replacing?.exercise.id && (group == "All" || $0.category == group)
        && (!withVideo || store.forms.clip(for: $0) != nil)
    }
  }
  private func filterButton(_ kind: FilterKind) -> some View {
    let values = filters[keyPath: kind.key]
    let active = !values.isEmpty
    let title =
      active
      ? (values.count < 3
        ? values.sorted().joined(separator: ", ") : "\(kind.rawValue) (\(values.count))")
      : "All " + kind.rawValue
    return HStack(spacing: 0) {
      Button {
        filterSheet = kind
      } label: {
        Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6).padding(
            .vertical, 6
          )
          .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
      }.accessibilityIdentifier("filter-" + kind.rawValue).accessibilityAddTraits(
        active ? .isSelected : [])
      if active {
        Button {
          filters[keyPath: kind.key].removeAll()
        } label: {
          Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44).contentShape(
            Rectangle())
        }.accessibilityLabel("Clear " + kind.rawValue)
      }
    }.foregroundStyle(active ? palette.accent : palette.text).buttonStyle(.plain)
      .background(
        active ? palette.accent.opacity(0.18) : palette.raised,
        in: RoundedRectangle(cornerRadius: 12))
  }
  private var filtered: Bool { withVideo || group != "All" || !filters.isEmpty }
  private func clearAll() {
    group = "All"
    filters = ExerciseFilters()
    withVideo = false
  }
  private func filterBar(count: Int) -> some View {
    VStack(spacing: 6) {
      HStack(spacing: 10) {
        filterButton(.equipment)
        filterButton(.muscles)
      }
      if withVideo || group != "All" {
        Button("Clear filters · \(count) results", action: clearAll)
          .font(.subheadline).frame(minHeight: 44).buttonStyle(.borderless)
      }
    }
  }
  private func rows(_ list: [Exercise], recent: Bool = false) -> some View {
    let key: KeyPath<Exercise, String> =
      recent && onAdd == nil ? \.recentRowID : \.catalogRowID
    return ForEach(list, id: key) { item in
      HStack {
        Button {
          if onAdd == nil {
            sheet = .detail(item)
          } else if replacing != nil {
            selected = [item]
          } else if let i = selected.firstIndex(where: { $0.id == item.id }) {
            selected.remove(at: i)
          } else {
            selected.append(item)
          }
        } label: {
          HStack {
            MovementLabel(
              exercise: item, showMuscle: onAdd == nil,
              displayName: collectionOnly ? store.collection?.byID[item.id]?.name : nil)
            Spacer()
            if onAdd != nil {
              Image(
                systemName: selected.contains(where: { $0.id == item.id })
                  ? "checkmark.circle.fill" : "circle"
              )
              .foregroundStyle(
                selected.contains(where: { $0.id == item.id }) ? palette.accent : palette.muted)
            } else {
              Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
            }
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier(item[keyPath: key])
        if onAdd != nil {
          Button("Details", systemImage: "info.circle") { sheet = .detail(item) }.labelStyle(
            .iconOnly
          ).buttonStyle(.borderless).frame(width: 44, height: 44).accessibilityIdentifier(
            "info-" + item.id)
        }
      }.padding(.vertical, 3)
    }.listRowBackground(Color.clear).listRowInsets(
      EdgeInsets(top: 7, leading: 0, bottom: 7, trailing: 0))
  }
  var body: some View {
    NavigationStack {
      let found = candidates.filter(filters.matches)
      let browsing = Exercise.tokens(filter).isEmpty
      let recentIDs = browsing ? search.recentIDs : []
      let lists =
        onAdd == nil
        ? ExerciseFilters.sections(found, recentIDs: recentIDs)
        : ExerciseFilters.sections(found, recentIDs: recentIDs, limit: 8, forPicker: true)
      let pinFilters = onAdd == nil && !typeSize.isAccessibilitySize
      List {
        if !pinFilters {
          Section {
            filterBar(count: found.count)
              .listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
          }
        }
        if !lists.recent.isEmpty {
          Section {
            rows(lists.recent, recent: true)
          } header: {
            sectionTitle("Recent Exercises")
          }
        }
        Section {
          if found.isEmpty {
            ContentUnavailableView {
              Label("No exercises found", systemImage: "magnifyingglass")
            } description: {
              Text("Try a different search or change your filters.")
            } actions: {
              if filtered { Button("Clear Filters", action: clearAll) }
            }.listRowBackground(Color.clear)
          }
          rows(lists.results)
        } header: {
          if browsing && !lists.results.isEmpty && (onAdd == nil || !lists.recent.isEmpty) {
            sectionTitle("All Exercises")
          }
        }
      }.listStyle(.insetGrouped).listSectionSpacing(14)
        .pageSurface().contentMargins(.top, 12, for: .scrollContent)
        .safeAreaInset(edge: .top, spacing: 0) {
          if pinFilters {
            filterBar(count: found.count)
              .padding(.horizontal, 20).padding(.vertical, 8)
              .background(palette.canvas)
          }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
          text: $filter, isPresented: $searching,
          placement: .navigationBarDrawer(displayMode: .always),
          prompt: "Search \(items.count) exercises"
        )
        .task {
          guard focusSearchOnOpen, !didFocusSearch else { return }
          await Task.yield()
          guard !Task.isCancelled else { return }
          didFocusSearch = true
          searching = true
        }
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItemGroup(placement: .primaryAction) {
            Menu(
              "Filters",
              systemImage: filtered
                ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease"
            ) {
              Toggle("With video", systemImage: "play.rectangle", isOn: $withVideo)
              Picker("Category", selection: $group) {
                ForEach(["All"] + Exercise.groups, id: \.self) { Text($0) }
              }.pickerStyle(.menu)
              Button("Equipment…") { filterSheet = .equipment }
              Button("Muscles…") { filterSheet = .muscles }
              if filtered { Button("Clear Filters", action: clearAll) }
              if onAdd == nil {
                Divider()
                if store.collection != nil {
                  Toggle("Collection only", systemImage: "books.vertical", isOn: $showCollection)
                }
                Button("Import Collection", systemImage: "square.and.arrow.down") {
                  choosingCollection = true
                }
                if store.collection != nil {
                  Button("Remove Collection", systemImage: "trash", role: .destructive) {
                    removingCollection = true
                  }
                }
              }
            }
            Button("Create") { sheet = .add }
          }
        }
        .safeAreaInset(edge: .bottom) {
          if onAdd != nil, !selected.isEmpty {
            Button {
              finishSelection()
            } label: {
              Text(replacing == nil ? "Add \(selected.count) selected" : "Replace Exercise")
                .frame(maxWidth: .infinity).blueButton()
            }.accessibilityIdentifier("add-selected").padding(.horizontal).padding(.vertical, 8)
              .background(.bar)
          }
        }
        .alert("Replace “\(replacing?.exercise.name ?? "")”?", isPresented: $confirmReplace) {
          Button("Cancel", role: .cancel) {}
          Button("Replace Exercise", role: .destructive) { acceptSelection() }
        } message: {
          Text(
            "This removes its sets and exercise notes from this workout. Pinned notes and past workouts will stay."
          )
        }
        .sheet(item: $filterSheet) { kind in
          FilterSheet(kind: kind, items: items, candidates: candidates, filters: $filters)
        }
        .sheet(
          item: $sheet,
          onDismiss: {
            refresh()
            if addAfterDetails {
              addAfterDetails = false
              finishSelection()
            }
          }
        ) { destination in
          switch destination {
          case .detail(let exercise):
            ExerciseDetails(
              item: exercise,
              actionTitle: onAdd == nil
                ? nil : (replacing == nil ? "Add Exercise" : "Replace Exercise")
            ) {
              if replacing != nil {
                selected = [exercise]
              } else if !selected.contains(where: { $0.id == exercise.id }) {
                selected.append(exercise)
              }
              addAfterDetails = true
              sheet = nil
            }
          case .add:
            EditExercise(
              item: Exercise(
                id: UUID().uuidString, name: "", category: "Push", equipment: "Bodyweight",
                target: "Chest", metric: .reps, aliases: [])
            ) { item in
              if collectionOnly { showCollection = false }
              filter = item.name
              clearAll()
            }
          }
        }
        .modifier(
          CollectionImport(
            choosing: $choosingCollection, removing: $removingCollection,
            showCollection: $showCollection, refresh: refresh)
        )
        .onChange(of: showCollection) { _, _ in
          clearAll()
          refresh()
        }
        .onChange(of: store.collection?.orderedIDs) { _, _ in
          clearAll()
          refresh()
        }
        .onAppear(perform: refresh)
    }
  }
  private func sectionTitle(_ text: String) -> some View {
    Text(text).font(.headline).textCase(nil).foregroundStyle(palette.text)
      .accessibilityAddTraits(.isHeader).listRowInsets(
        EdgeInsets())
  }
  private func finishSelection() {
    if let replacing, replacing.hasLoggedData { confirmReplace = true } else { acceptSelection() }
  }
  private func acceptSelection() {
    onAdd?(selected.map { store.exercise($0) })
    dismiss()
  }
}

struct EditExercise: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State var item: Exercise
  var saved: ((Exercise) -> Void)?
  @State private var picked: PhotosPickerItem?
  @State private var draft: Data?
  @State private var changed = false
  @State private var loading = false
  @State private var issue: String?
  private var photo: UIImage? {
    changed ? draft.flatMap { UIImage(data: $0) } : store.exercisePhoto(item)
  }
  private func clearPhoto() {
    picked = nil
    draft = nil
    changed = true
    issue = nil
  }
  private var photoChooser: some View {
    HStack(spacing: 18) {
      if let photo {
        Image(uiImage: photo).resizable().scaledToFill()
          .frame(width: 72, height: 72).clipShape(Circle())
      } else {
        Art(exercise: item, size: 72, original: true)
      }
      VStack(alignment: .leading, spacing: 4) {
        PhotosPicker(selection: $picked, matching: .images) {
          Label(photo == nil ? "Choose Photo" : "Change Photo", systemImage: "photo")
            .frame(minHeight: 44)
        }.accessibilityIdentifier("exercise-photo").disabled(loading)
        if loading { ProgressView() }
        if photo != nil {
          Button("Remove Photo", role: .destructive) { clearPhoto() }
            .disabled(loading).frame(minHeight: 44)
        }
      }
    }.buttonStyle(.borderless)
  }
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
        Section {
          photoChooser
        } header: {
          Text("Exercise photo")
        } footer: {
          Text("Photos stay on this iPhone. Choose an illustration below to switch back.")
        }.listRowBackground(palette.surface)
        Section("Illustration") {
          let usingPhoto = photo != nil
          let choices = options.filter { $0.category == item.category }
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 54))]) {
            ForEach(choices) { choice in
              Button {
                clearPhoto()
                item.artwork = choice.id
              } label: {
                Art(exercise: choice, original: true).padding(4).overlay(
                  Circle().stroke(
                    !usingPhoto && (item.artwork ?? item.id) == choice.id ? palette.accent : .clear,
                    lineWidth: 2))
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
              do {
                try store.saveExercise(item, photo: draft, changed: changed)
                saved?(item)
                dismiss()
              } catch { issue = error.localizedDescription }
            }.disabled(title.isEmpty || taken || loading)
          }
        }
        .task(id: picked) {
          guard let picked else {
            loading = false
            return
          }
          loading = true
          defer { if !Task.isCancelled { loading = false } }
          guard let bytes = try? await picked.loadTransferable(type: Data.self),
            let image = UIImage(data: bytes),
            let thumb = await image.byPreparingThumbnail(ofSize: CGSize(width: 768, height: 768)),
            let jpeg = thumb.jpegData(compressionQuality: 0.87)
          else {
            if !Task.isCancelled {
              issue = "Choose a different photo."
              self.picked = nil
            }
            return
          }
          guard !Task.isCancelled else { return }
          draft = jpeg
          changed = true
          issue = nil
        }
        .alert(
          "Exercise photo",
          isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
        ) {
          Button("OK") { issue = nil }
        } message: {
          Text(issue ?? "")
        }
    }
  }
}

#Preview { Library().environment(Store(preview: true)).preferredColorScheme(.dark) }

private enum FilterKind: String, Identifiable {
  case equipment = "Equipment"
  case muscles = "Muscles"
  var id: String { rawValue }
  var key: WritableKeyPath<ExerciseFilters, Set<String>> {
    self == .muscles ? \.muscles : \.equipment
  }
}

private struct FilterSheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var size
  let kind: FilterKind
  let items: [Exercise]
  let candidates: [Exercise]
  @Binding var filters: ExerciseFilters
  @State private var draft: ExerciseFilters

  init(
    kind: FilterKind, items: [Exercise], candidates: [Exercise], filters: Binding<ExerciseFilters>
  ) {
    self.kind = kind
    self.items = items
    self.candidates = candidates
    self._filters = filters
    self._draft = State(initialValue: filters.wrappedValue)
  }
  private struct Choices: Identifiable {
    let id: String
    let values: [String]
  }
  private var sections: [Choices] {
    var left = Set(
      items.flatMap { kind == .muscles ? [$0.target] + ($0.secondary ?? []) : [$0.equipment] })
    var groups = [Choices]()
    func take(_ name: String, _ choices: [String]) {
      let values = choices.filter { left.remove($0) != nil }
      if !values.isEmpty { groups.append(Choices(id: name, values: values)) }
    }
    if kind == .muscles {
      take(
        "Upper Body",
        [
          "Abs", "Biceps", "Chest", "Forearms", "Grip", "Lats", "Lower back", "Neck", "Obliques",
          "Shoulders", "Traps", "Triceps", "Upper back", "Back",
        ])
      take("Lower Body", ["Adductors", "Calves", "Glutes", "Hamstrings", "Quads", "Legs"])
    } else {
      take(
        "",
        [
          "Bodyweight", "Barbell", "Dumbbells", "Kettlebell", "Machine", "Cable", "Resistance band",
          "Plate", "Bench / box", "Pull-up bar", "Smith machine", "Rings",
        ])
      take(
        "Conditioning",
        [
          "Stationary bike", "Treadmill", "Stair climber", "Rowing machine", "Ski ergometer",
          "Elliptical", "Rope", "Outdoors", "Pool", "Heavy bag", "Sled",
        ])
    }
    if !left.isEmpty { groups.append(Choices(id: "Other", values: left.sorted())) }
    return groups
  }
  var body: some View {
    let count = candidates.filter(draft.matches).count
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          ForEach(sections) { section in
            if !section.id.isEmpty {
              Text(section.id).font(.subheadline.weight(.medium)).foregroundStyle(palette.muted)
            }
            LazyVGrid(
              columns: Array(
                repeating: GridItem(.flexible(), spacing: 10), count: size >= .xxLarge ? 1 : 2),
              spacing: 10
            ) {
              ForEach(section.values, id: \.self) { value in tile(value) }
            }
          }
        }.padding(16)
      }.pageSurface()
        .navigationTitle(kind == .equipment ? "Equipment" : "Muscle Group")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        .safeAreaInset(edge: .bottom) {
          let buttons =
            size.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
          buttons {
            Button {
              draft[keyPath: kind.key].removeAll()
            } label: {
              Text("Clear Filters").font(.body.weight(.medium)).frame(
                maxWidth: .infinity, minHeight: 48
              )
              .foregroundStyle(palette.text).background(
                palette.raised, in: RoundedRectangle(cornerRadius: 14))
            }.disabled(draft[keyPath: kind.key].isEmpty)
            Button {
              filters = draft
              dismiss()
            } label: {
              Text(count == 1 ? "Show 1 result" : "Show \(count) results").blueButton()
            }.accessibilityIdentifier("show-results").disabled(count == 0)
          }.padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
        }
    }.presentationDragIndicator(.visible)
  }
  private func tile(_ value: String) -> some View {
    let active = draft[keyPath: kind.key].contains(value)
    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    return Button {
      if active {
        draft[keyPath: kind.key].remove(value)
      } else {
        draft[keyPath: kind.key].insert(value)
      }
    } label: {
      HStack(spacing: 8) {
        if kind == .muscles {
          MuscleMap(muscles: [value]).frame(width: 44, height: 44).background(.white, in: Circle())
            .accessibilityHidden(true)
        } else if let item = items.first(where: { $0.equipment == value }) {
          Art(exercise: item, size: 42, original: true, neutral: true)
        }
        Text(value).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
      }.padding(9).frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .background(active ? palette.accent.opacity(0.17) : palette.raised, in: shape)
        .overlay(shape.stroke(active ? palette.accent : Color.clear, lineWidth: 1.5))
        .overlay(alignment: .topTrailing) {
          if active {
            Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(
              palette.accent
            ).padding(3)
          }
        }.contentShape(shape)
    }.buttonStyle(.plain).accessibilityLabel(value).accessibilityIdentifier("choice-" + value)
      .accessibilityAddTraits(active ? .isSelected : [])
  }
}
