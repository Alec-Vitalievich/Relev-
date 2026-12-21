import Foundation

enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        c.firstWeekday = 2
        return c
    }
    static let labels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static func start(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    static func index(_ date: Date) -> Int { (calendar.component(.weekday, from: date) + 5) % 7 }
    static func plus(_ count: Int, _ date: Date) -> Date {
        calendar.date(byAdding: .day, value: count, to: date) ?? date
    }
    static func monday(_ date: Date) -> Date { plus(-index(date), start(date)) }
    static func month(_ date: Date) -> Date { calendar.dateInterval(of: .month, for: date)!.start }
    static func label(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).day()) }
    static func same(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, inSameDayAs: b) }
}

extension Double {
    var tidy: String {
        var text = String(format: "%.2f", self)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return text
    }
}

enum Mass: String, Codable, CaseIterable {
    case kg, lb
    var factor: Double { self == .kg ? 1 : 1 / 0.45359237 }
    func display(_ kg: Double) -> String { (kg * factor).tidy }
    func label(_ kg: Double) -> String { display(kg) + " " + rawValue }
    func parse(_ input: String) -> Double? {
        guard let v = Double(input.replacingOccurrences(of: ",", with: ".")),
              v.isFinite, (0...2205).contains(v) else { return nil }
        return v / factor
    }
}

enum Measure: String, Codable, CaseIterable {
    case reps, sec, min
    var step: Int { self == .reps ? 1 : 5 }
    var limit: Int { self == .sec ? 3600 : 300 }
}

enum Gear: String, Codable, CaseIterable {
    case body = "Bodyweight", one = "Dumbbell", pair = "Dumbbells", bar = "Barbell"
    case optional = "Optional weights", other = "Other weight", cardio = "Machine"
    var weighted: Bool { self != .body && self != .cardio }
    var hint: String {
        switch self {
        case .pair: "per hand"
        case .bar: "including the bar"
        case .one: "one dumbbell"
        case .optional: "total added · 0 for bodyweight"
        default: "total load"
        }
    }
}

struct Exercise: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var group: String
    var gear: Gear
    var measure: Measure
    var side: Bool
    var cues: [String]
    var picture: String
    var unit: String { measure.rawValue + (side ? " / side" : "") }
    var example: Move {
        switch measure {
        case .sec: Move(id, 2, 20, 30, 45)
        case .min: Move(id, 1, 15, 25, 0)
        case .reps: Move(id, 3, 8, 12, gear.weighted ? 90 : 45)
        }
    }
}

struct Move: Identifiable, Hashable, Codable {
    var id: String
    var sets: Int
    var low: Int
    var high: Int
    var rest: Int
    var finisher: Bool

    init(_ id: String, _ sets: Int, _ low: Int, _ high: Int? = nil, _ rest: Int = 60, finish: Bool = false) {
        self.id = id
        self.sets = sets
        self.low = low
        self.high = high ?? low
        self.rest = rest
        self.finisher = finish
    }
    var range: String { low == high ? "\(low)" : "\(low)–\(high)" }
    func target(_ exercise: Exercise) -> String { "\(sets) × \(range) \(exercise.unit)" }
}

struct Routine: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String = ""
    var cover: String = "Barre"
    var day: Int? = nil
    var days: Set<Int> = []
    var moves: [Move] = []

    var schedule: String { days.isEmpty ? "Any day" : days.sorted().map { Day.labels[$0] }.joined(separator: " · ") }
    var label: String { day.map { "Day \($0)" } ?? "My routine" }
    var rounds: Int { moves.filter(\.finisher).map(\.sets).max() ?? 0 }
    var ordered: [Move] { moves.filter { !$0.finisher } + moves.filter(\.finisher) }
    func minutes(in data: TrainingData) -> Int {
        var seconds = 0
        for m in moves {
            let ex = data.exercise(m.id)
            let pace = ex.measure == .reps ? 3 : ex.measure == .sec ? 1 : 60
            let work = m.low * pace * (ex.side ? 2 : 1)
            seconds += work * m.sets + m.rest * (m.sets - 1) + (m.finisher ? 10 : 40)
        }
        return max(1, Int(ceil(Double(seconds) / 60)))
    }
}

enum Effort: String, Codable, CaseIterable {
    case easy = "Easy", steady = "Steady", hard = "Hard"
}

struct LoggedSet: Codable, Equatable {
    var kg: Double?
    var count: Int
    var done = false
}

struct Entry: Codable, Equatable, Identifiable {
    var target: Move
    var sets: [LoggedSet]
    var effort = Effort.steady
    var id: String { target.id }
    var completed: [LoggedSet] { sets.filter(\.done) }
    var finished: Bool { completed.count == target.sets }
    var last: LoggedSet? { completed.last }
    var uniform: Bool {
        completed.allSatisfy { abs(($0.kg ?? 0) - (last?.kg ?? 0)) < 0.001 }
    }

    func qualifies(for move: Move) -> Bool {
        finished && uniform && effort == .easy && completed.count >= move.sets &&
        completed.allSatisfy { $0.count >= move.high }
    }

    mutating func applyLoad(_ weight: Double?, at set: Int) {
        let old = sets[set].kg
        sets[set].kg = weight
        // A first weight entry also fills untouched, upcoming sets.
        for i in sets.indices where i > set && !sets[i].done && sets[i].kg == old {
            sets[i].kg = weight
        }
    }
}

struct Workout: Identifiable, Codable, Equatable {
    var id = UUID()
    var routine: Routine
    var date: Date
    var entries: [Entry]
    var note = ""
    var index = 0
    var restEnd: Date?
    var count: Int { entries.reduce(0) { $0 + $1.completed.count } }
    var total: Int { entries.reduce(0) { $0 + $1.sets.count } }

    // Strength work is sequential. Finishers alternate exercises each round.
    var nextIndex: Int? {
        if let i = entries.firstIndex(where: { !$0.target.finisher && !$0.finished }) { return i }
        return entries.indices.filter { !entries[$0].finished }
            .min { entries[$0].completed.count < entries[$1].completed.count }
    }

    func saved() -> Workout {
        var w = self
        w.index = 0
        w.restEnd = nil
        return w
    }
}

struct Plan {
    var kg: Double?
    var count: Int
    var reason: String
    var stage: String
    func line(_ exercise: Exercise, _ unit: Mass) -> String {
        let load = kg.map { unit.label($0) + " · " } ?? ""
        return "\(load)\(count) \(exercise.unit)"
    }
}

struct TrainingData: Codable, Equatable {
    var routines: [Routine] = Catalog.routines
    var extra: [Exercise] = []
    var log: [Workout] = []
    var draft: Workout?
    var unit = Mass.kg
    var seeds: [String: Double] = [:]
    var increment = 1.0
    var barIncrement = 2.5
    var autoRest = true

    var library: [Exercise] { Catalog.all + extra }
    func exercise(_ id: String) -> Exercise {
        Catalog.byID[id] ?? extra.first(where: { $0.id == id }) ?? Catalog.unknown
    }
    func prescription(_ id: String) -> Move {
        routines.lazy.compactMap { $0.moves.first { $0.id == id } }.first ?? exercise(id).example
    }
    func planned(_ date: Date) -> [Routine] { routines.filter { $0.days.contains(Day.index(date)) } }
    func records(on date: Date) -> [Workout] { log.filter { Day.same($0.date, date) } }
    func weekly(_ date: Date) -> [Workout] {
        let from = Day.monday(date), until = Day.plus(7, from)
        return log.filter { $0.date >= from && $0.date < until }
    }
    func upcoming(_ today: Date) -> (Routine, Date)? {
        for d in 0...7 {
            let date = Day.plus(d, today)
            let done = records(on: date).map(\.routine.id)
            if let r = planned(date).first(where: { !done.contains($0.id) }) { return (r, date) }
        }
        return routines.first.map { ($0, today) }
    }
    func streak(_ today: Date) -> Int {
        let weeks = Set(log.map { Day.monday($0.date) })
        var cursor = Day.monday(today)
        if !weeks.contains(cursor) { cursor = Day.plus(-7, cursor) }
        var value = 0
        while weeks.contains(cursor) {
            value += 1
            cursor = Day.plus(-7, cursor)
        }
        return value
    }
    func history(_ id: String, before: Date = .distantFuture, excluding: UUID? = nil) -> [(date: Date, entry: Entry)] {
        log.compactMap { w in
            guard w.date <= before, w.id != excluding,
                  let e = w.entries.first(where: { $0.id == id }), e.last != nil else { return nil }
            return (w.date, e)
        }
    }
    mutating func save(_ workout: Workout) {
        guard workout.count > 0 else { return }
        log.removeAll { $0.id == workout.id }
        log.append(workout.saved())
        log.sort { $0.date > $1.date }
        if draft?.id == workout.id { draft = nil }
    }

    func plan(_ move: Move, before date: Date = .now, excluding: UUID? = nil) -> Plan {
        let ex = exercise(move.id)
        let history = history(move.id, before: date, excluding: excluding)
        let required = ex.gear.weighted && ex.gear != .optional
        guard let recent = history.first, let last = recent.entry.last else {
            let seed = seeds[ex.id] ?? (ex.gear == .optional ? 0 : nil)
            let hint = required ? "Start light. Pick a load you can control with two good reps left." :
                "Start at the lower end. Keep the movement smooth and comfortable."
            return Plan(kg: seed, count: move.low, reason: hint, stage: "First session")
        }
        let entry = recent.entry
        let load = last.kg
        let increment = ex.gear == .bar ? barIncrement : self.increment
        let lowest = entry.completed.map(\.count).min() ?? move.low
        let base = min(move.high, max(move.low, lowest))
        if Day.plus(21, Day.start(recent.date)) < Day.start(date) {
            return Plan(kg: load, count: move.low, reason: "After a break, treat your last load as a reference. Start lighter if needed.", stage: "Ease back in")
        }
        if entry.effort == .hard || lowest < move.low {
            if let w = load, w > increment && entry.uniform {
                return Plan(kg: w - increment, count: move.low, reason: "The last session felt hard or fell short. Try one lighter step.", stage: "Ease back")
            }
            return Plan(kg: load, count: move.low, reason: "Work at an easier pace or reduce the load. Keep control throughout.", stage: "Ease back")
        }
        if !entry.finished || !entry.uniform || entry.completed.count < move.sets {
            return Plan(kg: load, count: move.low, reason: "Build up to all the planned sets at a consistent effort before increasing.", stage: "Repeat")
        }
        if lowest < move.high {
            let next = min(move.high, base + ex.measure.step)
            return Plan(kg: load, count: next, reason: "Keep the same effort. Add \(next - base) \(ex.measure.rawValue) per set if comfortable.", stage: "Build \(ex.measure.rawValue)")
        }
        guard let w = load, w > 0 else {
            return Plan(kg: load, count: base, reason: "Stay at the top of your range and focus on smooth, controlled technique.", stage: "Maintain")
        }
        let prior = history.dropFirst().first
        let qualifies = entry.qualifies(for: move) && prior?.entry.qualifies(for: move) == true &&
            abs((prior?.entry.last?.kg ?? 0) - w) < 0.001 &&
            !Day.same(recent.date, prior?.date ?? recent.date) &&
            !Day.same(recent.date, date) && Day.plus(21, prior?.date ?? .distantPast) >= recent.date
        if qualifies && increment <= w * 0.10 + 0.00001 {
            return Plan(kg: w + increment, count: move.low, reason: "Two easy sessions at the top of your range. Try adding \(unit.label(increment)) and restart at \(move.low) reps.", stage: "Add weight")
        }
        let why = qualifies ? "Your available increase is over 10%. Hold here or set a smaller weight step." : "Keep this load until two separate sessions reach the top of the range with two good reps left."
        return Plan(kg: w, count: base, reason: why, stage: "Hold weight")
    }

    func begin(_ r: Routine, on date: Date = .now) -> Workout {
        let entries = r.ordered.map { m in
            let suggested = plan(m, before: date)
            let set = LoggedSet(kg: suggested.kg, count: suggested.count)
            return Entry(target: m, sets: Array(repeating: set, count: m.sets))
        }
        return Workout(routine: r, date: date, entries: entries)
    }
}

extension TrainingData {
    // Validate references and array bounds before installing an imported log.
    var canRestore: Bool {
        let ids = Set(library.map(\.id))
        guard ids.count == library.count, increment > 0, barIncrement > 0,
              Set(routines.map(\.id)).count == routines.count,
              Set(log.map(\.id)).count == log.count,
              log.allSatisfy({ $0.count > 0 && $0.id != draft?.id && $0.date <= Day.plus(1,.now) }),
              seeds.allSatisfy({ ids.contains($0.key) && (0...2205).contains($0.value) }) else { return false }
        func valid(_ r: Routine) -> Bool {
            guard !r.moves.isEmpty, Set(r.moves.map(\.id)).count == r.moves.count,
                  r.days.allSatisfy({ (0..<7).contains($0) }), Catalog.covers.contains(r.cover) else { return false }
            return r.moves.allSatisfy { m in
                ids.contains(m.id) && (1...15).contains(m.sets) && m.low > 0 && m.low <= m.high &&
                m.high <= exercise(m.id).measure.limit && (0...300).contains(m.rest)
            }
        }
        for w in log + (draft.map { [$0] } ?? []) {
            guard valid(w.routine), w.entries.indices.contains(w.index), w.entries.map(\.target) == w.routine.ordered else { return false }
            for e in w.entries {
                guard e.sets.count == e.target.sets else { return false }
                for s in e.sets {
                    guard (0...9999).contains(s.count), (0...2205).contains(s.kg ?? 0) else { return false }
                    if s.done && (s.count == 0 || (exercise(e.id).gear.weighted && s.kg == nil)) { return false }
                }
            }
        }
        return routines.allSatisfy(valid)
    }
}
