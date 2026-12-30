import SwiftUI
import AudioToolbox
import UserNotifications

/// Alerts when a rest or timed exercise ends. Relevé plays a sound while it is open.
/// iOS delivers a notification when the app is in the background.
@MainActor final class Alarm {
    static let setting = "restAlerts"
    // A hold on both sides has the most: go, change sides, go, time’s up.
    private let ids = ["Releve.timer", "Releve.timer.2", "Releve.timer.3", "Releve.timer.4"]
    private var bells: [Bell] = []
    private var wait: Task<Void, Never>?
    private var enabled: Bool { UserDefaults.standard.object(forKey: Self.setting) as? Bool ?? true }

    /// Replaces the previous alarms. Pass none to cancel them.
    /// Without notifications they only sound while the app is open.
    func set(_ all: [Bell], notify: Bool = true) {
        wait?.cancel()
        bells = []
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        let coming = all.filter { $0.date > .now }
        let next = notify ? Array(coming.prefix(ids.count)) : coming
        guard enabled, !next.isEmpty else { return }
        bells = next
        wait = Task {
            for bell in next {
                try? await Task.sleep(for: .seconds(max(0, bell.date.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                // A suspended app wakes up late, after iOS has already shown the notification.
                guard UIApplication.shared.applicationState != .background, Date.now.timeIntervalSince(bell.date) < 2 else { continue }
                AudioServicesPlayAlertSound(1007)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            bells = []
        }
        guard notify else { return }
        #if DEBUG
        // The permission prompt would cover the screen during UI tests.
        if CommandLine.arguments.contains("-UITest") { return }
        #endif
        Task {
            // iOS only asks the first time.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            for (id, bell) in zip(ids, next) {
                guard bells == next else { break }
                guard bell.date > .now else { continue }
                let content = UNMutableNotificationContent()
                content.title = bell.title
                content.body = bell.text
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, bell.date.timeIntervalSinceNow), repeats: false)
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
            // The timer may have changed while iOS was adding the requests.
            if bells != next { set(bells) }
        }
    }
}

/// Notifications on the days that have a routine. Off until someone switches them on.
@MainActor enum Reminders {
    static let setting = "trainingReminder"
    static let time = "trainingReminderTime"
    /// Five in the afternoon, in minutes after midnight.
    static let usual = 17 * 60
    private static let ids = (0..<28).map { "Releve.day.\($0)" }
    private static var work: Task<Void, Never>?

    /// Replaces the earlier reminders. Pass none to turn them off.
    static func set(_ bells: [Bell]) {
        let earlier = work
        earlier?.cancel()
        work = Task {
            await earlier?.value
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: ids)
            center.removeDeliveredNotifications(withIdentifiers: ids)
            for (id, bell) in zip(ids, bells) {
                guard !Task.isCancelled else { return }
                let content = UNMutableNotificationContent()
                content.title = bell.title
                content.body = bell.text
                content.sound = .default
                // Without a time zone, it follows the clock on the device.
                let moment = Day.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: bell.date)
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: moment, repeats: false)))
            }
        }
    }
    /// Asks the first time. False when notifications are turned off for the app.
    static func allowed() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
    }
    static func blocked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }
    #if DEBUG
    /// What iOS is holding, for the interface tests.
    static func waiting() async -> String {
        await work?.value
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests().filter { ids.contains($0.identifier) }
        return "\(requests.count) reminders waiting"
    }
    #endif
}

/// Everything the reminders depend on. They are only planned again when one of these changes.
struct ReminderPlan: Equatable {
    var on: Bool
    var time: Int
    var routines: [Routine]
    var trained: Bool
    var today: Date
}

/// Goes around the whole app.
struct TrainingReminders: ViewModifier {
    let studio: Studio
    @AppStorage(Reminders.setting) private var on = false
    @AppStorage(Reminders.time) private var time = Reminders.usual
    func body(content: Content) -> some View {
        let plan = ReminderPlan(on: on, time: time, routines: studio.data.routines, trained: studio.data.trained(on: studio.today), today: Day.start(studio.today))
        content.onChange(of: plan, initial: true) { _, plan in
            var bells = plan.on ? studio.data.reminders(at: plan.time) : []
            #if DEBUG
            if CommandLine.arguments.contains("-ReminderSoon"), !bells.isEmpty { bells[0].date = .now + 40 }
            #endif
            Reminders.set(bells)
        }
    }
}

/// The controls for the settings page.
struct ReminderRows: View {
    @Environment(Studio.self) var studio
    @Environment(\.scenePhase) private var phase
    @AppStorage(Reminders.setting) private var on = false
    @AppStorage(Reminders.time) private var time = Reminders.usual
    @State private var blocked = false
    private var clock: Binding<Date> {
        Binding {
            Day.calendar.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: studio.today) ?? studio.today
        } set: {
            time = Day.calendar.component(.hour, from: $0) * 60 + Day.calendar.component(.minute, from: $0)
        }
    }
    private var note: String {
        if blocked { return "Notifications are turned off for Relevé. Allow them in the Settings app to get reminders." }
        guard on else { return "A notification on the days you’ve planned in Routines." }
        guard let next = studio.data.reminders(at: time).first else {
            return "None of your routines has a day yet. Open one in Routines and choose its days."
        }
        return "Next: " + next.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).hour().minute()) + ". You won’t get one on a day you’ve already trained. Reminders stop after four weeks away from Relevé."
    }
    var body: some View {
        Toggle("Remind me on training days", isOn: Binding(get: { on }, set: { new in
            on = new
            guard new else { return }
            Task {
                blocked = !(await Reminders.allowed())
                if blocked { on = false }
            }
        })).accessibilityIdentifier("trainingReminder")
        if on {
            DatePicker("Time", selection: clock, displayedComponents: .hourAndMinute).accessibilityIdentifier("reminderTime")
        }
        Text(note).font(.footnote).foregroundStyle(Color.muted).accessibilityIdentifier("reminderNote")
            // Someone may allow or turn off notifications in the Settings app and come back.
            .task(id: phase) { if phase == .active { blocked = await Reminders.blocked() } }
    }
}
