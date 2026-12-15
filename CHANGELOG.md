# Changelog

## 0.2.1

- Finish notification responses on the main actor. This fixes a UIKit crash when tapping a banner to resume a backgrounded app. Existing async response overrides still run.
- Open the Orders example in Xcode to try the standard adapter or an existing app delegate. Simulator UI tests send an order notification and check navigation from a cold launch, the background, and the foreground.

## 0.2.0

- Existing delegates can retain the adapter and forward callbacks. `Notifications.shared.start()` observes lifecycle and permission changes without assigning a notification center delegate.
- Failed APNs registration retries on the next eligible authorization refresh.
- `onBackgroundFetch` can report new data, no changes, or failure. Existing `onReceive` behavior is preserved when this handler is unset.
- `onActionResponse` receives the original custom action response, including inline replies. `onOpenSettings` handles the system's in-app settings button.

## 0.1.1

- A tap that none of the views on screen takes is dropped. Before, it waited, and opened its screen when the person reached that screen later.
- `decode(_:)` leaves out values JSON can't hold, such as a `Date` in a local notification's `userInfo`, instead of failing for the whole payload.

## 0.1.0

First release.

- `NotificationsAppDelegate` connects the system's notification callbacks on iOS, Mac Catalyst, macOS and visionOS. No method swizzling.
- Registers for remote notifications only once the person allows notifications, so servers never store devices that can't show them.
- `Notifications.shared`: permission, device token, foreground presentation, and a handler for received and background pushes.
- `.onNotificationTap { }` and `.onNotificationTap(Payload.self) { }` open the right screen, including after a cold launch. Dismissals and notification buttons don't open screens; an unhandled tap is dropped when the person leaves the app.
- `onTap` and `onAction` run your code on taps and notification buttons, without overriding the delegate.
- `PushNotification.decode(_:)` reads your own payload fields into a `Decodable` type.
- Sample pushes in `Examples` to try it in the Simulator.
