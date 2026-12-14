import UserNotifications
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// MARK: - NotificationsAppDelegate
/// An app delegate that connects the system's notification callbacks to ``Notifications``.
///
/// Add it to your app:
///
/// ```swift
/// @UIApplicationDelegateAdaptor(NotificationsAppDelegate.self) private var appDelegate
/// ```
///
/// On macOS, use `@NSApplicationDelegateAdaptor`. If your app already has an app delegate,
/// make it a subclass, and call `super` in the methods you override.
///
/// At launch it registers for remote notifications, as Apple recommends doing on every launch.
@MainActor
open class NotificationsAppDelegate: NSObject, UNUserNotificationCenterDelegate {
    #if canImport(UIKit)
    open func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifications.shared.start()
        application.registerForRemoteNotifications()
        return true
    }

    open func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Notifications.shared.didRegister(deviceToken: deviceToken)
    }

    open func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        Notifications.shared.didFailToRegister(error)
    }

    open func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any]
    ) async -> UIBackgroundFetchResult {
        let isActive = application.applicationState == .active
        switch await Notifications.shared.didReceiveRemote(PushNotification(userInfo: userInfo), isActive: isActive) {
        case .newData: return .newData
        case .noData: return .noData
        case .failed: return .failed
        }
    }
    #else
    open func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        Notifications.shared.start()
        NSApplication.shared.registerForRemoteNotifications()
    }

    open func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Notifications.shared.didRegister(deviceToken: deviceToken)
    }

    open func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        Notifications.shared.didFailToRegister(error)
    }

    open func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        let notification = PushNotification(userInfo: userInfo)
        let isActive = application.isActive
        Task { _ = await Notifications.shared.didReceiveRemote(notification, isActive: isActive) }
    }
    #endif

    nonisolated open func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let push = PushNotification(content: notification.request.content)
        return await Notifications.shared.willPresent(push)
    }

    nonisolated open func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let push = PushNotification(content: response.notification.request.content, actionIdentifier: response.actionIdentifier)
        await Notifications.shared.didTap(push)
    }
}

#if canImport(UIKit)
extension NotificationsAppDelegate: UIApplicationDelegate {}
#else
extension NotificationsAppDelegate: NSApplicationDelegate {}
#endif
