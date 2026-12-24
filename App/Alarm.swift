import SwiftUI
import AudioToolbox
import UserNotifications

/// Alerts when a rest or timed exercise ends. Relevé plays a sound while it is open.
/// iOS delivers a notification when the app is in the background.
@MainActor final class Alarm {
    static let setting = "restAlerts"
    private let id = "Releve.timer"
    private var end: Date?
    private var hold = false
    private var wait: Task<Void, Never>?
    private var enabled: Bool { UserDefaults.standard.object(forKey: Self.setting) as? Bool ?? true }

    /// Replaces the previous alarm. Pass nil to cancel it.
    func set(_ date: Date?, hold: Bool = false) {
        wait?.cancel()
        end = nil
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard enabled, let date, date > .now else { return }
        end = date
        self.hold = hold
        wait = Task {
            try? await Task.sleep(for: .seconds(date.timeIntervalSinceNow))
            guard !Task.isCancelled else { return }
            end = nil
            // A suspended app wakes up late, after iOS has already shown the notification.
            guard UIApplication.shared.applicationState != .background, Date.now.timeIntervalSince(date) < 2 else { return }
            AudioServicesPlayAlertSound(1007)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        #if DEBUG
        // The permission prompt would cover the screen during UI tests.
        if CommandLine.arguments.contains("-UITest") { return }
        #endif
        Task {
            // iOS only asks the first time.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true,
                  end == date, date > .now else { return }
            let content = UNMutableNotificationContent()
            content.title = hold ? "Time’s up" : "Rest complete"
            content.body = hold ? "Check off your set in Relevé." : "Ready for your next set."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, date.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            // The timer may have changed while iOS was adding the request.
            if end != date { set(end, hold: self.hold) }
        }
    }
}
