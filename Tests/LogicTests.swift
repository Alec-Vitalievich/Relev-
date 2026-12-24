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
    precondition(Mirror(reflecting:data).children.count == 9)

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

@main enum LogicTests {
    static func main() throws {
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
        precondition(abs(lb.parse("22,05")! - 10) < 0.01 && lb.display(10) == "22.05")
        precondition(lb.parse("-2") == nil && lb.parse("nan") == nil)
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
        print("Passed routine, circuit, load, history, unit, persistence, older save, streak and personal best checks.")
    }
}
