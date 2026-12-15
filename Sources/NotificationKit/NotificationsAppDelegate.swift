import CloudKit
// The delegate receives a thread-safe center and an immutable system response.
@preconcurrency import UserNotifications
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
/// you can also retain this adapter and forward delegate methods to it. In that case,
/// call `Notifications.shared.start()` directly and choose the notification center delegate yourself.
///
/// It registers for remote notifications once the person allows notifications, and at every launch after that.
/// You don't need to override its notification methods: ``Notifications`` has a handler for each event.
@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
@MainActor
open class NotificationsAppDelegate: NSObject, UNUserNotificationCenterDelegate {
    #if canImport(UIKit)
    open func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifications.shared.start()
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
        let isInForeground = application.applicationState != .background
        switch await Notifications.shared.didReceiveRemote(PushNotification(userInfo: userInfo), isInForeground: isInForeground) {
        case .newData: return .newData
        case .noData: return .noData
        case .failed: return .failed
        }
    }
    #else
    open func applicationWillFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        Notifications.shared.start()
    }

    open func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Notifications.shared.didRegister(deviceToken: deviceToken)
    }

    open func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        Notifications.shared.didFailToRegister(error)
    }

    open func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        let notification = PushNotification(userInfo: userInfo)
        let isInForeground = application.isActive
        Task { _ = await Notifications.shared.didReceiveRemote(notification, isInForeground: isInForeground) }
    }
    #endif

    nonisolated open func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let push = PushNotification(content: notification.request.content)
        return await Notifications.shared.willPresent(push)
    }

    // UIKit can snapshot the scene inside this completion when a tap resumes the app.
    nonisolated open func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        Task {
            await self.userNotificationCenter(center, didReceive: response)
            await MainActor.run { completionHandler() }
        }
    }

    @nonobjc
    nonisolated open func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let push = PushNotification(content: response.notification.request.content)
        if let handler = await Notifications.shared.didReceive(push, actionIdentifier: response.actionIdentifier) {
            await handler(response)
        }
    }

    nonisolated open func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        let push = notification.map { PushNotification(content: $0.request.content) }
        Task { @MainActor in Notifications.shared.onOpenSettings?(push) }
    }
}

#if canImport(UIKit)
@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
extension NotificationsAppDelegate: UIApplicationDelegate {}
#else
@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
extension NotificationsAppDelegate: NSApplicationDelegate {}
#endif
