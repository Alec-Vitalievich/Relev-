import SwiftUI
import UniformTypeIdentifiers

struct TrainingBackup: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: TrainingData
    init(data: TrainingData) { self.data = data }
    init(configuration:ReadConfiguration) throws {
        data = try JSONDecoder().decode(TrainingData.self, from:configuration.file.regularFileContents ?? Data())
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:try JSONEncoder().encode(data))
    }
}


struct SettingsScreen: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    @Environment(\.dismiss) var dismiss
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage(Appearance.setting) private var appearance = Appearance.automatic
    @AppStorage(Alarm.setting) private var alerts = true
    @AppStorage("warmUps") private var warmUps = true
    @State private var backup = false
    @State private var restore = false
    @State private var message: String?
    @State private var incoming: TrainingData?
    @State private var help = false
    var body: some View {
        @Bindable var studio = studio
        NavigationStack {
            Form {
                Section {
                    Picker("Appearance",selection:$appearance) {
                        ForEach(Appearance.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.accessibilityIdentifier("appearancePicker").recoloured()
                    Text("Automatic follows your device.").font(.footnote).foregroundStyle(Color.muted)
                    NavigationLink { DancerScreen(closes:false) } label: {
                        HStack { Text("My dancer"); Spacer(); Portrait(width:34) }
                    }.accessibilityIdentifier("dancerSettings")
                    NavigationLink("Colours and fonts") { LookScreen() }.accessibilityIdentifier("lookSettings")
                }.warmRows(scheme)
                Section("Weights") {
                    Picker("Unit",selection:$studio.data.unit) {
                        Text("Kilograms").tag(Mass.kg)
                        Text("Pounds").tag(Mass.lb)
                    }.recoloured().onChange(of:studio.data.unit) { _,_ in studio.data.fitSteps() }
                    step("Dumbbells & other",value:$studio.data.increment)
                    step("Barbell",value:$studio.data.barIncrement)
                    barLink
                    Text("Choose the smallest available increase. With two dumbbells, enter the weight of one. For a barbell, include the bar. Switching units converts existing weights and picks the nearest usual increase.").font(.footnote).foregroundStyle(Color.muted)
                }.warmRows(scheme)
                Section("Workout") {
                    Toggle("Keep screen awake", isOn:$keepAwake)
                    Text("Prevents Auto-Lock while Relevé is active. Turn off to save battery.").font(.footnote).foregroundStyle(Color.muted)
                    Toggle("Start rest timer automatically",isOn:$studio.data.autoRest)
                    Toggle("Alert when a timer ends",isOn:$alerts)
                    Text("Plays a sound or vibrates while Relevé is open. Allow notifications for Relevé in the Settings app to hear it when your device is locked.").font(.footnote).foregroundStyle(Color.muted)
                    Toggle("Suggest warm-up sets",isOn:$warmUps)
                    Text("Shows lighter sets to do before your first working set with weights.").font(.footnote).foregroundStyle(Color.muted)
                    Button("How streaks and weight targets work") { help = true }
                }.warmRows(scheme)
                Section("Reminders") { ReminderRows() }.warmRows(scheme)
                Section("Your data") {
                    Text("Your routines, sets and notes stay on this device. To move them to another device, export a backup and import it there.").font(.subheadline)
                    Button("Export backup",systemImage:"square.and.arrow.up") { backup = true }
                    Button("Import backup",systemImage:"square.and.arrow.down") { restore = true }
                }.warmRows(scheme)
                Section("Automatic backups") {
                    AutoBackupRows()
                    Text("Pick a folder once, such as one in iCloud Drive. A copy is saved there when you leave Relevé, and the last 7 days are kept. Anyone who can open that folder can read them.").font(.footnote).foregroundStyle(Color.muted)
                }.warmRows(scheme)
            }.scrollContentBackground(.hidden).background(Color.paper)
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .onChange(of:alerts) { _,_ in studio.alarm.set(Bell.rest(studio.data.draft?.restEnd)) }
            .sheet(isPresented:$help) { AboutProgress() }
            .fileExporter(isPresented:$backup,document:TrainingBackup(data:studio.data),contentType:.json,defaultFilename:"Releve backup") { r in
                if case .failure(let error) = r { message = error.localizedDescription }
            }
            .fileImporter(isPresented:$restore,allowedContentTypes:[.json]) { r in
                do {
                    let url = try r.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    var imported = try JSONDecoder().decode(TrainingData.self,from:Data(contentsOf:url))
                    guard imported.canRestore else { throw CocoaError(.fileReadCorruptFile) }
                    imported.fitSteps()
                    imported.log.sort { $0.date > $1.date }
                    incoming = imported
                } catch { message = "Couldn’t open a valid Relevé backup. \(error.localizedDescription)" }
            }
            .alert("Replace local data?",isPresented:Binding(get:{incoming != nil},set:{if !$0 { incoming = nil }}),presenting:incoming) { data in
                Button("Replace",role:.destructive) {
                    do { try studio.restore(data) } catch { message = error.localizedDescription }
                }
                Button("Cancel",role:.cancel) {}
            } message: { data in Text("The backup contains \(counted(data.log.count,"workout")) and \(counted(data.routines.count,"routine")). It will replace your local log, settings and unfinished session.") }
            .alert("Backup",isPresented:Binding(get:{message != nil},set:{ if !$0 { message = nil } })) { Button("OK") {} } message: { Text(message ?? "") }
        }.sheetTheme()
    }

    private var barLink: some View {
        let chosen = studio.data.bar.weight.tidy + " " + studio.data.unit.rawValue + " bar"
        return NavigationLink { BarScreen() } label: { LabeledContent("Bar and plates",value:chosen) }
            .accessibilityIdentifier("barSettings")
    }

    func step(_ title:String,value:Binding<Double>) -> some View {
        let unit = studio.data.unit
        return Picker(title,selection:value) {
            Text(unit.label(value.wrappedValue)).tag(value.wrappedValue)
            ForEach(WeightStep.choices.filter { abs($0/unit.factor-value.wrappedValue) > 0.001 },id:\.self) { n in
                Text("\(n.tidy) \(unit.rawValue)").tag(n/unit.factor)
            }
        }.recoloured()
    }
}

/// Changes show straight away, here and in the rest of the app.
struct LookScreen: View {
    @Environment(\.colorScheme) var scheme
    var body: some View {
        @Bindable var store = LookStore.shared
        Form {
            Section("Colour") {
                ThemeGrid(accent:0xC52E61).padding(.vertical,6)
                ColorPicker("Choose my own colour",selection:.customLook,supportsOpacity:false)
                Text("Shades are worked out for you, so words stay easy to read. The painted covers and your dancer keep their own colours.").font(.footnote).foregroundStyle(Color.muted)
            }.warmRows(scheme)
            Section("Lettering") {
                Picker("Text",selection:$store.look.text) {
                    ForEach(AppLook.Lettering.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.accessibilityIdentifier("textFont").recoloured()
                Picker("Headings",selection:$store.look.headings) {
                    Text("Book").tag(AppLook.Headings.original)
                    Text("Match the text").tag(AppLook.Headings.matching)
                }.accessibilityIdentifier("headingFont").recoloured()
            }.warmRows(scheme)
            Section {
                Picker("Text size",selection:$store.look.size) {
                    ForEach(AppLook.Size.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
            } header: { Text("Text size") } footer: { Text("Standard follows the text size on your device.") }.warmRows(scheme)
            Section {
                Button("Back to the original look") { store.look = AppLook() }.disabled(store.look == AppLook())
            }.warmRows(scheme)
        }.scrollContentBackground(.hidden).background(Color.paper)
        .navigationTitle("Colours and fonts").navigationBarTitleDisplayMode(.inline)
    }
}

struct BarScreen: View {
    @Environment(\.colorScheme) var scheme
    @Environment(Studio.self) var studio
    private var unit: Mass { studio.data.unit }
    private var bars: [Double] {
        let choices = BarSetup.bars(unit), chosen = studio.data.bar.weight
        return choices.contains(chosen) ? choices : (choices + [chosen]).sorted()
    }
    private var sizes: [Double] {
        Set(BarSetup.sizes(unit) + studio.data.bar.plates).sorted(by:>)
    }
    var body: some View {
        @Bindable var studio = studio
        Form {
            Section {
                Picker("Bar weight",selection:$studio.data.bar.weight) {
                    ForEach(bars,id:\.self) { Text(label($0)).tag($0) }
                }.accessibilityIdentifier("barWeight")
            } footer: {
                Text("While you train with a barbell, Relevé shows which plates to put on each side.")
            }.warmRows(scheme)
            Section {
                ForEach(sizes,id:\.self) { plate in
                    Toggle(label(plate),isOn:owned(plate))
                }
            } header: { Text("Your plates") } footer: {
                Text("Turn on the sizes you have. Relevé assumes there are enough pairs of each. Kilograms and pounds keep separate bars and plates.")
            }.warmRows(scheme)
        }.scrollContentBackground(.hidden).background(Color.paper)
        .navigationTitle("Bar and plates").navigationBarTitleDisplayMode(.inline)
    }

    private func label(_ weight:Double) -> String { "\(weight.tidy) \(unit.rawValue)" }
    private func owned(_ plate:Double) -> Binding<Bool> {
        Binding(get:{ studio.data.bar.plates.contains(plate) },set:{ studio.data.bar.set(plate,owned:$0) })
    }
}
