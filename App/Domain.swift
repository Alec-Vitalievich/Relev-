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
    /// The hours of a day, or the days of a month. Quicker than comparing every date with the calendar.
    static func span(_ unit: Calendar.Component, _ date: Date) -> Range<Date> {
        let whole = calendar.dateInterval(of: unit, for: date)!
        return whole.start..<whole.end
    }
    static func label(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).day()) }
    static func same(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, inSameDayAs: b) }
}

extension Double {
    var tidy: String { tidy(in: .current) }
    /// Up to two decimals, with a comma where people write one.
    func tidy(in locale: Locale) -> String {
        var text = String(format: "%.2f", self)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return locale.decimalSeparator == "," ? text.replacingOccurrences(of: ".", with: ",") : text
    }
}

func counted(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }

enum Mass: String, Codable, CaseIterable {
    case kg, lb
    var factor: Double { self == .kg ? 1 : 1 / 0.45359237 }
    /// A weight typed in the other unit, as the nearest half here: 40 kg becomes 88 lb, not 88.18.
    /// A weight typed in this unit has at most two decimals, and stays as it is.
    func fitted(_ kg: Double) -> Double {
        let hundredths = kg * factor * 100
        guard kg > 0, abs(hundredths - hundredths.rounded()) > 0.000_1 else { return kg }
        return max(0.5, (kg * factor * 2).rounded() / 2) / factor
    }
    func display(_ kg: Double) -> String { (fitted(kg) * factor).tidy }
    func label(_ kg: Double) -> String { display(kg) + " " + rawValue }
    func parse(_ input: String, locale: Locale = .current) -> Double? {
        var text = input
        // "1,234" is a thousand in English and a decimal in German. "1,234.5" can only be a thousand.
        if let mark = locale.groupingSeparator, [".", ","].contains(mark),
           text.range(of: "^[1-9]\\\(mark)[0-9]{3}([.,][0-9]*)?$", options: .regularExpression) != nil {
            text = text.replacingOccurrences(of: mark, with: "")
        }
        guard let v = Double(text.replacingOccurrences(of: ",", with: ".")),
              v.isFinite, (0...2205).contains(v) else { return nil }
        return v / factor
    }
}

/// A moment to alert someone, while they train or when the phone is locked.
struct Bell: Equatable {
    var date: Date
    var title: String
    var text: String
    static func rest(_ end: Date?) -> [Bell] {
        end.map { [Bell(date: $0, title: "Rest complete", text: "Ready for your next set.")] } ?? []
    }
}

/// A timed exercise. It counts you in, then times each side with a pause to change over.
struct Hold: Equatable {
    enum Stage: Equatable { case ready, side(Int), change, done }
    /// When the first side starts.
    let start: Date
    let seconds: Int
    let sides: Int
    static let pause = 5

    /// Minutes on a machine or a walk start straight away.
    init(_ amount: Int, _ exercise: Exercise, now: Date = .now) {
        let minutes = exercise.measure == .min
        start = now.addingTimeInterval(minutes ? 0 : Double(Self.pause))
        seconds = amount * (minutes ? 60 : 1)
        sides = exercise.side ? 2 : 1
    }
    /// When each stage ends, in order.
    private var stages: [(stage: Stage, end: Date)] {
        let one = start.addingTimeInterval(Double(seconds))
        guard sides == 2 else { return [(.ready, start), (.side(1), one)] }
        let two = one.addingTimeInterval(Double(Self.pause))
        return [(.ready, start), (.side(1), one), (.change, two), (.side(2), two.addingTimeInterval(Double(seconds)))]
    }
    /// What to do now, and the seconds left of it.
    func now(_ date: Date) -> (stage: Stage, left: Int) {
        guard let part = stages.first(where: { $0.end > date }) else { return (.done, 0) }
        return (part.stage, Int(ceil(part.end.timeIntervalSince(date))))
    }
    var bells: [Bell] {
        stages.map { part in
            switch part.stage {
            case .ready: Bell(date: part.end, title: "Go", text: sides == 2 ? "Hold the first side." : "Hold.")
            case .side(1) where sides == 2: Bell(date: part.end, title: "Change sides", text: "The second side starts in \(Self.pause) seconds.")
            case .change: Bell(date: part.end, title: "Go", text: "Hold the second side.")
            default: Bell(date: part.end, title: "Time’s up", text: "Check off your set in Relevé.")
            }
        }
    }
}

/// A follow-along class at the barre: one move after another, at a set tempo.
struct BarreClass: Equatable {
    enum Length: String, CaseIterable, Identifiable {
        case short = "Short", full = "Full", double = "Two rounds"
        var id: Self { self }
        var minutes: Int { Int((BarreClass(self).length / 60).rounded()) }
    }
    struct Step: Equatable {
        var id: String
        /// Reps on each side, or seconds for a hold.
        var count: Int
        /// Seconds for each rep.
        var pace: Double
    }
    enum Stage: Equatable { case ready, side(Int), change }
    struct Part: Equatable {
        var step: Int
        var stage: Stage
        var seconds: Double
        var end: Double
    }
    let steps: [Step]
    let parts: [Part]
    var length: Double { parts.last?.end ?? 0 }

    /// Speed is for tests. At 10, a class runs ten times as fast.
    init(_ length: Length, speed: Double = 1) {
        let short = [
            Step(id: "first", count: 8, pace: 6), Step(id: "second", count: 8, pace: 6),
            Step(id: "front", count: 8, pace: 4), Step(id: "tendu", count: 8, pace: 4),
            Step(id: "rise", count: 10, pace: 5), Step(id: "hold", count: 20, pace: 1)
        ]
        let full = Array(short[0...3]) + [
            Step(id: "brush", count: 12, pace: 3), Step(id: "retire", count: 8, pace: 5),
            Step(id: "rise", count: 10, pace: 5), Step(id: "parallel", count: 10, pace: 5),
            Step(id: "balance", count: 30, pace: 1), Step(id: "hold", count: 20, pace: 1)
        ]
        let chosen = length == .short ? short : length == .full ? full : full + full
        var parts = [Part](), end = 0.0
        func add(_ step: Int, _ stage: Stage, _ seconds: Double) {
            end += seconds / speed
            parts.append(Part(step: step, stage: stage, seconds: seconds / speed, end: end))
        }
        for (i, step) in chosen.enumerated() {
            let work = Double(step.count) * step.pace
            add(i, .ready, 8)
            add(i, .side(1), work)
            if Catalog.byID[step.id]?.side == true {
                add(i, .change, 5)
                add(i, .side(2), work)
            }
        }
        steps = chosen
        self.parts = parts
    }
    func start(of step: Int) -> Double { parts.first { $0.step == step }.map { $0.end - $0.seconds } ?? 0 }
    func end(of step: Int) -> Double { parts.last { $0.step == step }?.end ?? 0 }
    func part(at time: Double) -> Part? { parts.first { $0.end > time } }
}

/// Someone taking a barre class. Pausing and skipping keep track of what was done.
struct ClassRun: Equatable {
    let plan: BarreClass
    let started: Date
    private var played = 0.0
    private var since: Date?
    private var missed: Set<Int> = []

    init(_ plan: BarreClass, now: Date = .now) {
        self.plan = plan
        started = now
        since = now
    }
    var paused: Bool { since == nil }
    func elapsed(_ now: Date) -> Double {
        min(plan.length, played + max(0, since.map { now.timeIntervalSince($0) } ?? 0))
    }
    func isOver(_ now: Date) -> Bool { elapsed(now) >= plan.length }

    mutating func pause(_ now: Date = .now) {
        played = elapsed(now)
        since = nil
    }
    mutating func resume(_ now: Date = .now) {
        if paused { since = now }
    }
    private mutating func jump(to time: Double, _ now: Date) {
        played = time
        if !paused { since = now }
    }
    /// Goes to the next move. The one on screen doesn’t count.
    mutating func skip(_ now: Date = .now) {
        guard let step = plan.part(at: elapsed(now))?.step else { return }
        missed.insert(step)
        jump(to: plan.end(of: step), now)
    }
    /// Goes to the start of this move, or to the move before when this one has only just begun.
    mutating func back(_ now: Date = .now) {
        let time = elapsed(now)
        guard let step = plan.part(at: time)?.step else { return }
        let target = time - plan.start(of: step) < 3 ? max(0, step - 1) : step
        for step in target...step { missed.remove(step) }
        jump(to: plan.start(of: target), now)
    }
    /// A sound at every change that is still to come.
    func bells(_ now: Date = .now) -> [Bell] {
        guard !paused else { return [] }
        let time = elapsed(now)
        return plan.parts.filter { $0.end > time }
            .map { Bell(date: now.addingTimeInterval($0.end - time), title: "Barre class", text: "Next move.") }
    }
    /// Which rep of how many, starting at 1, and whether the move is on its way out or back.
    func rep(_ now: Date) -> (number: Int, active: Bool)? {
        let time = elapsed(now)
        guard let part = plan.part(at: time), case .side = part.stage else { return nil }
        let step = plan.steps[part.step], into = 1 - (part.end - time) / part.seconds
        guard step.pace > 1 else { return (1, true) }
        let reps = max(0, into) * Double(step.count)
        return (min(step.count, Int(reps) + 1), reps.truncatingRemainder(dividingBy: 1) < 0.5)
    }

    /// The moves that were finished, ready for the log. Nil when there are none.
    func workout(_ now: Date = .now) -> Workout? {
        let time = elapsed(now)
        var order = [String](), done = [String: (count: Int, sets: Int)]()
        for (i, step) in plan.steps.enumerated() where !missed.contains(i) && plan.end(of: i) <= time + 0.001 {
            if done[step.id] == nil { order.append(step.id) }
            done[step.id] = (step.count, (done[step.id]?.sets ?? 0) + 1)
        }
        guard !order.isEmpty else { return nil }
        let moves = order.map { Move($0, done[$0]!.sets, done[$0]!.count, nil, 0) }
        var workout = Workout(routine: Routine(name: "Barre class", cover: "Barre", moves: moves), date: started, entries: moves.map {
            Entry(target: $0, sets: Array(repeating: LoggedSet(kg: nil, count: $0.low, done: true), count: $0.sets))
        })
        workout.finished = now
        workout.barre = true
        return workout
    }
}

/// The smallest increase in weight someone can make, saved in kilograms.
enum WeightStep {
    static let choices = [0.25, 0.5, 1, 1.25, 2, 2.5, 5, 10]
    private static let pounds = [0.25: 0.5, 0.5: 1, 1: 2.5, 1.25: 2.5, 2: 5, 2.5: 5, 5: 10, 10: 10]
    private static let kilograms = [0.25: 0.25, 0.5: 0.25, 1: 0.5, 1.25: 0.5, 2: 1, 2.5: 1, 5: 2.5, 10: 5]
    private static func choice(_ kg: Double, _ unit: Mass) -> Double? {
        choices.first { abs($0 - kg * unit.factor) < 0.001 }
    }
    /// A step chosen in the other unit, as the nearest usual one in this unit: 2.5 kg becomes 5 lb, not 5.51.
    static func fitted(_ kg: Double, to unit: Mass) -> Double {
        guard choice(kg, unit) == nil, let old = choice(kg, unit == .kg ? .lb : .kg) else { return kg }
        return (unit == .kg ? kilograms[old]! : pounds[old]!) / unit.factor
    }
}

/// The bar and the plate sizes someone trains with, in one unit.
struct BarSetup: Codable, Equatable {
    var weight: Double
    var plates: [Double]

    static let kg = BarSetup(weight: 20, plates: [25, 20, 15, 10, 5, 2.5, 1.25])
    static let lb = BarSetup(weight: 45, plates: [45, 35, 25, 10, 5, 2.5])

    static func bars(_ unit: Mass) -> [Double] {
        unit == .kg ? [5, 6, 7.5, 8, 10, 12, 12.5, 15, 20, 25] : [10, 15, 18, 20, 22, 25, 30, 33, 35, 44, 45, 55, 60]
    }
    static func sizes(_ unit: Mass) -> [Double] {
        unit == .kg ? [25, 20, 15, 10, 5, 2.5, 2, 1.5, 1.25, 1, 0.5, 0.25] : [55, 45, 35, 25, 15, 10, 5, 2.5, 1.25, 1, 0.5, 0.25]
    }
    mutating func set(_ plate: Double, owned: Bool) {
        plates.removeAll { $0 == plate }
        if owned { plates.append(plate) }
        plates.sort(by: >)
    }
    // Plates in quarter steps keep the sums in BarLoad small.
    var valid: Bool {
        weight > 0 && weight <= 200 && Set(plates).count == plates.count &&
        plates.allSatisfy { (0.25...100).contains($0) && ($0 * 4).rounded() == $0 * 4 }
    }
}

/// The fewest plates that make a weight, or the closest weight below it.
struct BarLoad: Equatable {
    var side: [Double]
    var total: Double
    var exact: Bool

    /// Everything is in the unit on screen. Returns nil when the weight is lighter than the bar.
    init?(_ weight: Double, bar: Double, plates: [Double]) {
        let limit = 0.0...5000.0
        guard limit.contains(weight), limit.contains(bar) else { return nil }
        // Whole hundredths, as shown on screen, drop the tiny errors left by converting kg and lb.
        func whole(_ value: Double) -> Int { Int((value * 100).rounded()) }
        let gap = whole(weight) - whole(bar)
        guard gap >= 0 else { return nil }
        let pairs = Set(plates.filter(limit.contains).map { 2 * whole($0) }).filter { $0 > 0 }.sorted(by: >)
        // Counting in the largest step shared by every pair keeps the table short.
        let step = pairs.reduce(0) { a, b in
            var (x, y) = (a, b)
            while y > 0 { (x, y) = (y, x % y) }
            return x
        }
        let sizes = pairs.map { $0 / step }
        let room = step > 0 ? gap / step : 0
        // The fewest pairs for each weight up to the gap. More than room means it can’t be made.
        var fewest = [0] + Array(repeating: room + 1, count: room)
        for weight in fewest.indices {
            for size in sizes where size <= weight {
                fewest[weight] = min(fewest[weight], fewest[weight - size] + 1)
            }
        }
        var left = fewest.lastIndex { $0 <= room } ?? 0
        let added = left * step
        var side = [Double]()
        for size in sizes {
            while left >= size && fewest[left - size] == fewest[left] - 1 {
                side.append(Double(size * step) / 200)
                left -= size
            }
        }
        self.side = side
        total = Double(whole(bar) + added) / 100
        exact = added == gap
    }

    /// For example “Each side: 20 + 5 + 1.25”. Three or more of a size are counted: “3 × 20”.
    var text: String {
        guard !side.isEmpty else { return "Just the bar" }
        let sizes = Set(side).sorted(by: >).map { size in
            let count = side.filter { $0 == size }.count
            return count > 2 ? "\(count) × \(size.tidy)" : Array(repeating: size.tidy, count: count).joined(separator: " + ")
        }
        return "Each side: " + sizes.joined(separator: " + ")
    }
}

enum Measure: String, Codable, CaseIterable {
    case reps, sec, min
    var step: Int { self == .reps ? 1 : 5 }
    var limit: Int { self == .sec ? 3600 : 300 }
    func amount(_ n: Int) -> String { self == .reps ? counted(n, "rep") : "\(n) \(rawValue)" }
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
    var superset: UUID?
    var transition: Int?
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
    var ordered: [Move] {
        var result = [Move]()
        var seen = Set<UUID>()
        for var move in moves where !move.finisher {
            if let group = move.superset {
                guard seen.insert(group).inserted else { continue }
                let members = moves.filter { !$0.finisher && $0.superset == group }
                if members.count > 1 { result += members; continue }
                move.superset = nil
                move.transition = nil
            }
            result.append(move)
        }
        return result + moves.filter(\.finisher)
    }

    func groupName(_ id: UUID) -> String {
        let groups = moves.compactMap(\.superset)
        return "Superset " + String(Set(groups.prefix { $0 != id }).count + 1)
    }

    mutating func link(_ first: String, with second: String) {
        guard let a = moves.first(where: { $0.id == first && !$0.finisher }),
              let b = moves.first(where: { $0.id == second && !$0.finisher }),
              first != second, b.superset == nil else { return }
        let group = a.superset ?? UUID()
        for i in moves.indices where moves[i].id == first || moves[i].id == second {
            moves[i].superset = group
            moves[i].rest = a.rest
            moves[i].transition = a.transition ?? 0
        }
        moves = ordered
    }

    mutating func setBreaks(for move: Move) {
        for i in moves.indices where moves[i].id == move.id || (move.superset != nil && moves[i].superset == move.superset) {
            moves[i].rest = move.rest
            moves[i].transition = move.transition
        }
    }
    static let shortLengths = [20, 30, 40]
    /// The shorter versions worth offering, in minutes.
    func shortLengths(in data: TrainingData) -> [Int] {
        let full = minutes(in: data)
        return Self.shortLengths.filter { $0 + 5 <= full && shortened(to: $0, in: data).minutes(in: data) <= $0 }
    }
    /// The same routine for a day with less time. It takes away sets first, then exercises for areas that
    /// something else still trains, starting from the end. Exercises in a superset stay together.
    func shortened(to limit: Int, in data: TrainingData) -> Routine {
        var short = self
        short.moves = ordered
        var fits: Bool { short.minutes(in: data) <= limit }
        /// Regular exercises, with each superset as one group.
        var groups: [[Move]] {
            short.moves.filter { !$0.finisher }.reduce(into: []) { all, move in
                if let set = move.superset, all.last?.last?.superset == set { all[all.count - 1].append(move) }
                else { all.append([move]) }
            }
        }
        func drop(_ group: [Move]) {
            let ids = Set(group.map(\.id))
            short.moves.removeAll { ids.contains($0.id) }
        }
        while !fits, short.rounds > 1 {
            let rounds = short.rounds - 1
            for i in short.moves.indices where short.moves[i].finisher { short.moves[i].sets = min(rounds, short.moves[i].sets) }
        }
        // One set less at a time, from the last exercise up, but never below two.
        while !fits, let most = groups.flatMap({ $0 }).map(\.sets).max(), most > 2 {
            for group in groups.reversed() where !fits {
                let ids = Set(group.map(\.id))
                for i in short.moves.indices where ids.contains(short.moves[i].id) && short.moves[i].sets == most { short.moves[i].sets -= 1 }
            }
        }
        while !fits, short.moves.filter(\.finisher).count > 2, let last = short.moves.last { drop([last]) }
        func area(_ move: Move) -> String { data.exercise(move.id).group }
        while !fits, let spare = groups.last(where: { group in
            let others = Set(groups.filter { $0 != group }.flatMap { $0 }.map(area))
            return group.allSatisfy { others.contains(area($0)) }
        }) { drop(spare) }
        while !fits, short.moves.contains(where: { !$0.finisher }), let last = short.moves.last, last.finisher { drop([last]) }
        while !fits, groups.count > 1, let last = groups.last { drop(last) }
        return short
    }
    func minutes(in data: TrainingData) -> Int {
        var seconds = 0
        var timed = Set<UUID>()
        for m in moves {
            let ex = data.exercise(m.id)
            let pace = ex.measure == .reps ? 3 : ex.measure == .sec ? 1 : 60
            let work = m.low * pace * (ex.side ? 2 : 1)
            seconds += work * m.sets + (m.finisher ? 10 : 40)
            if let group = m.superset {
                guard timed.insert(group).inserted else { continue }
                let sets = moves.filter { $0.superset == group }.map(\.sets)
                let rounds = sets.max() ?? 1
                seconds += (sets.reduce(0,+) - rounds) * (m.transition ?? 0) + (rounds - 1) * m.rest
            } else {
                seconds += m.rest * (m.sets - 1)
            }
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

    /// More weight wins. At the same weight, more reps or a longer hold wins.
    func beats(_ other: LoggedSet) -> Bool {
        let gain = (kg ?? 0) - (other.kg ?? 0)
        return abs(gain) < 0.001 ? count > other.count : gain > 0
    }
}

struct Entry: Codable, Equatable, Identifiable {
    var target: Move
    var sets: [LoggedSet]
    var effort = Effort.steady
    /// A shorter workout left out some of the usual sets.
    var short: Bool?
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

    var best: LoggedSet? { completed.max { $1.beats($0) } }

    mutating func applyLoad(_ weight: Double?, at set: Int) {
        let old = sets[set].kg
        sets[set].kg = weight
        // A first weight entry also fills untouched, upcoming sets.
        for i in sets.indices where i > set && !sets[i].done && sets[i].kg == old {
            sets[i].kg = weight
        }
    }

    /// Unchecks a set while its number is blank, and checks it again once a new number is typed.
    /// `unchecked` remembers that set for as long as someone keeps typing in the same box.
    mutating func recheck(_ set: Int, valid: Bool, unchecked: inout Int?) {
        if !valid && sets[set].done {
            sets[set].done = false
            unchecked = set
        } else if valid && unchecked == set {
            sets[set].done = true
            unchecked = nil
        }
    }

    /// Uses a starting weight chosen partway through a workout, before any set is checked.
    mutating func start(at weight: Double?) {
        guard let weight, completed.isEmpty else { return }
        for i in sets.indices { sets[i].kg = weight }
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
    var pausedRest: Int?
    /// When the latest set was checked while training. Older and filled-in workouts don’t have one.
    var finished: Date?
    /// A follow-along barre class. It counts for the calendar and streak, but not for targets or bests.
    var barre: Bool?

    static let mostSets = 15
    /// How long the workout took, or nil when it was put aside for hours.
    var minutes: Int? {
        guard let finished else { return nil }
        let taken = Int((finished.timeIntervalSince(date) / 60).rounded())
        return (1...300).contains(taken) ? taken : nil
    }
    /// The time given to a workout that is written down on a later day.
    static func noon(_ day: Date) -> Date {
        Day.calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }
    func filledIn(now: Date = .now) -> Bool { !Day.same(date, now) && date == Self.noon(date) }

    /// One more set of the exercise on screen, for this workout only.
    mutating func addSet() {
        guard entries[index].sets.count < Self.mostSets, var set = entries[index].sets.last else { return }
        set.done = false
        entries[index].sets.append(set)
        matchTargets()
    }
    var canRemoveSet: Bool { entries[index].sets.count > 1 && !entries[index].finished }
    /// Takes away the last set that isn’t checked.
    mutating func removeSet() {
        guard canRemoveSet, let set = entries[index].sets.lastIndex(where: { !$0.done }) else { return }
        entries[index].sets.remove(at: set)
        matchTargets()
    }
    private mutating func matchTargets() {
        entries[index].target.sets = entries[index].sets.count
        if let i = routine.moves.firstIndex(where: { $0.id == entries[index].id }) {
            routine.moves[i].sets = entries[index].sets.count
        }
    }
    /// Adds an exercise after the main sets, before any finishers, and goes to it.
    mutating func add(_ entry: Entry) {
        guard !entry.target.finisher, entry.target.superset == nil, !entries.contains(where: { $0.id == entry.id }) else { return }
        // The routine and the entries must keep the same order.
        routine.moves = routine.ordered
        let place = entries.firstIndex { $0.target.finisher } ?? entries.count
        routine.moves.insert(entry.target, at: place)
        entries.insert(entry, at: place)
        index = place
    }

    mutating func startRest(_ seconds: Int, now: Date = .now) {
        pausedRest = nil
        restEnd = seconds > 0 ? now.addingTimeInterval(Double(seconds)) : nil
    }
    func remaining(at now: Date) -> Int {
        pausedRest ?? max(0,Int(ceil(restEnd?.timeIntervalSince(now) ?? 0)))
    }
    mutating func adjustRest(_ delta: Int, now: Date = .now) {
        let seconds = min(3599,max(0,remaining(at:now) + delta))
        if pausedRest != nil && seconds > 0 { pausedRest = seconds }
        else { startRest(seconds,now:now) }
    }
    mutating func pauseOrResume(now: Date = .now) {
        if let pausedRest { startRest(pausedRest,now:now) }
        else if remaining(at:now) > 0 { pausedRest = remaining(at:now); restEnd = nil }
    }
    var groupNext: Int? {
        guard let group = entries[index].target.superset else { return nil }
        return firstInGroup(group)
    }
    private func firstInGroup(_ group: UUID) -> Int? {
        entries.indices.filter { entries[$0].target.superset == group && !entries[$0].finished }
            .min { entries[$0].completed.count < entries[$1].completed.count }
    }
    var breakAfterSet: Int {
        let current = entries[index]
        guard let next = groupNext, entries[next].completed.count < current.completed.count else { return current.target.rest }
        return current.target.transition ?? 0
    }
    var count: Int { entries.reduce(0) { $0 + $1.completed.count } }
    var total: Int { entries.reduce(0) { $0 + $1.sets.count } }

    // Strength work is sequential. Finishers alternate exercises each round.
    var nextIndex: Int? {
        if let i = entries.firstIndex(where: { !$0.target.finisher && !$0.finished }) {
            if let group = entries[i].target.superset { return firstInGroup(group) }
            return i
        }
        return entries.indices.filter { !entries[$0].finished }
            .min { entries[$0].completed.count < entries[$1].completed.count }
    }

    func saved() -> Workout {
        var w = self
        w.index = 0
        w.startRest(0)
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
    var kgBar = BarSetup.kg
    var lbBar = BarSetup.lb
    /// Someone’s own reminders for an exercise, such as a seat height.
    var memos: [String: String] = [:]

    /// The bar and plates for the unit in use.
    var bar: BarSetup {
        get { unit == .kg ? kgBar : lbBar }
        set { if unit == .kg { kgBar = newValue } else { lbBar = newValue } }
    }
    /// Keeps the weight steps to ones you can load after the unit changes.
    mutating func fitSteps() {
        increment = WeightStep.fitted(increment, to: unit)
        barIncrement = WeightStep.fitted(barIncrement, to: unit)
    }
    var library: [Exercise] { Catalog.all + extra }
    func exercise(_ id: String) -> Exercise {
        Catalog.byID[id] ?? extra.first(where: { $0.id == id }) ?? Catalog.unknown
    }
    func prescription(_ id: String) -> Move {
        routines.lazy.compactMap { $0.moves.first { $0.id == id } }.first ?? exercise(id).example
    }
    func planned(_ date: Date) -> [Routine] { routines.filter { $0.days.contains(Day.index(date)) } }
    func records(on date: Date) -> [Workout] {
        let day = Day.span(.day, date)
        return log.filter { day.contains($0.date) }
    }
    func records(inMonthOf date: Date) -> [Workout] {
        let month = Day.span(.month, date)
        return log.filter { month.contains($0.date) }
    }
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
            guard w.date <= before, w.id != excluding, w.barre != true,
                  let e = w.entries.first(where: { $0.id == id }), e.last != nil else { return nil }
            return (w.date, e)
        }
    }
    func setLabel(_ set: LoggedSet, _ exercise: Exercise) -> String {
        (set.kg.map { unit.label($0) + " × " } ?? "") + "\(set.count) \(exercise.unit)"
    }
    /// What to put on the bar for the next set, or nil if there is no barbell weight to load.
    func plates(for entry: Entry) -> String? {
        guard exercise(entry.id).gear == .bar, let i = entry.sets.firstIndex(where: { !$0.done }),
              let kg = entry.sets[i].kg else { return nil }
        // Name the set when the others use a different weight.
        let mixed = entry.sets.contains { $0.kg != kg }
        let name = mixed ? (entry.target.finisher ? "Round" : "Set") + " \(i + 1) · " : ""
        guard let load = BarLoad(unit.fitted(kg) * unit.factor, bar: bar.weight, plates: bar.plates) else {
            return name + "Lighter than your \(bar.weight.tidy) \(unit.rawValue) bar"
        }
        return name + (load.exact ? "" : "Closest: \(load.total.tidy) \(unit.rawValue) · ") + load.text
    }
    func best(_ id: String, before: Date = .distantFuture, excluding: UUID? = nil) -> (date: Date, set: LoggedSet)? {
        // The log runs from newest to oldest. A tie goes to the day you first reached it.
        history(id, before: before, excluding: excluding).reversed()
            .compactMap { record in record.entry.best.map { (date: record.date, set: $0) } }
            .reduce(nil) { top, next in
                guard let top else { return next }
                return next.set.beats(top.set) ? next : top
            }
    }
    /// The exercises in this workout that beat every earlier session. A first session sets the starting point.
    func newBests(in workout: Workout) -> Set<String> {
        guard workout.barre != true else { return [] }
        return Set(workout.entries.filter { entry in
            guard let set = entry.best,
                  let earlier = best(entry.id, before: workout.date, excluding: workout.id) else { return false }
            return set.beats(earlier.set)
        }.map(\.id))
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
            let seed = seeds[ex.id].map(unit.fitted) ?? (ex.gear == .optional ? 0 : nil)
            let hint = required ? "Start light. Pick a load you can control with two good reps left." :
                "Start at the lower end. Keep the movement smooth and comfortable."
            return Plan(kg: seed, count: move.low, reason: hint, stage: "First session")
        }
        let entry = recent.entry
        let load = last.kg.map(unit.fitted)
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
        if entry.short == true && entry.finished && entry.uniform && entry.completed.count < move.sets {
            return Plan(kg: load, count: base, reason: "Last time was a shorter workout. Carry on from the same place.", stage: "Carry on")
        }
        if !entry.finished || !entry.uniform || entry.completed.count < move.sets {
            return Plan(kg: load, count: move.low, reason: "Build up to all the planned sets at a consistent effort before increasing.", stage: "Repeat")
        }
        if lowest < move.high {
            let next = min(move.high, base + ex.measure.step)
            return Plan(kg: load, count: next, reason: "Keep the same effort. Add \(ex.measure.amount(next - base)) per set if comfortable.", stage: "Build \(ex.measure.rawValue)")
        }
        guard let w = load, w > 0 else {
            return Plan(kg: load, count: base, reason: "Stay at the top of your range and focus on smooth, controlled technique.", stage: "Maintain")
        }
        // A shorter workout doesn’t count toward more weight, and doesn’t undo the full one before it.
        let prior = history.dropFirst().first { $0.entry.short != true }
        let qualifies = entry.qualifies(for: move) && prior?.entry.qualifies(for: move) == true &&
            abs(unit.fitted(prior?.entry.last?.kg ?? 0) - w) < 0.001 &&
            !Day.same(recent.date, prior?.date ?? recent.date) &&
            !Day.same(recent.date, date) && Day.plus(21, prior?.date ?? .distantPast) >= recent.date
        if qualifies && increment <= w * 0.10 + 0.00001 {
            return Plan(kg: w + increment, count: move.low, reason: "Two easy sessions at the top of your range. Try adding \(unit.label(increment)) and restart at \(move.low) reps.", stage: "Add weight")
        }
        let why = qualifies ? "Your available increase is over 10%. Hold here or set a smaller weight step." : "Keep this load until two separate sessions reach the top of the range with two good reps left."
        return Plan(kg: w, count: base, reason: why, stage: "Hold weight")
    }

    /// Give a number of minutes for a shorter version. The weights and reps still come from the full routine.
    func begin(_ r: Routine, on date: Date = .now, minutes: Int? = nil) -> Workout {
        guard let minutes else { return Workout(routine: r, date: date, entries: r.ordered.map { entry($0, on: date) }) }
        let short = r.shortened(to: minutes, in: self)
        return Workout(routine: short, date: date, entries: short.ordered.map { move in
            let full = r.moves.first { $0.id == move.id } ?? move
            var entry = entry(full, on: date)
            guard move.sets < full.sets else { return entry }
            entry.target = move
            entry.sets = Array(entry.sets.prefix(move.sets))
            entry.short = true
            return entry
        })
    }
    /// The sets to start with, filled in with the suggested weight and reps.
    func entry(_ move: Move, on date: Date) -> Entry {
        let suggested = plan(move, before: date)
        return Entry(target: move, sets: Array(repeating: LoggedSet(kg: suggested.kg, count: suggested.count), count: move.sets))
    }
    /// An exercise added partway through a workout. It isn’t part of a superset or the finishers.
    func extraEntry(_ id: String, on date: Date) -> Entry {
        var move = prescription(id)
        move.superset = nil
        move.transition = nil
        move.finisher = false
        return entry(move, on: date)
    }

    /// True when a routine, a saved workout or the one in progress has this exercise.
    func uses(_ id: String) -> Bool {
        routines.contains { $0.moves.contains { $0.id == id } } ||
            (log + (draft.map { [$0] } ?? [])).contains { $0.entries.contains { $0.id == id } }
    }
    /// Saves changes to a custom exercise. How it is measured stays the same once it is in use, so saved sets keep their meaning.
    mutating func update(_ changed: Exercise) {
        guard let i = extra.firstIndex(where: { $0.id == changed.id }) else { return }
        var new = changed
        if uses(changed.id) {
            new.gear = extra[i].gear
            new.measure = extra[i].measure
            new.side = extra[i].side
        }
        extra[i] = new
    }
    /// Deletes a custom exercise that nothing uses.
    mutating func remove(_ id: String) {
        guard !uses(id) else { return }
        extra.removeAll { $0.id == id }
        seeds[id] = nil
        memos[id] = nil
    }
}

extension TrainingData {
    /// One reminder for each day with a routine, for the next four weeks. Days are planned in Routines.
    /// iOS can’t skip one day of a repeating reminder, so each day gets its own.
    func reminders(at minutes: Int, now: Date = .now) -> [Bell] {
        let trained = trained(on: now)
        return (0..<28).compactMap { n in
            let day = Day.plus(n, Day.start(now)), routines = planned(day)
            guard let first = routines.first, n > 0 || !trained,
                  let date = Day.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day), date > now else { return nil }
            guard routines.count == 1 else {
                return Bell(date: date, title: "\(routines.count) workouts today", text: routines.map(\.name).joined(separator: " · "))
            }
            return Bell(date: date, title: first.name + " today", text: "About \(first.minutes(in: self)) minutes." + (first.shortLengths(in: self).isEmpty ? "" : " Short on time? You can trim it on Today."))
        }
    }
    /// True once something was saved or started on this day.
    func trained(on day: Date) -> Bool {
        !records(on: day).isEmpty || draft.map { Day.same($0.date, day) } == true
    }
}

/// Which sessions the progress chart shows.
enum ChartSpan: String, CaseIterable {
    case recent = "Last 12", half = "6 months", year = "Year", all = "All"
}

/// One Monday to Sunday week of saved workouts.
struct WeekReview: Equatable {
    struct Area: Equatable { var name: String; var sets: Int }
    struct Best: Equatable { var id: String; var set: LoggedSet }
    var workouts = 0
    var sets = 0
    /// Weight times reps, in kilograms.
    var lifted = 0.0
    var areas: [Area] = []
    var bests: [Best] = []
}

extension TrainingData {
    /// Lighter sets that lead up to the first working set. They are only a suggestion and are never logged.
    func warmUps(for entry: Entry, in workout: Workout) -> [LoggedSet] {
        let ex = exercise(entry.id)
        guard ex.measure == .reps, ex.gear.weighted, ex.gear != .optional, !entry.target.finisher,
              entry.completed.isEmpty, let kg = entry.sets.first?.kg, kg >= 5 else { return [] }
        let goal = unit.fitted(kg) * unit.factor
        var steps: [(part: Double, reps: Int)] = kg < 10 ? [(0.5, 8)] : [(0.5, 8), (0.75, 4)]
        if ex.gear == .bar { steps = [(0, 8), (0.5, 6), (0.75, 3)] }
        let size = (ex.gear == .bar ? barIncrement : increment) * unit.factor
        var sets = [LoggedSet](), last = 0.0
        for step in steps {
            // Round down to a weight that can be loaded. A bar is never lighter than itself.
            let weight = ex.gear == .bar
                ? BarLoad(max(bar.weight, goal * step.part), bar: bar.weight, plates: bar.plates)?.total ?? 0
                : (goal * step.part / size + 0.0001).rounded(.down) * size
            // Leave out steps too close to the one before or to the working weight.
            guard weight > 0, weight - last >= goal * 0.12, weight <= goal * 0.9 else { continue }
            sets.append(LoggedSet(kg: weight / unit.factor, count: step.reps))
            last = weight
        }
        return worked(ex, before: entry, in: workout) ? sets.suffix(1) : sets
    }
    /// True when another weighted exercise for the same area already has a checked set.
    func worked(_ ex: Exercise, before entry: Entry, in workout: Workout) -> Bool {
        ex.group != "Custom" && workout.entries.contains { other in
            let earlier = exercise(other.id)
            return other.id != entry.id && earlier.group == ex.group && earlier.gear.weighted &&
                other.completed.contains { ($0.kg ?? 0) > 0 }
        }
    }
    /// The plates for a warm-up set, or nil when the exercise doesn’t use a bar.
    func plates(for set: LoggedSet, _ exercise: Exercise) -> String? {
        guard exercise.gear == .bar, let kg = set.kg else { return nil }
        return BarLoad(unit.fitted(kg) * unit.factor, bar: bar.weight, plates: bar.plates)?.text
    }

    /// Weight times reps for the checked sets, in kilograms.
    func lifted(in workout: Workout) -> Double {
        workout.entries.reduce(0) { sum, entry in
            let ex = exercise(entry.id)
            guard ex.measure == .reps, ex.gear.weighted else { return sum }
            // A pair is logged per hand, and a move for each side is logged once.
            let times = (ex.gear == .pair ? 2.0 : 1) * (ex.side ? 2 : 1)
            return sum + entry.completed.reduce(0) { $0 + ($1.kg ?? 0) * Double($1.count) } * times
        }
    }

    /// Everything saved in the week that contains this date.
    func review(_ date: Date) -> WeekReview {
        var week = WeekReview()
        var areas = [String: Int]()
        for workout in weekly(date) {
            week.workouts += 1
            for entry in workout.entries where entry.last != nil {
                let ex = exercise(entry.id), done = entry.completed
                week.sets += done.count
                areas[ex.group, default: 0] += done.count
            }
            week.lifted += lifted(in: workout)
            // The log runs from newest to oldest, so the first best found for an exercise is the highest.
            let new = newBests(in: workout)
            for entry in workout.entries where new.contains(entry.id) && !week.bests.contains(where: { $0.id == entry.id }) {
                if let set = entry.best { week.bests.append(.init(id: entry.id, set: set)) }
            }
        }
        week.areas = areas.map { .init(name: $0.key, sets: $0.value) }
            .sorted { ($1.sets, $0.name) < ($0.sets, $1.name) }
        return week
    }

    /// Sessions for the progress chart, oldest first. Months count back from the latest session, so a break never empties the chart.
    func sessions(_ id: String, _ span: ChartSpan) -> [(date: Date, entry: Entry)] {
        let all = history(id)
        guard let latest = all.first?.date else { return [] }
        let months = span == .half ? -6 : span == .year ? -12 : nil
        if let months, let from = Day.calendar.date(byAdding: .month, value: months, to: Day.start(latest)) {
            return all.filter { $0.date >= from }.reversed()
        }
        return (span == .recent ? Array(all.prefix(12)) : all).reversed()
    }
}

extension TrainingData {
    // Saves from older versions don’t have newer settings, so those fall back to their defaults.
    // Add every new property here. Make new properties in the nested types optional.
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        routines = try c.decode([Routine].self, forKey: .routines)
        extra = try c.decode([Exercise].self, forKey: .extra)
        log = try c.decode([Workout].self, forKey: .log)
        draft = try c.decodeIfPresent(Workout.self, forKey: .draft)
        try c.read(.unit, into: &unit)
        try c.read(.seeds, into: &seeds)
        try c.read(.increment, into: &increment)
        try c.read(.barIncrement, into: &barIncrement)
        try c.read(.autoRest, into: &autoRest)
        try c.read(.kgBar, into: &kgBar)
        try c.read(.lbBar, into: &lbBar)
        try c.read(.memos, into: &memos)
    }
}

extension KeyedDecodingContainer {
    /// Leaves the default in place when an older save doesn’t have the key.
    func read<T: Decodable>(_ key: Key, into value: inout T) throws {
        if let saved = try decodeIfPresent(T.self, forKey: key) { value = saved }
    }
}

extension TrainingData {
    // Validate references and array bounds before installing an imported log.
    var canRestore: Bool {
        let ids = Set(library.map(\.id))
        guard ids.count == library.count, increment > 0, barIncrement > 0,
              kgBar.valid, lbBar.valid,
              Set(routines.map(\.id)).count == routines.count,
              Set(log.map(\.id)).count == log.count,
              log.allSatisfy({ $0.count > 0 && $0.id != draft?.id && $0.date <= Day.plus(1,.now) }),
              seeds.allSatisfy({ ids.contains($0.key) && (0...2205).contains($0.value) }) else { return false }
        func valid(_ r: Routine) -> Bool {
            guard !r.moves.isEmpty, Set(r.moves.map(\.id)).count == r.moves.count,
                  r.days.allSatisfy({ (0..<7).contains($0) }), Catalog.covers.contains(r.cover) else { return false }
            return r.moves.allSatisfy { m in
                ids.contains(m.id) && (1...15).contains(m.sets) && m.low > 0 && m.low <= m.high &&
                m.high <= exercise(m.id).measure.limit && (0...3599).contains(m.rest) &&
                (0...3599).contains(m.transition ?? 0) && !(m.finisher && m.superset != nil)
            }
        }
        for w in log + (draft.map { [$0] } ?? []) {
            guard (0...3599).contains(w.pausedRest ?? 0), valid(w.routine), w.entries.indices.contains(w.index), w.entries.map(\.target) == w.routine.ordered else { return false }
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
