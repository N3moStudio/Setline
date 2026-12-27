import Charts
import PhotosUI
import SwiftUI

struct MeasurementTile: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let kind: String
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(kind).font(.subheadline.bold())
        Spacer()
        Image(systemName: "chevron.right").font(.caption)
      }
      if let item = store.log.measurements.filter({ $0.kind == kind }).max(by: { $0.when < $1.when }
      ) {
        Text(
          display(store.log.settings.options.displayed(item, weight: store.unit)) + " "
            + store.log.settings.options.measurementUnit(kind, weight: store.unit))
      } else {
        Label("Add", systemImage: "plus").foregroundStyle(palette.muted)
      }
    }.frame(minHeight: 75, alignment: .top).card()
  }
}
struct BodyTrend: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  let kind: String?
  @State private var selected: String?
  @State private var add = false
  @State private var showAll = false
  @State private var focusedPhoto: Measurement?
  @State private var deleteFailed = false

  init(kind: String? = nil) { self.kind = kind }

  var body: some View {
    let all = store.log.measurements.sorted { $0.when > $1.when }
    let kinds = Measurement.orderedKinds(Set(all.map(\.kind)))
    let active = selected ?? kind ?? kinds.first ?? "Body Weight"
    let entries = all.filter { $0.kind == active }
    let history = showAll ? all : entries
    List {
      VStack(alignment: .leading, spacing: 14) {
        MeasurementChart(kind: active, entries: entries).id(active)
        if !kinds.isEmpty {
          chips(kinds.contains(active) ? kinds : [active] + kinds, active: active)
        }
        HStack {
          Text(showAll ? "Measurement History" : active + " History").font(.headline)
          Spacer()
          if kinds.count > 1 || showAll {
            Button(showAll ? "Show Selected" : "Show All") { showAll.toggle() }
              .font(.subheadline).buttonStyle(.borderless).frame(minHeight: 44)
          }
        }
      }.listRowSeparator(.hidden).listRowBackground(Color.clear)
      ForEach(history) { entry in
        historyRow(entry).listRowBackground(Color.clear)
      }.onDelete { offsets in
        let ids = Set(offsets.map { history[$0].id })
        var journal = store.log
        journal.measurements.removeAll { ids.contains($0.id) }
        do {
          try store.replaceJournal(journal)
          if !journal.measurements.contains(where: { $0.kind == active }) { selected = nil }
        } catch { deleteFailed = true }
      }
    }.listStyle(.plain).pageSurface()
      .navigationTitle("Measurements").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Button("Add measurements", systemImage: "plus") { add = true }
            .accessibilityIdentifier("add-measurements")
        }
      }
      .sheet(isPresented: $add) {
        MeasurementForm(kind: active) { saved in
          selected = saved.contains(active) ? active : saved.first
          showAll = false
        }
      }
      .sheet(item: $focusedPhoto) { entry in
        NavigationStack {
          if let picture = photo(entry) {
            Image(uiImage: picture).resizable().scaledToFit()
              .navigationTitle(entry.when.formatted(date: .abbreviated, time: .omitted))
              .navigationBarTitleDisplayMode(.inline)
              .toolbar { ToolbarItem(placement: .confirmationAction) { Close() } }
          }
        }
      }
      .alert("Couldn’t remove this measurement.", isPresented: $deleteFailed) { Button("OK") {} }
  }

  private func chips(_ kinds: [String], active: String) -> some View {
    ScrollViewReader { reader in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(kinds, id: \.self) { name in
            let current = name == active
            Button {
              selected = name
              showAll = false
            } label: {
              Text(name).font(.subheadline.weight(.medium))
                .padding(.vertical, 7).padding(.horizontal, 14)
                .foregroundStyle(current ? palette.onAccent : palette.text)
                .background(current ? palette.accent : palette.raised, in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(current ? .isSelected : [])
              .accessibilityIdentifier("trend-" + name).id(name)
          }
        }
      }.onChange(of: active, initial: true) { _, value in reader.scrollTo(value) }
    }
  }

  private func photo(_ entry: Measurement) -> UIImage? {
    guard let id = entry.progressPhotoID else { return nil }
    let name = id.uuidString + ".jpg"
    guard store.log.photos.contains(name) else { return nil }
    return UIImage(contentsOfFile: store.file(name).path)
  }

  private func historyRow(_ entry: Measurement) -> some View {
    let options = store.log.settings.options
    let amount = display(options.displayed(entry, weight: store.unit))
    let unit = options.measurementUnit(entry.kind, weight: store.unit)
    return HStack {
      VStack(alignment: .leading, spacing: 4) {
        if showAll { Text(entry.kind).font(.headline) }
        Text(entry.when.formatted(date: .abbreviated, time: .shortened))
          .font(.subheadline).foregroundStyle(palette.muted)
      }
      Spacer()
      Text(amount + " " + unit).monospacedDigit()
      if let picture = photo(entry) {
        Button {
          focusedPhoto = entry
        } label: {
          Image(uiImage: picture).resizable().scaledToFill().frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }.accessibilityLabel("Open progress picture").buttonStyle(.plain)
      }
    }.frame(minHeight: 40)
  }
}

private struct MeasurementChart: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  let kind: String
  let entries: [Measurement]
  @State private var range = GraphRange.quarter
  @State private var focus: Date?

  var body: some View {
    let rows = Measurement.trend(entries, kind: kind, range: range, calendar: store.calendar)
    let current =
      focus.flatMap { date in
        rows.min { abs($0.when.timeIntervalSince(date)) < abs($1.when.timeIntervalSince(date)) }
      } ?? entries.first
    let unit = store.log.settings.options.measurementUnit(kind, weight: store.unit)
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        if let current {
          VStack(alignment: .leading, spacing: 4) {
            Text(display(amount(current)) + " " + unit).font(.title3.bold()).monospacedDigit()
            Text(current.when.formatted(date: .abbreviated, time: .omitted))
              .font(.subheadline).foregroundStyle(palette.accent)
          }
        } else {
          Text(kind).font(.headline)
        }
        Spacer()
        Picker("Range", selection: $range) {
          ForEach(GraphRange.allCases, id: \.self) { item in
            Text(item == .quarter ? "Last 3 months" : item.rawValue).tag(item)
          }
        }.pickerStyle(.menu).labelsHidden().accessibilityIdentifier("measurement-range")
      }
      if entries.isEmpty {
        ContentUnavailableView(
          "No measurements yet", systemImage: "ruler",
          description: Text("Tap + to log a measurement and see your trend."))
      } else if rows.isEmpty {
        VStack(spacing: 10) {
          Text("No measurements in this range.").foregroundStyle(palette.muted)
          Button("Show All Time") { range = .all }.buttonStyle(.borderless)
        }.frame(maxWidth: .infinity, minHeight: 160)
      } else {
        plot(rows)
      }
    }.onChange(of: range) { _, _ in focus = nil }
      .onChange(of: entries) { _, _ in focus = nil }
  }

  private func amount(_ entry: Measurement) -> Double {
    store.log.settings.options.displayed(entry, weight: store.unit)
  }

  private func plot(_ rows: [Measurement]) -> some View {
    let values = rows.map(amount)
    let low = values.min() ?? 0
    let high = values.max() ?? 1
    let pad = max(1, (high - low) * 0.15)
    let first = rows.first?.when ?? .now
    let last = rows.last?.when ?? first
    let span = last.timeIntervalSince(first)
    let margin = span > 0 ? span * 0.02 : 43_200
    let dates = first.addingTimeInterval(-margin)...last.addingTimeInterval(margin)
    return Chart(rows) { row in
      LineMark(x: .value("Date", row.when), y: .value(kind, amount(row)))
        .foregroundStyle(palette.accent)
      PointMark(x: .value("Date", row.when), y: .value(kind, amount(row)))
        .foregroundStyle(palette.accent).symbolSize(rows.count > 60 ? 8 : 24)
    }.chartXSelection(value: $focus)
      .chartXScale(domain: dates)
      .chartYScale(domain: max(0, low - pad)...max(1, high + pad))
      .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
      .chartXAxis {
        if span == 0 {
          AxisMarks(values: [first]) { AxisValueLabel(format: .dateTime.month().day()) }
        } else {
          AxisMarks(values: .automatic(desiredCount: 4))
        }
      }
      .frame(height: 172)
  }
}

struct MeasurementForm: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  let kind: String
  var saved: (([String]) -> Void)? = nil
  @State private var fields: [String: String] = [:]
  @State private var when = Date()
  @State private var picked: PhotosPickerItem?
  @State private var photo: Data?
  @State private var loading = false
  @State private var issue: String?

  var body: some View {
    let logged = store.log.measurements
    let names = Measurement.orderedKinds(Set(Measurement.kinds).union(logged.map(\.kind)))
    let previous = Dictionary(
      logged.map { ($0.kind, $0) }, uniquingKeysWith: { $0.when >= $1.when ? $0 : $1 })
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          DatePicker("Date", selection: $when, in: ...Date.now, displayedComponents: [.date, .hourAndMinute])
            .frame(minHeight: 52)
          Divider()
          Text("Progress Picture").font(.headline).padding(.top, 22).padding(.bottom, 12)
          picture
          Text("Measurements").font(.headline).padding(.top, 28).padding(.bottom, 8)
          ForEach([kind] + names.filter { $0 != kind }, id: \.self) { name in
            input(name, previous: previous[name])
            Divider()
          }
        }.padding(.horizontal).padding(.bottom, 32)
      }.scrollDismissesKeyboard(.interactively)
        .pageSurface().navigationTitle("Log Measurements").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(loading || picked != nil)
              .accessibilityIdentifier("save-measurements")
          }
        }
        .task(id: picked) {
          guard let picked else {
            loading = false
            return
          }
          loading = true
          defer {
            if !Task.isCancelled {
              self.picked = nil
              loading = false
            }
          }
          guard let data = try? await picked.loadTransferable(type: Data.self),
            let image = UIImage(data: data),
            let reduced = await image.byPreparingThumbnail(
              ofSize: CGSize(width: 1400, height: 1400)),
            let bytes = reduced.jpegData(compressionQuality: 0.85)
          else {
            if !Task.isCancelled { issue = "Couldn’t load that picture. Choose a different one." }
            return
          }
          guard !Task.isCancelled else { return }
          photo = bytes
        }
        .alert(
          "Log Measurements",
          isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
        ) {
          Button("OK") { issue = nil }
        } message: {
          Text(issue ?? "")
        }
    }
  }

  private var picture: some View {
    VStack(spacing: 8) {
      PhotosPicker(selection: $picked, matching: .images) {
        Group {
          if loading {
            ProgressView("Preparing picture…")
          } else if let photo, let image = UIImage(data: photo) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 172)
              .accessibilityLabel("Change picture")
          } else {
            VStack(spacing: 6) {
              Image(systemName: "camera")
              Text("Add Picture").font(.subheadline)
            }.foregroundStyle(palette.accent)
          }
        }.frame(maxWidth: .infinity, minHeight: 86)
          .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.muted.opacity(0.3)))
          .contentShape(Rectangle())
      }.accessibilityIdentifier("measurement-photo")
      if photo != nil {
        Button("Remove Picture", role: .destructive) { photo = nil }.disabled(loading)
      }
    }
  }

  private func input(_ name: String, previous: Measurement?) -> some View {
    let options = store.log.settings.options
    let unit = options.measurementUnit(name, weight: store.unit)
    let label = (name == "Body Fat %" ? "Body Fat" : name) + " (\(unit))"
    let hint = previous.map { display(options.displayed($0, weight: store.unit)) } ?? "–"
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
      : AnyLayout(HStackLayout(spacing: 12))
    return layout {
      Text(label).fixedSize(horizontal: false, vertical: true)
      if !type.isAccessibilitySize { Spacer(minLength: 0) }
      TextField(
        label, text: Binding(get: { fields[name] ?? "" }, set: { fields[name] = $0 }),
        prompt: Text(hint).foregroundColor(palette.muted)
      )
      .keyboardType(.decimalPad).multilineTextAlignment(
        type.isAccessibilitySize ? .leading : .trailing
      )
      .monospacedDigit().frame(maxWidth: type.isAccessibilitySize ? .infinity : 110, minHeight: 44)
      .accessibilityLabel(label).accessibilityIdentifier("measurement-" + name)
    }.padding(.vertical, 3)
  }

  private func save() {
    do {
      let photoID = photo.map { _ in UUID() }
      let batch = try Measurement.batch(
        fields, when: when, settings: store.log.settings, photoID: photoID)
      var journal = store.log
      journal.measurements.insert(contentsOf: batch, at: 0)
      let file = photoID.map { store.file($0.uuidString + ".jpg") }
      if let file, let photo {
        try photo.write(to: file, options: [.atomic, .completeFileProtection])
        journal.photos.append(file.lastPathComponent)
      }
      do { try store.replaceJournal(journal) } catch {
        if let file { try? FileManager.default.removeItem(at: file) }
        throw error
      }
      for entry in batch { store.health.send(HealthExport(entry)) }
      saved?(batch.map(\.kind))
      dismiss()
    } catch let error as Measurement.InputError {
      issue = error.localizedDescription
    } catch {
      issue = "Couldn’t save the measurements. Check storage and try again."
    }
  }
}
struct PhotoCard: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let title: String
  let filename: String?
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      RoundedRectangle(cornerRadius: 15).fill(palette.raised).frame(height: 200)
        .overlay {
          if let filename, let image = UIImage(contentsOfFile: store.file(filename).path) {
            Image(uiImage: image).resizable().scaledToFill()
          } else {
            Image(systemName: title == "Then" ? "photo" : "camera.fill").font(.title)
              .foregroundStyle(palette.muted)
          }
        }.clipShape(RoundedRectangle(cornerRadius: 15))
      Text(title).font(.headline)
      if filename == nil { Text("No photo yet").foregroundStyle(palette.muted).font(.caption) }
    }.card(padding: 12)
  }
}
struct PhotoJournal: View {
  @Environment(Store.self) var store
  @State private var selection: PhotosPickerItem?
  @State private var error = false
  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
        ForEach(Array(store.log.photos.enumerated()), id: \.element) { index, filename in
          PhotoCard(title: "Photo \(index+1)", filename: filename)
            .contextMenu {
              Button("Remove Photo", role: .destructive) {
                do {
                  try FileManager.default.removeItem(at: store.file(filename))
                  var journal = store.log
                  journal.photos.removeAll { $0 == filename }
                  if let id = UUID(
                    uuidString: store.file(filename).deletingPathExtension().lastPathComponent)
                  {
                    for index in journal.measurements.indices
                    where journal.measurements[index].progressPhotoID == id {
                      journal.measurements[index].progressPhotoID = nil
                    }
                  }
                  store.log = journal
                } catch { self.error = true }
              }
            }
        }
      }
      if store.log.photos.isEmpty {
        ContentUnavailableView("No Photos Yet", systemImage: "photo.on.rectangle")
      }
      PhotosPicker(selection: $selection, matching: .images) {
        Label("Add Photo", systemImage: "plus").blueButton()
      }
    }.pageSurface().padding().navigationTitle("Photos")
      .task(id: selection) {
        guard let selection else { return }
        do {
          guard let data = try await selection.loadTransferable(type: Data.self),
            let image = UIImage(data: data),
            let bytes = image.preparingThumbnail(of: CGSize(width: 1400, height: 1400))?.jpegData(
              compressionQuality: 0.85)
          else { throw CocoaError(.fileReadCorruptFile) }
          let filename = UUID().uuidString + ".jpg"
          try bytes.write(to: store.file(filename), options: [.atomic, .completeFileProtection])
          store.log.photos.append(filename)
        } catch { self.error = true }
        self.selection = nil
      }.alert("Photo could not be updated", isPresented: $error) { Button("OK") {} }
  }
}
