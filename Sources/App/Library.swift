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
      if !original, let photo = store.exercisePhoto(exercise) {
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
  var replacing: Block? = nil
  var onAdd: (([Exercise]) -> Void)? = nil
  @State private var confirmReplace = false
  @State private var filter = ""
  @State private var group = "All"
  @State private var equipment = "All"
  @State private var target = "All"
  @State private var withVideo = false
  @State private var muscleFilter = false
  @State private var equipmentFilter = false
  @State private var selected = [Exercise]()
  @State private var sheet: Destination?
  @State private var search = ExerciseSearch()
  private var items: [Exercise] { search.items }
  private func refresh() {
    search = ExerciseSearch(items: store.library, history: store.log.history)
  }
  enum Destination: Identifiable {
    case detail(Exercise)
    case add
    var id: String {
      if case let .detail(item) = self { return item.id }
      return "new"
    }
  }
  var results: [Exercise] {
    search.results(for: filter).filter {
      $0.id != replacing?.exercise.id && (group == "All" || $0.category == group)
        && (equipment == "All" || $0.equipment == equipment)
        && (target == "All" || $0.target == target || $0.secondary?.contains(target) == true)
        && (!withVideo || store.forms.clip(for: $0) != nil)
    }
  }
  private func filterButton(_ title: String, active: Bool, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      HStack(spacing: 6) {
        Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
        Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(
          palette.muted)
      }
      .padding(.horizontal, 6).padding(.vertical, 6)
      .frame(maxWidth: .infinity, minHeight: 44)
      .foregroundStyle(active ? palette.accent : palette.text)
      .background(palette.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
  }
  var filtered: Bool { withVideo || group != "All" || equipment != "All" || target != "All" }
  var body: some View {
    NavigationStack {
      let found = results
      List {
        Section {
          VStack(spacing: 6) {
            HStack(spacing: 10) {
              filterButton(
                equipment == "All" ? "All Equipment" : equipment, active: equipment != "All"
              ) {
                equipmentFilter = true
              }
              filterButton(target == "All" ? "All Muscles" : target, active: target != "All") {
                muscleFilter = true
              }
            }
            if filtered {
              Button("Clear filters · \(found.count) results") {
                group = "All"
                equipment = "All"
                target = "All"
                withVideo = false
              }.font(.subheadline).frame(minHeight: 44).buttonStyle(.borderless)
            }
          }.listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
        }
        Section {
          if found.isEmpty {
            ContentUnavailableView.search(text: filter).listRowBackground(Color.clear)
          }
          ForEach(found) { item in
            HStack {
              Button {
                if onAdd == nil {
                  sheet = .detail(item)
                } else if replacing != nil {
                  selected = [item]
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
        }
      }.listStyle(.insetGrouped).listSectionSpacing(14)
        .pageSurface().contentMargins(.top, 12, for: .scrollContent)
        .navigationTitle(
          replacing != nil ? "Replace Exercise" : (onAdd == nil ? "Exercises" : "Pick Exercise")
        )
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
              Toggle("With video", systemImage: "play.rectangle", isOn: $withVideo)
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
          if onAdd != nil, !selected.isEmpty {
            Button {
              if let replacing, replacing.hasLoggedData {
                confirmReplace = true
              } else {
                acceptSelection()
              }
            } label: {
              Text(replacing == nil ? "Add \(selected.count) selected" : "Replace Exercise")
                .blueButton()
            }.accessibilityIdentifier("add-selected").padding()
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
        .sheet(isPresented: $muscleFilter) {
          FilterSheet(title: "All Muscles", items: items, selected: $target, muscles: true)
        }
        .sheet(isPresented: $equipmentFilter) {
          FilterSheet(title: "All Equipment", items: items, selected: $equipment, muscles: false)
        }
        .sheet(item: $sheet, onDismiss: refresh) { destination in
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
              withVideo = false
            }
          }
        }
        .onAppear(perform: refresh)
    }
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

struct ExerciseDetails: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var item: Exercise
  @State private var edit = false
  @State private var rest = false
  @State private var largeImage = false
  var body: some View {
    let ex = store.exercise(item)
    let stats = store.log.weightStats(item.id)
    let sessions = store.log.history.filter {
      $0.blocks.contains(where: { $0.exercise.id == item.id })
    }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 17) {
          let hasDemo = store.forms.clip(for: ex) != nil
          HStack {
            Button {
              largeImage = true
            } label: {
              Art(exercise: ex, size: 66)
            }.buttonStyle(.plain).accessibilityLabel("Enlarge exercise picture")
              .sheet(isPresented: $largeImage) {
                NavigationStack {
                  Group {
                    if let photo = store.exercisePhoto(ex) {
                      Image(uiImage: photo).resizable().scaledToFit()
                    } else {
                      Art(exercise: ex, size: 280)
                    }
                  }.navigationTitle(ex.name).navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Close() } }
                }.presentationDetents([.medium, .large])
              }
            VStack(alignment: .leading) {
              Text(ex.name).font(.title3.bold())
              Text(ex.category + " · " + ex.target).font(.subheadline).foregroundStyle(
                palette.muted)
            }
          }
          if hasDemo { FormVideo(exercise: ex) }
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
          if !hasDemo { FormVideo(exercise: ex) }
          Text("Pinned Exercise Notes").font(.headline)
          SavedNoteFields(location: .pinned(exercise: ex.id))
          Text("Defaults").font(.headline)
          VStack(spacing: 0) {
            detailRow("Track", ex.metric.title)
            Divider()
            detailRow("Equipment", ex.equipment)
            if let others = ex.secondary, !others.isEmpty {
              Divider()
              detailRow("Other muscles", others.joined(separator: ", "))
            }
            Divider()
            Button {
              rest = true
            } label: {
              let seconds = store.log.rest(for: ex)
              detailRow("Rest timer", seconds == 0 ? "Off" : clock(seconds), editable: true)
            }.buttonStyle(.plain)
          }.padding(.horizontal, 14).padding(.vertical, 2).card(palette.raised, padding: 2)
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
            Button("Edit", systemImage: "pencil") { edit = true }.accessibilityIdentifier(
              "edit-exercise")
          }
        }.sheet(isPresented: $rest) { ExerciseRest(exercise: ex) }.sheet(isPresented: $edit) {
          EditExercise(item: ex)
        }
    }
  }
  private func detailRow(_ name: String, _ value: String, editable: Bool = false) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) {
        Text(name).foregroundStyle(palette.muted).fixedSize()
        Spacer(minLength: 0)
        Text(value).fixedSize()
        if editable {
          Image(systemName: "chevron.right").font(.footnote).foregroundStyle(palette.muted)
        }
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(name).font(.subheadline).foregroundStyle(palette.muted)
        Text(value).fixedSize(horizontal: false, vertical: true)
      }
    }.padding(.vertical, 9)
      .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
      .accessibilityElement(children: .combine)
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
