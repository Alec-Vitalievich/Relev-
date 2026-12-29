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
