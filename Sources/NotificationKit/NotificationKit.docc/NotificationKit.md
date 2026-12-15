# ``NotificationKit``

Push notifications for SwiftUI: permission, device token, typed payloads, and taps that open the right screen.

## Overview

Add the app delegate, ask for permission, and handle taps on the screen they belong to:

```swift
@main
struct MyApp: App {
    @UIApplicationDelegateAdaptor(NotificationsAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onNotificationTap(OrderPush.self) { push in
                    router.openOrder(push.orderID)
                }
        }
    }
}
```

Apps with an existing delegate can retain a ``NotificationsAppDelegate`` adapter, call ``Notifications/start()`` at launch, and forward system events. The host chooses its notification center delegate.

## Topics

### Setup

- ``NotificationsAppDelegate``
- ``Notifications``

### Notifications

- ``PushNotification``
- ``SwiftUICore/View/onNotificationTap(perform:)``
- ``SwiftUICore/View/onNotificationTap(_:perform:)``
