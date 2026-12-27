import Foundation

/// A deliberately narrow projection. No workout titles, photos, notes, estimates
/// of energy expenditure or exercise history are sent to Apple Health.
struct HealthExport: Equatable {
  enum Kind: Equatable {
    case strength, cardio, mixed
    case bodyMass(Double)
  }
  let id: UUID
  let start: Date
  let end: Date
  let kind: Kind

  init?(_ session: Session) {
    guard let finish = session.end, finish > session.start, session.completed > 0 else {
      return nil
    }
    id = session.id
    start = session.start
    end = finish
    let categories = Set(
      session.blocks.filter { !$0.completedSets.isEmpty }.map { $0.exercise.category })
    if categories == ["Conditioning"] {
      kind = .cardio
    } else if categories.contains("Conditioning") {
      kind = .mixed
    } else {
      kind = .strength
    }
  }

  init?(_ measurement: Measurement) {
    guard measurement.kind == "Body Weight", measurement.value.isFinite, measurement.value > 0
    else { return nil }
    id = measurement.id
    start = measurement.when
    end = measurement.when
    kind = .bodyMass(measurement.value)
  }
}
