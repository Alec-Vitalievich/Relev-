import SwiftUI
import Charts

private extension Array where Element == Date {
    var uniquedDates: [Date] {
        guard let first, let last else { return [] }
        return Day.same(first,last) ? [first] : [first,last]
    }
}

struct ProgressScreen: View {
    @Environment(Studio.self) var studio
    @State private var focus: UUID?
    @State private var guide: Move?
    @State private var explore: String?
    @State private var help = false
    @State private var span = ChartSpan.recent
    private var data: TrainingData { studio.data }
    private var today: Date { studio.today }
    private var planDays: [Routine] {
        data.routines.sorted { a,b in due(a) < due(b) }
    }
    private func due(_ r: Routine) -> Int {
        let todayIndex = Day.index(today)
        let trained = data.records(on:today).contains { $0.routine.id == r.id }
        return r.days.map { day in
            let offset = (day-todayIndex+7)%7
            return offset == 0 && trained ? 7 : offset
        }.min() ?? 8
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Heading("Progress") {
                    Button { help = true } label: { Image(systemName:"info.circle").iconButton() }.accessibilityLabel("About progress")
                }
                HStack(spacing:5) {
                    stat("flame.fill",data.streak(today),"Week streak")
                    Divider().frame(height:48)
                    stat("calendar",data.weekly(today).count,"This week")
                    Divider().frame(height:48)
                    stat("checkmark.seal.fill",data.log.count,"Workouts")
                }.panel(13,fill:.blush)
                if !data.log.isEmpty {
                    WeekReviewCard()
                    if data.log.contains(where:{ $0.barre != true }) { chart }
                }
                VStack(alignment:.leading,spacing:7) {
                    Text("Weekly weight plan").display(25)
                    Text("Your next session for each routine. Targets update when you save a workout.").font(.subheadline).foregroundStyle(Color.muted)
                }
                if let routine = planDays.first(where:{ $0.id == focus }) ?? planDays.first {
                    ScrollView(.horizontal) {
                        HStack(spacing:10) {
                            ForEach(planDays) { r in
                                let active = r.id == routine.id
                                Button { focus = r.id } label: {
                                    VStack(alignment:.leading,spacing:5) {
                                        Text(due(r) > 7 ? "Any day" : due(r) == 0 ? "Today" : Day.plus(due(r),today).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                                            .font(.caption.bold())
                                        Text(r.day == nil ? r.name : r.label).font(.headline).lineLimit(1)
                                    }.padding(.vertical,12).padding(.horizontal,19).frame(minWidth:96)
                                        .foregroundStyle(active ? .white : Color.ink)
                                        .background(active ? Color.berryFill : Color.petal,in:RoundedRectangle(cornerRadius:16))
                                }.accessibilityAddTraits(active ? .isSelected : [])
                            }
                        }
                    }.scrollIndicators(.hidden)
                    Text(routine.name).display(22)
                    VStack(spacing:0) {
                        ForEach(routine.ordered) { m in
                            let ex = data.exercise(m.id)
                            let p = data.plan(m,before:Day.plus(min(7,due(routine)),today))
                            Button { guide = m } label: {
                                HStack(spacing:11) {
                                    PreviewTile(exercise:ex,size:49)
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(ex.name).font(.subheadline.bold())
                                        Text("\(m.sets) × \(p.count) \(ex.unit)").font(.footnote).foregroundStyle(Color.muted)
                                    }.multilineTextAlignment(.leading)
                                    Spacer(minLength:0)
                                    VStack(alignment:.trailing,spacing:5) {
                                        if let load = p.kg {
                                            Text(data.unit.label(load)).font(.headline)
                                        } else if ex.gear.weighted { Text("Set weight").font(.subheadline.bold()) }
                                        Text(p.stage).font(.caption)
                                    }.foregroundStyle(Color.berry)
                                    Image(systemName:"chevron.right").font(.caption2).foregroundStyle(Color.muted)
                                }.padding(.vertical,10).contentShape(Rectangle())
                            }
                            if m != routine.ordered.last { Divider() }
                        }
                    }.padding(.horizontal,12).panel(0)
                } else { Text("Create a routine to see exercise targets.").foregroundStyle(Color.muted) }
                PlanExplanation()
            }.padding(.bottom,30).contentWidth()
        }
        .sheet(item:$guide) { Guide(move:$0) }
        .sheet(isPresented:$help) { AboutProgress() }
    }
    func stat(_ icon: String, _ value: Int, _ title: String) -> some View {
        VStack(spacing:6) {
            Image(systemName:icon).foregroundStyle(Color.rose).frame(height:22)
            Text("\(value)").display(27)
            Text(title).font(.caption).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.75)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }.frame(maxWidth:.infinity)
    }

    var chart: some View {
        let ids = Set(data.log.filter { $0.barre != true }.flatMap { $0.entries.filter { $0.last != nil }.map(\.id) })
        let options = data.library.filter { ids.contains($0.id) }.sorted { $0.name < $1.name }
        let movement = options.first(where:{ $0.id == explore }) ?? options.first(where:{ $0.gear.weighted }) ?? options.first ?? Catalog.unknown
        let total = data.history(movement.id).count
        // A short history fits on the chart whole, so there is nothing to choose.
        let series = data.sessions(movement.id,total > 12 ? span : .all)
        let unit = movement.gear.weighted ? data.unit.rawValue : movement.measure.rawValue
        return VStack(alignment:.leading,spacing:12) {
            Menu {
                ForEach(options) { item in Button(item.name) { explore = item.id } }
            } label: {
                HStack {
                    Text(movement.name).font(.headline)
                    Spacer()
                    Image(systemName:"chevron.down")
                }.foregroundStyle(Color.berry)
            }
            if let last = series.last?.entry.last {
                HStack {
                    Text("Last set").font(.caption.bold()).foregroundStyle(Color.muted)
                    Text((last.kg.map { data.unit.label($0) + " × " } ?? "") + "\(last.count) \(movement.unit)").font(.subheadline.bold())
                }
            }
            if let best = data.best(movement.id) {
                HStack {
                    Text("Best set").font(.caption.bold()).foregroundStyle(Color.muted)
                    Text(data.setLabel(best.set,movement)).font(.subheadline.bold())
                    Spacer(minLength:0)
                    Text(best.date.formatted(date:.abbreviated,time:.omitted)).font(.caption).foregroundStyle(Color.muted)
                }.accessibilityElement(children:.combine).accessibilityIdentifier("bestSet")
            }
            if total > 12 {
                Picker("Sessions on the chart",selection:$span) {
                    ForEach(ChartSpan.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Text(series.count == total ? "All \(total) sessions" : "\(series.count) of \(total) sessions")
                    .font(.caption).foregroundStyle(Color.muted).accessibilityIdentifier("chartCount")
            }
            Chart(series.indices,id:\.self) { n in
                let item = series[n]
                let v = item.entry.last?.kg.map { $0 * data.unit.factor } ?? Double(item.entry.last?.count ?? 0)
                LineMark(x:.value("Date",item.date),y:.value(unit,v)).foregroundStyle(Color.rose)
                // Dots would cover the line in a long history.
                if series.count <= 40 {
                    PointMark(x:.value("Date",item.date),y:.value(unit,v)).foregroundStyle(Color.berry)
                }
            }.chartXAxis {
                let dates = series.map(\.date).uniquedDates
                let years = Set(dates.map { Day.calendar.component(.year,from:$0) }).count > 1
                let day = Date.FormatStyle.dateTime.month(.abbreviated).day()
                AxisMarks(values:dates) { mark in
                    // The last date sits to the left of its line, as there is no room on the right.
                    AxisValueLabel(format:years ? day.year() : day,
                                   anchor:dates.count == 1 ? .top : mark.index == 0 ? .topLeading : .topTrailing,
                                   collisionResolution:.disabled)
                }
            }.frame(height:122).padding(.horizontal,10)
            Button("View set history") { guide = data.prescription(movement.id) }
                .font(.subheadline.bold()).foregroundStyle(Color.berry)
        }.panel()
    }
}

/// Totals, areas trained and new bests for one week, with arrows to look back.
struct WeekReviewCard: View {
    @Environment(Studio.self) var studio
    @State private var back: Int?
    var body: some View {
        let data = studio.data
        let monday = Day.monday(studio.today)
        // Until this week has a workout, start on last week.
        let shown = back ?? (data.weekly(monday).isEmpty && !data.weekly(Day.plus(-7,monday)).isEmpty ? 1 : 0)
        let start = Day.plus(-7*shown,monday)
        let week = data.review(start), before = data.review(Day.plus(-7,start))
        let oldest = data.log.last.map { Day.monday($0.date) } ?? monday
        VStack(alignment:.leading,spacing:14) {
            HStack {
                arrow("chevron.left","Previous week",enabled:start > oldest) { back = shown+1 }
                Spacer(minLength:0)
                VStack(spacing:3) {
                    Text(shown == 0 ? "This week" : shown == 1 ? "Last week" : "\(shown) weeks ago").display(21)
                        .accessibilityIdentifier("weekTitle")
                    Text((start..<Day.plus(6,start)).formatted(.interval.month(.abbreviated).day())).font(.caption).foregroundStyle(Color.muted)
                }
                Spacer(minLength:0)
                arrow("chevron.right","Next week",enabled:shown > 0) { back = shown-1 }
            }
            HStack(alignment:.top,spacing:14) {
                total("\(week.workouts)",week.workouts == 1 ? "Workout" : "Workouts","\(before.workouts)")
                total("\(week.sets)",week.sets == 1 ? "Set" : "Sets","\(before.sets)")
                total(weight(week.lifted),"\(data.unit.rawValue) lifted",weight(before.lifted))
            }
            if week.workouts == 0 {
                Text("No workouts saved.").font(.subheadline).foregroundStyle(Color.muted)
            } else {
                Text(week.areas.map { "\($0.name) \($0.sets)" }.joined(separator:"  ·  "))
                    .font(.subheadline).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                    .accessibilityLabel("Sets by area: " + week.areas.map { "\($0.name) \($0.sets)" }.joined(separator:", "))
            }
            if !week.bests.isEmpty {
                Divider()
                Text(week.bests.count == 1 ? "New best" : "\(week.bests.count) new bests").smallLabel()
                ForEach(week.bests,id:\.id) { best in
                    let ex = data.exercise(best.id)
                    HStack(alignment:.firstTextBaseline) {
                        Label(ex.name,systemImage:"star.fill").font(.subheadline)
                        Spacer(minLength:8)
                        Text(data.setLabel(best.set,ex)).font(.subheadline.bold()).multilineTextAlignment(.trailing)
                    }.accessibilityElement(children:.combine)
                }
            }
        }.panel()
    }
    private func weight(_ kg: Double) -> String { Int((kg * studio.data.unit.factor).rounded()).formatted() }
    private func total(_ value: String, _ title: String, _ before: String) -> some View {
        VStack(spacing:4) {
            Text(value).display(25).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption.bold())
            Text("Week before: \(before)").font(.caption2).foregroundStyle(Color.muted)
        }.lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(maxWidth:.infinity).accessibilityElement(children:.combine)
    }
    private func arrow(_ icon: String, _ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action:action) { Image(systemName:icon).iconButton(36) }
            .disabled(!enabled).opacity(enabled ? 1 : 0.4).accessibilityLabel(name)
    }
}

struct PlanExplanation: View {
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("How progression works").font(.headline)
            Text("Start with a comfortable weight. Build reps within your target range before adding weight.")
            Text("Complete all sets at one weight at the top of your range on two separate days. Mark both Easy when you have two good reps left. The next day’s suggestion can rise by one available step, up to 10%.")
            Text("Hard sessions lower the next target when possible. Timed and bodyweight moves build up to the limit you set. Adjust any suggestion to how you feel.")
        }.font(.subheadline).foregroundStyle(Color.ink).panel()
    }
}
struct AboutProgress: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text("Streaks").display(24)
                    Text("Each Monday–Sunday week with a saved workout adds one week. A streak stays active through the current week so you can take rest days.")
                    PlanExplanation()
                    Text("Allow time to recover between strength sessions. Stop if an exercise hurts. Ask a qualified trainer for help with unfamiliar technique.")
                    Link("Mayo Clinic · Weight training technique",destination:URL(string:"https://www.mayoclinic.org/healthy-lifestyle/fitness/in-depth/weight-training/art-20045842")!)
                    Link("ACSM · Resistance training progression",destination:URL(string:"https://pubmed.ncbi.nlm.nih.gov/19204579/")!)
                }.padding()
            }.background(Color.paper).navigationTitle("Training guide").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { dismiss() } }
        }.sheetTheme()
    }
}
