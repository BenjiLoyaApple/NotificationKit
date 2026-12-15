#if os(iOS)
import NotificationKit
import Testing
import UIKit

@MainActor
struct ForwardingTests {
    @Test
    func silentPushReturnsTheAppsFetchResult() async {
        let delegate = ForwardingAppDelegate()
        let notifications = Notifications.shared
        let previous = notifications.onBackgroundFetch
        defer { notifications.onBackgroundFetch = previous }

        var deliveries = 0
        notifications.onBackgroundFetch = { push in
            deliveries += 1
            #expect(push.userInfo["orderID"] as? String == "A1")
            return .noData
        }
        let result = await delegate.application(
            UIApplication.shared,
            didReceiveRemoteNotification: ["aps": ["content-available": 1], "orderID": "A1"]
        )
        #expect(result == .noData)
        #expect(deliveries == 1)
    }
}
#endif
