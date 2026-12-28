import SwiftUI

struct CalendarScreen: View {
    @Environment(Studio.self) var studio
    @State private var choose = false
    @State private var detail: Workout?
    @State private var pending: Routine?
    var date: Date { studio.selectedDate }
    var month: Date { Day.month(date) }
    var isFuture: Bool { Day.start(date) > Day.start(studio.today) }
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 800
            ScrollView {
                VStack(alignment:.leading,spacing:17) {
                    Heading("Calendar") {
                        Button("Today") { studio.selectedDate = studio.today }.font(.subheadline.bold()).foregroundStyle(Color.berry)
                            .lineLimit(1).fixedSize().dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            .padding(.horizontal,14).padding(.vertical,8).frame(minHeight:37).background(Color.petal,in:Capsule())
                    }
                    if wide {
                        HStack(alignment:.top,spacing:25) {
                            grid.frame(maxWidth:.infinity)
                            dayInfo.frame(maxWidth:.infinity)
                        }
                    } else { grid; dayInfo }
                }.contentWidth(wide ? 1080 : 595).padding(.bottom,32)
            }
        }
        .sheet(isPresented:$choose,onDismiss:{
            if let pending { begin(pending); self.pending = nil }
        }) {
            RoutineChooser(title:"Log a workout") { pending = $0 }
        }
        .sheet(item:$detail) { workout in
            WorkoutDetails(workout:workout)
        }
    }
    func begin(_ r: Routine) {
        let time = Day.same(date,studio.today) ? Date.now : Workout.noon(date)
        studio.start(r,on:time)
    }
    func turn(_ delta: Int) {
        if let next = Day.calendar.date(byAdding:.month,value:delta,to:month) { studio.selectedDate = next }
    }

    var grid: some View {
        let range = Day.calendar.range(of:.day,in:.month,for:month) ?? 1..<31
        let leading = Day.index(month)
        let total = studio.data.records(inMonthOf:month).count
        return VStack(spacing:16) {
            HStack {
                Button { turn(-1) } label: { Image(systemName:"chevron.left").iconButton(36) }.accessibilityLabel("Previous month")
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year())).display(21)
                Spacer()
                Button { turn(1) } label: { Image(systemName:"chevron.right").iconButton(36) }.accessibilityLabel("Next month")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:8) {
                ForEach(Day.labels,id:\.self) {
                    Text($0).font(.caption.bold()).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                ForEach(0..<(range.count+leading),id:\.self) { i in
                    if i < leading { Color.clear.frame(height:43) }
                    else { dayButton(Day.plus(i-leading,month)) }
                }
            }
            HStack(spacing:7) {
                Circle().fill(Color.rose).frame(width:6,height:6)
                Text("Planned")
                Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.berry)
                Text("Logged")
                Spacer()
                Text("\(total) \(total == 1 ? "workout" : "workouts")").bold()
            }.font(.caption).foregroundStyle(Color.muted)
                .lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }.panel(14)
    }
    func dayButton(_ d: Date) -> some View {
        let selected = Day.same(d,date)
        let planned = !studio.data.planned(d).isEmpty
        let done = !studio.data.records(on:d).isEmpty
        return Button { studio.selectedDate = d } label: {
            VStack(spacing:3) {
                Text("\(Day.calendar.component(.day,from:d))").font(.fixed(16,.semibold,.chosen(or:.rounded)))
                if done {
                    Image(systemName:"checkmark.circle.fill").font(.system(size:11)).foregroundStyle(selected ? .white : Color.berry).frame(height:10)
                } else {
                    Circle().fill(selected ? .white : Color.rose).frame(width:5,height:10).opacity(planned ? 1 : 0)
                }
            }
            .foregroundStyle(selected ? .white : Color.ink)
            .frame(maxWidth:.infinity,minHeight:43)
            .background(selected ? Color.berryFill : done ? Color.petal : .clear,in:RoundedRectangle(cornerRadius:13))
            .overlay { if !selected && Day.same(d,studio.today) { RoundedRectangle(cornerRadius:13).strokeBorder(Color.rose) } }
        }.accessibilityLabel("\(d.formatted(date:.complete,time:.omitted)), \(done ? "logged" : planned ? "planned" : "rest")")
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    var dayInfo: some View {
        let done = studio.data.records(on:date)
        let planned = studio.data.planned(date).filter { r in !done.contains { $0.routine.id == r.id } }
        return VStack(alignment:.leading,spacing:14) {
            Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())).display(23)
            ForEach(done) { w in
                let bests = studio.data.newBests(in:w).count
                Button { detail = w } label: {
                    HStack(spacing:14) {
                        Figure(picture:"cheer").frame(width:62,height:74).background(Color.tile,in:RoundedRectangle(cornerRadius:15))
                            .overlay(alignment:.bottomTrailing) {
                                Image(systemName:"checkmark.circle.fill").font(.title3).foregroundStyle(.white,Color.berryFill).offset(x:5,y:5)
                            }
                        VStack(alignment:.leading,spacing:5) {
                            Text(w.routine.name).font(.headline)
                            Text(counted(w.count,"set") + " logged").font(.subheadline).foregroundStyle(Color.muted)
                            if bests > 0 {
                                Label(bests == 1 ? "New best" : "\(bests) new bests",systemImage:"star.fill")
                                    .font(.caption.bold()).foregroundStyle(Color.berry)
                            }
                        }.multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName:"chevron.right").font(.footnote)
                    }.panel(14)
                }.accessibilityIdentifier("savedWorkout")
            }
            ForEach(planned) { r in
                HStack {
                    VStack(alignment:.leading,spacing:5) {
                        Text("Scheduled").smallLabel()
                        Text(r.name).font(.headline)
                        Text(counted(r.moves.count,"exercise")).font(.footnote).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    if !isFuture && studio.data.draft == nil {
                        Button { begin(r) } label: { Text(Day.same(date,studio.today) ? "Start" : "Log").capsuleButton() }
                    }
                }.panel(14)
            }
            if done.isEmpty && planned.isEmpty {
                HStack(spacing:14) {
                    Figure(picture:"sit").frame(width:78,height:66).background(Color.tile,in:RoundedRectangle(cornerRadius:15))
                    Label("Rest day",systemImage:"moon.stars").foregroundStyle(Color.muted)
                }.frame(maxWidth:.infinity,alignment:.leading).panel(14)
            }
            if !isFuture && !studio.data.routines.isEmpty && studio.data.draft == nil {
                Button { choose = true } label: {
                    Label("Log a workout",systemImage:"plus").frame(maxWidth:.infinity).capsuleButton(solid:false)
                }
            }
        }
    }
}

struct WorkoutDetails: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    let workout: Workout
    @State private var confirm = false
    var body: some View {
        let bests = studio.data.newBests(in:workout)
        NavigationStack {
            List {
                Section {
                    Text(workout.routine.name).display(23)
                    Text("\(counted(workout.count,"set")) · \(counted(workout.entries.filter { !$0.completed.isEmpty }.count,"exercise"))" + (workout.minutes.map { " · \($0) min" } ?? "")).foregroundStyle(Color.berry)
                    if !workout.note.isEmpty { Text(workout.note) }
                }.warmRows(scheme)
                ForEach(workout.entries.filter { !$0.completed.isEmpty }) { e in
                    let ex = studio.data.exercise(e.id)
                    HStack(alignment:.top) {
                        PreviewTile(exercise:ex,size:54)
                        VStack(alignment:.leading,spacing:6) {
                            Text(ex.name).font(.headline)
                            ForEach(e.completed.indices,id:\.self) { i in
                                let set = e.completed[i]
                                Text((set.kg.map { studio.data.unit.label($0) + " × " } ?? "") + "\(set.count) \(ex.unit)").font(.subheadline)
                            }
                        }
                        Spacer()
                        VStack(alignment:.trailing,spacing:6) {
                            Text(e.effort.rawValue)
                            if bests.contains(e.id) { Label("Best",systemImage:"star.fill") }
                        }.font(.caption.bold()).foregroundStyle(Color.berry)
                    }
                }.warmRows(scheme)
                Button("Delete workout",role:.destructive) { confirm = true }.warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper)
                .navigationTitle(workout.date.formatted(date:.abbreviated,time:.omitted)).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.topBarLeading) { Button("Done") { dismiss() } }
                    ToolbarItem(placement:.topBarTrailing) {
                        Button("Edit") {
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(for:.milliseconds(450))
                                studio.run = workout
                            }
                        }
                    }
                }
                .alert("Delete this workout?",isPresented:$confirm) {
                    Button("Delete",role:.destructive) { studio.data.log.removeAll { $0.id == workout.id }; dismiss() }
                    Button("Cancel",role:.cancel) {}
                } message: { Text("Its sets will be removed from history and your targets will be recalculated.") }
        }.sheetTheme()
    }
}

