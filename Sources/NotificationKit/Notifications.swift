import Foundation
import Observation
import UserNotifications
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// MARK: - Notifications
/// The app's notifications: permission, device token, and what happens when one arrives.
///
/// Set it up once, when the app starts:
///
/// ```swift
/// @main
/// struct MyApp: App {
///     @UIApplicationDelegateAdaptor(NotificationsAppDelegate.self) private var appDelegate
///
///     init() {
///         Notifications.shared.onDeviceToken = { token in
///             // send the token to your server or provider
///         }
///     }
/// }
/// ```
///
/// Its properties are observable, so views update when the permission or the token changes.
@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
@MainActor
@Observable
public final class Notifications {
    /// The app's notifications.
    public static let shared = Notifications()

    /// Whether the app may show notifications, or `nil` until the app has read it from the system.
    ///
    /// Updated at launch, after ``requestAuthorization(options:)``, and when the app becomes active,
    /// so a change in Settings shows up when the person comes back.
    public private(set) var authorizationStatus: UNAuthorizationStatus?

    /// The device token from Apple Push Notification service, once the app has it.
    ///
    /// Automatic registration starts once the person allows notifications.
    public private(set) var deviceToken: Data?

    /// Why the app couldn't get a device token, for example a missing Push Notifications capability.
    public private(set) var registrationError: (any Error)?

    /// The tap waiting for a view to handle it, such as the one that launched the app.
    /// Dropped when the views on screen don't take it, or when the person leaves the app,
    /// so an old tap never opens a screen later.
    private(set) var pendingTap: PushNotification?

    /// Called with the device token when the app gets it, and at once if it already has one.
    ///
    /// Send the token to your server, or hand it to your provider:
    ///
    /// ```swift
    /// Notifications.shared.onDeviceToken = { token in
    ///     Messaging.messaging().apnsToken = token
    /// }
    /// ```
    @ObservationIgnored public var onDeviceToken: (@MainActor (Data) -> Void)? {
        didSet {
            if let deviceToken { onDeviceToken?(deviceToken) }
        }
    }

    /// Called when a notification arrives: while the app is open, and in the background
    /// for pushes with `content-available`.
    ///
    /// Use it to refresh data. In the background, the app tells the system it got new data
    /// when the closure returns, and that it failed when the closure throws. In the open app, an error is ignored.
    @ObservationIgnored public var onReceive: (@MainActor (PushNotification) async throws -> Void)?

    /// Handles a remote fetch and reports its outcome. Takes precedence over `onReceive`
    /// for fetch callbacks. Foreground presentation still calls `onReceive`.
    @ObservationIgnored public var onBackgroundFetch: (@MainActor (PushNotification) async throws -> ReceiveResult)?

    /// Called when the person taps a notification, while a view opens its screen.
    ///
    /// Use it for work that doesn't belong to a view, such as refreshing the data the screen shows.
    /// To open the screen, use ``SwiftUICore/View/onNotificationTap(_:perform:)`` in your views.
    @ObservationIgnored public var onTap: (@MainActor (PushNotification) async -> Void)?

    /// Called when the person chooses a button you added to the notification with a `UNNotificationCategory`.
    ///
    /// ```swift
    /// Notifications.shared.onAction = { action, notification in
    ///     if action == "archive" {
    ///         try? await inbox.archive(notification.decode(MessagePush.self).id)
    ///     }
    /// }
    /// ```
    @ObservationIgnored public var onAction: (@MainActor (_ action: String, PushNotification) async -> Void)?

    /// Handles custom actions with their original request and any text input.
    /// Read system response fields here, then pass values such as the reply string to your UI.
    /// When installed, this handler takes precedence over `onAction`.
    @ObservationIgnored public var onActionResponse: (@Sendable (UNNotificationResponse) async -> Void)?

    /// Opens the app's notification settings. The system may supply no notification.
    @ObservationIgnored public var onOpenSettings: (@MainActor (PushNotification?) -> Void)?

    /// How a notification shows while the app is open. By default as a banner, in Notification Center, with sound.
    ///
    /// Return `[]` to hide one, for example a message in the chat that's already on screen.
    @ObservationIgnored public var presentationOptions: @MainActor (PushNotification) -> UNNotificationPresentationOptions = { _ in
        [.banner, .list, .sound]
    }

    @ObservationIgnored var registerForRemoteNotifications: @MainActor () -> Void = {
        #if canImport(UIKit)
        UIApplication.shared.registerForRemoteNotifications()
        #else
        NSApplication.shared.registerForRemoteNotifications()
        #endif
    }

    @ObservationIgnored private var didRequestRegistration = false
    @ObservationIgnored private var started = false

    init() {}

    /// The device token as a hexadecimal string, the form most servers expect.
    public var deviceTokenString: String? {
        deviceToken?.map { String(format: "%02x", $0) }.joined()
    }

    /// Asks the person to allow notifications.
    ///
    /// The system shows its alert only the first time; later calls return the person's choice at once.
    ///
    /// - Parameter options: What notifications may do. By default: alerts, badges and sounds.
    /// - Returns: Whether notifications are allowed.
    @discardableResult
    public func requestAuthorization(options: UNAuthorizationOptions = [.alert, .badge, .sound]) async throws -> Bool {
        let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: options)
        await refreshAuthorizationStatus()
        return granted
    }

    /// Reads ``authorizationStatus`` again from the system.
    public func refreshAuthorizationStatus() async {
        update(await UNUserNotificationCenter.current().notificationSettings().authorizationStatus)
    }

    // MARK: Events
    /// Starts permission refresh and lifecycle observation. Safe to call more than once.
    /// Call at launch for manual integration. The app retains ownership of its delegates.
    public func start() {
        guard !started else { return }
        started = true
        Task { await refreshAuthorizationStatus() }
        #if canImport(UIKit)
        let didBecomeActive = UIApplication.didBecomeActiveNotification
        let didLeave = UIApplication.didEnterBackgroundNotification
        #else
        let didBecomeActive = NSApplication.didBecomeActiveNotification
        let didLeave = NSApplication.didResignActiveNotification
        #endif
        NotificationCenter.default.addObserver(forName: didBecomeActive, object: nil, queue: .main) { _ in
            Task { @MainActor in await Notifications.shared.refreshAuthorizationStatus() }
        }
        NotificationCenter.default.addObserver(forName: didLeave, object: nil, queue: .main) { _ in
            Task { @MainActor in Notifications.shared.didLeaveApp() }
        }
    }

    func didLeaveApp() {
        pendingTap = nil
    }

    func update(_ status: UNAuthorizationStatus) {
        authorizationStatus = status
        guard !didRequestRegistration, status != .notDetermined, status != .denied else { return }
        didRequestRegistration = true
        registerForRemoteNotifications()
    }

    func didRegister(deviceToken: Data) {
        didRequestRegistration = true
        self.deviceToken = deviceToken
        registrationError = nil
        onDeviceToken?(deviceToken)
    }

    func didFailToRegister(_ error: any Error) {
        didRequestRegistration = false
        registrationError = error
    }

    func willPresent(_ notification: PushNotification) -> UNNotificationPresentationOptions {
        if let onReceive {
            Task { try? await onReceive(notification) }
        }
        return presentationOptions(notification)
    }

    func didReceiveRemote(_ notification: PushNotification, isInForeground: Bool) async -> ReceiveResult {
        guard !(isInForeground && notification.isVisible) else { return .noData }
        do {
            if let onBackgroundFetch { return try await onBackgroundFetch(notification) }
            guard let onReceive else { return .noData }
            try await onReceive(notification)
            return .newData
        } catch {
            return .failed
        }
    }

    @discardableResult
    func didReceive(_ notification: PushNotification, actionIdentifier: String) async -> (@Sendable (UNNotificationResponse) async -> Void)? {
        switch actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            pendingTap = notification
            await onTap?(notification)
        case UNNotificationDismissActionIdentifier:
            break
        default:
            if let onActionResponse { return onActionResponse }
            await onAction?(actionIdentifier, notification)
        }
        return nil
    }

    func handlePendingTap(_ handle: (PushNotification) -> Bool) {
        guard let pendingTap else { return }
        if handle(pendingTap) {
            self.pendingTap = nil
        } else {
            Task { dropUnclaimedTap(pendingTap.id) }
        }
    }

    /// Runs after every view on screen has seen the tap, so a tap none of them took
    /// never opens a screen that appears later.
    private func dropUnclaimedTap(_ id: UUID) {
        if pendingTap?.id == id { pendingTap = nil }
    }

    /// Outcome reported to the system after handling a remote fetch.
    public enum ReceiveResult: Sendable {
        case newData
        case noData
        case failed
    }
}
