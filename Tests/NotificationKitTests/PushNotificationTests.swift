import Foundation
import Testing
import UserNotifications
@testable import NotificationKit

struct PushNotificationTests {
    private struct OrderPush: Decodable, Equatable {
        let orderID: String
        let total: Int
    }

    @Test
    func payloadDecodesIntoYourType() throws {
        // Given
        let notification = PushNotification(userInfo: ["aps": ["alert": "Shipped"], "orderID": "A1", "total": 42])

        // When
        let order = try notification.decode(OrderPush.self)

        // Then
        #expect(order == OrderPush(orderID: "A1", total: 42))
    }

    @Test
    func valuesJSONCannotHoldDoNotBreakDecoding() throws {
        // Given
        let notification = PushNotification(userInfo: ["orderID": "A1", "total": 42, "scheduledAt": Date(), "raw": Data([1])])

        // When
        let order = try notification.decode(OrderPush.self)

        // Then
        #expect(order == OrderPush(orderID: "A1", total: 42))
    }

    @Test
    func payloadOfAnotherShapeDoesNotDecode() {
        // Given
        let notification = PushNotification(userInfo: ["chatID": "C7"])

        // When
        let order = try? notification.decode(OrderPush.self)

        // Then
        #expect(order == nil)
    }

    @Test
    func titleAndBodyComeFromTheAlert() {
        // Given
        let userInfo: [AnyHashable: Any] = ["aps": ["alert": ["title": "Order", "body": "Shipped"]]]

        // When
        let notification = PushNotification(userInfo: userInfo)

        // Then
        #expect(notification.title == "Order")
        #expect(notification.body == "Shipped")
        #expect(notification.isVisible)
    }

    @Test
    func alertTextIsTheBody() {
        // Given
        let userInfo: [AnyHashable: Any] = ["aps": ["alert": "Shipped"]]

        // When
        let notification = PushNotification(userInfo: userInfo)

        // Then
        #expect(notification.title.isEmpty)
        #expect(notification.body == "Shipped")
    }

    @Test(arguments: [(nil, false), ("sound", true), ("badge", true), ("alert", true)] as [(String?, Bool)])
    func onlyAPushWithoutAlertSoundOrBadgeIsSilent(key: String?, isVisible: Bool) {
        // Given
        var aps: [String: Any] = ["content-available": 1]
        if let key { aps[key] = "default" }

        // When
        let notification = PushNotification(userInfo: ["aps": aps])

        // Then
        #expect(notification.isVisible == isVisible)
    }

    private struct ChatPush: Decodable {
        enum Kind: String, Decodable { case chat }
        let type: Kind
        let id: String
    }

    @Test
    func pushOfAnotherKindDoesNotDecode() {
        // Given
        let order = PushNotification(userInfo: ["type": "order", "id": "A1"])
        let chat = PushNotification(userInfo: ["type": "chat", "id": "C7"])

        // When
        let fromOrder = try? order.decode(ChatPush.self)
        let fromChat = try? chat.decode(ChatPush.self)

        // Then
        #expect(fromOrder == nil)
        #expect(fromChat?.id == "C7")
    }
}
