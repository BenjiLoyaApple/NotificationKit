import SwiftUI

// MARK: - onNotificationTap
extension View {
    /// Runs the action when the person taps a notification.
    ///
    /// A tap that launched the app waits until a view with this modifier appears, so cold launches work too.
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
    /// Taps that don't decode are left for other views, so each screen can handle its own payload:
    ///
    /// ```swift
    /// struct OrderPush: Decodable {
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

private struct NotificationTapModifier: ViewModifier {
    let handle: (PushNotification) -> Bool

    func body(content: Content) -> some View {
        content.onChange(of: Notifications.shared.pendingTap?.id, initial: true) {
            Notifications.shared.handlePendingTap(handle)
        }
    }
}
