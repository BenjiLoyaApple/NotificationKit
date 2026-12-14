import Foundation
import UserNotifications

// MARK: - PushNotification
/// A notification the app received or the person tapped.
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
    /// The action the person chose, such as a button you added with a category.
    ///
    /// `UNNotificationDefaultActionIdentifier` when they tapped the notification itself;
    /// `nil` when the notification arrived without a tap.
    public let actionIdentifier: String?

    /// Creates a notification, for example to test your handlers or to build a preview.
    public init(title: String = "", body: String = "", userInfo: [AnyHashable: Any] = [:], actionIdentifier: String? = nil) {
        self.title = title
        self.body = body
        self.userInfo = userInfo
        self.actionIdentifier = actionIdentifier
    }

    nonisolated init(content: UNNotificationContent, actionIdentifier: String? = nil) {
        self.init(title: content.title, body: content.body, userInfo: content.userInfo, actionIdentifier: actionIdentifier)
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
    ///
    /// - Parameters:
    ///   - type: The type to decode.
    ///   - decoder: The decoder to use, for example one with your date or key strategy.
    /// - Throws: `DecodingError` when the payload doesn't match the type.
    public func decode<T: Decodable>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder()) throws -> T {
        let object = Dictionary(userInfo.compactMap { key, value in (key as? String).map { ($0, value) } }) { first, _ in first }
        guard JSONSerialization.isValidJSONObject(object) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "The payload isn't valid JSON."))
        }
        return try decoder.decode(type, from: JSONSerialization.data(withJSONObject: object))
    }

    var hasAlert: Bool {
        (userInfo["aps"] as? [String: Any])?["alert"] != nil
    }
}
