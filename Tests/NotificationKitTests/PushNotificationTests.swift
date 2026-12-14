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
        #expect(notification.hasAlert)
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

    @Test
    func silentPushHasNoAlert() {
        // Given
        let userInfo: [AnyHashable: Any] = ["aps": ["content-available": 1]]

        // When
        let notification = PushNotification(userInfo: userInfo)

        // Then
        #expect(!notification.hasAlert)
    }
}
