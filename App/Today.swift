import SwiftUI

struct TodayView: View {
    @Environment(Studio.self) var studio
    @Binding var settings: Bool
    @State private var override: UUID?
    @State private var edit: Routine?
    @State private var selection: Move?
    @State private var choose = false
    @State private var dressing = false

    private var current: Routine? {
        studio.data.draft?.routine ?? studio.data.routines.first { $0.id == override } ?? studio.data.upcoming(studio.today)?.0
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 760
            if wide, let r = current {
                VStack(spacing: 21) {
                    header
                    HStack(alignment:.top,spacing:26) {
                        ScrollView {
                            VStack(alignment: .leading,spacing:22) {
                                WeekStrip()
                                hero(r).frame(height:max(258,min(350,(proxy.size.width-66)/3)))
                                WeekSummary()
                                weekList
                            }.padding(.bottom,26)
                        }.scrollIndicators(.hidden).frame(maxWidth:.infinity)
                        ScrollView {
                            exercises(r).padding(.bottom,26)
                        }.scrollIndicators(.hidden).frame(maxWidth:.infinity)
                    }
                }.contentWidth(1110)
            } else {
                ScrollView {
                    VStack(alignment: .leading,spacing:18) {
                        header
                        WeekStrip()
                        if let r = current {
                            hero(r)
                            exercises(r)
                            WeekSummary()
                        } else {
                            ContentUnavailableView {
                                VStack(spacing: 12) { Figure(picture: "wave").frame(width: 130, height: 150); Text("Build your first routine") }
                            } description: { Text("Pick your exercises and set days for training.") }
                            Button { edit = Routine() } label: { Text("Create routine").frame(maxWidth: .infinity).capsuleButton() }
                        }
                    }
                    .padding(.bottom, 32)
                    .contentWidth(570)
                }
            }
        }
        .sheet(item: $edit) { RoutineEditor(routine: $0) }
        .sheet(item: $selection) { Guide(move: $0) }
        .sheet(isPresented: $dressing) { NavigationStack { DancerScreen() }.sheetTheme() }
        .sheet(isPresented: $choose) {
            RoutineChooser(title: "Choose routine") { r in override = r.id }
        }
    }
    private var header: some View {
        let count = studio.data.streak(studio.today)
        return HStack(spacing: 10) {
            HStack(spacing: 6) {
                Button { dressing = true } label: {
                    Portrait(width: 37).offset(y: 1).frame(width: 40, height: 40).background(Color.tile).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.rose.opacity(0.35)))
                }.accessibilityLabel("My dancer")
                Text("Relevé").display(34).tracking(-1.1).minimumScaleFactor(0.72).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { studio.tab = .progress } label: {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill").foregroundStyle(Color.rose)
                    Text(count == 1 ? "1 week" : "\(count) weeks").font(.fixed(13,.bold,.chosen(or:.rounded)))
                }
                .foregroundStyle(Color.berry).padding(.horizontal, 12).frame(height: 36)
                .background(Color.petal,in: Capsule())
            }.accessibilityLabel("\(count) week streak")
            Button { settings = true } label: { Image(systemName: "gearshape").iconButton(38) }
                .accessibilityLabel("Settings")
        }.padding(.top, 9)
    }

    private var weekList: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("This week").display(23)
            ForEach(0..<7,id:\.self) { day in
                let d = Day.plus(day,Day.monday(studio.today))
                ForEach(studio.data.planned(d)) { routine in
                    Button {
                        if studio.data.draft != nil { studio.openCalendar(d) }
                        else { override = routine.id }
                    } label: {
                        HStack(spacing:13) {
                            Text(Day.labels[day]).font(.subheadline.bold()).foregroundStyle(Color.berry)
                                .frame(width:47,height:45).background(Color.blush,in:RoundedRectangle(cornerRadius:12))
                            Text(routine.name).font(.headline)
                            Spacer()
                            if studio.data.records(on:d).contains(where: { $0.routine.id == routine.id }) {
                                Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.rose)
                            } else { Image(systemName:"chevron.right").font(.footnote) }
                        }.panel(12,radius:16)
                    }
                }
            }
        }
    }

    func hero(_ r: Routine) -> some View {
        let isDraft = studio.data.draft != nil
        let next = studio.data.upcoming(studio.today)
        let schedule = next?.0.id == r.id && override == nil && !r.days.isEmpty ? next?.1 : nil
        let when = schedule.map { date in
            if Day.same(date,studio.today) { return "Today" }
            return date.formatted(.dateTime.weekday(.wide))
        } ?? "Ready"
        return VStack(alignment: .leading,spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "dumbbell.fill").font(.system(size:12))
                Text(isDraft ? "In progress" : "\(when)  ·  \(r.label)").font(.tag).textCase(.uppercase).tracking(0.7)
            }
            .foregroundStyle(Color.berry).padding(.horizontal,11).padding(.vertical,7)
            .background(Color.surface.opacity(0.78), in: Capsule())
            .padding(.bottom, 11)
            Text(r.name)
                .display(33).tracking(-0.7)
                .minimumScaleFactor(0.62).lineLimit(2).frame(maxWidth: 202, minHeight: 72, alignment:.leading)
                .padding(.bottom, 7)
            HStack(spacing: 5) {
                Image(systemName:"clock")
                Text("~\(r.minutes(in:studio.data)) min")
                Text("·")
                Text(counted(r.moves.count,"exercise"))
            }.font(.fixed(13,.medium)).foregroundStyle(Color.ink.opacity(0.82))
                .minimumScaleFactor(0.78).lineLimit(1)
            Spacer(minLength: 19)
            Button {
                override = nil
                studio.start(r)
            } label: {
                HStack(spacing: 9) {
                    Image(systemName:"play.fill").font(.system(size:12))
                    Text(isDraft ? "Resume workout" : "Start workout")
                }.capsuleButton()
            }.accessibilityIdentifier("startWorkout")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 21).padding(.vertical,22)
        .frame(minHeight: 241)
        .background {
            GeometryReader { g in
                RoutineCover(name: r.cover).frame(width:g.size.width,height:g.size.height)
                    .overlay(CoverShade(light:[Color(hex: 0xFFE2E7).opacity(0.95), Color(hex: 0xFFE2E7).opacity(0.78),.clear],end:0.6,dark:Color(hex: 0x3A1D2A)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius:26).strokeBorder(Color.rose.opacity(0.09)))
        .shadow(color: .berryFill.opacity(0.08),radius:9,y:5)
    }

    func exercises(_ r: Routine) -> some View {
        VStack(alignment: .leading,spacing: 13) {
            HStack {
                Text("Exercises").display(25)
                Spacer()
                if studio.data.draft == nil {
                    Button { choose = true } label: {
                        HStack(spacing: 5) { Text("Switch routine"); Image(systemName:"chevron.down").font(.caption.bold()) }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.berry)
                    }
                    Button { edit = r } label: {
                        Image(systemName:"pencil").font(.system(size:16,weight:.semibold)).foregroundStyle(Color.berry)
                            .frame(width:34,height:34).background(Color.petal,in:Circle())
                    }.accessibilityLabel("Edit routine")
                }
            }
            block(r.moves.filter { !$0.finisher })
            if r.rounds > 0 {
                HStack {
                    Text("Ballet finisher").display(22)
                    Spacer()
                    Text(r.rounds == 1 ? "1 round" : "\(r.rounds) rounds").smallLabel()
                }.padding(.top,8)
                block(r.moves.filter(\.finisher))
            }
        }
    }
    @ViewBuilder func block(_ moves: [Move]) -> some View {
        if !moves.isEmpty {
            VStack(spacing:0) {
                ForEach(moves) { m in
                    Button { selection = m } label: {
                        MoveRow(move: m).padding(.vertical,9)
                    }
                    if m.id != moves.last?.id { Divider().overlay(Color.edge).padding(.leading,83) }
                }
            }.padding(.horizontal, 12).padding(.vertical, 2).panel(0)
        }
    }
}

struct WeekStrip: View {
    @Environment(Studio.self) var studio
    var body: some View {
        let today = studio.today
        let start = Day.monday(today)
        VStack(spacing: 10) {
            HStack {
                Button { studio.openCalendar(today) } label: {
                    HStack(spacing: 6) {
                        Text(today.formatted(.dateTime.month(.wide).year())).font(.fixed(16,.semibold))
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }
                }
                Spacer()
                let count = studio.data.weekly(today).count
                Text(count == 1 ? "1 workout this week" : "\(count) workouts this week")
                    .foregroundStyle(Color.muted).font(.fixed(13,.medium))
            }
            HStack(spacing: 3) {
                ForEach(0..<7,id:\.self) { i in
                    let d = Day.plus(i,start)
                    let current = Day.same(d,today)
                    let done = !studio.data.records(on:d).isEmpty
                    let planned = !studio.data.planned(d).isEmpty
                    Button { studio.openCalendar(d) } label: {
                        VStack(spacing:5) {
                            Text(Day.labels[i]).font(.fixed(12,.medium))
                                .foregroundStyle(current ? .white : Color.muted)
                            Text("\(Day.calendar.component(.day,from:d))").font(.fixed(18,.semibold,.chosen(or:.rounded)))
                            if done {
                                Image(systemName:"checkmark").font(.system(size:10,weight:.heavy)).foregroundStyle(current ? .white : Color.berry).frame(height:6)
                            } else {
                                Circle().fill(current ? .white : Color.rose).frame(width:5,height:6).opacity(planned ? 1 : 0)
                            }
                        }
                        .foregroundStyle(current ? .white : Color.ink)
                        .frame(maxWidth:.infinity,minHeight:66)
                        .background(current ? Color.berryFill : (done ? Color.petal : .clear),in:RoundedRectangle(cornerRadius:18))
                    }.accessibilityLabel("\(d.formatted(date:.complete,time:.omitted)), \(done ? "completed" : planned ? "planned" : "rest")")
                }
            }
        }
    }
}

struct WeekSummary: View {
    @Environment(Studio.self) var studio
    var body: some View {
        Button { studio.tab = .progress } label: {
            HStack(spacing:13) {
                Image(systemName:"chart.line.uptrend.xyaxis").iconButton(44)
                VStack(alignment:.leading, spacing:5) {
                    Text("Your weight plan").font(.headline)
                    Text("See targets for the week").font(.subheadline).foregroundStyle(Color.muted)
                }
                Spacer()
                Image(systemName:"arrow.right").foregroundStyle(Color.berry)
            }.panel(16,fill:.blush)
        }
    }
}
