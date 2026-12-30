import Foundation

enum SetlineCSV {
  private static func cell(_ text: String, alwaysQuote: Bool = true) -> String {
    var safe = text
    if let lead = text.nonBlank?.first, "=+-@'".contains(lead) { safe = "'" + text }
    if !alwaysQuote, !safe.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) {
      return safe
    }
    return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
  }
  private static func encode(_ rows: [[String]]) -> String {
    rows.map { $0.map { cell($0) }.joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
  }
  // The original CSV columns remain plain text, with subsequent notes in
  // separate columns so quoted and multiline notes retain their boundaries.
  private static func remainder(_ notes: NoteList?) -> String {
    guard let texts = notes?.nonBlank?.texts, texts.count > 1,
      let data = try? JSONEncoder().encode(Array(texts.dropFirst()))
    else { return "" }
    return String(decoding: data, as: UTF8.self)
  }
  static func library(_ pack: SetlinePack) -> String {
    var rows = [
      [
        "Exercise", "Category", "Target", "Equipment", "Track", "ID", "Aliases", "Secondary",
        "Rest seconds", "Pinned cue", "Artwork", "More pinned cues", "Default reps per side",
      ]
    ]
    for e in pack.exercises {
      rows.append([
        e.name, e.category, e.target, e.equipment, e.metric.title, e.id,
        e.aliases.joined(separator: "|"), e.secondary?.joined(separator: "|") ?? "",
        e.restSeconds.map(String.init) ?? "", pack.cues[e.id]?.nonBlank?.texts.first ?? "",
        e.artwork ?? "", remainder(pack.cues[e.id]), e.perSideOverride.map { String($0) } ?? "",
      ])
    }
    return encode(rows)
  }
  static func workouts(_ history: [Session], includeNotes: Bool) -> String {
    var rows = [
      [
        "Start", "Workout", "Exercise", "Set", "Warmup", "kg", "Reps", "Seconds", "Meters",
        "Set type", "RPE", "Workout note", "Exercise note", "Pinned cue", "End", "Unit",
        "Workout ID", "Block ID", "Exercise ID", "Track", "Category", "Target", "Equipment",
        "Routine ID", "More exercise notes", "More pinned cues",
        "Superset ID", "Target reps min", "Target reps max", "Default reps per side",
        "Reps per side", "Exercise unit",
      ]
    ]
    for s in history {
      for block in s.blocks {
        let e = block.exercise
        for (n, set) in block.sets.enumerated() where set.done {
          var fields = [
            s.start.ISO8601Format(), s.name, e.name, String(n + 1), String(set.warmup),
            String(set.kg), String(set.reps), String(set.seconds), String(set.meters),
          ]
          fields += [
            set.type.rawValue, set.rpe.map { String($0) } ?? "", includeNotes ? s.note ?? "" : "",
            includeNotes ? block.note?.nonBlank?.texts.first ?? "" : "",
            includeNotes ? block.pinnedAtFinish?.nonBlank?.texts.first ?? "" : "",
          ]
          fields += [
            (s.end ?? s.start).ISO8601Format(), s.loggedUnit?.rawValue ?? "kg", s.id.uuidString,
            block.id.uuidString, e.id,
            e.metric.title, e.category, e.target, e.equipment, s.routineID?.uuidString ?? "",
          ]
          fields += [
            includeNotes ? remainder(block.note) : "",
            includeNotes ? remainder(block.pinnedAtFinish) : "",
            block.supersetID?.uuidString ?? "",
            set.repRange.map { String($0.low) } ?? "", set.repRange.map { String($0.high) } ?? "",
          ]
          fields += [
            e.perSideOverride.map { String($0) } ?? "", set.repsPerSide.map { String($0) } ?? "",
            block.loggedWeightUnit?.rawValue ?? "",
          ]
          rows.append(fields)
        }
      }
    }
    // Keep numeric set columns unquoted for compatibility with older readers.
    return rows.map { row in row.map { Double($0) != nil ? $0 : cell($0) }.joined(separator: ",") }
      .joined(separator: "\r\n") + "\r\n"
  }

  /// Best-effort conversion for Hevy's Strong importer. Its English layout has
  /// no workout IDs, side flags, superset links or separate pinned notes.
  static func strongWorkouts(
    _ history: [Session], includeNotes: Bool, exerciseName: (Exercise) -> String = { $0.name }
  ) throws -> String {
    let date = DateFormatter()
    date.locale = Locale(identifier: "en_US_POSIX")
    date.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let format = FloatingPointFormatStyle<Double>.number.locale(date.locale)
      .grouping(.never).precision(.fractionLength(0...10))
    func duration(_ time: TimeInterval) -> String {
      let minutes = Int(time / 60)
      if minutes == 0 { return "\(Int(time))s" }
      if minutes < 60 { return "\(minutes)m" }
      return "\(minutes / 60)h" + (minutes % 60 == 0 ? "" : " \(minutes % 60)m")
    }
    func text(_ value: String) -> String { cell(value, alwaysQuote: false) }
    var csv =
      "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\r\n"
    var starts = Set<String>()
    for session in history.sorted(by: { $0.start < $1.start }) where session.completed > 0 {
      let start = date.string(from: session.start)
      guard starts.insert(start).inserted else {
        throw TransferError(
          "Two workouts start at \(start). Change one start time so they stay separate.")
      }
      guard starts.count <= 3000 else {
        throw TransferError(
          "Hevy accepts up to 3,000 workouts. Save a Setline file for your full history.")
      }
      let prefix = [start, text(session.displayName), duration(session.duration)]
      let workoutNote = includeNotes ? text(session.note ?? "") : ""
      for block in session.blocks {
        let exercise = text(exerciseName(block.exercise))
        let notes =
          includeNotes
          ? text(
            [block.note, block.pinnedAtFinish].flatMap { $0?.nonBlank?.texts ?? [] }
              .joined(separator: " · ")) : ""
        var workingSet = 0
        for entry in block.completedSets {
          let order: String
          switch entry.type {
          case .normal:
            workingSet += 1
            order = String(workingSet)
          case .warmup: order = "W"
          case .dropset: order = "D"
          case .failure: order = "F"
          }
          let values = [
            exercise, order, entry.kg.formatted(format), String(entry.totalReps),
            (entry.meters / 1000).formatted(format), String(entry.seconds),
            notes, workoutNote, entry.rpe?.formatted(format) ?? "",
          ]
          csv += (prefix + values).joined(separator: ",") + "\r\n"
        }
      }
    }
    guard !starts.isEmpty else { throw TransferError("No completed sets to export.") }
    guard csv.utf16.count <= 6_000_000 else {
      throw TransferError(
        "This file exceeds Hevy’s character limit. Try excluding notes or save a Setline file.")
    }
    return csv
  }

  /// Older Strong files do not label their weight units. Ask before reading any loads.
  static func isStrong(_ text: String) -> Bool {
    let first = text.prefix(while: { !$0.isNewline }).lowercased()
    return first.contains("workout name") && first.contains("exercise name")
      && first.contains("set order")
  }

  static func parseStrong(_ text: String, library: [Exercise], unit: Unit) throws -> SetlinePack {
    let csv = text.trimmingCharacters(in: CharacterSet(charactersIn: "\u{feff}"))
    guard csv.utf8.count <= 32 * 1024 * 1024, isStrong(csv) else {
      throw TransferError("Choose an English Strong workout CSV of 32 MB or less.")
    }
    let separator: Character = csv.prefix(while: { !$0.isNewline }).contains(";") ? ";" : ","
    let rows = try records(csv, delimiter: separator)
    guard let header = rows.first, rows.count > 1 else {
      throw TransferError("The Strong file has no workouts.")
    }
    let keys = header.map { $0.matchKey }
    let fields = Set(keys)
    let required: Set<String> = [
      "date", "workout name", "exercise name", "set order", "reps", "seconds",
    ]
    let optional: Set<String> = [
      "workout", "duration", "duration sec", "notes", "workout notes", "rpe",
    ]
    let loads = fields.intersection(["weight", "weight kg", "weight lb", "weight lbs"])
    let distances = fields.intersection(["distance", "distance meters", "distance km"])
    guard fields.count == keys.count, required.isSubset(of: fields),
      fields.isSubset(of: required.union(optional).union(loads).union(distances)),
      loads.count == 1, let load = loads.first, distances.count == 1,
      let distance = distances.first,
      !(fields.contains("duration") && fields.contains("duration sec"))
    else { throw TransferError("Check the column names in the English Strong export.") }
    guard
      load == "weight"
        || (unit == .kg ? load == "weight kg" : ["weight lb", "weight lbs"].contains(load))
    else {
      throw TransferError("The selected weight unit does not match the Strong header.")
    }
    var builder = CSVBuilder(library: library)
    var workoutIDs = [String: UUID]()
    for (index, row) in rows.dropFirst().enumerated() {
      do {
        guard keys.count == row.count else { throw TransferError("Check the column count.") }
        let source = Dictionary(uniqueKeysWithValues: zip(keys, row))
        guard let stamp = source["date"]?.nonBlank,
          let name = source["exercise name"]?.nonBlank,
          let label = source["set order"]?.nonBlank
        else { throw TransferError("Include date, exercise name and set order.") }
        var values = ["start": stamp, "exercise": name, "unit": unit.rawValue]
        if let identifier = source["workout"]?.nonBlank {
          if workoutIDs[identifier] == nil { workoutIDs[identifier] = UUID() }
          values["workout id"] = workoutIDs[identifier]?.uuidString
        }
        values["workout"] = source["workout name"]
        values["workout note"] = source["workout notes"]
        values["exercise note"] = source["notes"]
        values["reps"] = source["reps"]
        values["seconds"] = source["seconds"]
        values[distance == "distance meters" ? "meters" : "distance km"] = source[distance]
        if let effort = source["rpe"]?.nonBlank, Double(effort) != 0 { values["rpe"] = effort }
        // Strong writes zero placeholders for non-weighted movements. Keep
        // explicit zero load only where the matched exercise uses weights.
        let known =
          builder.lookup[name.matchKey] ?? Exercise.foreignID(name).flatMap { builder.lookup[$0] }
        if let weight = source[load]?.nonBlank, Double(weight) != 0 || known?.metric.weight == true
        {
          values["weight"] = weight
        }
        switch label.uppercased() {
        case "W": values["set type"] = "warmup"
        case "F": values["set type"] = "failure"
        case "D": values["set type"] = "dropset"
        default:
          guard let number = Int(label), number > 0 else {
            throw TransferError("Unknown set order.")
          }
        }
        if let raw = source["duration sec"]?.nonBlank ?? source["duration"]?.nonBlank {
          let seconds = try strongSeconds(raw, numeric: fields.contains("duration sec"))
          values["duration minutes"] = String(Double(seconds) / 60)
        }
        try builder.add(values, workout: true, hevy: false)
      } catch { throw TransferError("Row \(index + 2) · " + error.localizedDescription) }
    }
    try builder.pack.validate()
    return builder.pack
  }

  private static func strongSeconds(_ raw: String, numeric: Bool) throws -> Int {
    let issue = TransferError("Check the Strong workout duration.")
    if numeric {
      guard let value = Int(raw), (0...9_999_999).contains(value) else { throw issue }
      return value
    }
    var digits = ""
    var seconds = 0
    var prior = 3601
    for c in raw.lowercased() where !c.isWhitespace {
      if c.isNumber {
        digits.append(c)
        continue
      }
      guard let multiplier = ["h": 3600, "m": 60, "s": 1][String(c)],
        multiplier < prior, let n = Int(digits), n <= 9_999_999 / multiplier
      else { throw issue }
      seconds += n * multiplier
      digits = ""
      prior = multiplier
    }
    guard digits.isEmpty, prior < 3601, seconds <= 9_999_999 else { throw issue }
    return seconds
  }

  /// A single logical record may include commas, CRLF and quoted line breaks.
  static func records(_ text: String) throws -> [[String]] {
    let delimiter: Character = text.prefix(while: { !$0.isNewline }).contains("\t") ? "\t" : ","
    return try records(text, delimiter: delimiter)
  }

  private static func records(_ text: String, delimiter: Character) throws -> [[String]] {
    var rows = [[String]]()
    var row = [String]()
    var field = ""
    var quoted = false
    var closed = false
    func finishField() {
      row.append(field)
      field = ""
      closed = false
    }
    func finishRow() {
      finishField()
      if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
      row = []
    }
    for ch in text {
      if ch == "\"" {
        if quoted {
          quoted = false
          closed = true
        } else if closed {
          quoted = true
          closed = false
          field.append(ch)
        } else if field.isEmpty {
          quoted = true
        } else {
          throw TransferError("Unexpected quotes in row \(rows.count+1).")
        }
      } else if quoted {
        field.append(ch)
      } else if ch == delimiter {
        finishField()
      } else if ch.isNewline {
        finishRow()
      } else if closed {
        if !ch.isWhitespace {
          throw TransferError("Check the field after the quote in row \(rows.count+1).")
        }
      } else {
        field.append(ch)
      }
    }
    guard !quoted else { throw TransferError("A quoted field is missing its closing quote.") }
    finishRow()
    return rows
  }

  static func parse(_ text: String, library: [Exercise]) throws -> SetlinePack {
    let rows = try records(text)
    guard let header = rows.first, rows.count > 1 else {
      throw TransferError("A header and at least one row are required.")
    }
    let keys = header.map { $0.matchKey }
    guard Set(keys).count == keys.count else {
      throw TransferError("Please remove duplicate column names.")
    }
    let hevy = keys.contains("exercise title") && keys.contains("start time")
    let workout =
      hevy || keys.contains("date") || keys.contains("start") || keys.contains("start time")
    if !workout && (keys.contains("reps") || keys.contains("workout") || keys.contains("rpe")) {
      throw TransferError("Add a Date column with a day like 2026-03-14 for each workout.")
    }
    guard hevy || keys.contains("exercise") || keys.contains("name") else {
      throw TransferError("Use an exercise library CSV or a Setline or Hevy workout CSV.")
    }
    var builder = CSVBuilder(library: library)
    for (index, row) in rows.dropFirst().enumerated() {
      guard keys.count == row.count else {
        throw TransferError("Row \(index+2) has \(row.count) columns. Expected \(keys.count).")
      }
      var values = Dictionary(uniqueKeysWithValues: zip(keys, row))
      if !hevy {
        for (key, value) in values where value.first == "'" {
          let raw = String(value.dropFirst())
          if let lead = raw.nonBlank?.first, "=+-@'".contains(lead) { values[key] = raw }
        }
      }
      do { try builder.add(values, workout: workout, hevy: hevy) } catch {
        throw TransferError("Row \(index+2) · " + error.localizedDescription)
      }
    }
    for i in builder.pack.workouts.indices {
      builder.pack.workouts[i].blocks.clearOrphanedLinks()
    }
    if hevy { builder.pack.extractTemplates() }
    return builder.pack
  }
}

/// Common validation and exercise resolution for spreadsheets and chat logs.
struct CSVBuilder {
  var pack = SetlinePack()
  var lookup = [String: Exercise]()
  var used = Set<String>()
  var sessions = [String: Int]()
  private var supersetIDs = [Int: [String: UUID]]()
  private var explicitBlocks = [Int: [UUID: Int]]()
  private var hevyRounds = [UUID: [String: Int]]()
  var dates = [String: Date]()
  let dateFormats: [DateFormatter] = [
    "d MMM yyyy, HH:mm", "d MMM yyyy, HH:mm:ss", "MMM d, yyyy, h:mm a", "yyyy-MM-dd HH:mm:ss",
  ].map {
    let parser = DateFormatter()
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.dateFormat = $0
    return parser
  }
  init(library: [Exercise]) {
    for e in library {
      for alias in e.aliases where lookup[alias.matchKey] == nil { lookup[alias.matchKey] = e }
    }
    for e in library {
      lookup[e.name.matchKey] = e
      lookup[e.id] = e
    }
  }
  mutating func date(_ text: String) throws -> Date {
    if let saved = dates[text] { return saved }
    if text.count == 10
      || ((text.count == 16 || text.count == 19) && text.prefix(10).contains("-")
        && [" ", "T"].contains(String(text.dropFirst(10).prefix(1))))
    {
      let found = try HistoryDate.local(String(text.prefix(10)), time: String(text.dropFirst(11)))
      dates[text] = found
      return found
    }
    let parsed = try? Date(text, strategy: .iso8601)
    if let found = parsed ?? dateFormats.lazy.compactMap({ $0.date(from: text) }).first {
      dates[text] = found
      return found
    }
    throw TransferError("Check the date and time.")
  }
  mutating func add(_ row: [String: String], workout: Bool, hevy: Bool) throws {
    func field(_ keys: String...) -> String? {
      for k in keys { if let value = row[k]?.nonBlank { return value } }
      return nil
    }
    func notes(_ first: String?, extras: String) throws -> NoteList? {
      var list = [first].compactMap { $0 }
      if let raw = field(extras), !hevy {
        guard let rest = try? JSONDecoder().decode([String].self, from: Data(raw.utf8)) else {
          throw TransferError("Check the additional notes in \(extras).")
        }
        list += rest
      }
      return NoteList(list).nonBlank
    }
    func number(_ value: String?) throws -> Double {
      guard let value else { return 0 }
      guard let x = Double(value), x.isFinite, (0...9_999_999).contains(x) else {
        throw TransferError("Check the numeric fields.")
      }
      return x
    }
    func uuid(_ key: String) throws -> UUID? {
      guard let text = field(key) else { return nil }
      guard let id = UUID(uuidString: text) else { throw TransferError("Invalid \(key).") }
      return id
    }
    guard let title = field("exercise title", "exercise", "name") else {
      throw TransferError("Missing exercise name.")
    }
    let id = field("exercise id", "id")
    let suppliedUnit = try Unit.imported(field("unit", "weight unit"))
    let pounds = field("weight lbs", "weight lb", "lb", "lbs")
    let kilos = field("kg", "weight kg")
    let raw = field("weight")
    if raw != nil && suppliedUnit == nil {
      throw TransferError("Include a Unit of lb or kg when using Weight.")
    }
    guard [raw, kilos, pounds].compactMap({ $0 }).count <= 1 else {
      throw TransferError("Use only one weight column per set.")
    }
    let unit = suppliedUnit ?? (pounds != nil || (hevy && row["weight lbs"] != nil) ? .lb : .kg)
    let weightUnit: Unit = pounds != nil ? .lb : kilos != nil ? .kg : unit
    let kg = weightUnit.kilos(try number(kilos ?? pounds ?? raw))
    let reps = try number(field("reps"))
    let seconds = try number(field("duration seconds", "seconds"))
    let meters =
      try number(field("meters", "distance km", "distance miles"))
      * (field("meters") != nil ? 1 : field("distance km") != nil ? 1000 : 1609.344)
    let explicit = field("track", "exercise type", "metric")
    var mode: Metric?
    if let explicit {
      mode = Metric.allCases.first {
        $0.title.matchKey == explicit.matchKey || $0.rawValue.matchKey == explicit.matchKey
      }
      if mode == nil { throw TransferError("Unknown tracking mode “\(explicit)”.") }
    }
    let hasLoad =
      kg > 0 || field("weight kg", "weight lbs", "weight", "weight lb", "lb", "lbs") != nil
    let inferred: Metric =
      meters > 0
      ? (seconds > 0 ? .distanceTime : .weightDistance)
      : seconds > 0 ? (hasLoad ? .weightTime : .time) : hasLoad || !workout ? .weightReps : .reps
    let known =
      id.flatMap { lookup[$0] } ?? lookup[title.matchKey]
      ?? Exercise.foreignID(title).flatMap { lookup[$0] }
    var exercise = known ?? Exercise.fromTitle(title, metric: mode ?? inferred)
    if let id { exercise.id = id }
    if !workout || field("exercise id") != nil { exercise.name = title }
    let category = field("category") ?? exercise.category
    guard let group = Exercise.groups.first(where: { $0.matchKey == category.matchKey }) else {
      throw TransferError("Category must be Push, Pull, Legs, Core or Conditioning.")
    }
    exercise.category = group
    exercise.target = field("target", "primary muscle", "primary muscle group") ?? exercise.target
    exercise.equipment = field("equipment", "equipment or setting") ?? exercise.equipment
    exercise.metric = mode ?? exercise.metric
    if kg > 0 && exercise.metric == .reps && mode == nil { exercise.metric = .weightReps }
    func repFlag(_ key: String) throws -> Bool? {
      guard !hevy, let marker = field(key) else { return nil }
      guard let perSide = Bool(marker.lowercased()), !perSide || exercise.metric.repsRequired else {
        throw TransferError("Use true or false for \(key). Only rep exercises can use true.")
      }
      return perSide
    }
    if !hevy, row["default reps per side"] != nil {
      exercise.perSideOverride = try repFlag("default reps per side")
    }
    if let rest = field("rest seconds") {
      guard let n = Int(rest), (0...3600).contains(n) else {
        throw TransferError("Invalid rest time.")
      }
      exercise.restSeconds = n
    }
    if let secondary = field("secondary", "other muscles") {
      exercise.secondary = secondary.components(separatedBy: CharacterSet(charactersIn: "|,"))
        .compactMap(\.nonBlank)
    }
    if let aliases = field("aliases") {
      exercise.aliases = aliases.components(separatedBy: CharacterSet(charactersIn: "|,"))
        .compactMap(\.nonBlank)
    }
    exercise.artwork = field("artwork") ?? exercise.artwork
    if used.insert(exercise.id).inserted {
      pack.exercises.append(exercise)
      lookup[title.matchKey] = exercise
      lookup[exercise.id] = exercise
    } else if !workout && lookup[exercise.id] != exercise {
      throw TransferError("Two rows disagree about the same exercise.")
    }
    guard workout else {
      pack.cues[exercise.id] = try notes(field("pinned cue", "notes"), extras: "more pinned cues")
      return
    }
    let name = field("workout", "title", "workout name") ?? "Workout"
    let start: Date
    if let day = field("date") {
      let time = field("time", "start time")
      start = try date(day + (time.map { " " + $0 } ?? ""))
    } else {
      start = try date(field("start", "start time") ?? "")
    }
    let end: Date
    if let explicit = field("end", "end time") {
      end = try date(explicit)
    } else {
      let minutes = try number(field("duration minutes", "workout minutes"))
      end = start.addingTimeInterval(minutes * 60)
    }
    guard end >= start else { throw TransferError("The workout ends before it starts.") }
    let workoutID = try uuid("workout id")
    let key = workoutID?.uuidString ?? (name + " " + start.ISO8601Format())
    let index = sessions[key] ?? pack.workouts.count
    if sessions[key] == nil {
      sessions[key] = index
      pack.workouts.append(
        Session(
          id: workoutID ?? UUID(), start: start, end: end, name: name, loggedUnit: unit,
          routineID: try uuid("routine id")))
    } else {
      guard pack.workouts[index].start == start && pack.workouts[index].name == name else {
        throw TransferError("One workout ID has different dates or names.")
      }
      if end != start {
        guard pack.workouts[index].end == start || pack.workouts[index].end == end else {
          throw TransferError("Two rows disagree about when this workout ended.")
        }
        pack.workouts[index].end = end
      }
    }
    if let note = field("description", "workout note", "workout notes", "session note") {
      if let saved = pack.workouts[index].note {
        if saved != note && !saved.components(separatedBy: "\n").contains(note) {
          pack.workouts[index].note = saved + "\n" + note
        }
      } else {
        pack.workouts[index].note = note
      }
    }
    // Hevy may reuse a group number in each workout. Setline files carry
    // the original UUID, which can also be shared with a saved routine.
    var superset: UUID?
    if let label = field("superset id"), !["null", "none"].contains(label.lowercased()) {
      if !hevy, let id = UUID(uuidString: label) {
        superset = id
      } else {
        superset = supersetIDs[index]?[label] ?? UUID()
        supersetIDs[index, default: [:]][label] = superset
      }
    }
    let blockID = try uuid("block id")
    let existing: Int?
    if let blockID {
      existing = explicitBlocks[index]?[blockID]
    } else if field("set index") == "0" || field("set") == "1" {
      existing = nil
    } else if hevy, let superset, let setIndex = field("set index").flatMap(Int.init), setIndex > 0
    {
      // Keep alternating rounds (A1, B1, A2, B2) in the original two blocks.
      existing = hevyRounds[superset]?[exercise.id]
    } else {
      let blocks = pack.workouts[index].blocks
      existing = blocks.last?.exercise.id == exercise.id ? blocks.indices.last : nil
    }
    let local = try notes(
      field("exercise notes", "exercise note", "notes", "note"), extras: "more exercise notes")
    let pinned = try notes(
      field("pinned cue", "pinned note", "pinned notes", "pinned exercise note"),
      extras: "more pinned cues")
    let b: Int
    if let existing {
      b = existing
      let same = pack.workouts[index].blocks[b]
      guard same.exercise.id == exercise.id else {
        throw TransferError("Conflicting exercises in one block.")
      }
      if let superset {
        guard same.supersetID == nil || same.supersetID == superset else {
          throw TransferError("Conflicting supersets in one exercise block.")
        }
        pack.workouts[index].blocks[b].supersetID = superset
      }
      if let local { pack.workouts[index].blocks[b].note = local.appendingTo(same.note) }
      if let pinned {
        pack.workouts[index].blocks[b].pinnedAtFinish = pinned.appendingTo(same.pinnedAtFinish)
      }
    } else {
      b = pack.workouts[index].blocks.count
      pack.workouts[index].blocks.append(
        Block(
          id: blockID ?? UUID(), exercise: exercise, sets: [],
          note: local, pinnedAtFinish: pinned, supersetID: superset))
    }
    // Only the Setline export uses this column as a display snapshot.
    // The kg column above always stores the actual load, including lb exercises.
    if !hevy, workoutID != nil, blockID != nil, row["kg"] != nil, row["unit"] != nil,
      let savedUnit = try Unit.imported(field("exercise unit"))
    {
      guard exercise.metric.weight else {
        throw TransferError("Only exercises with weights can have a weight unit.")
      }
      if let prior = pack.workouts[index].blocks[b].loggedWeightUnit, prior != savedUnit {
        throw TransferError("Conflicting weight units in one exercise block.")
      }
      pack.workouts[index].blocks[b].loggedWeightUnit = savedUnit
    }
    if let blockID { explicitBlocks[index, default: [:]][blockID] = b }
    if hevy, let superset { hevyRounds[superset, default: [:]][exercise.id] = b }
    if let note = field("set note", "set notes") {
      let position = pack.workouts[index].blocks[b].sets.count + 1
      let saved = pack.workouts[index].blocks[b].note
      pack.workouts[index].blocks[b].note = NoteList(["Set \(position) · " + note]).appendingTo(
        saved)
    }
    let kind =
      field("set type")?.matchKey.replacingOccurrences(of: " ", with: "")
      ?? (field("warmup") == "true" ? "warmup" : "normal")
    guard let style = SetType(rawValue: kind), reps.rounded() == reps else {
      throw TransferError("Invalid set type or rep count.")
    }
    var entry = Entry(
      kg: kg, reps: Int(reps), seconds: Int(seconds.rounded()), meters: meters, done: true)
    // Neither a matching exercise name nor a Hevy import implies per-side reps.
    entry.repsPerSide = try repFlag("reps per side")
    if kg == 0 && exercise.metric.weight && (hevy || raw != nil || kilos != nil || pounds != nil) {
      entry.zeroLoad = true
    }
    if let effort = field("rpe") { entry.rpe = try number(effort) }
    if field("target reps min", "target reps max") != nil {
      guard exercise.metric.repsRequired,
        let low = field("target reps min").flatMap(Int.init),
        let high = field("target reps max").flatMap(Int.init),
        RepRange(low: low, high: high).isValid
      else { throw TransferError("Check the minimum and maximum target reps.") }
      entry.repRange = RepRange(low: low, high: high)
    }
    entry.type = style
    guard entry.valid(for: exercise.metric) && entry.inRange else {
      throw TransferError("Check the values for “\(title)” and its tracking mode.")
    }
    pack.workouts[index].blocks[b].sets.append(entry)
  }
}

extension Exercise {
  static func foreignID(_ title: String) -> String? {
    let mapping = [
      "bench press barbell": "flat-barbell-bench-press",
      "bench press dumbbell": "flat-dumbbell-bench-press",
      "incline bench press barbell": "incline-barbell-bench-press-30",
      "incline bench press dumbbell": "incline-dumbbell-bench-press",
      "bicep curl dumbbell": "standing-dumbbell-biceps-curl",
      "bicep curl barbell": "standing-barbell-biceps-curl",
      "lat pulldown cable": "wide-grip-cable-lat-pulldown",
      "lateral raise machine": "seated-machine-lateral-raise",
      "lateral raise dumbbell": "standing-dumbbell-lateral-raise",
      "leg press machine": "45-sled-leg-press",
      "leg press horizontal machine": "horizontal-seated-leg-press",
      "glute kickback machine": "machine-glute-kickback",
      "seated leg curl machine": "seated-machine-leg-curl",
      "pull up": "overhand-bodyweight-pull-up",
      "glute bridge": "bodyweight-floor-glute-bridge",
      "romanian deadlift barbell": "barbell-romanian-deadlift",
      "seated cable row v grip cable": "close-grip-seated-cable-row",
      "seated calf raise": "seated-machine-calf-raise",
      "squat barbell": "high-bar-barbell-back-squat",
      "deadlift barbell": "conventional-barbell-deadlift",
      "triceps pushdown cable": "rope-cable-triceps-pushdown",
      "shoulder press dumbbell": "standing-dumbbell-shoulder-press",
    ]
    return mapping[title.matchKey]
  }

  static func fromTitle(_ title: String, metric: Metric) -> Exercise {
    let key = title.matchKey
    let equipment = ["Machine", "Cable", "Barbell", "Dumbbell", "Kettlebell", "Band"].first {
      key.contains($0.lowercased())
    }
    let guesses = [
      ("tricep", "Push", "Triceps"), ("bicep", "Pull", "Biceps"), ("chest", "Push", "Chest"),
      ("bench", "Push", "Chest"),
      ("row", "Pull", "Back"), ("leg", "Legs", "Legs"), ("squat", "Legs", "Quads"),
      ("calf", "Legs", "Calves"),
      ("shoulder", "Push", "Shoulders"), ("plank", "Core", "Abs"),
    ]
    let guess = guesses.first { key.contains($0.0) }
    let name = key == "triceps extension machine" ? "Seated Machine Triceps Extension" : title
    return Exercise(
      id: UUID().uuidString, name: name,
      category: guess?.1 ?? (metric.timeRequired ? "Conditioning" : "Push"),
      equipment: equipment == "Dumbbell"
        ? "Dumbbells" : equipment ?? (metric.weight ? "Other" : "Bodyweight"),
      target: guess?.2 ?? "Full body", metric: metric, aliases: name == title ? [] : [title])
  }
}

extension SetlinePack {
  /// Some CSV writers encode plans as workouts. Require both labels to
  /// avoid mistaking a normal workout titled "Template" for an unlogged plan.
  mutating func extractTemplates() {
    var history: [Session] = []
    let label = try? NSRegularExpression(
      pattern: #"(?i)^template\s*[-–—:]\s*(.+?)\s*[-–—:]\s*not completed$"#)
    let timer = try? NSRegularExpression(
      pattern: #"(?i)\brest\s*:\s*([0-9]+)\s*(?:s|sec|seconds)\b"#)
    func capture(_ expression: NSRegularExpression?, _ text: String) -> String? {
      guard
        let match = expression?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
        let range = Range(match.range(at: 1), in: text)
      else { return nil }
      return String(text[range]).nonBlank
    }
    for s in workouts.sorted(by: { $0.start > $1.start }) {
      guard let title = capture(label, s.name) else {
        history.append(s)
        continue
      }
      var template = Routine.from(s)
      template.name = title
      template.instructions = s.note
      for (i, b) in s.blocks.enumerated() {
        for j in template.blocks[i].sets.indices { template.blocks[i].sets[j].zeroLoad = nil }
        guard let note = b.note?.nonBlank else { continue }
        if cues[b.exercise.id] == nil { cues[b.exercise.id] = note }
        if let raw = capture(timer, note.texts.joined(separator: " ")), let rest = Int(raw),
          rest <= 3600
        {
          template.blocks[i].exercise.restSeconds = rest
          if let index = exercises.firstIndex(where: { $0.id == b.exercise.id }),
            exercises[index].restSeconds == nil
          {
            exercises[index].restSeconds = rest
          }
        }
      }
      routines.append(template)
    }
    routines.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    workouts = history
    for index in workouts.indices {
      let key = workouts[index].name.matchKey.split(separator: " ").filter { $0 != "routine" }
        .joined(separator: " ")
      workouts[index].routineID = routines.first { $0.name.matchKey == key }?.id
    }
  }
}
