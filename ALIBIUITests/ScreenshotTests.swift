import XCTest

/// Raw App Store screenshots for ALIBI from stable, local-only surfaces.
/// The launch argument skips the tutorial and Game Center so the capture
/// repeats. `appstore/capture.sh alibi <device>` exports the attachments.
/// The names match `shots` in appstore/alibi/app.json.
final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureMarketingScreens() throws {
        let app = XCUIApplication()

        launch(app)
        capture(app, "title")

        // A pack button's label starts with the pack name, then its
        // subtitle and progress. The Manor shows a bigger house than the
        // Cottage. -ALIBIScreenshotPlace stages the case
        // (AlibiGame.stageForScreenshot): all but two people placed, then
        // everyone, which closes the case.
        app.terminate()
        launch(app, place: "2")
        tapPrefix(app, "Houses,")
        tapPrefix(app, "Manor")
        XCTAssertTrue(app.buttons["Leave case"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        capture(app, "board")

        app.terminate()
        launch(app, place: "all")
        tapPrefix(app, "Houses,")
        tapPrefix(app, "Manor")
        Thread.sleep(forTimeInterval: 3.0)
        capture(app, "solved")

        app.terminate()
        launch(app)
        tapFirst(app, labels: ["Help"])
        tapFirst(app, labels: ["How to play"])
        XCTAssertTrue(app.staticTexts["Who was where?"].waitForExistence(timeout: 5))
        for _ in 0..<3 { tapFirst(app, labels: ["Next"]) }
        XCTAssertTrue(app.staticTexts["Clues about places"].waitForExistence(timeout: 5))
        capture(app, "tutorial")

        app.terminate()
        launch(app)
        tapFirst(app, labels: ["Help"])
        tapFirst(app, labels: ["The idea"])
        XCTAssertTrue(app.staticTexts["Every clue rules out cells"].waitForExistence(timeout: 5))
        // On iPad the step button can sit below the fold of the sheet; the
        // first step is enough there.
        for _ in 0..<3 {
            let next = app.buttons["Next step"]
            guard next.waitForExistence(timeout: 2), next.isHittable else { break }
            next.tap()
            Thread.sleep(forTimeInterval: 0.6)
        }
        capture(app, "idea")

        // Themed houses: the picker, then a case in one theme. The theme
        // persists, so the last step puts the country house back for the
        // next run.
        app.terminate()
        launch(app, place: "2")
        tapPrefix(app, "Houses,")
        tapPrefix(app, "Change theme")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Space station")).firstMatch.waitForExistence(timeout: 5))
        capture(app, "themes")
        tapPrefix(app, "Space station")
        tapPrefix(app, "Station,")
        XCTAssertTrue(app.buttons["Leave case"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        capture(app, "themed")
        app.terminate()
        launch(app)
        tapPrefix(app, "Houses,")
        tapPrefix(app, "Change theme")
        tapPrefix(app, "Country house")

        // The in-app purchase review screenshot; not a marketing panel.
        app.terminate()
        launch(app)
        tapFirst(app, labels: ["Settings"])
        scrollToTap(app, label: "Support ALIBI")
        Thread.sleep(forTimeInterval: 1.0)
        capture(app, "support")
    }

    @MainActor
    private func launch(_ app: XCUIApplication, place: String? = nil) {
        app.launchArguments = ["-ALIBIScreenshotMode"] + (place.map { ["-ALIBIScreenshotPlace", $0] } ?? [])
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        Thread.sleep(forTimeInterval: 1.2)
    }

    @MainActor
    private func tapPrefix(_ app: XCUIApplication, _ prefix: String) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No button starts with \(prefix)")
        button.tap()
        Thread.sleep(forTimeInterval: 0.8)
    }

    @MainActor
    private func tapFirst(_ app: XCUIApplication, labels: [String]) {
        for label in labels {
            let button = app.buttons[label]
            if button.waitForExistence(timeout: 4), button.isHittable, button.isEnabled {
                button.tap()
                Thread.sleep(forTimeInterval: 0.8)
                return
            }
            let text = app.staticTexts[label]
            if text.waitForExistence(timeout: 2), text.isHittable {
                text.tap()
                Thread.sleep(forTimeInterval: 0.8)
                return
            }
        }
        XCTFail("Could not find any of: \(labels.joined(separator: ", "))")
    }

    @MainActor
    private func scrollToTap(_ app: XCUIApplication, label: String, maxSwipes: Int = 8) {
        for _ in 0..<maxSwipes {
            let button = app.buttons[label]
            if button.exists, button.isHittable {
                button.tap()
                Thread.sleep(forTimeInterval: 0.8)
                return
            }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTFail("\(label) never appeared after \(maxSwipes) scrolls")
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
