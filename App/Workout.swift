import SwiftUI

struct WorkoutView: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    @State var session: Workout
    let editing: Bool
    @State private var breaks = false
    @State private var guide = false
    @State private var list = false
    @State private var review = false
    @State private var discard = false
    @State private var abandon = false
    @State private var hold: Hold?
    @State private var ended: Workout?
    @State private var closed = false
    @State private var swaps = false
    @State private var unchecked: Int?
    @AppStorage("warmUps") private var suggestWarmUps = true
    @State private var warmWeight: Double?
    @State private var warmed: [String: Set<Int>] = [:]
    @FocusState private var input: String?
    var current: Entry { session.entries[session.index] }
    var ex: Exercise { studio.data.exercise(current.id) }
    private var nextSet: Int? { current.sets.firstIndex(where: { !$0.done }) }
    private var next: Int? {
        let entries = session.entries
        if let partner = session.groupNext { return partner }
        if !current.target.finisher {
            if let later = entries.indices.first(where: { $0 > session.index && !entries[$0].finished }) {
                return later
            }
        }
        return entries.indices.filter { entries[$0].target.finisher && !entries[$0].finished }
            .min { entries[$0].completed.count < entries[$1].completed.count } ?? session.nextIndex
    }
    private var moveOn: Bool {
        if current.finished { return true }
        if let partner = session.groupNext { return partner != session.index }
        guard let next, current.target.finisher else { return false }
        return current.completed.count > session.entries[next].completed.count
    }
    private var canLog: Bool {
        guard let n = nextSet else { return true }
        let set = current.sets[n]
        return set.count > 0 && (!ex.gear.weighted || set.kg != nil)
    }
    private var actionTitle: String {
        if session.nextIndex == nil { return "Review workout" }
        if moveOn && !editing && current.target.superset != nil && session.groupNext != nil { return "Next in superset" }
        if moveOn || editing { return "Next exercise" }
        if !canLog {
            return ex.gear.weighted && nextSet.map { current.sets[$0].kg == nil } == true ? "Enter a weight" : "Enter \(ex.measure.rawValue)"
        }
        return current.target.finisher ? "Log round \((nextSet ?? 0)+1)" : "Log set \((nextSet ?? 0)+1)"
    }

    func mark(_ i: Int) {
        hideKeyboard()
        let wasDone = current.sets[i].done
        session.entries[session.index].sets[i].done.toggle()
        hold = nil
        let live = !editing && !session.filledIn()
        if !wasDone && live { session.finished = .now }
        // Nobody rests while writing down an earlier workout.
        if !wasDone && live && studio.data.autoRest && session.nextIndex != nil {
            session.startRest(session.breakAfterSet)
        } else { session.startRest(0) }
    }

    private var bells: [Bell] { hold?.bells ?? Bell.rest(session.restEnd) }

    var body: some View {
        Group {
            if let ended {
                FinishScreen(workout:ended) {
                    studio.openCalendar(ended.date)
                    dismiss()
                }
            } else { workout }
        }
        .onChange(of:bells,initial:true) { _, bells in
            if !editing && ended == nil { studio.alarm.set(bells) }
        }
        // Moving to another box ends the correction.
        .onChange(of:input) { _,_ in unchecked = nil }
        // Wait until typing ends, so the boxes don’t move while a weight is entered.
        .onChange(of:WarmUpSource(id:current.id,kg:current.sets.first?.kg,typing:input != nil),initial:true) { old,new in
            if !new.typing || old.id != new.id { warmWeight = new.kg }
        }
        .onChange(of:studio.data.seeds[ex.id]) { _,weight in
            // Only the guide can set a starting weight here. Otherwise the exercise changed.
            if guide && !editing { session.entries[session.index].start(at:weight) }
        }
        .onDisappear {
            // A rest keeps counting after you leave the workout. A timed exercise doesn’t.
            // Read the draft: by now a saved workout is in the log, so it can look like an edit.
            studio.alarm.set(Bell.rest(studio.data.draft?.restEnd))
        }
    }

    private var workout: some View {
        NavigationStack {
            VStack(spacing:0) {
                HStack {
                    Button { list = true } label: {
                        Label("\(session.index+1) of \(session.entries.count)",systemImage:"list.bullet")
                            .font(.subheadline.bold()).foregroundStyle(Color.berry)
                    }.accessibilityIdentifier("workoutList")
                    Spacer()
                    if !editing {
                        Button { breaks = true } label: {
                            Label("Rest",systemImage:"timer").font(.subheadline.bold()).foregroundStyle(Color.berry).padding(8).background(Color.blush,in:Capsule())
                        }.accessibilityIdentifier("restOptions")
                    }
                    Spacer()
                    Text("\(session.count) / \(session.total) sets").font(.subheadline.bold()).foregroundStyle(Color.muted)
                }.lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xxLarge).padding(.top,6)
                ProgressView(value:Double(session.count),total:Double(max(session.total,1))).padding(.vertical,10)
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            HStack(alignment:.center) {
                                VStack(alignment:.leading,spacing:4) {
                                    if let group = current.target.superset {
                                        Text(session.routine.groupName(group) + " · Round " + String(max(1,min(current.completed.count + (moveOn ? 0 : 1),current.sets.count)))).smallLabel()
                                        if let partner = session.groupNext, partner != session.index {
                                            Text("Next · " + studio.data.exercise(session.entries[partner].id).name).font(.caption.bold()).foregroundStyle(Color.berry)
                                        } else {
                                            Text("With · " + session.entries.filter { $0.target.superset == group && $0.id != current.id }.map { studio.data.exercise($0.id).name }.joined(separator:" + ")).font(.caption).foregroundStyle(Color.muted)
                                        }
                                    }
                                    Text(ex.name).display(26)
                                    Text(current.target.target(ex)).font(.subheadline).foregroundStyle(Color.muted)
                                    if let memo = studio.data.memos[ex.id] {
                                        Label(memo,systemImage:"pin.fill").font(.footnote.weight(.semibold)).foregroundStyle(Color.berry)
                                            .fixedSize(horizontal:false,vertical:true).accessibilityIdentifier("pinnedNote")
                                    }
                                }
                                Spacer(minLength:0)
                                Button { guide = true } label: {
                                    Image(systemName:"info.circle").iconButton()
                                }.accessibilityLabel("Exercise guide")
                            }.id("start")
                            if !editing && ex.picture != "custom" {
                                Button { guide = true } label: { PosePair(exercise:ex,height:127) }
                                    .buttonStyle(.plain).accessibilityLabel("View technique")
                            }
                            if !editing { targetInfo }
                            if !editing && suggestWarmUps { warmUps }
                            setTable
                            if ex.measure != .reps && !editing { timer }
                            if current.completed.count > 0 {
                                VStack(alignment:.leading,spacing:7) {
                                    Text("How did these sets feel?").font(.subheadline.bold())
                                    Picker("Effort",selection:$session.entries[session.index].effort) {
                                        ForEach(Effort.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                                    }.pickerStyle(.segmented)
                                    Text(ex.measure == .reps ? "Pick Easy if you could do at least two more good reps. Choose Hard if form slipped." : "Choose Easy for a comfortable pace or hold. Choose Hard if form slipped.").font(.caption).foregroundStyle(Color.muted)
                                }
                            }
                            if !editing && current.completed.isEmpty {
                                Button("Swap exercise",systemImage:"arrow.triangle.2.circlepath") { swaps = true }
                                    .font(.subheadline.bold()).padding(.vertical,6)
                            }
                            TextField("Workout notes",text:$session.note,axis:.vertical).focused($input,equals:"Workout notes").panel(13,radius:15)
                            if !editing {
                                Button("Discard workout",role:.destructive) { discard = true }.font(.subheadline).padding(.vertical,10)
                            }
                        }.padding(.vertical,8)
                    }
                    .scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
                    .onChange(of:current.id) { _,_ in
                        hold = nil
                        scroll.scrollTo("start",anchor:.top)
                    }
                }
                if !editing && input == nil && (session.restEnd != nil || session.pausedRest != nil) {
                    RestBar(session:$session)
                }
                if input != nil {
                    HStack {
                        Text(input ?? "").font(.subheadline.bold()).foregroundStyle(Color.muted)
                        Spacer()
                        Button("Done") { hideKeyboard() }
                            .font(.headline).foregroundStyle(Color.berry).frame(minWidth:64,minHeight:46)
                    }.padding(.vertical,8)
                } else {
                    navigation
                }
            }
            .contentWidth(710).background(Color.paper.ignoresSafeArea())
            .navigationTitle(editing ? "Edit workout" : session.routine.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Button {
                        if editing && session.saved() != studio.data.log.first(where:{ $0.id == session.id })?.saved() { abandon = true; return }
                        if !editing { studio.data.draft = session }
                        dismiss()
                    } label: { Image(systemName:editing ? "xmark" : "chevron.down") }
                    .accessibilityLabel(editing ? "Cancel" : "Save for later")
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button(editing ? "Save" : "Finish") { review = true }.disabled(session.count == 0)
                        .accessibilityIdentifier("finishWorkout")
                }
            }
        }
        .sheetTheme()
        .onChange(of:session) { _, value in
            if !editing && !closed { studio.data.draft = value }
        }
        .sheet(isPresented:$guide) { Guide(move:current.target) }
        .sheet(isPresented:$breaks) {
            WorkoutBreaks(move:current.target) { move, save, start in
                if let move {
                    session.routine.setBreaks(for:move)
                    for i in session.entries.indices { session.entries[i].target = session.routine.moves[i] }
                    if save, let i = studio.data.routines.firstIndex(where:{ $0.id == session.routine.id }),
                       let original = studio.data.routines[i].moves.first(where:{ $0.id == move.id && $0.superset == move.superset }) {
                        var updated = original
                        updated.rest = move.rest
                        updated.transition = move.transition
                        studio.data.routines[i].setBreaks(for:updated)
                    }
                }
                if let start { hold = nil; session.startRest(start) }
            }
        }
        .sheet(isPresented:$list) { overview }
        .sheet(isPresented:$swaps) { swapMenu }
        .alert("Discard workout?",isPresented:$discard) {
            Button("Discard",role:.destructive) { closed = true; studio.data.draft = nil; dismiss() }
            Button("Cancel",role:.cancel) {}
        } message: { Text("This removes this unfinished session and its checked sets.") }
        .alert("Discard your changes?",isPresented:$abandon) {
            Button("Discard changes",role:.destructive) { dismiss() }
            Button("Keep editing",role:.cancel) {}
        } message: { Text("The workout in your log stays as it was.") }
        // An alert, as an action sheet lets the pink button behind it show through its text.
        .alert("Save \(session.count) of \(session.total) sets?",isPresented:$review) {
            Button("Save workout") {
                closed = true
                let edited = editing
                studio.data.save(session)
                if edited {
                    studio.openCalendar(session.date)
                    dismiss()
                } else {
                    studio.alarm.set([])
                    ended = session.saved()
                }
            }
            Button("Keep training",role:.cancel) {}
        } message: {
            Text("Only checked sets will count toward your log and weight plan.")
        }
    }

    private var navigation: some View {
        HStack(spacing:11) {
            Button { go(session.index-1) } label: { Image(systemName:"chevron.left").iconButton(46) }
                .disabled(session.index == 0).opacity(session.index == 0 ? 0.4 : 1)
                .accessibilityLabel("Previous exercise")
            let enabled = canLog || moveOn || editing
            Button {
                if session.nextIndex == nil { review = true }
                else if editing { go((session.index+1) % session.entries.count) }
                else if moveOn, let next { go(next) }
                else if let nextSet { mark(nextSet) }
            } label: {
                Text(actionTitle).frame(maxWidth:.infinity).capsuleButton(solid:enabled)
            }.disabled(!enabled).accessibilityIdentifier("nextExercise")
            Button { go(session.index+1) } label: { Image(systemName:"chevron.right").iconButton(46) }
                .disabled(session.index+1 == session.entries.count)
                .opacity(session.index+1 == session.entries.count ? 0.4 : 1)
                .accessibilityLabel("Forward")
        }.padding(.vertical,8)
    }

    private func go(_ index:Int) {
        guard session.entries.indices.contains(index) else { return }
        hideKeyboard()
        session.index = index
    }
    func hideKeyboard() {
        input = nil
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),to:nil,from:nil,for:nil)
    }
    var targetInfo: some View {
        let data = studio.data
        let plan = data.plan(current.target,before:session.date,excluding:session.id)
        let last = data.history(ex.id,before:session.date,excluding:session.id).first?.entry.last
        let best = data.best(ex.id,before:session.date,excluding:session.id)?.set
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(plan.stage).smallLabel()
                Spacer()
                if let last {
                    Text("Last  " + (last.kg.map { data.unit.label($0) + " × " } ?? "") + "\(last.count) \(ex.measure.rawValue)")
                        .font(.caption.bold()).foregroundStyle(Color.muted)
                }
            }
            Text(plan.line(ex,data.unit)).font(.headline)
            Text(plan.reason).font(.footnote).foregroundStyle(Color.muted)
            if let best {
                if let now = current.best, now.beats(best) {
                    Label("New best · " + data.setLabel(now,ex),systemImage:"star.fill")
                        .font(.subheadline.bold()).foregroundStyle(Color.berry).accessibilityIdentifier("newBest")
                } else {
                    Label("Best · " + data.setLabel(best,ex),systemImage:"star")
                        .font(.caption.bold()).foregroundStyle(Color.muted)
                }
            }
        }
    }

    /// Lighter sets to do before the first working set. Ticking one only marks your place.
    @ViewBuilder private var warmUps: some View {
        let data = studio.data
        let entry: Entry = {
            var e = current
            if !e.sets.isEmpty { e.sets[0].kg = warmWeight }
            return e
        }()
        let sets = data.warmUps(for:entry,in:session)
        if !sets.isEmpty {
            VStack(alignment:.leading,spacing:4) {
                Text(sets.count == 1 ? "Warm-up set" : "Warm-up sets").font(.subheadline.bold())
                Text(data.worked(ex,before:entry,in:session) ? "This area is already warm, so one lighter set is enough. It isn’t logged." : "Lighter sets before your first working set. They aren’t logged.")
                    .font(.caption).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                ForEach(sets.indices,id:\.self) { i in
                    let ticked = warmed[ex.id]?.contains(i) == true
                    Button {
                        if ticked { warmed[ex.id]?.remove(i) } else { warmed[ex.id,default:[]].insert(i) }
                    } label: {
                        HStack {
                            VStack(alignment:.leading,spacing:2) {
                                Text(data.setLabel(sets[i],ex)).font(.subheadline.bold())
                                if let plates = data.plates(for:sets[i],ex) {
                                    Text(plates).font(.caption).foregroundStyle(Color.muted)
                                }
                            }.multilineTextAlignment(.leading)
                            Spacer(minLength:0)
                            Image(systemName:ticked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size:24,weight:.medium)).foregroundStyle(ticked ? Color.berry : Color.rose.opacity(0.62))
                                .frame(width:45)
                        }.frame(minHeight:44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children:.combine).accessibilityAddTraits(ticked ? [.isButton,.isSelected] : .isButton)
                    .accessibilityIdentifier("warmUp-\(i)")
                }
            }.panel(12,radius:18,fill:.blush)
        }
    }

    var setTable: some View {
        VStack(alignment:.leading,spacing:10) {
            if ex.gear.weighted { Text("Weight · \(ex.gear.hint)").font(.footnote.weight(.medium)).foregroundStyle(Color.muted) }
            HStack {
                Text(current.target.finisher ? "Round" : "Set").lineLimit(1).minimumScaleFactor(0.5).frame(width:48)
                if ex.gear.weighted { Text(studio.data.unit.rawValue.uppercased()).frame(maxWidth:.infinity) }
                Text(ex.unit.capitalized).frame(maxWidth:.infinity)
                Text("Done").lineLimit(1).minimumScaleFactor(0.5).frame(width:45)
            }.font(.caption.bold()).foregroundStyle(Color.muted)
            ForEach(current.sets.indices,id:\.self) { i in
                let set = current.sets[i]
                let valid = set.count > 0 && (!ex.gear.weighted || set.kg != nil)
                HStack {
                    Text("\(i+1)").font(.headline).frame(width:48)
                    if ex.gear.weighted {
                        NumberEntry(initial:set.kg.map(studio.data.unit.display) ?? "",decimal:true,label:"Weight, set \(i+1)",input:$input) { text in
                            let weight = studio.data.unit.parse(text)
                            session.entries[session.index].applyLoad(weight,at:i)
                            session.entries[session.index].recheck(i,valid:weight != nil,unchecked:&unchecked)
                        }.accessibilityIdentifier("weight-\(i)")
                    }
                    NumberEntry(initial:set.count > 0 ? "\(set.count)" : "",decimal:false,label:"\(ex.measure.rawValue.capitalized), set \(i+1)",input:$input) { text in
                        let value = Int(text) ?? 0
                        let n = (1...9999).contains(value) ? value : 0
                        session.entries[session.index].sets[i].count = n
                        session.entries[session.index].recheck(i,valid:n > 0,unchecked:&unchecked)
                    }.accessibilityIdentifier("count-\(i)")
                    Button {
                        mark(i)
                    } label: {
                        Image(systemName:set.done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size:30,weight:.medium)).frame(width:45,height:44)
                            .foregroundStyle(set.done ? Color.berry : Color.rose.opacity(valid ? 0.62 : 0.22))
                    }
                    .disabled(!valid)
                    .accessibilityLabel(set.done ? "Undo set \(i+1)" : "Complete set \(i+1)")
                    .accessibilityIdentifier("set-\(i)")
                }
            }
            if !editing { PlateLine(entry:current) }
            HStack {
                setButton("Remove set","minus",enabled:session.canRemoveSet) { session.removeSet() }
                Spacer(minLength:8)
                setButton("Add set","plus",enabled:current.sets.count < Workout.mostSets) { session.addSet() }
            }
        }.id(current.id).panel(12,radius:18)
    }

    private func setButton(_ title:String,_ icon:String,enabled:Bool,change:@escaping () -> Void) -> some View {
        Button {
            hideKeyboard()
            unchecked = nil
            change()
        } label: {
            Label(title,systemImage:icon).font(.footnote.bold()).foregroundStyle(Color.berry)
                .lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.horizontal,6).frame(minHeight:40).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.35)
    }

    var timer: some View {
        let n = current.sets.first(where:{ !$0.done })?.count ?? current.target.low
        return Group {
            if let hold {
                HoldBar(hold:hold) { self.hold = nil }
            } else {
                Button {
                    session.startRest(0)
                    hold = Hold(n,ex)
                } label: {
                    Label("Time \(n) \(ex.unit)",systemImage:"timer").frame(maxWidth:.infinity).capsuleButton(solid:false)
                }.disabled(n == 0)
            }
        }
    }

    var overview: some View {
        NavigationStack {
            List {
                ForEach(session.entries.indices,id:\.self) { i in
                    let e = session.entries[i]
                    Button {
                        go(i)
                        list = false
                    } label: {
                        HStack {
                            let exercise = studio.data.exercise(e.id)
                            PreviewTile(exercise:exercise,size:42)
                            VStack(alignment:.leading) {
                                if let group = e.target.superset { Text(session.routine.groupName(group)).smallLabel() }
                                Text(exercise.name).font(.subheadline.bold()).foregroundStyle(Color.ink)
                            }
                            Spacer()
                            Text("\(e.completed.count)/\(e.target.sets)").font(.subheadline)
                            if e.finished { Image(systemName:"checkmark.circle.fill") }
                        }
                    }.accessibilityIdentifier("jump-\(e.id)").warmRows(scheme)
                }
                Section {
                    NavigationLink {
                        LibraryView(exclude:Set(session.entries.map(\.id))) { extra in
                            hideKeyboard()
                            session.add(studio.data.extraEntry(extra.id,on:session.date))
                            list = false
                        }
                    } label: { Label("Add exercise",systemImage:"plus.circle.fill").foregroundStyle(Color.berry) }
                        .accessibilityIdentifier("addToWorkout")
                } footer: { Text("Adds it to this workout. Your routine stays the same.") }
                .warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper)
                .navigationTitle("Exercises").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Close") { list = false } }
        }.sheetTheme()
    }

    var swapMenu: some View {
        NavigationStack {
            LibraryView(exclude:Set(session.entries.map(\.id))) { replacement in
                var move = replacement.measure == ex.measure ? current.target : replacement.example
                move.id = replacement.id
                move.finisher = current.target.finisher
                move.superset = current.target.superset
                move.transition = current.target.transition
                move.rest = current.target.rest
                let plan = studio.data.plan(move,before:session.date)
                let newSet = LoggedSet(kg:plan.kg,count:plan.count)
                session.routine.moves[session.index] = move
                session.entries[session.index] = Entry(target:move,sets:Array(repeating:newSet,count:move.sets),short:current.short)
                swaps = false
            }.toolbar { Button("Cancel") { swaps = false } }
        }.sheetTheme()
    }
}

/// What the suggested warm-up sets depend on.
private struct WarmUpSource: Equatable {
    var id: String
    var kg: Double?
    var typing: Bool
}

/// Which plates to put on each side of the bar for the next set.
struct PlateLine: View {
    @Environment(Studio.self) var studio
    let entry: Entry
    var body: some View {
        if let line = studio.data.plates(for:entry) {
            Text(line).font(.footnote.weight(.semibold)).foregroundStyle(Color.berry)
                .fixedSize(horizontal:false,vertical:true)
                .accessibilityIdentifier("plates")
        }
    }
}

struct NumberEntry: View {
    var initial: String
    var decimal: Bool
    var label: String
    let input: FocusState<String?>.Binding
    var change: (String) -> Void
    @State private var value = ""
    private var editing: Bool { input.wrappedValue == label }
    var body: some View {
        TextField("–",text:$value)
            .keyboardType(decimal ? .decimalPad : .numberPad)
            .font(.system(.body,design:.chosen(or:.rounded),weight:.semibold))
            .multilineTextAlignment(.center)
            .focused(input,equals:label)
            .frame(maxWidth:.infinity,minHeight:44)
            .background(Color.blush,in:RoundedRectangle(cornerRadius:12))
            .accessibilityLabel(label)
            .onAppear { value = initial }
            .onChange(of:initial) { _,new in if !editing { value = new } }
            .onChange(of:value) { _,new in if editing { change(new) } }
            .onChange(of:editing) { _,focus in if !focus { value = initial } }
    }
}

/// Counts you in, then times each side of a hold.
struct HoldBar: View {
    let hold: Hold
    var stop: () -> Void
    var body: some View {
        TimelineView(.periodic(from:.now,by:0.25)) { context in
            let now = hold.now(context.date)
            HStack {
                Image(systemName:now.stage == .done ? "checkmark.circle.fill" : "timer")
                Text(title(now.stage) + (now.stage == .done ? "" : "  " + durationText(now.left))).monospacedDigit()
                    .accessibilityIdentifier("holdTimer")
                Spacer()
                Button(now.stage == .done ? "Dismiss" : "Stop") { stop() }.font(.subheadline.bold())
            }.font(.headline).foregroundStyle(Color.berry).panel(13,radius:15,fill:.blush)
        }
    }
    private func title(_ stage: Hold.Stage) -> String {
        switch stage {
        case .ready: "Get ready"
        case .side(let n): hold.sides == 1 ? "Exercise" : n == 1 ? "First side" : "Second side"
        case .change: "Change sides"
        case .done: hold.sides == 1 ? "Exercise complete" : "Both sides complete"
        }
    }
}

/// What someone did, shown once when they save a workout.
struct FinishScreen: View {
    @Environment(Studio.self) var studio
    let workout: Workout
    var done: () -> Void
    var body: some View {
        let data = studio.data
        let found = data.newBests(in:workout)
        let bests = workout.entries.filter { found.contains($0.id) }
        let streak = data.streak(studio.today)
        VStack(spacing:0) {
            ScrollView {
                VStack(spacing:18) {
                    Figure(picture:"cheer").frame(width:180,height:205).padding(12)
                        .background(Color.tile,in:RoundedRectangle(cornerRadius:26)).padding(.top,28)
                    VStack(spacing:6) {
                        Text("Workout saved").display(32).accessibilityIdentifier("workoutSaved")
                        Text(workout.routine.name).foregroundStyle(Color.muted)
                    }.multilineTextAlignment(.center)
                    HStack(alignment:.top,spacing:12) {
                        if let minutes = workout.minutes { stat("\(minutes)",minutes == 1 ? "Minute" : "Minutes") }
                        stat("\(workout.count)",workout.count == 1 ? "Set" : "Sets")
                        let lifted = Int((data.lifted(in:workout) * data.unit.factor).rounded())
                        if lifted > 0 { stat(lifted.formatted(),"\(data.unit.rawValue) lifted") }
                    }.panel(16,fill:.blush)
                    if !bests.isEmpty {
                        VStack(alignment:.leading,spacing:10) {
                            Text(bests.count == 1 ? "New best" : "\(bests.count) new bests").smallLabel()
                            ForEach(bests) { entry in
                                let ex = data.exercise(entry.id)
                                HStack(alignment:.firstTextBaseline) {
                                    Label(ex.name,systemImage:"star.fill").font(.subheadline)
                                    Spacer(minLength:8)
                                    if let best = entry.best {
                                        Text(data.setLabel(best,ex)).font(.subheadline.bold()).multilineTextAlignment(.trailing)
                                    }
                                }.accessibilityElement(children:.combine)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading).panel()
                    }
                    if streak > 1 && !workout.filledIn() {
                        Label("\(streak) weeks in a row",systemImage:"flame.fill").font(.subheadline.bold()).foregroundStyle(Color.berry)
                    }
                }.padding(.bottom,20).contentWidth(560)
            }
            Button(action:done) { Text("Done").frame(maxWidth:.infinity).capsuleButton() }
                .accessibilityIdentifier("leaveFinish").contentWidth(560).padding(.vertical,10)
        }
        .background(Color.paper.ignoresSafeArea()).foregroundStyle(Color.ink)
    }
    private func stat(_ value: String, _ title: String) -> some View {
        VStack(spacing:4) {
            Text(value).display(27)
            Text(title).font(.caption).foregroundStyle(Color.muted)
        }.lineLimit(1).minimumScaleFactor(0.6).dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(maxWidth:.infinity).accessibilityElement(children:.combine)
    }
}

struct RestBar: View {
    @Binding var session: Workout
    var body: some View {
        TimelineView(.periodic(from:.now,by:1)) { context in
            let seconds = session.remaining(at:context.date)
            HStack(spacing:6) {
                Figure(picture:seconds == 0 ? "cheer" : "sit").frame(width:46,height:44).padding(2)
                    .background(Color.tile,in:RoundedRectangle(cornerRadius:12))
                Text(seconds == 0 ? "Rest complete" : durationText(seconds)).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityLabel(seconds == 0 ? "Rest complete" : "Rest " + durationText(seconds))
                Spacer(minLength:0)
                if seconds > 0 {
                    Button("−15") { session.adjustRest(-15) }.frame(minWidth:40,minHeight:44).accessibilityLabel("Subtract 15 seconds")
                    Button { session.pauseOrResume() } label: {
                        Image(systemName:session.pausedRest == nil ? "pause.fill" : "play.fill").frame(width:40,height:44)
                    }.accessibilityLabel(session.pausedRest == nil ? "Pause rest" : "Resume rest")
                }
                Button("+15") { session.adjustRest(15) }.frame(minWidth:40,minHeight:44).accessibilityLabel("Add 15 seconds")
                Button(seconds == 0 ? "Dismiss" : "Skip") { session.startRest(0) }.frame(minHeight:44)
            }.font(.subheadline.bold()).foregroundStyle(Color.berry).panel(8,radius:15,fill:.blush)
        }
    }
}

struct WorkoutBreaks: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    @State var move: Move
    @State private var save = false
    @State private var manual = 60
    var apply: (Move?,Bool,Int?) -> Void
    var body: some View {
        @Bindable var studio = studio
        NavigationStack {
            Form {
                Section("One-time break") {
                    DurationField(title:"Duration",seconds:$manual)
                    Button("Start \(durationText(manual)) now",systemImage:"timer") {
                        apply(nil,false,manual); dismiss()
                    }.disabled(manual == 0).accessibilityIdentifier("startBreak")
                }.warmRows(scheme)
                Section {
                    Toggle("Start rest timer automatically",isOn:$studio.data.autoRest)
                } footer: { Text("Applies to all workouts immediately.") }
                .warmRows(scheme)
                BreakFields(seconds:$move.rest,transition:$move.transition,grouped:move.superset != nil)
                Section {
                    if let routine = studio.data.routines.first(where:{ $0.id == studio.run?.routine.id }),
                       routine.moves.contains(where:{ $0.id == move.id && $0.superset == move.superset }) {
                        Toggle("Also update routine",isOn:$save)
                    }
                    Button("Apply and start rest") { apply(move,save,move.rest); dismiss() }
                } footer: { Text("Tap Apply to change upcoming breaks. Choose Apply and start rest to replace the current timer too.") }
                .warmRows(scheme)
            }
            // Light mode keeps the system’s form background.
            .scrollContentBackground(scheme == .dark ? .hidden : .automatic).background(Color.paper)
            .navigationTitle("Rest settings").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Apply") { apply(move,save,nil); dismiss() } }
            }
        }.sheetTheme().onAppear { manual = move.rest > 0 ? move.rest : 60 }
    }
}
