import SwiftUI

enum SectionTab: String, CaseIterable {
    case today = "Today", routines = "Routines", library = "Library", calendar = "Calendar", progress = "Progress"
    var symbol: String {
        switch self {
        case .today: "house"
        case .routines: "dumbbell"
        case .library: "book.closed"
        case .calendar: "calendar"
        case .progress: "chart.xyaxis.line"
        }
    }
}

/// Writes the log away from the screen, so a long one never holds up typing.
/// Changes that arrive during a write are saved together, straight after it.
final class LogWriter: @unchecked Sendable {
    private let queue = DispatchQueue(label: "studio.releve.log", qos: .userInitiated)
    private let lock = NSLock()
    private var waiting: TrainingData?

    func save(_ data: TrainingData, to file: URL, failed: @escaping @MainActor (Error) -> Void) {
        lock.withLock { waiting = data }
        queue.async { [self] in
            let newest = lock.withLock {
                defer { waiting = nil }
                return waiting
            }
            guard let newest else { return }
            do {
                try JSONEncoder().encode(newest).write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
            } catch {
                Task { @MainActor in failed(error) }
            }
        }
    }
    /// Waits until everything is saved.
    func finish() { queue.sync {} }
}

@MainActor @Observable final class Studio {
    var tab = SectionTab.today
    var today = Date.now
    var selectedDate = Date.now
    var run: Workout?
    var barre: BarreClass.Length?
    var errorText: String?
    var data = TrainingData() { didSet { persist() } }
    let file: URL
    let alarm = Alarm()
    private var writable = true
    @ObservationIgnored private let writer = LogWriter()

    /// There is something to lose, and it could be read.
    var worthBackingUp: Bool { writable && !data.log.isEmpty }

    init() {
        var filename = "Releve.json"
        #if DEBUG
        if CommandLine.arguments.contains("-UITest") {
            filename = "UITest.json"
        }
        #endif
        let folder = URL.applicationSupportDirectory
        file = folder.appending(path: filename)
        AutoBackup.shared.use(.init(title: "Releve backup") { [weak self] in
            guard let self, self.writable else { throw CocoaError(.fileReadCorruptFile) }
            let data = self.data
            return {
                let encoder = JSONEncoder()
                encoder.outputFormatting = .sortedKeys
                return try encoder.encode(data)
            }
        })
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            #if DEBUG
            if CommandLine.arguments.contains("-ReminderCheck") {
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    errorText = await Reminders.waiting()
                }
            }
            if CommandLine.arguments.contains("-UITest") && CommandLine.arguments.contains("-Fresh") {
                UserDefaults.standard.removeObject(forKey: Appearance.setting)
                UserDefaults.standard.removeObject(forKey: "warmUps")
                UserDefaults.standard.removeObject(forKey: Reminders.setting)
                UserDefaults.standard.removeObject(forKey: Reminders.time)
                LookStore.shared.look = AppLook()
                DancerStore.shared.dancer = Dancer()
                if CommandLine.arguments.contains("-History") { addHistory() }
                if CommandLine.arguments.contains("-BackupCheck") { errorText = Self.checkBackups() }
                return
            }
            #endif
            if FileManager.default.fileExists(atPath: file.path) {
                data = try JSONDecoder().decode(TrainingData.self, from: Data(contentsOf: file))
                data.fitSteps()
                alarm.set(Bell.rest(data.draft?.restEnd))
            }
        } catch {
            writable = false
            errorText = "Couldn’t read the saved log. Saving is disabled to protect your file. If you have a backup, import it in Settings. \(error.localizedDescription)"
        }
    }

    #if DEBUG
    /// Tries the backup rules on real files in a temporary folder. Returns what went wrong, or that all is well.
    private static func checkBackups() -> String {
        do {
            let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
            func read(_ name: String) throws -> String { try String(contentsOf: folder.appending(path: name), encoding: .utf8) }
            var log = BackupLog()
            log.use(folder: try folder.bookmarkData(), name: "Test")
            func save(_ text: String, keep: Int = 7) throws { log = try AutoBackup.write(log, "Test", keep) { Data(text.utf8) } }
            try save("one")
            try save("two")
            let first = log.copies[0].name
            guard try files() == [first], try read(first) == "two" else { return "The day’s copy wasn’t updated" }
            // Something else changes the file. It must be left alone from now on.
            try Data("theirs".utf8).write(to: folder.appending(path: first))
            try save("two")
            try save("three")
            let second = log.copies.last!.name
            guard second != first, try files().count == 2, try read(first) == "theirs", try read(second) == "three" else { return "A changed copy wasn’t kept" }
            for i in log.copies.indices { log.copies[i].date -= 3 * 86400 }
            try save("four", keep: 1)
            let third = log.copies.last!.name
            guard try files() == [first, third].sorted(), try read(first) == "theirs", try read(third) == "four" else { return "Old copies weren’t tidied safely" }
            return "Backups are safe"
        } catch { return "Backup check failed: \(error)" }
    }
    /// Sixty weeks of made-up sessions for the interface tests.
    private func addHistory() {
        var sample = data
        let routine = Routine(name: "Sample", moves: [Move("goblet", 3, 8), Move("bug", 3, 8)])
        for week in (0..<60).reversed() {
            var workout = sample.begin(routine, on: Day.plus(-7 * week - 7, .now))
            for i in workout.entries.indices {
                workout.entries[i].sets = Array(repeating: LoggedSet(kg: i == 0 ? Double(10 + (60 - week) / 4) : nil, count: 8, done: true), count: 3)
            }
            sample.save(workout)
        }
        data = sample
    }
    #endif

    private func persist() {
        guard writable else { return }
        writer.save(data, to: file) { [weak self] error in
            self?.errorText = "Couldn’t save to this device. \(error.localizedDescription)"
        }
    }
    /// iOS can close the app soon after it leaves the screen.
    func finishSaving() { writer.finish() }
    func restore(_ backup: TrainingData) throws {
        if !writable {
            // Keep the log that couldn’t be read, and start a new one from the backup.
            if FileManager.default.fileExists(atPath: file.path) {
                let kept = "Releve unreadable \(Int(Date.now.timeIntervalSince1970)).json"
                try FileManager.default.moveItem(at: file, to: URL.applicationSupportDirectory.appending(path: kept))
            }
            writable = true
        }
        data = backup
        alarm.set(Bell.rest(backup.draft?.restEnd))
    }
    func openCalendar(_ date: Date) {
        selectedDate = date
        tab = .calendar
    }
    func start(_ r: Routine, on day: Date = .now, minutes: Int? = nil) {
        guard !r.moves.isEmpty else { return }
        if let draft = data.draft {
            run = draft
            return
        }
        let date = Day.same(day, .now) ? Date.now : min(day, .now)
        let session = data.begin(r, on: date, minutes: minutes)
        data.draft = session
        run = session
    }
    func put(_ r: Routine) {
        if let i = data.routines.firstIndex(where: { $0.id == r.id }) { data.routines[i] = r }
        else { data.routines.append(r) }
    }
}

@main struct ReleveApp: App {
    @State private var studio = Studio()
    @Environment(\.scenePhase) private var phase
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage(Appearance.setting) private var appearance = Appearance.automatic
    var body: some Scene {
        WindowGroup {
            Dressed(appearance: appearance) { Root() }
                .environment(studio)
                .modifier(TrainingReminders(studio: studio))
                .modifier(AutoBackups(worthKeeping: studio.worthBackingUp))
                .onChange(of: keepAwake && phase == .active, initial: true) { _, awake in
                    UIApplication.shared.isIdleTimerDisabled = awake
                }
        }
    }
}

struct Root: View {
    @Environment(Studio.self) var studio
    @Environment(\.scenePhase) var phase
    @State private var settings = false
    var body: some View {
        @Bindable var studio = studio
        VStack(spacing: 0) {
            Group {
                switch studio.tab {
                case .today: TodayView(settings: $settings)
                case .routines: RoutinesView()
                case .library: LibraryView()
                case .calendar: CalendarScreen()
                case .progress: ProgressScreen()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let draft = studio.data.draft, studio.tab != .today {
                Button { studio.run = draft } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Resume \(draft.routine.name)").lineLimit(1)
                        Spacer()
                        Text("\(draft.count)/\(draft.total) sets")
                    }.font(.subheadline.bold()).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .padding(.horizontal,22).padding(.vertical,8).frame(minHeight:46)
                }.foregroundStyle(.white).background(Color.berryFill)
            }
            HStack(spacing: 0) {
                ForEach(SectionTab.allCases, id: \.self) { item in
                    let selected = studio.tab == item
                    Button {
                        if item == .calendar { studio.selectedDate = studio.today }
                        studio.tab = item
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: item.symbol)
                                .symbolVariant(selected ? .fill : .none)
                                .font(.system(size: 20, weight: .medium))
                                .frame(height: 25)
                            Text(item.rawValue).font(.fixed(11, selected ? .bold : .medium))
                        }
                        .foregroundStyle(selected ? Color.berry : Color.muted)
                        .frame(maxWidth: 140, minHeight: 57).contentShape(Rectangle())
                    }
                    .accessibilityLabel(item.rawValue)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 7).padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(Color.surface.shadow(.drop(color: Color.shade.opacity(0.05), radius: 11, y: -3)))
            .overlay(alignment: .top) { Divider().opacity(0.5) }
        }
        .buttonStyle(.plain)
        .background(Color.paper.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .sheet(isPresented: $settings) { SettingsScreen() }
        .fullScreenCover(item: $studio.run) { w in
            WorkoutView(session: w, editing: studio.data.log.contains(where: { $0.id == w.id }))
        }
        .fullScreenCover(item: $studio.barre) { BarreScreen(length: $0) }
        .alert("Storage", isPresented: Binding(get: { studio.errorText != nil }, set: { if !$0 { studio.errorText = nil } })) {
            Button("OK") { studio.errorText = nil }
        } message: { Text(studio.errorText ?? "") }
        .onChange(of: phase) { _, new in
            if new == .active { studio.today = .now } else { studio.finishSaving() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in studio.today = .now }
    }
}
