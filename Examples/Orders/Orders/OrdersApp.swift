import NotificationKit
import SwiftUI

struct OrderPush: Decodable {
    enum Kind: String, Decodable { case order }
    let type: Kind
    let orderID: String
}

@Observable
private final class OrderStore {
    var updatedOrderID: String?
}

@Observable
private final class DeliveryHistory {
    var received = 0
}

@main
struct OrdersApp: App {
    #if FORWARDING
    @UIApplicationDelegateAdaptor(ForwardingAppDelegate.self) private var delegate
    #else
    @UIApplicationDelegateAdaptor(NotificationsAppDelegate.self) private var delegate
    #endif

    private let orders: OrderStore
    private let history: DeliveryHistory

    init() {
        let orders = OrderStore()
        let history = DeliveryHistory()
        self.orders = orders
        self.history = history
        Notifications.shared.presentationOptions = { notification in
            (try? notification.decode(OrderPush.self)) == nil ? [] : [.banner, .list]
        }
        Notifications.shared.onReceive = { notification in
            guard let push = try? notification.decode(OrderPush.self) else { return }
            orders.updatedOrderID = push.orderID
            history.received += 1
        }
    }

    var body: some Scene {
        WindowGroup { OrdersView(orders: orders, history: history) }
    }
}

private struct OrdersView: View {
    let orders: OrderStore
    let history: DeliveryHistory
    @State private var path: [String] = []
    @State private var permissionError: String?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                NavigationLink("Order A1", value: "A1")
                if Notifications.shared.authorizationStatus == .notDetermined {
                    Button("Enable notifications") {
                        Task {
                            do { _ = try await Notifications.shared.requestAuthorization() }
                            catch { permissionError = error.localizedDescription }
                        }
                    }
                } else if Notifications.shared.authorizationStatus == .denied {
                    Text("Allow notifications in Settings to try a push.")
                }
                if let updated = orders.updatedOrderID {
                    Text("Last updated order: \(updated)")
                    Text("Order updates: \(history.received)")
                }
                if let permissionError { Text(permissionError) }
            }
            .navigationTitle("Orders")
            .navigationDestination(for: String.self) { id in
                Text("Order details: " + id).navigationTitle("Order " + id)
            }
        }
        .onNotificationTap(OrderPush.self) { push in
            path.append(push.orderID)
        }
    }
}
