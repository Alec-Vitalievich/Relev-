import SwiftUI

/// Starts a follow-along barre class.
struct BarreCard: View {
    @Environment(Studio.self) var studio
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:14) {
                Figure(picture:"front").frame(width:78,height:92).background(Color.tile,in:RoundedRectangle(cornerRadius:15))
                VStack(alignment:.leading,spacing:6) {
                    Text("Barre class").display(24)
                    Text("Follow your dancer through ballet moves at a steady tempo. No weights needed.")
                        .font(.subheadline).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                }
            }
            ViewThatFits(in:.horizontal) {
                HStack(spacing:10) { choices }
                VStack(spacing:10) { choices }
            }
        }.frame(maxWidth:.infinity,alignment:.leading).panel(14)
    }
    private var choices: some View {
        ForEach(BarreClass.Length.allCases) { length in
            Button { studio.barre = length } label: {
                VStack(spacing:2) {
                    Text(length.rawValue).font(.subheadline.bold())
                    Text("~\(length.minutes) min").font(.caption)
                }.lineLimit(1).foregroundStyle(Color.berry).padding(.horizontal,8).padding(.vertical,8)
                    .frame(maxWidth:.infinity,minHeight:52).background(Color.petal,in:RoundedRectangle(cornerRadius:16))
            }.accessibilityIdentifier("barre-\(length.rawValue)")
        }
    }
}

/// The dancer leads one move after another.
struct BarreScreen: View {
    @Environment(Studio.self) var studio
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var run: ClassRun
    @State private var leaving = false
    @State private var ended: Workout?

    init(length: BarreClass.Length) {
        var speed = 1.0
        #if DEBUG
        if CommandLine.arguments.contains("-FastClass") { speed = 12 }
        #endif
        _run = State(initialValue:ClassRun(BarreClass(length,speed:speed)))
    }

    var body: some View {
        Group {
            if let ended {
                FinishScreen(workout:ended) {
                    studio.openCalendar(ended.date)
                    dismiss()
                }
            } else {
                TimelineView(.periodic(from:.now,by:0.1)) { time in
                    lesson(time.date).onChange(of:run.isOver(time.date)) { _,over in if over { finish() } }
                }
            }
        }
        .background(Color.paper.ignoresSafeArea()).foregroundStyle(Color.ink).tint(Color.berry)
        .onChange(of:run,initial:true) { _,run in
            if ended == nil { studio.alarm.set(run.bells(),notify:false) }
        }
        .onChange(of:phase) { _,phase in if phase == .background && ended == nil { run.pause() } }
        // A rest in a workout left for later keeps counting.
        .onDisappear { studio.alarm.set(Bell.rest(studio.data.draft?.restEnd)) }
        .alert("Leave the class?",isPresented:$leaving) {
            if run.workout() != nil { Button("Save what I did") { finish() } }
            Button("Leave without saving",role:.destructive) { dismiss() }
            Button("Keep going",role:.cancel) { run.resume() }
        } message: { Text("Moves you finished can go in your calendar.") }
    }

    private func finish() {
        guard ended == nil else { return }
        run.pause()
        studio.alarm.set([])
        guard let workout = run.workout() else { dismiss(); return }
        studio.data.save(workout)
        ended = workout
    }

    private func lesson(_ now: Date) -> some View {
        let plan = run.plan, elapsed = run.elapsed(now)
        let part = plan.part(at:elapsed) ?? plan.parts[plan.parts.count-1]
        let step = plan.steps[part.step]
        let ex = studio.data.exercise(step.id)
        let rep = run.rep(now)
        // The dancer turns round for the second side.
        let turned = part.stage == .side(2) || part.stage == .change
        return VStack(spacing:14) {
            HStack {
                Button { run.pause(); leaving = true } label: { Image(systemName:"xmark").iconButton() }
                    .accessibilityLabel("Leave class")
                Spacer()
                Text("Move \(part.step+1) of \(plan.steps.count)").font(.subheadline.bold()).foregroundStyle(Color.muted)
                Spacer()
                Text(durationText(Int(ceil(plan.length-elapsed)))).font(.subheadline.bold()).monospacedDigit().foregroundStyle(Color.muted)
                    .frame(minWidth:40).accessibilityLabel("Time left " + durationText(Int(ceil(plan.length-elapsed))))
            }.dynamicTypeSize(...DynamicTypeSize.xxLarge).padding(.top,8)
            ProgressView(value:elapsed,total:plan.length)
            ZStack {
                pose(ex,false).opacity(rep?.active == true ? 0 : 1)
                pose(ex,true).opacity(rep?.active == true ? 1 : 0)
            }
            .animation(.easeInOut(duration:0.45),value:rep?.active)
            .scaleEffect(x:turned ? -1 : 1)
            .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Color.tile,in:RoundedRectangle(cornerRadius:26))
            VStack(spacing:7) {
                Text(title(part.stage,ex)).smallLabel().accessibilityIdentifier("classStage")
                Text(ex.name).display(29).multilineTextAlignment(.center).minimumScaleFactor(0.7).lineLimit(2)
                Text(count(part,step,rep?.number,elapsed)).font(.fixed(22,.semibold,.chosen(or:.rounded))).monospacedDigit().foregroundStyle(Color.berry)
                Text(ex.cues.count > 1 ? ex.cues[part.stage == .ready ? 0 : 1] : "").font(.subheadline).foregroundStyle(Color.muted)
                    .multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.7).frame(minHeight:58,alignment:.top)
            }.dynamicTypeSize(...DynamicTypeSize.accessibility1)
            HStack(spacing:26) {
                Button { run.back() } label: { Image(systemName:"backward.end.fill").iconButton(50) }.accessibilityLabel("Back")
                Button { if run.paused { run.resume() } else { run.pause() } } label: {
                    Image(systemName:run.paused ? "play.fill" : "pause.fill").font(.system(size:24,weight:.semibold))
                        .foregroundStyle(.white).frame(width:70,height:70).background(Color.berryFill,in:Circle())
                }.accessibilityLabel(run.paused ? "Resume class" : "Pause class")
                Button { run.skip() } label: { Image(systemName:"forward.end.fill").iconButton(50) }.accessibilityLabel("Skip move")
            }.padding(.bottom,12)
        }.buttonStyle(.plain).contentWidth(620)
    }
    private func pose(_ ex: Exercise, _ active: Bool) -> some View {
        Figure(picture:ex.picture,active:active,paired:true).environment(\.colorScheme,.light)
    }
    private func title(_ stage: BarreClass.Stage, _ ex: Exercise) -> String {
        if run.paused { return "Paused" }
        switch stage {
        case .ready: return "Get ready"
        case .change: return "Change sides"
        case .side(let n): return !ex.side ? "Both legs" : n == 1 ? "First side" : "Second side"
        }
    }
    /// The rep during a move, and the seconds left of anything else.
    private func count(_ part: BarreClass.Part, _ step: BarreClass.Step, _ rep: Int?, _ elapsed: Double) -> String {
        if let rep, step.pace > 1 { return "\(rep) of \(step.count)" }
        return "\(max(0,Int(ceil(part.end-elapsed)))) sec"
    }
}
