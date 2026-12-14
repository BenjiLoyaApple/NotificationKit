# Changelog

## 0.1.0

First release.

- `NotificationsAppDelegate` connects the system's notification callbacks, on iOS and macOS.
- `Notifications.shared`: permission, device token, foreground presentation, and a handler for received and background pushes.
- `.onNotificationTap { }` and `.onNotificationTap(Payload.self) { }` open the right screen, including after a cold launch.
- `PushNotification.decode(_:)` reads your own payload fields into a `Decodable` type.
