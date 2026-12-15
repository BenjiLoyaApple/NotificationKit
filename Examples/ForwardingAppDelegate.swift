import NotificationKit
import UserNotifications
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// Use this pattern inside your existing delegate. Keep its superclass and setup.
@MainActor
final class ForwardingAppDelegate: NSObject, UNUserNotificationCenterDelegate {
    private let notifications = NotificationsAppDelegate()

    private func startNotifications() {
        UNUserNotificationCenter.current().delegate = self
        Notifications.shared.start()
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await notifications.userNotificationCenter(center, willPresent: notification)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        notifications.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        notifications.userNotificationCenter(center, openSettingsFor: notification)
    }
}

#if canImport(UIKit)
extension ForwardingAppDelegate: UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        startNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        notifications.application(application, didRegisterForRemoteNotificationsWithDeviceToken: token)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        notifications.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        await notifications.application(application, didReceiveRemoteNotification: userInfo)
    }
}
#else
extension ForwardingAppDelegate: NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        startNotifications()
    }

    func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        notifications.application(application, didRegisterForRemoteNotificationsWithDeviceToken: token)
    }

    func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        notifications.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    }

    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        notifications.application(application, didReceiveRemoteNotification: userInfo)
    }
}
#endif
