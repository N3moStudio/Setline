import Foundation

/// Percentages use the working weight entered for this exercise, never an estimated 1RM.
/// Only the recipe is saved. Applying it creates regular, editable warm-up rows.
struct WarmUpPlan: Codable, Equatable {
  struct Step: Codable, Equatable {
    var percent: Int
    var reps: Int
  }

  struct Rounding: Codable, Equatable {
    var plate: Double?  // nil uses every load available at the selected gym
    var dumbbell: Double
    var other: Double
  }

  static let increments = [0.25, 0.5, 1, 1.25, 2.5, 5, 10, 20]
  static let percentages = Array(stride(from: 5, through: 95, by: 5))
  static let maxCount = 8
  var steps = [
    Step(percent: 40, reps: 5), Step(percent: 60, reps: 5), Step(percent: 80, reps: 3),
  ]
  var pounds = Rounding(dumbbell: 5, other: 2.5)
  var kilos = Rounding(dumbbell: 2.5, other: 1.25)

  subscript(unit: Unit) -> Rounding {
    get { unit == .lb ? pounds : kilos }
    set {
      if unit == .lb { pounds = newValue } else { kilos = newValue }
    }
  }

  static func supports(_ item: Exercise) -> Bool {
    item.metric == .weightReps && item.resistance != .assisted
      && !item.name.localizedCaseInsensitiveContains("assisted")
      && !item.equipment.localizedCaseInsensitiveContains("assisted")

  }

  var valid: Bool {
    guard (1...Self.maxCount).contains(steps.count) else { return false }
    var previous = 0
    for step in steps {
      guard step.percent > previous, Self.percentages.contains(step.percent),
        (1...30).contains(step.reps)
      else { return false }
      previous = step.percent
    }
    return [pounds, kilos].allSatisfy {
      Self.increments.contains($0.dumbbell) && Self.increments.contains($0.other)
        && ($0.plate.map(Self.increments.contains) ?? true)
    }
  }

  mutating func addStep() {
    guard valid, steps.count < Self.maxCount, let last = steps.last else { return }
    if last.percent < 95 {
      steps.append(Step(percent: min(95, last.percent + 10), reps: last.reps))
    } else if let gap = Self.percentages.last(where: { p in !steps.contains { $0.percent == p } }) {
      steps.append(Step(percent: gap, reps: last.reps))
      steps.sort { $0.percent < $1.percent }
    }
  }

  struct Load: Equatable {
    let step: Step
    let kg: Double
    var repsPerSide: Bool = false
    var entry: Entry {
      Entry(kg: kg, reps: step.reps, warmup: true, repsPerSide: repsPerSide ? true : nil)
    }
  }

  func preview(for block: Block, target: Double, settings: Settings) -> [Load] {
    guard valid, Self.supports(block.exercise), target > 0, target <= 10_000 else { return [] }
    let unit = settings.weightUnit(for: block.exercise)
    let targetKg = unit.kilos(target)
    let gym = settings.gym
    let barbell = block.exercise.equipment == "Barbell"
    let available = barbell ? pairedLoads(gym, below: targetKg) : []
    let step =
      block.exercise.equipment.localizedCaseInsensitiveContains("dumbbell")
      ? self[unit].dumbbell : self[unit].other
    var previous = block.sets.filter { $0.warmup && $0.done }.map(\.kg).max() ?? 0
    var result = [Load]()
    for item in steps {
      let desired = target * Double(item.percent) / 100
      let kg: Double
      if barbell {
        let exact = unit.kilos(desired)
        // Prefer the lighter option when two available loads are equally close.
        guard let nearest = available.min(by: { abs($0 - exact) + 1e-8 < abs($1 - exact) })
        else { continue }
        kg = nearest
      } else {
        let count = min((desired / step).rounded(), ceil(target / step) - 1)
        kg = unit.kilos(max(1, count) * step)
      }
      guard kg > previous + 1e-6, kg < targetKg - 1e-6 else { continue }
      result.append(Load(step: item, kg: kg, repsPerSide: block.exercise.usesPerSideReps))
      previous = kg
    }
    return result
  }

  // Same per-side quarter units as PlateLoad. A single pass gives all reachable
  // weights, even when the smallest plate isn't a divisor of every other plate.
  private func pairedLoads(_ gym: Gym, below kg: Double) -> [Double] {
    let total = gym.unit.display(kg)
    guard (0...1_000).contains(gym.bar), total > gym.bar, total <= 10_000 else { return [] }
    let top = Int(((total - gym.bar) * 2).rounded(.up))
    var possible = Array(repeating: false, count: top + 1)
    possible[0] = true
    for plate in gym.plates
    where (0.25...1_000).contains(plate) && plate * 4 == (plate * 4).rounded() {
      let size = Int(plate * 4)
      guard size <= top else { continue }
      for index in size...top where possible[index - size] { possible[index] = true }
    }
    let increment = self[gym.unit].plate
    return possible.indices.compactMap { index in
      guard possible[index] else { return nil }
      let added = Double(index) / 2
      if let increment, added.truncatingRemainder(dividingBy: increment) != 0 { return nil }
      let load = gym.unit.kilos(gym.bar + added)
      return load > 0 && load < kg - 1e-6 ? load : nil
    }
  }
}

extension Block {
  /// Re-check completed rows here in case a set was checked off on the Lock Screen
  /// while the calculator was open. Never roll a working set back to an old snapshot.
  mutating func applyWarmUps(_ rows: [Entry]) {
    guard WarmUpPlan.supports(exercise) else { return }
    var highest = sets.filter { $0.warmup && $0.done }.map(\.kg).max() ?? 0
    let pending = rows.filter {
      guard $0.warmup, !$0.done, $0.valid(for: exercise.metric), $0.kg > highest + 1e-6 else {
        return false
      }
      highest = $0.kg
      return true
    }
    guard !pending.isEmpty else { return }
    sets.removeAll { $0.warmup && !$0.done && $0.started == nil }
    let insertion = sets.lastIndex(where: \.warmup).map { $0 + 1 } ?? 0
    sets.insert(contentsOf: pending, at: insertion)
  }
}
