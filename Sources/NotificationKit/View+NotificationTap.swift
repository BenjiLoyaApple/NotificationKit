import SwiftUI

// MARK: - onNotificationTap
@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
extension View {
    /// Runs the action when the person taps a notification.
    ///
    /// A tap that launched the app waits until a view with this modifier appears, so cold launches work too.
    /// Once views with this modifier are on screen, a tap none of them takes is dropped.
    ///
    /// This form takes every tap. Use it once, near the root, or use the typed form on each screen — not both,
    /// or the typed handlers may miss their taps.
    ///
    /// ```swift
    /// NavigationStack(path: $path) { … }
    ///     .onNotificationTap { notification in
    ///         path.append(notification.title)
    ///     }
    /// ```
    public func onNotificationTap(perform action: @escaping (PushNotification) -> Void) -> some View {
        modifier(NotificationTapModifier { notification in
            action(notification)
            return true
        })
    }

    /// Runs the action when the person taps a notification whose payload decodes as the type.
    ///
    /// Taps that don't decode are left for the other views on screen, so each screen can handle its own payload.
    /// A tap none of them takes is dropped, so it never opens a screen that appears later.
    /// When several kinds of push share fields, tell them apart with a one-case enum:
    /// a push of another kind then doesn't decode, and goes to the screen it belongs to.
    ///
    /// ```swift
    /// struct OrderPush: Decodable {
    ///     enum Kind: String, Decodable { case order }
    ///     let type: Kind
    ///     let orderID: String
    /// }
    ///
    /// OrdersView()
    ///     .onNotificationTap(OrderPush.self) { push in
    ///         path.append(push.orderID)
    ///     }
    /// ```
    public func onNotificationTap<Payload: Decodable>(
        _ type: Payload.Type,
        perform action: @escaping (Payload) -> Void
    ) -> some View {
        modifier(NotificationTapModifier { notification in
            guard let payload = try? notification.decode(type) else { return false }
            action(payload)
            return true
        })
    }
}

@available(iOSApplicationExtension, unavailable)
@available(macCatalystApplicationExtension, unavailable)
@available(macOSApplicationExtension, unavailable)
@available(visionOSApplicationExtension, unavailable)
private struct NotificationTapModifier: ViewModifier {
    let handle: (PushNotification) -> Bool

    func body(content: Content) -> some View {
        content.onChange(of: Notifications.shared.pendingTap?.id, initial: true) {
            Notifications.shared.handlePendingTap(handle)
        }
    }
}
