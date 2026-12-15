# NotificationKit

[![Tests](https://github.com/BenjiLoyaApple/NotificationKit/actions/workflows/tests.yml/badge.svg)](https://github.com/BenjiLoyaApple/NotificationKit/actions/workflows/tests.yml)

Handle push notifications in SwiftUI. Ask for permission, receive the APNs device token, decode your own payloads, and open a screen from a notification tap, including at launch.

- **No method swizzling, no magic.** One app delegate you can read in a minute, or subclass.
- **Typed payloads.** A push becomes your `Decodable` type.
- **Taps that open the right screen**, after a cold launch too.
- **Swift 6, `@Observable`, async/await.** No external dependencies.
- iOS 17, iPadOS 17, Mac Catalyst 17, macOS 14 and visionOS 1.
- Tested in a shipping-ready app with Firebase Cloud Messaging on iPhone and Mac.

```swift
ContentView()
    .onNotificationTap(OrderPush.self) { push in
        path.append(push.orderID)
    }
```

## Why you need it

SwiftUI has no API for push notifications. Every app ends up writing the same code:

- an `AppDelegate`, wired in with `@UIApplicationDelegateAdaptor`, just to get the device token;
- `UNUserNotificationCenterDelegate` methods to show notifications while the app is open, and to learn about taps;
- parsing `[AnyHashable: Any]` by hand, key by key;
- a way to get a tap from the delegate to the right screen — and to keep it until that screen exists, when the tap launched the app;
- keeping the permission state current after the person changes it in Settings.

| Problem | What NotificationKit does |
| --- | --- |
| No device token in SwiftUI | `NotificationsAppDelegate` registers once notifications are allowed, and hands you the token |
| Delegate boilerplate | the delegate is written once, in the package |
| Untyped payloads | `decode(_:)` turns a payload into your `Decodable` type |
| Taps far from the UI | `.onNotificationTap` runs on the screen that handles it, after a cold launch too |
| Stale permission state | `authorizationStatus` is observable and refreshes when the app becomes active |
| Duplicate handling | a visible push in the open app runs your handler once, not twice |

## Installation

In Xcode, choose **File › Add Package Dependencies** and enter:

```
https://github.com/BenjiLoyaApple/NotificationKit
```

Or in `Package.swift`:

```swift
.package(url: "https://github.com/BenjiLoyaApple/NotificationKit", from: "0.2.1")
```

Requires Xcode 26. Turn on the **Push Notifications** capability for your app target. For pushes that refresh data in the background, also turn on **Background Modes › Remote notifications**.

## 1. Add the app delegate

```swift
import NotificationKit
import SwiftUI

@main
struct MyApp: App {
    @UIApplicationDelegateAdaptor(NotificationsAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

On macOS, use `@NSApplicationDelegateAdaptor`. The ready-made adapter sets itself as `UNUserNotificationCenter.current().delegate` during launch. Existing subclasses can continue to call `super`.

### Use your existing AppDelegate

Keep a `NotificationsAppDelegate()` as a property of your delegate. At launch, start observation and choose who handles notification center events:

```swift
// In your existing AppDelegate
private let notifications = NotificationsAppDelegate()

// In your launch method, if the adapter should handle notification center events:
UNUserNotificationCenter.current().delegate = notifications
Notifications.shared.start()
```

Forward APNs registration success, registration failure, and remote fetch from your app delegate to the matching methods on `notifications`. On iOS, return the adapter’s background fetch result. If your app already owns the notification center delegate, keep that delegate installed and forward foreground presentation, responses, and settings from it. For responses, forward the original completion handler as shown in the example so the adapter can finish on the main actor. Forward each event once. `start()` is idempotent and leaves the center delegate under your control.

See [the complete forwarding example for UIKit and AppKit](Examples/ForwardingAppDelegate.swift). SDKs that take over either delegate require their own documented forwarding support.

## 2. Ask for permission

```swift
Button("Turn On Notifications") {
    Task { try? await Notifications.shared.requestAuthorization() }
}
.disabled(Notifications.shared.authorizationStatus != .notDetermined)
```

`authorizationStatus` is observable: views update when the person answers, and when they come back from Settings. It's `nil` for a moment at launch, until the app has read it, so a prompt never flashes for someone who already answered.

## 3. Send the device token

Automatic APNs registration begins once the person allows notifications. After a registration failure, the next authorization refresh retries if permission allows it. This happens automatically when the app becomes active. To retry from your UI, call `await Notifications.shared.refreshAuthorizationStatus()`. Give the token to your server or provider:

```swift
Notifications.shared.onDeviceToken = { token in
    Task { try? await api.saveDeviceToken(token) }
}
```

The handler also runs at once if the app already has a token, so it doesn't matter when you set it. `Notifications.shared.deviceTokenString` gives the token in the hexadecimal form most servers expect.

## 4. Open the right screen on tap

Describe your payload as a `Decodable` type:

```swift
struct OrderPush: Decodable {
    let orderID: String
}
```

and handle it on the screen it belongs to:

```swift
NavigationStack(path: $path) {
    OrdersView()
}
.onNotificationTap(OrderPush.self) { push in
    path.append(push.orderID)
}
```

A tap whose payload doesn't decode as `OrderPush` is left for the other views on screen, so each screen handles only its own pushes. A tap that launched the app waits until views with `.onNotificationTap` appear. A tap that none of the views on screen takes is dropped, so it never opens a screen the person reaches later — put the handler on a view that is already on screen, such as the `NavigationStack` or the tab view, not on a screen deeper in.

Give each payload type at least one required property. A type whose properties are all optional decodes from any payload, and would take every tap. When several kinds of push share fields, tell them apart with a one-case enum. A push of another kind then doesn't decode, and goes to the screen it belongs to:

```swift
struct OrderPush: Decodable {
    enum Kind: String, Decodable { case order }
    let type: Kind
    let orderID: String
}
```

A tap also never waits past the moment the person leaves the app.

To handle every tap in one place, leave out the type:

```swift
.onNotificationTap { notification in
    router.open(notification.userInfo)
}
```

This form takes every tap. Use it once near the root. In a multi-window app, route taps centrally to the intended window because the pending tap is shared across scenes.

## 5. Refresh data when a push arrives

```swift
Notifications.shared.onReceive = { notification in
    if let order = try? notification.decode(OrderPush.self) {
        try await store.refreshOrder(order.orderID)
    }
}
```

It runs when a notification arrives while the app is open, and in the background for pushes with `"content-available": 1`. In the background, the app tells the system it got new data when the closure returns, and that it failed when it throws.

For a precise fetch result, install `onBackgroundFetch`. It handles remote fetch callbacks (including silent pushes while active). When installed, it replaces `onReceive` for those callbacks. Foreground presentation still uses `onReceive`. Throwing reports `.failed`.

```swift
Notifications.shared.onBackgroundFetch = { push in
    guard let order = try? push.decode(OrderPush.self) else { return .noData }
    let changed = try await store.refreshIfNeeded(order.orderID)
    return changed ? .newData : .noData
}
```

## Showing notifications in the open app

By default a notification shows as a banner, in Notification Center, with sound — even while the app is open. Decide per notification:

```swift
Notifications.shared.presentationOptions = { notification in
    notification.userInfo["chatID"] as? String == currentChatID ? [] : [.banner, .sound]
}
```

## Firebase Cloud Messaging

Hand the APNs token to Firebase, and turn off Firebase's method swizzling, since NotificationKit is the app delegate. In `Info.plist`, set `FirebaseAppDelegateProxyEnabled` to `NO`, then:

```swift
Notifications.shared.onDeviceToken = { token in
    Messaging.messaging().apnsToken = token
}
```

For FCM's delivery reports, pass received messages to Firebase inside your existing handlers. If you install `onBackgroundFetch`, also forward the fetch messages there:

```swift
Notifications.shared.onReceive = { notification in
    Messaging.messaging().appDidReceiveMessage(notification.userInfo)
}
```

Topics, FCM tokens and everything else stay as in the Firebase documentation.

## CloudKit subscriptions

Pushes from your CloudKit subscriptions arrive through the same callbacks. Read CloudKit's fields with `CKNotification`:

```swift
Notifications.shared.onReceive = { notification in
    guard let query = CKNotification(fromRemoteNotificationDictionary: notification.userInfo) as? CKQueryNotification,
          let recordID = query.recordID
    else { return }
    try await store.refresh(recordID)
}
```

## Try the Orders app in Simulator

Open [Orders.xcodeproj](Examples/Orders/Orders.xcodeproj), select **Orders** and an iPhone simulator, then Run. Tap **Enable notifications** and allow alerts. The example links the package in this checkout. Both payload files already target its bundle ID.

From the repository root, run the following command or drag [order.apns](Examples/order.apns) onto Simulator.

```bash
xcrun simctl push booted org.example.NotificationKitOrders Examples/order.apns
```

Tap **Order shipped** to open **Order A1**. One tap on Back returns to Orders. Try the same push after pressing Home, then after stopping the app in Xcode. For that last check, tap the banner to launch the app. In the foreground an order also updates the order store and delivery count. The app’s presentation policy suppresses chat banners while it is open. Send [chat.apns](Examples/chat.apns) from the background to check that tapping a different payload leaves the order list in place.

Select the **Orders Forwarding** scheme to run the same app with [its own notification center delegate](Examples/ForwardingAppDelegate.swift). To run the automated banner and navigation checks, get an iPhone UDID with `xcrun simctl list devices available`, then run:

```bash
python3 Examples/Orders/test-pushes.py <simulator-udid>
python3 Examples/Orders/test-pushes.py <simulator-udid> --scheme "Orders Forwarding"
```

The driver delivers the sample via Apple's Simulator while XCUITest taps the system banner. The checks cover terminated, background and foreground app states. Use an English-language simulator with banners enabled and Focus off. [Apple's Simulator push documentation](https://developer.apple.com/documentation/xcode-release-notes/xcode-11_4-release-notes)

## Sharing events between features and windows

Each closure on `Notifications.shared` has one owner. Assigning a new `onReceive` replaces the previous closure. Install it at app startup and call the services that need the event. For example, an activity feed and an order cache can both consume a delivery:

```swift
Notifications.shared.onReceive = { notification in
    guard let push = try? notification.decode(OrderPush.self) else { return }
    activityFeed.recordOrderUpdate(push.orderID)
    try await orderCache.refresh(push.orderID)
}
```

Keep navigation in one place. On an iPhone with one scene, put the typed tap handler on the root navigation stack, as in Orders. In a macOS app with a primary window and several order windows, attach the handler **only to the primary window's root** while that root is present. Declare the detail scene as `WindowGroup("Order", id: "order", for: String.self)`. From the primary root, use SwiftUI's environment action to select the order window by its ID:

```swift
@Environment(\.openWindow) private var openWindow

// On the primary window's content:
.onNotificationTap(OrderPush.self) { push in
    openWindow(id: "order", value: push.orderID)
}
```

SwiftUI brings the window for that value forward or creates it. If users can close the primary window independently, give the app coordinator responsibility for consuming taps and selecting the destination scene. A view modifier can consume a pending tap only while its view exists. Installing a competing catch-all handler in every window makes the destination depend on which view consumes the tap first.

## What's inside

| Type | Use it to |
| --- | --- |
| `NotificationsAppDelegate` | connect the system's callbacks; use it as is, or subclass it |
| `Notifications` | permission, device token, received pushes, foreground presentation |
| `PushNotification` | read the title, body and payload, or decode the payload into your type |
| `.onNotificationTap` | open the right screen when a notification is tapped |

## Work on tap, and buttons

To do something when a notification is tapped that isn't about a screen — refresh data, log an event — use `onTap`. It runs while the view opens the screen:

```swift
Notifications.shared.onTap = { notification in
    if let order = try? notification.decode(OrderPush.self) {
        try? await store.refreshOrder(order.orderID)
    }
}
```

Dismissing a notification opens nothing. Buttons you add with `UNNotificationCategory` go to `onAction`, and open nothing either:

```swift
Notifications.shared.onAction = { action, notification in
    if action == "archive", let message = try? notification.decode(MessagePush.self) {
        try? await inbox.archive(message.id)
    }
}
```

For a custom action that needs text input or request metadata, use `onActionResponse`. It receives the original system response and takes precedence over `onAction` for custom buttons. Default taps and dismissals keep their existing behavior. The closure is `@Sendable`; extract values before calling a main-actor UI method.

```swift
Notifications.shared.onActionResponse = { response in
    guard response.actionIdentifier == "reply",
          let reply = response as? UNTextInputNotificationResponse else { return }
    await inbox.reply(to: response.notification.request.identifier, text: reply.userText)
}
```

To offer an in-app settings button, request authorization with `.providesAppNotificationSettings` alongside your usual options. Install the handler at launch. The optional push is `nil` when the system opens settings without a specific notification.

```swift
Notifications.shared.onOpenSettings = { _ in router.openNotificationSettings() }
```

## How it works

```
APNs ─► NotificationsAppDelegate ─► Notifications.shared ─┬─► onDeviceToken     token for your server or provider
                                                          ├─► presentationOptions banner while the app is open
                                                          ├─► onReceive          refresh data, in the background too
                                                          ├─► onTap / onAction   work on tap, notification buttons
                                                          └─► pending tap ─► .onNotificationTap in your views
```

The delegate turns the system's callbacks into a `PushNotification` and hands it to `Notifications.shared`, which is observable and lives on the main actor. A tap stays pending until a view takes it, which is how a tap that launched the app reaches a screen that didn't exist yet.

## FAQ

**Why an app delegate, and not swizzling?** SwiftUI has no API for the device token: it comes only to the app delegate. Swizzling it, as some SDKs do, is hidden and breaks when two libraries do it. A delegate you add yourself is visible, and you can subclass it.

**Why a shared instance?** The system has one notification center and one app delegate per app. `Notifications.shared` mirrors that, the way `UNUserNotificationCenter.current()` does.

**My app sends only silent pushes, without asking for permission.** Silent pushes need a token but no permission. Call `UIApplication.shared.registerForRemoteNotifications()` at launch yourself; the token still arrives in `onDeviceToken`.

**Can I use it in a Notification Service Extension?** Yes: `PushNotification` and `decode(_:)` work in app extensions. The rest of the package is for the app itself, and isn't available there.

**Does it schedule local notifications or subscribe to topics?** No. Scheduling stays with `UNUserNotificationCenter`, and topics or subscriptions with your provider. Local notifications you schedule do show and open screens through NotificationKit.

## Testing your handlers

`PushNotification` has a public initializer, so you can call your own handlers in tests and previews:

```swift
let push = PushNotification(title: "Shipped", userInfo: ["orderID": "A1"])
try await handleOrderPush(push)
```

## Changes

See [CHANGELOG.md](CHANGELOG.md).

## License

MIT. See [LICENSE](LICENSE).
