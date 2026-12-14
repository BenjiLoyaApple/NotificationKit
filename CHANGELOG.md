# Changelog

## 0.1.0

First release.

- `NotificationsAppDelegate` connects the system's notification callbacks on iOS, Mac Catalyst, macOS and visionOS. No method swizzling.
- Registers for remote notifications only once the person allows notifications, so servers never store devices that can't show them.
- `Notifications.shared`: permission, device token, foreground presentation, and a handler for received and background pushes.
- `.onNotificationTap { }` and `.onNotificationTap(Payload.self) { }` open the right screen, including after a cold launch. Dismissals and notification buttons don't open screens; an unhandled tap is dropped when the person leaves the app.
- `onTap` and `onAction` run your code on taps and notification buttons, without overriding the delegate.
- `PushNotification.decode(_:)` reads your own payload fields into a `Decodable` type.
- Sample pushes in `Examples` to try it in the Simulator.
