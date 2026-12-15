import Foundation
import Testing
import UserNotifications
@testable import NotificationKit

@MainActor
struct NotificationsTests {
    private struct OrderPush: Decodable {
        let orderID: String
    }

    private struct Failure: Error {}

    @Test
    func failedRegistrationRetriesOnceOnTheNextAllowedRefresh() {
        let notifications = Notifications()
        var attempts = 0
        notifications.registerForRemoteNotifications = { attempts += 1 }
        notifications.update(.authorized)
        notifications.didFailToRegister(Failure())

        #expect(notifications.registrationError is Failure)
        notifications.update(.denied)
        #expect(attempts == 1)
        notifications.update(.authorized)
        notifications.update(.authorized)
        #expect(attempts == 2)

        notifications.didRegister(deviceToken: Data([1]))
        notifications.update(.authorized)
        #expect(notifications.registrationError == nil)
        #expect(attempts == 2)
    }

    @Test(arguments: [Notifications.ReceiveResult.newData, .noData, .failed])
    func fetchReportsTheExplicitResultOnce(_ result: Notifications.ReceiveResult) async {
        let notifications = Notifications()
        notifications.onReceive = { _ in Issue.record("Fetch was delivered twice") }
        var deliveries = 0
        notifications.onBackgroundFetch = { _ in
            deliveries += 1
            return result
        }

        let reported = await notifications.didReceiveRemote(PushNotification(), isInForeground: false)
        #expect(reported == result)
        #expect(deliveries == 1)
    }

    @Test
    func fetchFailureAndForegroundPresentationUseSeparatePaths() async {
        let notifications = Notifications()
        var deliveries = 0
        notifications.onBackgroundFetch = { _ in
            deliveries += 1
            throw Failure()
        }
        let alert = PushNotification(userInfo: ["aps": ["alert": "Hello"]])
        let skipped = await notifications.didReceiveRemote(alert, isInForeground: true)
        #expect(skipped == .noData)
        #expect(deliveries == 0)
        let failed = await notifications.didReceiveRemote(PushNotification(), isInForeground: true)
        #expect(failed == .failed)
        #expect(deliveries == 1)
    }

    @Test
    func onlyCustomButtonsSelectTheFullResponseHandler() async {
        let notifications = Notifications()
        let push = PushNotification()
        notifications.onAction = { _, _ in Issue.record("Custom action was delivered twice") }
        notifications.onActionResponse = { _ in }

        let reply = await notifications.didReceive(push, actionIdentifier: "reply")
        #expect(reply != nil)
        #expect(notifications.pendingTap == nil)
        let dismiss = await notifications.didReceive(push, actionIdentifier: UNNotificationDismissActionIdentifier)
        #expect(dismiss == nil)
        #expect(notifications.pendingTap == nil)
        let tap = await notifications.didReceive(push, actionIdentifier: UNNotificationDefaultActionIdentifier)
        #expect(tap == nil)
        #expect(notifications.pendingTap?.id == push.id)
    }

    @Test
    func tokenIsGivenToAHandlerSetLater() {
        // Given
        let notifications = Notifications()
        notifications.didRegister(deviceToken: Data([0x0a, 0xff]))
        var received: Data?

        // When
        notifications.onDeviceToken = { received = $0 }

        // Then
        #expect(received == Data([0x0a, 0xff]))
        #expect(notifications.deviceTokenString == "0aff")
    }

    @Test
    func newTokenReachesTheHandler() {
        // Given
        let notifications = Notifications()
        var received: [Data] = []
        notifications.onDeviceToken = { received.append($0) }

        // When
        notifications.didRegister(deviceToken: Data([1]))
        notifications.didRegister(deviceToken: Data([2]))

        // Then
        #expect(received == [Data([1]), Data([2])])
    }

    @Test
    func tapWaitsForAViewThatHandlesIt() async {
        // Given
        let notifications = Notifications()
        await notifications.didReceive(PushNotification(userInfo: ["orderID": "A1"]), actionIdentifier: UNNotificationDefaultActionIdentifier)
        var orders: [String] = []

        // When
        notifications.handlePendingTap { notification in
            (try? notification.decode([String: Int].self)) != nil
        }
        notifications.handlePendingTap { notification in
            guard let order = try? notification.decode(OrderPush.self) else { return false }
            orders.append(order.orderID)
            return true
        }

        // Then
        #expect(orders == ["A1"])
        #expect(notifications.pendingTap == nil)
    }

    @Test
    func tapNoViewOnScreenTakesIsDropped() async {
        // Given
        let notifications = Notifications()
        await notifications.didReceive(PushNotification(userInfo: ["chatID": "C7"]), actionIdentifier: UNNotificationDefaultActionIdentifier)
        var orders: [String] = []

        // When
        notifications.handlePendingTap { notification in
            guard let order = try? notification.decode(OrderPush.self) else { return false }
            orders.append(order.orderID)
            return true
        }
        await Task.yield()

        // Then
        #expect(orders.isEmpty)
        #expect(notifications.pendingTap == nil)
    }

    @Test
    func newTapIsNotDroppedForAnEarlierOne() async {
        // Given
        let notifications = Notifications()
        await notifications.didReceive(PushNotification(userInfo: ["chatID": "C7"]), actionIdentifier: UNNotificationDefaultActionIdentifier)
        notifications.handlePendingTap { _ in false }

        // When
        await notifications.didReceive(PushNotification(userInfo: ["orderID": "A1"]), actionIdentifier: UNNotificationDefaultActionIdentifier)
        await Task.yield()

        // Then
        #expect(notifications.pendingTap?.userInfo["orderID"] as? String == "A1")
    }

    @Test
    func backgroundPushReportsNewData() async {
        // Given
        let notifications = Notifications()
        var received: [String] = []
        notifications.onReceive = { received.append($0.body) }

        // When
        let result = await notifications.didReceiveRemote(PushNotification(body: "Sync"), isInForeground: false)

        // Then
        #expect(result == .newData)
        #expect(received == ["Sync"])
    }

    @Test
    func failedRefreshReportsFailure() async {
        // Given
        let notifications = Notifications()
        notifications.onReceive = { _ in throw Failure() }

        // When
        let result = await notifications.didReceiveRemote(PushNotification(), isInForeground: false)

        // Then
        #expect(result == .failed)
    }

    @Test
    func withoutAHandlerThereIsNoData() async {
        // Given
        let notifications = Notifications()

        // When
        let result = await notifications.didReceiveRemote(PushNotification(), isInForeground: false)

        // Then
        #expect(result == .noData)
    }

    @Test
    func visiblePushInTheOpenAppIsHandledOnce() async {
        // Given
        let notifications = Notifications()
        var count = 0
        notifications.onReceive = { _ in count += 1 }
        let push = PushNotification(userInfo: ["aps": ["alert": "Hi", "content-available": 1]])

        // When
        let result = await notifications.didReceiveRemote(push, isInForeground: true)

        // Then
        #expect(result == .noData)
        #expect(count == 0)
    }

    @Test
    func presentationFollowsYourRule() {
        // Given
        let notifications = Notifications()
        notifications.presentationOptions = { $0.title == "Muted" ? [] : [.banner] }

        // When
        let muted = notifications.willPresent(PushNotification(title: "Muted"))
        let shown = notifications.willPresent(PushNotification(title: "Order"))

        // Then
        #expect(muted == [])
        #expect(shown == [.banner])
    }

    @Test
    func dismissingANotificationDoesNothing() async {
        // Given
        let notifications = Notifications()
        var events: [String] = []
        notifications.onTap = { _ in events.append("tap") }
        notifications.onAction = { action, _ in events.append(action) }

        // When
        await notifications.didReceive(PushNotification(userInfo: ["orderID": "A1"]), actionIdentifier: UNNotificationDismissActionIdentifier)

        // Then
        #expect(notifications.pendingTap == nil)
        #expect(events.isEmpty)
    }

    @Test
    func buttonGoesToTheActionHandlerAndOpensNothing() async {
        // Given
        let notifications = Notifications()
        var actions: [String] = []
        notifications.onAction = { action, notification in actions.append("\(action) \(notification.body)") }

        // When
        await notifications.didReceive(PushNotification(body: "A2"), actionIdentifier: "archive")

        // Then
        #expect(actions == ["archive A2"])
        #expect(notifications.pendingTap == nil)
    }

    @Test
    func tapRunsTheTapHandlerAndWaitsForAView() async {
        // Given
        let notifications = Notifications()
        var tapped: [String] = []
        notifications.onTap = { tapped.append($0.body) }

        // When
        await notifications.didReceive(PushNotification(body: "A1"), actionIdentifier: UNNotificationDefaultActionIdentifier)

        // Then
        #expect(tapped == ["A1"])
        #expect(notifications.pendingTap?.body == "A1")
    }

    @Test
    func permissionIsUnknownUntilRead() {
        // Given
        let notifications = Notifications()

        // When
        let status = notifications.authorizationStatus

        // Then
        #expect(status == nil)
    }

    @Test
    func leavingTheAppDropsAnUnhandledTap() async {
        // Given
        let notifications = Notifications()
        await notifications.didReceive(PushNotification(userInfo: ["orderID": "A1"]), actionIdentifier: UNNotificationDefaultActionIdentifier)

        // When
        notifications.didLeaveApp()

        // Then
        #expect(notifications.pendingTap == nil)
    }

    @Test(arguments: [UNAuthorizationStatus.notDetermined, .denied])
    func withoutPermissionTheDeviceIsNotRegistered(status: UNAuthorizationStatus) {
        // Given
        let notifications = Notifications()
        var registrations = 0
        notifications.registerForRemoteNotifications = { registrations += 1 }

        // When
        notifications.update(status)

        // Then
        #expect(registrations == 0)
        #expect(notifications.authorizationStatus == status)
    }

    @Test
    func allowedNotificationsRegisterTheDeviceOnce() {
        // Given
        let notifications = Notifications()
        var registrations = 0
        notifications.registerForRemoteNotifications = { registrations += 1 }

        // When
        notifications.update(.notDetermined)
        notifications.update(.authorized)
        notifications.update(.authorized)

        // Then
        #expect(registrations == 1)
    }
}
