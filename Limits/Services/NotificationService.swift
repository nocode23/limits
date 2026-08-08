import Foundation
import UserNotifications
import os

/// Thin wrapper around local (non-push) notifications — no server involved,
/// nothing leaves the device.
@MainActor
final class NotificationService: NSObject {
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "NotificationService")

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            logger.error("Notification authorization failed: \(error, privacy: .public)")
        }
    }

    func send(title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            logger.error("Failed to schedule notification: \(error, privacy: .public)")
        }
    }
}

extension NotificationService: UNUserNotificationCenterDelegate {
    // The delegate protocol itself isn't main-actor isolated and can be called
    // from any thread, unlike the rest of this class.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
