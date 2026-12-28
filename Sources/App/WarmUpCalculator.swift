import SwiftUI

extension TrainingOptions {
  fileprivate var warmUps: WarmUpPlan {
    guard let warmUpPlan, warmUpPlan.valid else { return WarmUpPlan() }
    return warmUpPlan
  }
}

struct WarmUpCalculator: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.locale) private var locale
  @Environment(\.palette) private var palette
  @FocusState private var typing: Bool
  @State private var draft: WeightDraft?
  let block: Block
  let apply: ([Entry]) -> Void

  private var settings: Settings { store.log.settings }
  private var unit: Unit { settings.weightUnit(for: block.exercise) }
  private var suggested: Double {
    let work = block.sets.filter { !$0.warmup && $0.kg > 0 }
    let kg = work.first(where: { !$0.done })?.kg ?? work.last?.kg ?? 0
    return (unit.display(kg) * 100).rounded() / 100
  }
  private var input: Binding<String> {
    Binding(
      get: {
        if let draft { return draft.text }
        guard suggested > 0 else { return "" }
        return suggested.formatted(
          .number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
      },
      set: { if let value = WeightDraft($0, locale: locale) { draft = value } })
  }

  var body: some View {
    let plan = settings.options.warmUps
    let target = draft?.value ?? suggested
    let preview = plan.preview(for: block, target: target, settings: settings)
    let replacing = block.sets.contains { $0.warmup && !$0.done && $0.started == nil }
    let barbell = block.exercise.equipment == "Barbell"
    let gym = settings.gym
    NavigationStack {
      Form {
        Section {
          let layout =
            size >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
          layout {
            Text("Working weight").accessibilityHidden(true)
            HStack {
              TextField("0", text: input)
                .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                .focused($typing).font(.body.monospacedDigit())
                .frame(minWidth: 72, minHeight: 44)
                .accessibilityIdentifier("warmup-weight")
                .accessibilityLabel(
                  unit == .kg ? "Working weight in kilograms" : "Working weight in pounds")
              Text(unit.rawValue).foregroundStyle(palette.muted).accessibilityHidden(true)
            }
          }
        } header: {
          SettingsHeading(store.exercise(block.exercise).name)
        } footer: {
          if barbell {
            Text("\(gym.name) · \(display(gym.bar)) \(gym.unit.rawValue) bar and paired plates")
          }
        }.listRowBackground(palette.surface)
        Section {
          if preview.isEmpty {
            Text(
              target <= 0
                ? "Enter your working weight."
                : "No lighter sets available. Check your weight and rounding."
            )
            .foregroundStyle(palette.muted)
          }
          ForEach(preview, id: \.step.percent) { load in
            let weight = display(unit.display(load.kg)) + " " + unit.rawValue
            LabeledContent("\(load.step.percent)%") {
              Text("\(weight) × \(load.step.reps)" + (load.repsPerSide ? "/side" : "")).font(
                .body.monospacedDigit()
              )
              .foregroundStyle(palette.text)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
              "\(load.step.percent) percent, \(weight), \(load.step.reps) reps"
                + (load.repsPerSide ? " per side" : ""))
          }
          NavigationLink("Formula & rounding") {
            WarmUpPreferences(unit: barbell ? gym.unit : unit)
          }
        } header: {
          SettingsHeading("Warm-up sets")
        } footer: {
          if replacing {
            Text("Only unfinished warm-ups will be replaced.")
          } else if !preview.isEmpty && preview.count < plan.steps.count {
            Text("Repeated weights and completed warm-ups are skipped.")
          }
        }.listRowBackground(palette.surface)
        Section {
          Button {
            apply(preview.map(\.entry))
            dismiss()
          } label: {
            Text(replacing ? "Replace Warm-ups" : "Add Warm-up Sets")
              .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
          }.disabled(preview.isEmpty).accessibilityIdentifier("insert-warmups")
        }.listRowBackground(palette.surface)
      }
      .settingsPage("Warm-up Calculator")
      .scrollDismissesKeyboard(.interactively)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Close() }
        ToolbarItem(placement: .keyboard) {
          Button("Done") { typing = false }
        }
      }
    }
  }
}

struct WarmUpPreferences: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var size
  @State var unit: Unit? = nil

  private var plan: WarmUpPlan {
    get { store.log.settings.options.warmUps }
    nonmutating set {
      guard newValue.valid else { return }
      store.log.settings.options.warmUpPlan = newValue
    }
  }
  private func rounding<Value>(_ path: WritableKeyPath<WarmUpPlan.Rounding, Value>) -> Binding<
    Value
  > {
    let key = unit ?? store.unit
    return Binding(get: { plan[key][keyPath: path] }, set: { plan[key][keyPath: path] = $0 })
  }

  var body: some View {
    let selected = unit ?? store.unit
    let steps = plan.steps
    Form {
      Section {
        ForEach(steps.indices, id: \.self) { index in
          formulaRow(index, steps: steps)
        }
        Button("Add Set", systemImage: "plus") { plan.addStep() }
          .disabled(plan.steps.count >= WarmUpPlan.maxCount)
      } header: {
        SettingsHeading("Percentage of working weight")
      }.listRowBackground(palette.surface)
      Section {
        Picker("Equipment unit", selection: Binding(get: { selected }, set: { unit = $0 })) {
          Text("lb").tag(Unit.lb)
          Text("kg").tag(Unit.kg)
        }.pickerStyle(.segmented)
        Picker("Barbell", selection: rounding(\.plate)) {
          Text("Available plates").tag(nil as Double?)
          ForEach(WarmUpPlan.increments, id: \.self) { value in
            Text(display(value) + " " + selected.rawValue).tag(Optional(value))
          }
        }
        Picker("Dumbbells", selection: rounding(\.dumbbell)) { increments(selected) }
        Picker("Other weights", selection: rounding(\.other)) { increments(selected) }
      } header: {
        SettingsHeading("Rounding")
      } footer: {
        Text("Barbells use the bar and plates in your selected gym.")
      }.listRowBackground(palette.surface)
      Button("Reset to Default") { store.log.settings.options.warmUpPlan = nil }
        .listRowBackground(palette.surface)
    }.settingsPage("Warm-up Calculator")
  }

  private func increments(_ unit: Unit) -> some View {
    ForEach(WarmUpPlan.increments, id: \.self) { value in
      Text(display(value) + " " + unit.rawValue).tag(value)
    }
  }

  private func formulaRow(_ index: Int, steps: [WarmUpPlan.Step]) -> some View {
    let lower = index > 0 ? steps[index - 1].percent : 0
    let upper = index + 1 < steps.count ? steps[index + 1].percent : 100
    let choices = WarmUpPlan.percentages.filter { lower < $0 && $0 < upper }
    let layout =
      size >= .xxLarge
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
      : AnyLayout(HStackLayout(spacing: 4))
    return layout {
      Text("Set \(index + 1)").font(.subheadline)
      if size < .xxLarge { Spacer(minLength: 0) }
      Menu {
        ForEach(choices, id: \.self) { value in
          Button("\(value)%") {
            if plan.steps.indices.contains(index) { plan.steps[index].percent = value }
          }
        }
      } label: {
        Text("\(steps[index].percent)%").frame(minWidth: 44, minHeight: 44)
      }.accessibilityLabel("Set \(index + 1) percentage").accessibilityValue(
        "\(steps[index].percent)%")
      Menu {
        ForEach(1...30, id: \.self) { value in
          Button("\(value)") {
            if plan.steps.indices.contains(index) { plan.steps[index].reps = value }
          }
        }
      } label: {
        Text("\(steps[index].reps) reps").frame(minWidth: 44, minHeight: 44)
      }.accessibilityLabel("Set \(index + 1) reps").accessibilityValue("\(steps[index].reps)")
      Button("Remove set \(index + 1)", systemImage: "minus.circle") {
        guard plan.steps.indices.contains(index), plan.steps.count > 1 else { return }
        plan.steps.remove(at: index)
      }.labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44).disabled(steps.count <= 1)
    }.buttonStyle(.borderless)
  }
}
