import Foundation
import UserNotifications

// MARK: - PushNotification
/// A notification the app received or the person tapped.
///
/// It also works in app extensions, such as a Notification Service Extension that decodes the payload.
///
/// Read your own fields with ``decode(_:decoder:)``:
///
/// ```swift
/// struct OrderPush: Decodable {
///     let orderID: String
/// }
///
/// let order = try notification.decode(OrderPush.self)
/// ```
public struct PushNotification: Identifiable, @unchecked Sendable {
    /// A new value for every delivery, so the same notification tapped twice is handled twice.
    public let id = UUID()
    /// The notification's title, or an empty string.
    public let title: String
    /// The notification's text, or an empty string.
    public let body: String
    /// The whole payload, including the `aps` dictionary.
    // Payloads hold only immutable property-list values, so they're safe to share.
    public let userInfo: [AnyHashable: Any]

    /// Creates a notification, for example to test your handlers or to build a preview.
    public init(title: String = "", body: String = "", userInfo: [AnyHashable: Any] = [:]) {
        self.title = title
        self.body = body
        self.userInfo = userInfo
    }

    nonisolated init(content: UNNotificationContent) {
        self.init(title: content.title, body: content.body, userInfo: content.userInfo)
    }

    init(userInfo: [AnyHashable: Any]) {
        let alert = (userInfo["aps"] as? [String: Any])?["alert"]
        let fields = alert as? [String: Any]
        self.init(
            title: fields?["title"] as? String ?? "",
            body: fields?["body"] as? String ?? alert as? String ?? "",
            userInfo: userInfo
        )
    }

    /// Decodes your fields from the payload.
    ///
    /// The payload is read as JSON, so your type gets every top-level key you send, and ignores the rest.
    /// Values JSON can't hold, such as a `Date` in a local notification's `userInfo`, are left out.
    /// Give the type at least one required property: a type whose properties are all optional
    /// decodes from any payload.
    ///
    /// - Parameters:
    ///   - type: The type to decode.
    ///   - decoder: The decoder to use, for example one with your date or key strategy.
    /// - Throws: `DecodingError` when the payload doesn't match the type.
    public func decode<T: Decodable>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder()) throws -> T {
        let fields = userInfo.compactMap { key, value -> (String, Any)? in
            guard let key = key as? String, JSONSerialization.isValidJSONObject([key: value]) else { return nil }
            return (key, value)
        }
        let object = Dictionary(fields) { first, _ in first }
        return try decoder.decode(type, from: JSONSerialization.data(withJSONObject: object))
    }

    var isVisible: Bool {
        guard let aps = userInfo["aps"] as? [String: Any] else { return false }
        return aps["alert"] != nil || aps["sound"] != nil || aps["badge"] != nil
    }
}
