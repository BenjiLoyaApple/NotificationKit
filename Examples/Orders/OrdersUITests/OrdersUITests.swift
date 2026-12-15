import XCTest

@MainActor
final class OrdersUITests: XCTestCase {
    func testSystemNotificationOpensExactlyOneOrder() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()
        let enable = app.buttons["Enable notifications"]
        let allow = system.buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "Разрешить"])).firstMatch
        if allow.exists {
            allow.tap()
        } else if enable.waitForExistence(timeout: 4) {
            enable.tap()
            XCTAssertTrue(allow.waitForExistence(timeout: 10))
            allow.tap()
        }

        for state in ["terminated", "background", "foreground"] {
            switch state {
            case "terminated":
                app.terminate()
                XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
            case "background":
                XCUIDevice.shared.press(.home)
                XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
            default: break
            }

            // The macOS test driver sends order.apns to this simulator via simctl.
            XCTContext.runActivity(named: "Deliver order.apns while " + state) { _ in
                let banner = system.descendants(matching: .any)
                    .matching(NSPredicate(format: "label CONTAINS %@", "Order shipped")).firstMatch
                XCTAssertTrue(banner.waitForExistence(timeout: 20))
                banner.tap()
            }
            XCTAssertTrue(app.staticTexts["Order details: A1"].waitForExistence(timeout: 10))
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Orders"].exists, "One back action must return to the list.")
            if state == "foreground" {
                XCTAssertTrue(app.staticTexts["Last updated order: A1"].exists)
                XCTAssertTrue(app.staticTexts["Order updates: 1"].exists)
            }
        }
    }
}
