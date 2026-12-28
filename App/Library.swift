import SwiftUI

struct LibraryView: View {
    @Environment(Studio.self) var studio
    var exclude: Set<String> = []
    var pick: ((Exercise) -> Void)?
    @State private var query = ""
    @State private var group = "All"
    @State private var selection: Move?
    @State private var custom = false
    private var results: [Exercise] {
        studio.data.library.filter { e in
            guard !exclude.contains(e.id), group == "All" || e.group == group else { return false }
            let aliases = ["press":"overhead press","walk":"walking pad","first":"plie","front":"tendu front","barRow":"barbell row","plank":"plank","row":"dumbbell row","heel":"dead bug"]
            let needle = query.trimmingCharacters(in:.whitespacesAndNewlines)
            return needle.isEmpty || "\(e.name) \(e.group) \(e.gear.rawValue) \(aliases[e.id] ?? "")".localizedStandardContains(needle)
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing: 13) {
            HStack {
                Text(pick == nil ? "Exercise library" : "Add exercise").display(30)
                Spacer()
                Button { custom = true } label: { Image(systemName:"plus").iconButton() }.accessibilityLabel("New exercise")
            }.padding(.top,12)
            SearchBox(text: $query)
            ScrollView(.horizontal) {
                HStack(spacing: 9) {
                    ForEach(["All","Legs","Glutes","Upper body","Core","Ballet","Cardio","Custom"],id:\.self) { name in
                        Button { group = name } label: {
                            Text(name).font(.subheadline.weight(.semibold)).padding(.horizontal,15).frame(height:37)
                                .foregroundStyle(group == name ? .white : Color.muted)
                                .background(group == name ? Color.berryFill : Color.surface, in:Capsule())
                                .overlay(Capsule().strokeBorder(Color.edge))
                        }.accessibilityAddTraits(group == name ? .isSelected : [])
                    }
                }
            }.scrollIndicators(.hidden)
            ScrollView {
                LazyVGrid(columns:[GridItem(.adaptive(minimum: 290),spacing:12)],spacing:11) {
                    ForEach(results) { ex in
                        Button {
                            if let pick { pick(ex) }
                            else { selection = studio.data.prescription(ex.id) }
                        } label: {
                            HStack(spacing: 11) {
                                PreviewTile(exercise:ex,size:69)
                                VStack(alignment:.leading,spacing: 6) {
                                    Text(ex.name).font(.system(.body,design:.chosen(or:.rounded),weight:.semibold))
                                    Text("\(ex.group) · \(ex.gear.rawValue)").font(.caption).foregroundStyle(Color.muted)
                                }.multilineTextAlignment(.leading)
                                Spacer(minLength:0)
                                Image(systemName: pick == nil ? "chevron.right" : "plus.circle.fill").foregroundStyle(Color.berry)
                            }.panel(11,radius:18)
                        }
                        .accessibilityIdentifier("library-\(ex.id)")
                    }
                }.padding(.bottom,25)
                if results.isEmpty {
                    ContentUnavailableView {
                        VStack(spacing:12) { Figure(picture:"wave").frame(width:120,height:140); Text("No exercises found") }
                    } description: { Text("Change the filter or add your own exercise with +.") }
                }
            }.scrollDismissesKeyboard(.immediately)
        }
        .contentWidth(1050).background(Color.paper)
        .buttonStyle(.plain)
        .sheet(item:$selection) { Guide(move:$0,editable:true) }
        .sheet(isPresented:$custom) {
            NewExercise { ex in
                studio.data.extra.append(ex)
                if let pick { pick(ex) } else { group = "Custom"; query = "" }
            }
        }
    }
}

/// Adds a custom exercise, or changes one.
struct NewExercise: View {
    @Environment(\.colorScheme) var scheme
    @Environment(\.dismiss) var dismiss
    @Environment(Studio.self) var studio
    private let original: Exercise?
    private let add: (Exercise) -> Void
    @State private var name: String
    @State private var gear: Gear
    @State private var side: Bool
    @State private var measure: Measure
    @State private var notes: String
    @State private var picture: String
    init(_ original: Exercise? = nil, add: @escaping (Exercise) -> Void) {
        self.original = original
        self.add = add
        _name = State(initialValue:original?.name ?? "")
        _gear = State(initialValue:original?.gear ?? .other)
        _side = State(initialValue:original?.side ?? false)
        _measure = State(initialValue:original?.measure ?? .reps)
        _notes = State(initialValue:original?.cues.joined(separator:"\n") ?? "")
        _picture = State(initialValue:original?.picture ?? "custom")
    }
    private var changed: Bool {
        original.map { $0.name != name || $0.cues.joined(separator:"\n") != notes || $0.picture != picture } ?? (!name.isEmpty || !notes.isEmpty)
    }
    var body: some View {
        NavigationStack {
            Form {
                let fixed = original.map { studio.data.uses($0.id) } ?? false
                Section {
                    TextField("Name",text:$name)
                    Group {
                        Picker("Equipment",selection:$gear) { ForEach(Gear.allCases,id:\.self) { Text($0.rawValue).tag($0) } }
                        if !gear.weighted {
                            Picker("Track",selection:$measure) { ForEach(Measure.allCases,id:\.self) { Text($0.rawValue).tag($0) } }
                        }
                        Toggle("Each side",isOn:$side)
                    }.disabled(fixed)
                    TextField("Technique notes",text:$notes,axis:.vertical)
                } header: { Text("Exercise") } footer: {
                    if fixed { Text("Equipment and tracking can’t change while a routine or a saved workout uses this exercise.") }
                }.warmRows(scheme)
                Section("Illustration") {
                    Picker("Use a similar movement",selection:$picture) {
                        Text("None").tag("custom")
                        ForEach(Catalog.all) { Text($0.name).tag($0.id) }
                    }
                    if picture != "custom" {
                        Figure(picture:picture).frame(height:140)
                            .background(scheme == .dark ? Color.tile : .clear,in:RoundedRectangle(cornerRadius:15))
                    }
                }.warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper)
                .navigationTitle(original == nil ? "New exercise" : "Edit exercise").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("Save") {
                            let ex = Exercise(id:original?.id ?? UUID().uuidString,name:name.trimmingCharacters(in:.whitespacesAndNewlines),group:"Custom",gear:gear,measure:gear.weighted ? .reps : measure,side:side,cues:notes.isEmpty ? [] : [notes],picture:picture)
                            dismiss()
                            add(ex)
                        }.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    }
                }
        }.sheetTheme().interactiveDismissDisabled(changed)
    }
}

struct PosePair: View {
    let exercise: Exercise
    var height: CGFloat = 165
    var body: some View {
        HStack(spacing: 0) {
            pose(false)
            Image(systemName:"arrow.right").font(.headline).foregroundStyle(Color.berry)
            pose(true)
        }.panel(12,fill:.blush)
    }
    func pose(_ final: Bool) -> some View {
        VStack(spacing:6) {
            Figure(picture:exercise.picture,active:final,paired:true)
                .environment(\.colorScheme,.light).frame(height:height)
                .background(Color.tile,in:RoundedRectangle(cornerRadius:15))
            Text(final ? (exercise.measure == .sec ? "Hold" : "Move") : "Set up").smallLabel()
        }.frame(maxWidth:.infinity)
    }
}

struct Guide: View {
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    let move: Move
    /// Custom exercises can be changed from the library, where nothing else is being edited.
    var editable = false
    @State private var seed = ""
    @State private var saved = false
    @State private var editing = false
    @State private var deleting = false
    private var memo: Binding<String> {
        Binding(get:{ studio.data.memos[move.id] ?? "" },set:{ text in
            let blank = text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
            studio.data.memos[move.id] = blank ? nil : text
        })
    }
    var ex: Exercise { studio.data.exercise(move.id) }
    var body: some View {
        let data = studio.data
        let recommendation = data.plan(move)
        let history = data.history(ex.id)
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    Text(ex.name).display(29)
                    Text("\(ex.gear.rawValue)  ·  \(move.target(ex))").font(.subheadline.weight(.medium)).foregroundStyle(Color.muted)
                    if ex.picture != "custom" { PosePair(exercise:ex) }
                    VStack(alignment:.leading,spacing:6) {
                        Label("My note",systemImage:"pin.fill").font(.subheadline.bold()).foregroundStyle(Color.berry)
                        TextField("Seat height, grip, a cue that helps",text:memo,axis:.vertical)
                            .accessibilityIdentifier("exerciseNote")
                        Text("Shows each time you train this exercise.").font(.caption).foregroundStyle(Color.muted)
                    }.frame(maxWidth:.infinity,alignment:.leading).panel(13,radius:18)
                    ForEach(ex.cues.indices,id:\.self) { i in
                        HStack(alignment:.top,spacing:12) {
                            Text("\(i+1)").font(.subheadline.bold()).foregroundStyle(Color.berry).frame(width:27,height:27).background(Color.petal,in:Circle())
                            Text(ex.cues[i]).frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                        }
                    }
                    if !ex.cues.isEmpty {
                        Text("Move within a comfortable range. Stop if you feel pain.").font(.footnote).foregroundStyle(Color.muted)
                    }
                    VStack(alignment:.leading,spacing:10) {
                        Text(recommendation.stage).smallLabel()
                        Text(recommendation.line(ex,data.unit)).font(.title3.bold())
                        if ex.gear.weighted { Text("Load · \(ex.gear.hint)").font(.caption.weight(.semibold)).foregroundStyle(Color.berry) }
                        Text(recommendation.reason).font(.subheadline).foregroundStyle(Color.muted)
                        if history.isEmpty && ex.gear.weighted {
                            HStack {
                                TextField("Starting weight",text:$seed).keyboardType(.decimalPad)
                                    .padding(.horizontal,12).frame(minHeight:44)
                                    .background(Color.blush,in:RoundedRectangle(cornerRadius:12))
                                    .onChange(of:seed) { _,_ in saved = false }
                                Text(data.unit.rawValue)
                                Button(saved ? "Saved" : "Set weight") {
                                    studio.data.seeds[ex.id] = data.unit.parse(seed)
                                    saved = true
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),to:nil,from:nil,for:nil)
                                }.disabled(!seed.isEmpty && data.unit.parse(seed) == nil)
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).panel()
                    if !history.isEmpty {
                        Text("Past sessions").display(23)
                        ForEach(history.indices,id:\.self) { i in
                            let record = history[i]
                            HStack(alignment:.top) {
                                Text(record.date.formatted(date:.abbreviated,time:.omitted)).font(.subheadline.bold())
                                Spacer()
                                VStack(alignment:.trailing,spacing:4) {
                                    ForEach(record.entry.completed.indices,id:\.self) { n in
                                        let set = record.entry.completed[n]
                                        Text((set.kg.map { data.unit.label($0) + " × " } ?? "") + "\(set.count) \(ex.unit)")
                                    }
                                    Text(record.entry.effort.rawValue).foregroundStyle(Color.berry)
                                }.font(.subheadline)
                            }.panel(13)
                        }
                    }
                    if editable && ex.group == "Custom" {
                        Button { editing = true } label: {
                            Label("Edit exercise",systemImage:"pencil").frame(maxWidth:.infinity).capsuleButton(solid:false)
                        }.buttonStyle(.plain)
                        if data.uses(ex.id) {
                            Text("To delete this exercise, take it out of your routines first. Exercises in saved workouts stay in the library.")
                                .font(.footnote).foregroundStyle(Color.muted)
                        } else {
                            Button("Delete exercise",role:.destructive) { deleting = true }.font(.subheadline)
                                .frame(maxWidth:.infinity,minHeight:44)
                        }
                    }
                }.padding(20)
            }.scrollDismissesKeyboard(.interactively)
            .sheet(isPresented:$editing) { NewExercise(ex) { studio.data.update($0) } }
            .alert("Delete this exercise?",isPresented:$deleting) {
                Button("Delete",role:.destructive) {
                    dismiss()
                    studio.data.remove(move.id)
                }
                Button("Cancel",role:.cancel) {}
            } message: { Text("\(ex.name) will be removed from your library.") }
            .navigationTitle("Exercise guide").navigationBarTitleDisplayMode(.inline)
            .background(Color.paper)
            .toolbar { Button("Done") { dismiss() } }
            .onAppear { seed = data.seeds[ex.id].map(data.unit.display) ?? "" }
        }.sheetTheme()
    }
}
