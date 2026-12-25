import SwiftUI

struct RoutinesView: View {
    @Environment(Studio.self) var studio
    @State private var edit: Routine?
    @State private var removing: Routine?
    @State private var restore = false
    var body: some View {
        ScrollView {
            VStack(alignment:.leading, spacing:20) {
                Heading("My routines") {
                    Button { edit = Routine() } label: { Image(systemName:"plus").iconButton() }
                        .accessibilityLabel("New routine")
                }
                LazyVGrid(columns:[GridItem(.adaptive(minimum:320),spacing:18)],spacing:18) {
                    ForEach(studio.data.routines) { r in
                        VStack(alignment:.leading,spacing:0) {
                            Button { edit = r } label: {
                                VStack(alignment:.leading,spacing:9) {
                                    Text(r.label).smallLabel()
                                    Text(r.name).display(24).multilineTextAlignment(.leading)
                                        .lineLimit(2).minimumScaleFactor(0.7).frame(maxWidth:202,alignment:.leading)
                                    Text("\(counted(r.moves.count,"exercise")) · ~\(r.minutes(in:studio.data)) min").font(.subheadline)
                                }.frame(maxWidth:.infinity,minHeight:119,alignment:.leading).padding(17)
                                .background {
                                    GeometryReader { geo in
                                        Image(r.cover).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height,alignment:.topTrailing).clipped()
                                            .overlay(CoverShade(light:[Color(hex: 0xFCE4EB),Color(hex: 0xFCE4EB).opacity(0.9),.clear],end:0.78,dark:Color(hex: 0x472735)))
                                    }
                                }
                            }.accessibilityIdentifier("routine-\(r.name)")
                            HStack(spacing:12) {
                                Text(r.schedule).font(.footnote.weight(.medium)).foregroundStyle(Color.muted).lineLimit(2)
                                Spacer(minLength:0)
                                Menu {
                                    Button("Edit routine",systemImage:"pencil") { edit = r }
                                    Button("Duplicate",systemImage:"doc.on.doc") {
                                        edit = Routine(name:r.name + " copy",cover:r.cover,moves:r.moves)
                                    }
                                    Button("Delete",systemImage:"trash",role:.destructive) { removing = r }
                                } label: {
                                    Image(systemName:"ellipsis").iconButton(38)
                                }.accessibilityLabel("Routine options")
                                if studio.data.draft == nil {
                                    Button { studio.start(r) } label: { Label("Start",systemImage:"play.fill").capsuleButton() }
                                } else {
                                    Button { edit = r } label: { Text("Edit").capsuleButton(solid:false) }
                                }
                            }.padding(12)
                        }.background(Color.surface).clipShape(RoundedRectangle(cornerRadius:22)).panel(0,radius:22)
                    }
                }
                Button { edit = Routine() } label: {
                    Label("Create routine",systemImage:"plus").frame(maxWidth:.infinity).capsuleButton(solid:false)
                }
                if !Catalog.routines.allSatisfy({ defaultR in studio.data.routines.contains { $0.day == defaultR.day } }) {
                    Button("Restore missing ballet routines") { restore = true }.foregroundStyle(Color.berry).font(.subheadline.bold())
                }
            }.contentWidth(1110).padding(.bottom,35)
        }
        .sheet(item:$edit) { RoutineEditor(routine:$0) }
        .alert("Delete routine?",isPresented:Binding(get:{removing != nil},set:{ if !$0 { removing = nil } }),presenting:removing) { r in
            Button("Delete",role:.destructive) { studio.data.routines.removeAll { $0.id == r.id } }
            Button("Cancel",role:.cancel) {}
        } message: { r in Text("Remove \(r.name) from your schedule? Your workout history will stay.") }
        .alert("Restore missing days?",isPresented:$restore) {
            Button("Restore") {
                for r in Catalog.routines where !studio.data.routines.contains(where:{ $0.day == r.day }) { studio.put(r) }
            }
            Button("Cancel",role:.cancel) {}
        }
    }
}

struct RoutineChooser: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    var title: String
    var pick: (Routine) -> Void
    var body: some View {
        NavigationStack {
            List(studio.data.routines) { r in
                Button { dismiss(); pick(r) } label: {
                    HStack(spacing:14) {
                        Image(r.cover).resizable().scaledToFill().frame(width:62,height:66,alignment:.trailing).clipped().clipShape(RoundedRectangle(cornerRadius:12))
                        VStack(alignment:.leading,spacing:6) {
                            Text(r.name).font(.headline)
                            Text("\(r.schedule) · \(counted(r.moves.count,"exercise"))").font(.footnote).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Image(systemName:"chevron.right").foregroundStyle(Color.berry)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).warmRows(scheme)
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .scrollContentBackground(.hidden).background(Color.paper)
            .toolbar { Button("Cancel") { dismiss() } }
        }.sheetTheme().presentationDetents([.medium,.large])
    }
}

struct RoutineEditor: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    @State var routine: Routine
    @State private var selected: Move?
    @State private var adding = false
    @State private var reset = false
    @State private var changed = false
    private var name: String { routine.name.trimmingCharacters(in:.whitespacesAndNewlines) }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Routine name",text:$routine.name)
                    HStack(spacing:9) {
                        ForEach(Catalog.covers,id:\.self) { cover in
                            Button { routine.cover = cover } label: {
                                Image(cover).resizable().aspectRatio(1.5,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:10))
                                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(routine.cover == cover ? Color.berry : .clear,lineWidth:2.4))
                            }.buttonStyle(.plain).accessibilityLabel(cover + " cover")
                                .accessibilityAddTraits(routine.cover == cover ? .isSelected : [])
                        }
                    }
                }.warmRows(scheme)
                Section("Repeat every week") {
                    HStack(spacing:4) {
                        ForEach(0..<7,id:\.self) { i in
                            let chosen = routine.days.contains(i)
                            Button {
                                if chosen { routine.days.remove(i) } else { routine.days.insert(i) }
                            } label: {
                                Text(Day.labels[i]).font(.fixed(12,.semibold)).minimumScaleFactor(0.72)
                                    .frame(maxWidth:.infinity,minHeight:40).foregroundStyle(chosen ? .white : Color.ink)
                                    .background(chosen ? Color.berryFill : Color.blush,in:RoundedRectangle(cornerRadius:12))
                            }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
                        }
                    }
                }.warmRows(scheme)
                Section {
                    ForEach(routine.moves) { m in
                        Button { selected = m } label: {
                            HStack(spacing:9) {
                                let ex = studio.data.exercise(m.id)
                                PreviewTile(exercise:ex,size:46)
                                VStack(alignment:.leading,spacing:3) {
                                    Text(ex.name).font(.subheadline.bold()).foregroundStyle(Color.ink)
                                    Text(m.target(ex)).font(.caption).foregroundStyle(Color.muted)
                                    if let group = m.superset {
                                        Text(routine.groupName(group)).font(.caption.bold()).foregroundStyle(Color.berry)
                                    }
                                    if m.finisher { Text("Finisher").font(.caption2.bold()).foregroundStyle(Color.berry) }
                                }
                                Spacer(minLength:0)
                                Image(systemName:"slider.horizontal.3").foregroundStyle(Color.berry)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("target-" + m.id)
                    }
                    .onDelete { routine.moves.remove(atOffsets:$0); routine.moves = routine.ordered }
                    .onMove { from,to in
                        routine.moves.move(fromOffsets:from,toOffset:to)
                        routine.moves = routine.ordered
                    }
                    Button("Add exercise",systemImage:"plus.circle.fill") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),to:nil,from:nil,for:nil)
                        adding = true
                    }.foregroundStyle(Color.berry)
                } header: {
                    HStack { Text("Exercises"); Spacer(); EditButton().textCase(nil) }
                } footer: { Text("Tap an exercise to create a superset, set breaks or swap it. Finishers run in rounds after the main sets.") }
                .warmRows(scheme)
                if routine.day != nil {
                    Button("Restore original exercises") { reset = true }.foregroundStyle(Color.berry).warmRows(scheme)
                }
            }.scrollContentBackground(.hidden).background(Color.paper).scrollDismissesKeyboard(.immediately)
            .navigationTitle("Routine builder").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Save") {
                        routine.name = name
                        studio.put(routine)
                        dismiss()
                    }.disabled(name.isEmpty || routine.moves.isEmpty)
                }
            }
            .sheet(isPresented:$adding) {
                NavigationStack {
                    LibraryView(exclude:Set(routine.moves.map(\.id))) { ex in
                        routine.moves.append(ex.example)
                        routine.moves = routine.ordered
                        adding = false
                    }.toolbar { Button("Done") { adding = false } }
                }.sheetTheme()
            }
            .sheet(item:$selected) { m in
                MoveEditor(move:m,options:routine.moves,originalID:m.id) { result, partner in
                    if let i = routine.moves.firstIndex(where: { $0.id == m.id }) {
                        if let result {
                            routine.moves[i] = result
                            routine.setBreaks(for:result)
                            if let partner { routine.link(result.id,with:partner) }
                        } else { routine.moves.remove(at:i) }
                        routine.moves = routine.ordered
                    }
                }
            }
            .alert("Replace the exercise list?",isPresented:$reset) {
                Button("Restore") {
                    if let original = Catalog.routines.first(where: { $0.day == routine.day }) { routine.moves = original.moves }
                }
                Button("Cancel",role:.cancel) {}
            }
        }.sheetTheme()
        // A swipe down would throw the changes away. Cancel still does.
        .onChange(of:routine) { _,_ in changed = true }
        .interactiveDismissDisabled(changed)
    }
}

struct MoveEditor: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    @State var move: Move
    let options: [Move]
    let originalID: String
    private var grouped: Bool { move.superset != nil || partner != nil }
    private var used: Set<String> { Set(options.map(\.id)) }
    @State private var partner: String?
    var save: (Move?,String?) -> Void
    @State private var swaps = false
    @State private var guide = false
    private var ex: Exercise { studio.data.exercise(move.id) }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { guide = true } label: { MoveRow(move:move,showLast:false) }.buttonStyle(.plain)
                    Stepper("Sets   \(move.sets)",value:$move.sets,in:1...15)
                    Stepper("Minimum   \(move.low) \(ex.unit)",value:$move.low,in:1...ex.measure.limit)
                        .onChange(of:move.low) { _,n in move.high = max(n,move.high) }
                    Stepper("Maximum   \(move.high) \(ex.unit)",value:$move.high,in:move.low...ex.measure.limit)
                    Toggle("Finisher",isOn:$move.finisher).disabled(grouped)
                }.warmRows(scheme)
                if !move.finisher {
                    Section {
                        if let group = move.superset {
                            ForEach(options.filter { $0.superset == group }) { member in
                                Label(studio.data.exercise(member.id).name,systemImage:"link")
                            }
                            Button("Leave superset") { move.superset = nil; move.transition = nil; partner = nil }
                        }
                        Picker(move.superset == nil ? "Superset with" : "Add to superset",selection:$partner) {
                            Text("None").tag(String?.none)
                            ForEach(options.filter { !$0.finisher && $0.superset == nil && $0.id != originalID && $0.id != move.id }) { item in
                                Text(studio.data.exercise(item.id).name).tag(Optional(item.id))
                            }
                        }.accessibilityIdentifier("supersetPicker")
                    } header: { Text("Superset") } footer: {
                        Text("Alternate one set of each exercise per round. Add two or more regular exercises to your routine to pair them.")
                    }.warmRows(scheme)
                }
                BreakFields(seconds:$move.rest,transition:$move.transition,grouped:grouped)
                Section("Swap exercise") {
                    ForEach((Catalog.alternatives[move.id] ?? []).filter { !used.contains($0) },id:\.self) { id in
                        Button(studio.data.exercise(id).name) { move.id = id }
                    }
                    Button("Choose from library") { swaps = true }
                }.warmRows(scheme)
                Button("Remove exercise",role:.destructive) { save(nil,nil); dismiss() }.warmRows(scheme)
            }
            .scrollContentBackground(.hidden).background(Color.paper)
            .navigationTitle("Exercise targets").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Apply") { save(move,partner); dismiss() } }
            }
            .sheet(isPresented:$swaps) {
                NavigationStack {
                    LibraryView(exclude:used) { new in
                        let original = move
                        move = new.example
                        move.finisher = original.finisher
                        move.superset = original.superset
                        move.rest = original.rest
                        move.transition = original.transition
                        swaps = false
                    }.toolbar { Button("Cancel") { swaps = false } }
                }.sheetTheme()
            }
            .sheet(isPresented:$guide) { Guide(move:move) }
        }.sheetTheme()
    }
}

struct BreakFields: View {
    @Environment(\.colorScheme) var scheme
    @Binding var seconds: Int
    @Binding var transition: Int?
    let grouped: Bool
    var body: some View {
        Section {
            if grouped {
                DurationField(title:"Between exercises",seconds:Binding(get:{ transition ?? 0 },set:{ transition = $0 }))
            }
            DurationField(title:grouped ? "After each round" : "After each set",seconds:$seconds)
        } header: { Text("Rest timer") } footer: {
            Text(grouped ? "Shared by this superset. Choose 0:00 to go straight to the next exercise." : "Choose 0:00 for no automatic break.")
        }.warmRows(scheme)
    }
}

struct DurationField: View {
    let title: String
    @Binding var seconds: Int
    var body: some View {
        DisclosureGroup {
            HStack {
                Picker("Minutes",selection:Binding(get:{ seconds/60 },set:{ seconds = $0*60 + seconds%60 })) {
                    ForEach(0..<60,id:\.self) { Text("\($0) min").tag($0) }
                }
                Picker("Seconds",selection:Binding(get:{ seconds%60 },set:{ seconds = seconds/60*60 + $0 })) {
                    ForEach(0..<60,id:\.self) { Text("\($0) sec").tag($0) }
                }
            }.pickerStyle(.wheel).frame(height:132).clipped()
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach([0,15,30,45,60,90,120,180,300],id:\.self) { value in
                        Button(value == 0 ? "Off" : durationText(value)) { seconds = value }
                            .font(.subheadline.bold()).padding(10).background(Color.blush,in:Capsule()).buttonStyle(.plain)
                    }
                }
            }
        } label: {
            HStack { Text(title); Spacer(); Text(seconds == 0 ? "Off" : durationText(seconds)).monospacedDigit().foregroundStyle(Color.berry) }
        }
    }
}
func durationText(_ n: Int) -> String { String(format:"%d:%02d",n/60,n%60) }
