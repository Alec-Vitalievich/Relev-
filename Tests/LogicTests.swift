import Foundation

/// Opens a save written by Relevé 1.1.0. Add a file for each release that changes the saved data.
func checkSaves() throws {
    let file = URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Saves/1.1.0.json")
    let old = try Data(contentsOf:file)
    let data = try JSONDecoder().decode(TrainingData.self,from:old)
    precondition(data.canRestore && data.routines[0].name == "Mat work" && data.extra.count == 1)
    precondition(data.log[0].entries[0].last?.kg == 12.5 && data.log[0].note == "Felt good" && data.draft?.pausedRest == 42)
    precondition(data.unit == .lb && data.seeds == ["goblet":10] && data.increment == 2 && data.barIncrement == 5 && !data.autoRest)
    // Every property must be read back, so a new one has to be added to init(from:).
    precondition(Mirror(reflecting:data).children.count == 12)
    precondition(data.kgBar == .kg && data.lbBar == .lb)
    let latest = try JSONDecoder().decode(TrainingData.self,from:Data(contentsOf:file.deletingLastPathComponent().appendingPathComponent("1.5.0.json")))
    precondition(latest.canRestore && latest.log == data.log && latest.bar == latest.lbBar)
    precondition(latest.kgBar == BarSetup(weight:15,plates:[20,10,5]) && latest.lbBar == BarSetup(weight:35,plates:[45,25,10,5,2.5,1.25]))
    precondition(latest.memos.isEmpty && latest.log[0].minutes == nil)
    let copy = try JSONDecoder().decode(TrainingData.self,from:JSONEncoder().encode(latest))
    precondition(copy == latest)
    let noted = try JSONDecoder().decode(TrainingData.self,from:Data(contentsOf:file.deletingLastPathComponent().appendingPathComponent("1.10.0.json")))
    precondition(noted.canRestore && noted.memos == ["goblet":"Rack pin 4"] && noted.log[0].minutes == 47)
    let again = try JSONDecoder().decode(TrainingData.self,from:JSONEncoder().encode(noted))
    precondition(again == noted)

    let json = try JSONSerialization.jsonObject(with:old) as! [String:Any]
    func open(without keys:String...) throws -> TrainingData {
        try JSONDecoder().decode(TrainingData.self,from:JSONSerialization.data(withJSONObject:json.filter { !keys.contains($0.key) }))
    }
    let missing = try open(without:"unit","seeds","increment","barIncrement","autoRest","draft")
    precondition(missing.log == data.log && missing.routines == data.routines)
    precondition(missing.unit == .kg && missing.increment == 1 && missing.barIncrement == 2.5 && missing.autoRest && missing.draft == nil)
    // A file without training records is not a Relevé save.
    precondition((try? open(without:"log")) == nil && (try? open(without:"routines")) == nil)
}

/// Every colour keeps its brightness, so the contrast that was checked for the rose look stays the same.
func checkLook() throws {
    let shades = [(0x412130, 0xFFF8F9), (0x826671, 0xFFF8F9), (0xC52E61, 0xFCE4EB), (0xFFFFFF, 0xC52E61), (0xFBEAF0, 0x1D1016), (0xCBABB8, 0x2B1922), (0xFF94B4, 0x472735)]
    var looks = AppLook.Theme.allCases.map { theme in
        var look = AppLook()
        look.theme = theme
        return look
    }
    for custom in [0xFFFF00, 0x00FF00, 0x0000FF, 0xFF0000, 0x000000, 0xFFFFFF, 0x808080] {
        var look = AppLook()
        look.theme = .custom
        look.custom = custom
        looks.append(look)
    }
    for look in looks {
        for (words, page) in shades {
            let before = Shade(words).contrast(Shade(page)), after = Shade(look.tint(words)).contrast(Shade(look.tint(page)))
            precondition(abs(after - before) / before < 0.05, "\(look.theme) \(String(words, radix: 16)) on \(String(page, radix: 16)): \(before) became \(after)")
        }
        let copy = try JSONDecoder().decode(AppLook.self, from: JSONEncoder().encode(look))
        precondition(copy == look)
    }
    precondition(AppLook().tint(0xC52E61) == 0xC52E61 && looks[1].tint(0xC52E61) != 0xC52E61)
    precondition(looks[1].tint(0xFFFFFF) == 0xFFFFFF && looks[1].tint(0) == 0)
    // Green stays green, unless green is the chosen colour.
    let sage = looks[AppLook.Theme.allCases.firstIndex(of: .sage)!]
    precondition(looks[1].tint(0x418573) == 0x418573 && sage.tint(0x418573) != 0x418573)
    let unknown = try JSONDecoder().decode(AppLook.self, from: Data(#"{"theme":"Neon","text":"Book","custom":-4}"#.utf8))
    precondition(unknown.theme == .original && unknown.text == .book && unknown.custom == nil && unknown.size == .standard)
}

func checkDancer() throws {
    for _ in 0..<200 {
        let one = Dancer.surprise()
        let copy = try JSONDecoder().decode(Dancer.self, from: JSONEncoder().encode(one))
        precondition(copy == one)
    }
    // A look from another version keeps what this one knows.
    let other = try JSONDecoder().decode(Dancer.self, from: Data(#"{"hair":"mohawk","skin":6042662,"face":9,"mouth":"cat"}"#.utf8))
    precondition(other.hair == .ballet && other.skin == 6042662 && other.face == 0 && other.mouth == .cat && other.tie == nil)
}

func checkPlates() {
    func load(_ weight: Double,_ setup: BarSetup = .kg) -> BarLoad? { BarLoad(weight,bar:setup.weight,plates:setup.plates) }
    precondition(load(72.5)?.side == [25,1.25] && load(72.5)?.exact == true && load(72.5)?.total == 72.5)
    precondition(load(72.5,BarSetup(weight:20,plates:[1.25,5,20]))?.text == "Each side: 20 + 5 + 1.25")
    precondition(load(20)?.text == "Just the bar" && load(20)?.exact == true)
    precondition(load(19.99) == nil && load(0) == nil && load(-5) == nil && load(.nan) == nil && load(.infinity) == nil)
    precondition(load(43.3)?.total == 42.5 && load(43.3)?.exact == false && load(43.3)?.side == [10,1.25])
    precondition(load(21)?.total == 20 && load(21)?.side == [] && load(21)?.exact == false)
    precondition(load(60,BarSetup(weight:20,plates:[]))?.total == 20)
    // Taking the largest plate first would miss these.
    precondition(BarLoad(80,bar:20,plates:[25,15])?.side == [15,15])
    precondition(BarLoad(80,bar:20,plates:[25,10,1.25])?.side == [10,10,10])
    precondition(BarLoad(76,bar:20,plates:[25,15])?.total == 70)
    precondition(load(220)?.text == "Each side: 4 × 25" && load(120)?.text == "Each side: 25 + 25")
    precondition(load(140,BarSetup(weight:20,plates:[15,5]))?.text == "Each side: 4 × 15")
    precondition(BarLoad(60,bar:20,plates:[0,-5,.nan,.infinity,20,20])?.side == [20])
    // Compare every small weight with a plain search.
    for plates in [[1.0,3,4],[2,5,7.5],[1.25,2,15],[0.25,0.5,10,25]] {
        for quarter in 0...160 {
            let side = Double(quarter) / 4
            var made: Set<Double> = [0], count = 0, reached: [Double:Int] = [0:0]
            while !made.isEmpty {
                count += 1
                made = Set(made.flatMap { sum in plates.map { sum + $0 } }.filter { $0 <= side && reached[$0] == nil })
                for sum in made { reached[sum] = count }
            }
            let best = reached.keys.max()!, found = BarLoad(20 + side * 2,bar:20,plates:plates)!
            precondition(found.total == 20 + best * 2 && found.exact == (best == side))
            precondition(found.side.count == reached[best] && found.side.reduce(0,+) == best && found.side == found.side.sorted(by:>))
        }
    }
    // Pounds are stored in kilograms. The conversion must not stop a weight from being made.
    for n in 0...864 {
        let pounds = 45 + 2.5 * Double(n)
        let saved = Mass.lb.parse(pounds.tidy)!
        let found = load(saved * Mass.lb.factor,.lb)!
        precondition(found.exact == (n % 2 == 0) && found.total == pounds - (n % 2 == 0 ? 0 : 2.5))
    }
    // The largest weights, with the finest plates a save may hold.
    let started = Date.now
    let fine = BarSetup(weight:20,plates:(1...30).map { Double($0) / 4 })
    precondition(fine.valid && load(2205)?.total == 2205 && load(2205,.lb)?.exact == true && load(2205 * Mass.lb.factor,fine) != nil)
    precondition(Date.now.timeIntervalSince(started) < 2)

    var data = TrainingData()
    precondition(data.exercise("rdl").gear == .bar && data.exercise("goblet").gear == .one)
    var entry = data.begin(Routine(name:"Bar",moves:[Move("rdl",3,8)])).entries[0]
    precondition(data.plates(for:entry) == nil)
    entry.applyLoad(62.5,at:0)
    precondition(data.plates(for:entry) == "Each side: 20 + 1.25")
    entry.sets[0].done = true
    entry.applyLoad(43.3,at:1)
    precondition(data.plates(for:entry) == "Set 2 · Closest: 42.5 kg · Each side: 10 + 1.25")
    entry.target.finisher = true
    entry.sets = Array(repeating:LoggedSet(kg:15,count:8),count:3)
    precondition(data.plates(for:entry) == "Lighter than your 20 kg bar")
    entry.sets[0].kg = 21
    precondition(data.plates(for:entry) == "Round 1 · Closest: 20 kg · Just the bar")
    for i in entry.sets.indices { entry.sets[i].done = true }
    precondition(data.plates(for:entry) == nil)
    entry.sets = [LoggedSet(kg:Mass.lb.parse("135"),count:8)]
    data.unit = .lb
    precondition(data.plates(for:entry) == "Each side: 45")
    // Each unit keeps its own bar and plates.
    data.bar.weight = 35
    data.bar.set(45,owned:false)
    precondition(data.lbBar == BarSetup(weight:35,plates:[35,25,10,5,2.5]) && data.kgBar == .kg && data.canRestore)
    precondition(data.plates(for:entry) == "Each side: 25 + 25")
    data.bar.set(45,owned:true)
    data.bar.set(45,owned:true)
    precondition(data.bar.plates == BarSetup.lb.plates)
    let dumbbell = data.begin(Routine(name:"Squat",moves:[Move("goblet",3,8)]))
    var held = dumbbell.entries[0]
    held.applyLoad(60,at:0)
    precondition(data.plates(for:held) == nil)
    for unit in Mass.allCases {
        precondition(BarSetup(weight:BarSetup.bars(unit)[0],plates:BarSetup.sizes(unit)).valid)
        let usual = unit == .kg ? BarSetup.kg : .lb
        precondition(BarSetup.bars(unit).contains(usual.weight) && Set(BarSetup.sizes(unit)).isSuperset(of:usual.plates))
    }
    for bad in [BarSetup(weight:0,plates:[20]),BarSetup(weight:500,plates:[]),BarSetup(weight:20,plates:[20,20]),BarSetup(weight:20,plates:[-5]),BarSetup(weight:20,plates:[0.01])] {
        var broken = data
        broken.kgBar = bad
        precondition(!broken.canRestore)
    }
    data.bar.plates = []
    precondition(data.canRestore)
}

/// Correcting a checked set, starting weights, and finding a day’s workouts.
func checkCorrections() {
    var entry = Entry(target:Move("goblet",3,8),sets:Array(repeating:LoggedSet(kg:20,count:8),count:3))
    entry.sets[0].done = true
    var unchecked: Int?
    // Clear “8” and type “9”: blank for a moment, then checked again.
    entry.sets[0].count = 0
    entry.recheck(0,valid:false,unchecked:&unchecked)
    precondition(!entry.sets[0].done && unchecked == 0)
    entry.sets[0].count = 9
    entry.recheck(0,valid:true,unchecked:&unchecked)
    precondition(entry.sets[0].done && unchecked == nil && entry.completed.map(\.count) == [9])
    // A set that wasn’t checked stays that way, and so does one left blank.
    entry.recheck(1,valid:false,unchecked:&unchecked)
    entry.recheck(1,valid:true,unchecked:&unchecked)
    precondition(!entry.sets[1].done && unchecked == nil)
    entry.recheck(0,valid:false,unchecked:&unchecked)
    unchecked = nil
    entry.recheck(0,valid:true,unchecked:&unchecked)
    precondition(!entry.sets[0].done)
    // A starting weight fills every set, but only before the first one is checked.
    entry.start(at:nil)
    precondition(entry.sets.allSatisfy { $0.kg == 20 })
    entry.start(at:12.5)
    precondition(entry.sets.allSatisfy { $0.kg == 12.5 })
    entry.sets[0].done = true
    entry.start(at:30)
    precondition(entry.sets.allSatisfy { $0.kg == 12.5 })

    // Days run from midnight to midnight, including the two that aren’t 24 hours long.
    var data = TrainingData()
    let move = Move("bug",1,8,12)
    let r = Routine(name:"Mat",moves:[move])
    func log(_ date: Date) {
        var w = data.begin(r,on:date)
        w.entries[0].sets[0].done = true
        data.save(w)
    }
    let c = Day.calendar
    let first = c.date(from:DateComponents(year:2024,month:1,day:1))!
    for day in 0..<366 {
        let start = Day.start(Day.plus(day,first)), end = Day.start(Day.plus(day+1,first))
        log(start)
        log(end.addingTimeInterval(-1))
    }
    for day in 0..<366 {
        let date = Day.plus(day,first)
        precondition(data.records(on:date) == data.log.filter { Day.same($0.date,date) } && data.records(on:date).count == 2)
    }
    precondition(data.records(inMonthOf:first).count == 62 && data.records(inMonthOf:Day.plus(40,first)).count == 58)
    precondition(data.records(on:Day.plus(-1,first)).isEmpty && data.records(on:Day.plus(366,first)).isEmpty)
    // One rep is singular.
    precondition(data.plan(Move("bug",1,8,20),before:Day.plus(366,first)).reason.contains("Add 1 rep per set"))
    precondition(Measure.reps.amount(2) == "2 reps" && Measure.sec.amount(5) == "5 sec" && Measure.min.amount(1) == "1 min")
}

/// Sets and exercises added or removed partway through a workout.
func checkSessionChanges() {
    var data = TrainingData()
    var w = data.begin(data.routines[0])
    func aligned() -> Bool { w.entries.map(\.target) == w.routine.ordered && w.entries.allSatisfy { $0.sets.count == $0.target.sets } }
    w.index = 1
    w.entries[1].applyLoad(20,at:0)
    w.entries[1].sets[2].done = true
    w.addSet()
    precondition(w.entries[1].sets.count == 4 && w.entries[1].sets[3] == LoggedSet(kg:20,count:8) && aligned())
    w.entries[1].sets[3].done = true
    // A checked set is never taken away.
    w.removeSet()
    w.removeSet()
    precondition(w.entries[1].sets.count == 2 && w.entries[1].finished && !w.canRemoveSet && aligned())
    w.removeSet()
    precondition(w.entries[1].sets.count == 2 && data.routines[0].moves[1].sets == 3)
    for _ in 0..<30 { w.addSet() }
    precondition(w.entries[1].sets.count == Workout.mostSets && aligned())
    // An added exercise goes before the finishers.
    w.add(data.extraEntry("curl",on:w.date))
    precondition(w.entries[w.index].id == "curl" && w.entries[w.index + 1].target.finisher && !w.entries[w.index - 1].target.finisher && aligned())
    let count = w.entries.count
    w.add(data.extraEntry("curl",on:w.date))
    precondition(w.entries.count == count)
    // A finisher or superset in another routine is added as a plain exercise.
    var paired = Routine(name:"Pair",moves:[Move("plank",2,30),Move("fly",3,8)])
    paired.link("plank",with:"fly")
    data.routines.append(paired)
    w.add(data.extraEntry("fly",on:w.date))
    w.add(data.extraEntry("clam",on:w.date))
    precondition(w.entries[w.index].id == "clam" && !w.entries[w.index].target.finisher && aligned())
    data.save(w)
    precondition(data.canRestore)
    var pair = data.begin(paired)
    pair.addSet()
    pair.add(data.extraEntry("curl",on:pair.date))
    precondition(pair.entries.map(\.target) == pair.routine.ordered && pair.entries.map(\.id) == ["plank","fly","curl"])
    pair.entries[0].sets[0].done = true
    data.save(pair)
    precondition(data.canRestore)

    let day = Day.plus(-3,.now)
    precondition(Workout(routine:paired,date:Workout.noon(day),entries:[]).filledIn())
    precondition(!Workout(routine:paired,date:Workout.noon(day).addingTimeInterval(1),entries:[]).filledIn())
    precondition(!Workout(routine:paired,date:Workout.noon(.now),entries:[]).filledIn())
    var timed = Workout(routine:paired,date:day,entries:[])
    precondition(timed.minutes == nil)
    timed.finished = day.addingTimeInterval(2710)
    precondition(timed.minutes == 45 && timed.saved().minutes == 45)
    timed.finished = day.addingTimeInterval(86400)
    precondition(timed.minutes == nil)

    let german = Locale(identifier:"de_DE"), english = Locale(identifier:"en_US")
    precondition(12.5.tidy(in:german) == "12,5" && 1.25.tidy(in:english) == "1.25" && 20.0.tidy(in:german) == "20")
    for n in 0...4000 {
        let weight = Double(n) / 4
        precondition(Mass.kg.parse(weight.tidy(in:german),locale:german) == weight)
        precondition(Mass.kg.parse(weight.tidy(in:english),locale:english) == weight)
    }
}

/// Timed exercises count you in and time both sides.
func checkHolds() {
    let data = TrainingData(), now = Date(timeIntervalSince1970:1_800_000_000)
    func at(_ hold: Hold,_ seconds: Double) -> String { "\(hold.now(now.addingTimeInterval(seconds)))" }
    func same(_ hold: Hold,_ seconds: Double,_ stage: Hold.Stage,_ left: Int) -> Bool {
        let now = hold.now(now.addingTimeInterval(seconds))
        return now.stage == stage && now.left == left
    }
    let side = Hold(20,data.exercise("side"),now:now)
    precondition(same(side,0,.ready,5) && same(side,5,.side(1),20) && same(side,24.5,.side(1),1), at(side,5))
    precondition(same(side,25,.change,5) && same(side,30,.side(2),20) && same(side,50,.done,0), at(side,30))
    precondition(side.bells.map { $0.date.timeIntervalSince(now) } == [5,25,30,50])
    precondition(side.bells.map(\.title) == ["Go","Change sides","Go","Time’s up"])
    let plank = Hold(30,data.exercise("plank"),now:now)
    precondition(same(plank,4,.ready,1) && same(plank,5,.side(1),30) && same(plank,35,.done,0) && plank.bells.map(\.title) == ["Go","Time’s up"])
    // Minutes start straight away.
    let walk = Hold(5,data.exercise("walk"),now:now)
    precondition(same(walk,0,.side(1),300) && same(walk,300,.done,0) && walk.bells.last!.date == now.addingTimeInterval(300))
    precondition(Bell.rest(nil).isEmpty && Bell.rest(now).count == 1)
}

/// Custom exercises can be changed, and deleted while nothing uses them.
func checkCustom() {
    var data = TrainingData()
    let made = Exercise(id:"mine",name:"Cable pul",group:"Custom",gear:.other,measure:.reps,side:false,cues:[],picture:"custom")
    data.extra = [made]
    data.seeds["mine"] = 10
    data.memos["mine"] = "Pin 4"
    var changed = made
    changed.name = "Cable pull"
    changed.gear = .body
    data.update(changed)
    precondition(data.exercise("mine") == changed)
    data.update(made)
    data.routines[0].moves.append(Move("mine",3,8))
    data.update(changed)
    // The name changes. The equipment can’t once a routine uses it.
    precondition(data.exercise("mine").name == "Cable pull" && data.exercise("mine").gear == .other)
    data.remove("mine")
    precondition(data.extra.count == 1 && data.canRestore)
    data.routines[0].moves.removeLast()
    data.remove("mine")
    precondition(data.extra.isEmpty && data.seeds.isEmpty && data.memos.isEmpty && data.canRestore)
}

/// A shorter workout keeps the routine, the order and the weight plan intact.
func checkShort() throws {
    var data = TrainingData()
    for routine in Catalog.routines {
        let before = routine
        precondition(routine.shortLengths(in:data) == Routine.shortLengths)
        for limit in Routine.shortLengths {
            let short = routine.shortened(to:limit,in:data)
            let ids = short.moves.map(\.id)
            precondition(short.minutes(in:data) <= limit && short.minutes(in:data) > limit - 8 && short.id == routine.id)
            precondition(ids == routine.ordered.map(\.id).filter(ids.contains) && short.moves.first?.id == routine.moves.first?.id)
            precondition(short.moves.allSatisfy { move in move.sets >= 1 && move.sets <= routine.moves.first { $0.id == move.id }!.sets })
            // Something for the legs, upper body and core stays in.
            let areas = Set(short.moves.map { data.exercise($0.id).group })
            precondition(areas.isSuperset(of:["Legs","Upper body","Core"]))
        }
        precondition(routine == before && routine.shortened(to:300,in:data).moves == routine.ordered)
    }
    // A superset stays whole or goes, and something is always left.
    var pair = Routine(name:"Pairs",moves:[Move("goblet",3,8),Move("row",3,8),Move("press",3,8),Move("bug",3,8),Move("rdl",3,8)])
    pair.link("row",with:"press")
    for limit in 1...40 {
        let short = pair.shortened(to:limit,in:data)
        precondition([0,2].contains(short.moves.filter { $0.superset != nil }.count) && !short.moves.isEmpty)
        precondition(Set(short.moves.filter { $0.superset != nil }.map(\.sets)).count < 2)
    }
    precondition(Routine(name:"Tiny",moves:[Move("bug",2,8)]).shortLengths(in:data).isEmpty)

    let lift = Move("goblet",3,8,10), day = Day.plus(-10,.now)
    let routine = Routine(name:"Lift",moves:[lift,Move("row",3,8),Move("press",3,8),Move("bug",3,8)])
    func train(_ days:Int,_ reps:Int,minutes:Int? = nil,_ effort:Effort = .easy) {
        var workout = data.begin(routine,on:Day.plus(days,day),minutes:minutes)
        workout.entries[0].sets = workout.entries[0].sets.map { _ in LoggedSet(kg:20,count:reps,done:true) }
        workout.entries[0].effort = effort
        data.save(workout)
    }
    train(0,9)
    precondition(data.log[0].entries[0].short == nil && data.plan(lift).count == 10)
    train(2,9,minutes:11,.steady)
    precondition(data.log[0].entries[0].short == true && data.log[0].entries[0].sets.count == 2 && data.log[0].entries[0].finished)
    precondition(data.plan(lift).stage == "Carry on" && data.plan(lift).count == 9 && data.plan(lift).kg == 20)
    // One full session at the top isn’t enough. Two are, even with a short one between them.
    train(4,10)
    precondition(data.plan(lift).stage == "Hold weight")
    train(5,10,minutes:11)
    precondition(data.plan(lift).kg == 20)
    train(6,10)
    precondition(data.plan(lift).kg == 21 && data.plan(lift).stage == "Add weight")
    train(7,10,minutes:11,.hard)
    precondition(data.plan(lift).kg == 19)
    data.draft = data.begin(routine,minutes:11)
    precondition(data.canRestore)
    let copy = try JSONDecoder().decode(TrainingData.self,from:JSONEncoder().encode(data))
    precondition(copy == data && copy.canRestore)
}

/// Reminders come on planned days only, and never on a day someone has already trained.
func checkReminders() {
    var data = TrainingData()
    // Monday 28 December 2026, nine in the morning.
    let monday = Day.calendar.date(from:DateComponents(year:2026,month:12,day:28,hour:9))!
    let all = data.reminders(at:17 * 60,now:monday)
    precondition(all.count == 12 && all[0].title == "Strength & Stability today" && all[0].text.hasPrefix("About 50 minutes"))
    precondition(all.allSatisfy { Day.calendar.component(.hour,from:$0.date) == 17 && [0,2,4].contains(Day.index($0.date)) })
    precondition(all.map(\.date) == all.map(\.date).sorted() && Day.same(all[0].date,monday) && all[1].title.hasPrefix("Control"))
    // Too late today, so the next one is Wednesday.
    precondition(Day.index(data.reminders(at:8 * 60 + 30,now:monday)[0].date) == 2)
    precondition(data.reminders(at:9 * 60,now:monday).count == 11)
    // A workout in progress or saved today is enough. Yesterday’s isn’t.
    data.draft = data.begin(data.routines[1],on:monday)
    precondition(data.trained(on:monday) && data.reminders(at:17 * 60,now:monday).count == 11)
    data.draft!.entries[0].sets[0].done = true
    data.save(data.draft!)
    precondition(data.draft == nil && data.reminders(at:17 * 60,now:monday).count == 11)
    precondition(Day.index(data.reminders(at:17 * 60,now:Day.plus(1,monday))[0].date) == 2)
    data.routines[1].days = [0,1]
    let pair = data.reminders(at:17 * 60,now:Day.plus(3,monday)).first { Day.index($0.date) == 0 }!
    precondition(pair.title == "2 workouts today" && pair.text == "Strength & Stability · Control & Posture")
    // Every day of the week still fits the limit.
    data.routines[0].days = Set(0..<7)
    precondition(data.reminders(at:0,now:monday).count == 27 && data.reminders(at:23 * 60 + 59,now:Day.plus(1,monday)).count == 28)
    for i in data.routines.indices { data.routines[i].days = [] }
    precondition(data.reminders(at:17 * 60,now:monday).isEmpty)
}

/// Weights typed in one unit read well in the other.
func checkUnits() {
    let kg = Mass.kg, lb = Mass.lb
    precondition(lb.display(40) == "88" && lb.display(60) == "132.5" && lb.display(0) == "0" && lb.display(0.1) == "0.5")
    precondition(kg.display(lb.parse("135")!) == "61" && kg.display(lb.parse("45")!) == "20.5")
    // Whatever someone typed stays exactly as it was in its own unit.
    for n in 1...20000 {
        let typed = Double(n) / 100
        precondition(kg.display(kg.parse(typed.tidy)!) == typed.tidy && lb.display(lb.parse(typed.tidy)!) == typed.tidy)
        for unit in Mass.allCases {
            let shown = unit.fitted(unit == .kg ? lb.parse(typed.tidy)! : typed)
            precondition(unit.fitted(shown) == shown && abs(shown - (unit == .kg ? lb.parse(typed.tidy)! : typed)) <= 0.2501 || typed < 1.2)
        }
    }
    var data = TrainingData()
    data.save({
        var w = data.begin(Routine(name:"Lift",moves:[Move("rdl",3,8,10)]),on:Day.plus(-2,.now))
        w.entries[0].sets = Array(repeating:LoggedSet(kg:60,count:8,done:true),count:3)
        return w
    }())
    let kept = data.log
    data.unit = .lb
    data.fitSteps()
    let next = data.begin(Routine(name:"Lift",moves:[Move("rdl",3,8,10)]))
    precondition(lb.display(next.entries[0].sets[0].kg!) == "132.5" && abs(next.entries[0].sets[0].kg! * lb.factor - 132.5) < 0.0001)
    data.unit = .kg
    data.fitSteps()
    precondition(data.log == kept && data.plan(Move("rdl",3,8,10)).kg == 60)
}

/// The follow-along barre class.
func checkBarre() throws {
    let zero = Date(timeIntervalSince1970:1_800_000_000)
    func at(_ s: Double) -> Date { zero.addingTimeInterval(s) }
    for length in BarreClass.Length.allCases {
        let plan = BarreClass(length)
        precondition(plan.steps.allSatisfy { Catalog.byID[$0.id]?.group == "Ballet" && $0.count > 0 && $0.pace > 0 })
        precondition(plan.steps.allSatisfy { ($0.pace == 1) == (Catalog.byID[$0.id]!.measure == .sec) })
        precondition(abs(plan.parts.reduce(0) { $0 + $1.seconds } - plan.length) < 0.001 && plan.parts.map(\.end) == plan.parts.map(\.end).sorted())
        // Watching it through logs every set, and the log stays valid.
        let run = ClassRun(plan,now:zero)
        precondition(!run.isOver(at(plan.length - 1)) && run.isOver(at(plan.length)))
        let made = run.workout(at(plan.length))!
        precondition(made.count == plan.steps.count && made.total == made.count && made.minutes == length.minutes && Set(made.entries.map(\.id)).count == made.entries.count)
        var data = TrainingData()
        data.save(made)
        let copy = try JSONDecoder().decode(TrainingData.self,from:JSONEncoder().encode(data))
        // The date is made up, so only the shape is checked here.
        precondition(copy == data && made.entries.map(\.target) == made.routine.ordered)
    }
    precondition(BarreClass.Length.allCases.map(\.minutes) == [6,11,23], "\(BarreClass.Length.allCases.map(\.minutes))")
    precondition(abs(BarreClass(.full,speed:10).length * 10 - BarreClass(.full).length) < 0.001)

    var run = ClassRun(BarreClass(.short),now:zero)
    precondition(run.rep(at(3)) == nil && run.rep(at(8.1))! == (1,true) && run.rep(at(12))! == (1,false) && run.rep(at(55.9))! == (8,false))
    precondition(run.workout(at(50)) == nil && run.workout(at(56))!.entries.map(\.id) == ["first"])
    precondition(run.bells(at(0)).count == run.plan.parts.count && run.bells(at(9)).first!.date == at(56))
    // Time stands still during a pause.
    run.pause(at(60))
    precondition(run.elapsed(at(500)) == 60 && run.bells(at(500)).isEmpty)
    run.resume(at(500))
    precondition(run.elapsed(at(510)) == 70)
    // A skipped move isn’t logged. Going back gives another chance.
    run.skip(at(510))
    precondition(run.elapsed(at(510)) == run.plan.start(of:2) && run.workout(at(510))!.entries.map(\.id) == ["first"])
    run.back(at(511))
    precondition(run.elapsed(at(511)) == run.plan.start(of:1) && run.workout(at(511 + 56))!.entries.map(\.id) == ["first","second"])
    run.back(at(531))
    precondition(run.elapsed(at(531)) == run.plan.start(of:1))
    run.pause(at(531))
    for _ in run.plan.steps { run.skip(at(531)) }
    precondition(run.isOver(at(531)) && run.workout(at(531))!.entries.map(\.id) == ["first"])
    var none = ClassRun(BarreClass(.short),now:zero)
    for _ in 0..<9 { none.skip(at(0)) }
    none.back(at(0))
    precondition(none.isOver(at(0)) && none.workout(at(0)) == nil)

    // A class counts for the calendar and streak, and leaves targets and bests alone.
    var data = TrainingData()
    let move = Move("first",2,8,12)
    data.save({
        var w = data.begin(Routine(name:"Ballet",moves:[move]),on:Day.plus(-1,.now))
        w.entries[0].sets = Array(repeating:LoggedSet(kg:nil,count:7,done:true),count:2)
        return w
    }())
    let before = data.plan(move).count
    var past = ClassRun(BarreClass(.short),now:Date.now.addingTimeInterval(-600))
    past.pause()
    data.save(past.workout()!)
    precondition(data.log.count == 2 && data.plan(move).count == before && data.history("first").count == 1 && data.newBests(in:data.log[0]).isEmpty)
    precondition(data.canRestore && data.review(.now).sets >= 6 && data.streak(.now) >= 1)
}

/// Suggested warm-up sets, the weekly summary and the longer progress chart.
func checkReview() {
    var data = TrainingData()
    func warm(_ id: String, _ kg: Double?, earlier: String? = nil) -> [String] {
        var moves = [Move(id,3,8)]
        if let earlier { moves.insert(Move(earlier,3,8),at:0) }
        var w = data.begin(Routine(name:"Lift",moves:moves))
        if earlier != nil { w.entries[0].applyLoad(20,at:0); w.entries[0].sets[0].done = true }
        let i = w.entries.count - 1
        w.entries[i].applyLoad(kg,at:0)
        return data.warmUps(for:w.entries[i],in:w).map { data.setLabel($0,data.exercise(id)) }
    }
    precondition(warm("rdl",60) == ["20 kg × 8 reps","30 kg × 6 reps","45 kg × 3 reps"])
    precondition(warm("rdl",62.5) == ["20 kg × 8 reps","30 kg × 6 reps","45 kg × 3 reps"])
    // Close to the bar there is less to build up to.
    precondition(warm("rdl",30) == ["20 kg × 8 reps"] && warm("rdl",20).isEmpty && warm("rdl",15).isEmpty)
    precondition(warm("goblet",20) == ["10 kg × 8 reps","15 kg × 4 reps"] && warm("goblet",8) == ["4 kg × 8 reps"])
    precondition(warm("goblet",4).isEmpty && warm("goblet",nil).isEmpty && warm("bug",nil).isEmpty && warm("reverse",20).isEmpty)
    // One set is enough once the same area has been trained.
    precondition(warm("rdl",60,earlier:"goblet") == ["45 kg × 3 reps"] && warm("press",20,earlier:"goblet").count == 2)
    data.unit = .lb
    data.fitSteps()
    precondition(warm("rdl",Mass.lb.parse("135")) == ["45 lb × 8 reps","65 lb × 6 reps","100 lb × 3 reps"])
    precondition(warm("goblet",Mass.lb.parse("35")) == ["17.5 lb × 8 reps","25 lb × 4 reps"])
    data = TrainingData()
    var set = data.begin(Routine(name:"Lift",moves:[Move("rdl",3,8)]))
    set.entries[0].applyLoad(60,at:0)
    precondition(data.plates(for:data.warmUps(for:set.entries[0],in:set)[1],data.exercise("rdl")) == "Each side: 5")
    set.entries[0].sets[0].done = true
    precondition(data.warmUps(for:set.entries[0],in:set).isEmpty)
    // Every suggestion climbs, stays under the working weight and can be loaded.
    for unit in Mass.allCases {
        data.unit = unit
        data.fitSteps()
        for id in ["rdl","goblet"] {
            for n in 1...400 {
                var w = data.begin(Routine(name:"Lift",moves:[Move(id,3,8)]))
                w.entries[0].applyLoad(Double(n) / unit.factor,at:0)
                let loads = data.warmUps(for:w.entries[0],in:w).map { $0.kg! * unit.factor }
                precondition(loads == loads.sorted() && Set(loads).count == loads.count && loads.allSatisfy { $0 > 0 && $0 < Double(n) })
                if id == "rdl" { precondition(loads.allSatisfy { BarLoad($0,bar:data.bar.weight,plates:data.bar.plates)?.exact == true }) }
            }
        }
    }

    data = TrainingData()
    let monday = Day.monday(Day.calendar.date(from:DateComponents(year:2026,month:3,day:18,hour:12))!)
    func save(_ day: Int, _ sets: [(String, Double?, Int)]) {
        var w = data.begin(Routine(name:"Mix",moves:sets.map { Move($0.0,2,8) }),on:Day.plus(day,monday).addingTimeInterval(3600))
        for i in sets.indices { w.entries[i].sets = Array(repeating:LoggedSet(kg:sets[i].1,count:sets[i].2,done:true),count:2) }
        data.save(w)
    }
    precondition(data.review(monday) == WeekReview())
    save(-1,[("goblet",20,8)])
    save(0,[("goblet",22,8),("bug",nil,8)])
    save(6,[("goblet",24,8),("press",10,8),("row",10,8)])
    save(7,[("goblet",30,8)])
    let week = data.review(Day.plus(3,monday))
    precondition(week.workouts == 2 && week.sets == 10)
    // Both hands of a pair and both sides count: 352 + 384 + 320 + 320.
    precondition(week.lifted == 1376)
    precondition(week.areas == [.init(name:"Legs",sets:4),.init(name:"Upper body",sets:4),.init(name:"Core",sets:2)])
    // The higher of two bests is listed once. A first session isn’t a best.
    precondition(week.bests == [.init(id:"goblet",set:LoggedSet(kg:24,count:8,done:true))])
    precondition(data.review(Day.plus(-1,monday)).workouts == 1 && data.review(Day.plus(7,monday)).lifted == 480)

    precondition(ChartSpan.allCases.allSatisfy { data.sessions("plank",$0).isEmpty })
    data.log = []
    for week in 0..<100 { save(-7 * week,[("goblet",Double(100 - week),8)]) }
    func count(_ span: ChartSpan) -> Int { data.sessions("goblet",span).count }
    precondition(count(.recent) == 12 && count(.half) == 26 && count(.year) == 53 && count(.all) == 100)
    for span in ChartSpan.allCases {
        let dates = data.sessions("goblet",span).map(\.date)
        precondition(dates == dates.sorted() && dates.last == data.log[0].date)
    }
}

@main enum LogicTests {
    static func main() throws {
        BackupTests.run()
        let now = Date.now, monday = Day.monday(now)
        var data = TrainingData()
        precondition(Catalog.byID.count == 49 && data.canRestore)
        precondition(data.routines.map { $0.moves.count } == [13,13,16])
        precondition(data.routines.map(\.rounds) == [2,1,2])
        for (day,r) in data.routines.enumerated() {
            precondition(data.planned(Day.plus(2*day,monday)) == [r])
            let ex = r.moves.map { data.exercise($0.id) }
            precondition(ex.allSatisfy { $0.picture != "custom" && $0.cues.count == 3 })
            var session = data.begin(r)
            let main = session.entries.filter { !$0.target.finisher }
            for i in main.indices {
                for j in session.entries[i].sets.indices {
                    precondition(session.nextIndex == i)
                    session.entries[i].sets[j].done = true
                }
            }
            for j in 0..<r.rounds {
                for i in main.count..<session.entries.count {
                    precondition(session.nextIndex == i)
                    session.entries[i].sets[j].done = true
                }
            }
            precondition(session.nextIndex == nil && session.count == session.total)
        }
        var paired = Routine(name:"Pairs",moves:[Move("bug",3,8),Move("bird",2,8),Move("side",2,20),Move("plank",1,30)])
        paired.link("bug",with:"side")
        paired.link("bird",with:"plank")
        precondition(paired.moves.map(\.id) == ["bug","side","bird","plank"])
        var timing = paired.moves[0]
        timing.transition = 7
        timing.rest = 412
        paired.setBreaks(for:timing)
        var pairSession = data.begin(paired)
        for (step,i) in [0,1,0,1,0,2,3,2].enumerated() {
            precondition(pairSession.nextIndex == i)
            pairSession.index = i
            let set = pairSession.entries[i].completed.count
            pairSession.entries[i].sets[set].done = true
            precondition(pairSession.breakAfterSet == [7,412,7,412,412,0,60,60][step])
        }
        precondition(pairSession.nextIndex == nil)
        pairSession.startRest(89,now:now)
        pairSession.pauseOrResume(now:now.addingTimeInterval(10))
        pairSession.adjustRest(15,now:now.addingTimeInterval(20))
        precondition(pairSession.pausedRest == 94)
        var pending = data
        pending.draft = pairSession
        let restored = try JSONDecoder().decode(TrainingData.self,from:JSONEncoder().encode(pending))
        precondition(restored == pending && restored.canRestore)
        pairSession.pauseOrResume(now:now)
        precondition(pairSession.remaining(at:now.addingTimeInterval(1)) == 93)
        pairSession.adjustRest(-120,now:now)
        precondition(pairSession.restEnd == nil && pairSession.pausedRest == nil)
        paired.moves.removeFirst()
        precondition(paired.ordered[0].superset == nil)
        let m = Move("goblet",3,8,10)
        let r = Routine(name:"Strength",moves:[m])
        func lifted(_ daysAgo: Int,_ reps: Int,_ kg: Double = 20,_ effort: Effort = .easy) -> Workout {
            var w = data.begin(r,on:Day.plus(-daysAgo,now))
            w.entries[0].effort = effort
            w.entries[0].sets = Array(repeating:LoggedSet(kg:kg,count:reps,done:true),count:m.sets)
            return w
        }
        precondition(data.plan(m).kg == nil)
        data.seeds["goblet"] = 10
        precondition(data.plan(m).kg == 10)
        let empty = data.begin(r)
        data.save(empty)
        precondition(data.log.isEmpty)
        data.save(lifted(14,8))
        precondition(data.plan(m).kg == 20 && data.plan(m).count == 9)
        data.save(lifted(10,10))
        precondition(data.plan(m).kg == 20)
        data.save(lifted(7,10))
        precondition(data.plan(m).kg == 21 && data.plan(m).count == 8)
        precondition(data.plan(m,before:Day.plus(-7,now)).kg == 20)
        data.increment = 2.5
        precondition(data.plan(m).kg == 20)
        data.increment = 1
        var partial = lifted(5,10)
        partial.entries[0].sets[2].done = false
        partial.entries[0].sets[2].kg = 50
        data.save(partial)
        precondition(data.plan(m).kg == 20 && data.plan(m).count == 8)
        let hard = lifted(3,8,20,.hard)
        data.save(hard)
        data.save(hard)
        precondition(data.log.count == 5 && data.plan(m).kg == 19)
        precondition(data.history("goblet",before:Day.plus(-11,now)).count == 1)
        precondition(data.history("goblet",excluding:hard.id).first?.entry.last?.kg == 20)
        let lb = Mass.lb
        precondition(abs(lb.parse("22,05")! - 10) < 0.01 && lb.display(10) == "22")
        precondition(lb.parse("-2") == nil && lb.parse("nan") == nil)
        let english = Locale(identifier:"en_US"), german = Locale(identifier:"de_DE")
        precondition(Mass.kg.parse("1,234",locale:english) == 1234 && abs(lb.parse("1,234",locale:english)! * lb.factor - 1234) < 0.001)
        precondition(abs(lb.parse("1,234.5",locale:english)! * lb.factor - 1234.5) < 0.001)
        precondition(Mass.kg.parse("1,234",locale:german) == 1.234 && Mass.kg.parse("32,5",locale:english) == 32.5 && Mass.kg.parse("1.234",locale:english) == 1.234)
        // Steps stay ones you can load when the unit changes, and your own choice is kept.
        var steps = TrainingData()
        steps.unit = .lb
        steps.fitSteps()
        precondition(lb.display(steps.increment) == "2.5" && lb.display(steps.barIncrement) == "5")
        steps.fitSteps()
        precondition(lb.display(steps.increment) == "2.5" && lb.display(steps.barIncrement) == "5")
        steps.barIncrement = 2.5 / lb.factor
        steps.fitSteps()
        precondition(lb.display(steps.barIncrement) == "2.5")
        for kg in WeightStep.choices {
            let pounds = WeightStep.fitted(kg,to:.lb) * lb.factor
            precondition(WeightStep.choices.contains { abs($0 - pounds) < 0.001 })
            precondition(WeightStep.choices.contains(WeightStep.fitted(pounds / lb.factor,to:.kg)))
        }
        let body = Move("side",2,20,40)
        var holds = data.begin(Routine(name:"Core",moves:[body]))
        holds.entries[0].sets = Array(repeating:LoggedSet(kg:nil,count:20,done:true),count:2)
        data.save(holds)
        precondition(data.plan(body).count == 25 && data.plan(body).kg == nil)
        data.draft = data.begin(r)
        data.draft!.entries[0].applyLoad(25,at:0)
        precondition(data.draft?.entries[0].sets.last?.kg == 25)
        let backup = try JSONEncoder().encode(data)
        let copy = try JSONDecoder().decode(TrainingData.self,from:backup)
        precondition(copy == data && copy.canRestore)
        data.draft?.index = 100
        precondition(!data.canRestore)
        data = TrainingData()
        data.save(lifted(14,9))
        data.save(lifted(7,9))
        precondition(data.streak(now) == 2)
        data.save(lifted(0,9))
        precondition(data.streak(now) == 3 && data.weekly(now).count == 1)
        precondition(data.streak(Day.plus(14,now)) == 0)
        data = TrainingData()
        data.save(lifted(20,8))
        precondition(data.newBests(in:data.log[0]).isEmpty && data.best("goblet")?.set.count == 8)
        data.save(lifted(15,10))
        data.save(lifted(10,6,22.5))
        data.save(lifted(5,12))
        data.save(lifted(2,6,22.5))
        // Newest first: a tie and lighter sets aren’t bests. More weight or more reps is.
        precondition(data.log.map { data.newBests(in:$0).count } == [0,0,1,1,0])
        precondition(data.best("goblet")!.set.kg == 22.5 && data.best("goblet")!.date == data.log[2].date)
        precondition(data.setLabel(data.best("goblet")!.set,data.exercise("goblet")) == "22.5 kg × 6 reps")
        precondition(data.best("goblet",before:Day.plus(-12,now))?.set.count == 10 && data.best("side") == nil)
        var unchecked = lifted(1,20,60)
        for i in unchecked.entries[0].sets.indices { unchecked.entries[0].sets[i].done = false }
        precondition(data.newBests(in:unchecked).isEmpty)
        data.save(holds)
        precondition(data.best("side")?.set.count == 20)
        try checkSaves()
        checkPlates()
        checkCorrections()
        checkReview()
        checkSessionChanges()
        checkHolds()
        checkCustom()
        checkUnits()
        try checkShort()
        checkReminders()
        try checkBarre()
        try checkLook()
        try checkDancer()
        print("Passed reminder, shorter workout, barre class, unit, session change, hold timer, custom exercise, warm-up, weekly summary, chart range, routine, circuit, load, history, unit, persistence, older save, streak, personal best, plate, correction and colour checks.")
    }
}
