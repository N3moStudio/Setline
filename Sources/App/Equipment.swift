import SwiftUI

struct Equipment: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var editing: Gym?
  var body: some View {
    @Bindable var store = store
    let settings = store.log.settings
    let options = $store.log.settings.options
    Form {
      Section {
        Toggle("Show plate chips", isOn: options.showPlates)
      } footer: {
        Text(
          "See the plates for each side below your next barbell set. The calculator is also available in the exercise menu during a workout."
        )
      }.listRowBackground(palette.surface)
      Section {
        ForEach([Gym.standard(settings.unit)] + settings.options.gyms) { gym in
          let userGym = settings.options.gyms.contains { $0.id == gym.id }
          HStack {
            Button {
              store.log.settings.options.selectedGym = userGym ? gym.id : nil
            } label: {
              HStack {
                Image(systemName: settings.gym.id == gym.id ? "checkmark.circle.fill" : "circle")
                  .foregroundStyle(settings.gym.id == gym.id ? palette.accent : palette.muted)
                VStack(alignment: .leading, spacing: 5) {
                  Text(gym.name).foregroundStyle(palette.text)
                  Text(
                    display(gym.bar) + " " + gym.unit.rawValue
                      + " bar · \(gym.plates.count) plate sizes"
                  )
                  .font(.footnote).foregroundStyle(palette.muted)
                }
                Spacer()
              }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if userGym {
              Button("Edit", systemImage: "pencil") { editing = gym }
                .labelStyle(.iconOnly).buttonStyle(.borderless)
            }
          }
        }
        Button("Add Gym", systemImage: "plus") {
          var gym = Gym.standard(settings.unit)
          gym.id = UUID()
          gym.name = ""
          editing = gym
        }.frame(maxWidth: .infinity)
      } header: {
        Text("Gyms")
      } footer: {
        Text("Tap a gym to use its plates and bar. The default gym follows your weight unit.")
      }.listRowBackground(palette.surface)
      NavigationLink {
        PlateCalculator()
      } label: {
        Label("Plate Calculator", systemImage: "dumbbell.fill")
      }
    }.pageSurface().navigationTitle("Equipment")
      .sheet(item: $editing) { gym in EditGym(gym: gym) }
  }
}
private struct EditGym: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State var gym: Gym
  @State private var deleting = false
  var body: some View {
    let existing = store.log.settings.options.gyms.contains { $0.id == gym.id }
    let title = gym.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let choices: [Double] =
      gym.unit == .lb
      ? [100, 55, 45, 35, 25, 10, 5, 2.5, 1.25, 1, 0.5, 0.25]
      : [50, 25, 20, 15, 10, 5, 2.5, 2, 1.5, 1.25, 1, 0.5, 0.25]
    NavigationStack {
      Form {
        TextField("Gym name", text: $gym.name)
        Picker("Equipment unit", selection: $gym.unit) {
          Text("Pounds").tag(Unit.lb)
          Text("Kilograms").tag(Unit.kg)
        }.onChange(of: gym.unit) { _, unit in
          let defaults = Gym.standard(unit)
          gym.bar = defaults.bar
          gym.plates = defaults.plates
        }
        LabeledContent("Bar (\(gym.unit.rawValue))") {
          TextField("Weight", value: $gym.bar, format: .number)
            .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
        }
        Section("Plate sizes") {
          ForEach(choices, id: \.self) { size in
            Button {
              if gym.plates.contains(size) {
                gym.plates.removeAll { $0 == size }
              } else {
                gym.plates.append(size)
              }
            } label: {
              Label(
                display(size) + " " + gym.unit.rawValue,
                systemImage: gym.plates.contains(size) ? "checkmark.circle.fill" : "circle")
            }
          }
        }.listRowBackground(palette.surface)
        if existing { Button("Delete Gym", role: .destructive) { deleting = true } }
      }.pageSurface()
        .navigationTitle(existing ? "Edit Gym" : "Add Gym").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              gym.name = title
              var options = store.log.settings.options
              options.gyms.removeAll { $0.id == gym.id }
              options.gyms.append(gym)
              options.selectedGym = gym.id
              store.log.settings.options = options
              dismiss()
            }.disabled(title.isEmpty || gym.plates.isEmpty || !(0...1000).contains(gym.bar))
          }
        }
        .alert("Delete this gym?", isPresented: $deleting) {
          Button("Cancel", role: .cancel) {}
          Button("Delete Gym", role: .destructive) {
            var options = store.log.settings.options
            options.gyms.removeAll { $0.id == gym.id }
            if options.selectedGym == gym.id { options.selectedGym = nil }
            store.log.settings.options = options
            dismiss()
          }
        }
    }
  }
}
struct PlateCalculator: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var initialKg = 0.0
  @State private var bar = 0.0
  @State private var weight = 0.0
  var body: some View {
    let gym = store.log.settings.gym
    let unit = gym.unit
    let result = PlateLoad.calculate(total: weight, bar: bar, unit: unit, available: gym.plates)
    Form {
      Section {
        LabeledContent("Target (\(unit.rawValue))") {
          TextField("Weight", value: $weight, format: .number).multilineTextAlignment(.trailing)
            .keyboardType(.decimalPad)
        }
        LabeledContent("Bar (\(unit.rawValue))") {
          TextField("Bar", value: $bar, format: .number).multilineTextAlignment(.trailing)
            .keyboardType(.decimalPad)
        }
      } header: {
        Text(gym.name)
      } footer: {
        Text("Uses matching plates on both sides and assumes enough pairs of each available size.")
      }.listRowBackground(palette.surface)
      Section("Plates per side") {
        if let result {
          ForEach(result.plates.keys.sorted(by: >), id: \.self) { size in
            LabeledContent(
              display(size) + " " + unit.rawValue, value: "× \(result.plates[size] ?? 0)")
          }
          if result.plates.isEmpty { Text("Bar only") }
          if result.unloaded > 0.001 {
            Text(display(result.unloaded) + " " + unit.rawValue + " remains unloaded.")
              .foregroundStyle(.orange)
          }
        } else {
          Text("Enter a target between the weight of your bar and 10,000.")
        }
      }.listRowBackground(palette.surface)
    }.pageSurface().onAppear {
      bar = gym.bar
      weight = initialKg > 0 ? unit.display(initialKg) : gym.bar + 2 * (gym.plates.max() ?? 0)
    }.navigationTitle("Plate Calculator")
  }
}
struct PlateChips: View {
  @Environment(\.palette) private var palette
  var gym: Gym
  var kg: Double
  var body: some View {
    if let load = gym.load(kg: kg) {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) {
          Text("Per side · " + gym.unit.rawValue).foregroundStyle(palette.muted)
          if load.plates.isEmpty { Text("Bar only") }
          ForEach(load.plates.keys.sorted(by: >), id: \.self) { size in
            Text("\(load.plates[size] ?? 0) × " + display(size)).padding(.horizontal, 9).padding(
              .vertical, 5
            )
            .background(palette.accent.opacity(0.16), in: Capsule())
          }
          if load.unloaded > 0.001 {
            Text(display(load.unloaded) + " " + gym.unit.rawValue + " short in total")
              .foregroundStyle(.orange)
          }
        }.font(.caption)
      }
    } else {
      Text("Check this weight against your gym’s bar.").font(.caption).foregroundStyle(.orange)
    }
  }
}
