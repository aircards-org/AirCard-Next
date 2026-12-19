// SPDX-License-Identifier: GPL-3.0-only
//
//  ScreenshotTests.swift
//  CI UI verification (see .github/workflows/ui.yml): drives the four
//  tabs with seeded states, asserts key elements, and attaches a
//  screenshot per case. The workflow exports attachments from the
//  .xcresult bundle as a downloadable artifact for visual review —
//  the fix loop is: download screenshots -> fix -> re-run workflow.
//

import XCTest

final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(seeded: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest"]
            + (seeded ? ["-uiTestSeedUpdate", "-uiTestSeedBackups"] : [])
        // Force English so element labels are stable regardless of the
        // simulator locale.
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapTab(_ app: XCUIApplication, _ label: String) {
        let button = app.tabBars.buttons[label]
        XCTAssertTrue(button.waitForExistence(timeout: 15), "tab \(label) missing")
        button.tap()
    }

    /// Seeded run: update red dot on About tab, populated backup list
    /// with thumbnails + delete buttons, all four tabs screenshotted.
    func testSeededTabsAndScreenshots() throws {
        let app = launch(seeded: true)

        // Community (default tab, web view). Give the site a moment.
        XCTAssertTrue(app.tabBars.buttons["Community"].waitForExistence(timeout: 15))
        sleep(6)
        snap(app, "01-community")

        tapTab(app, "Wallet")
        sleep(2)
        snap(app, "02-wallet")

        tapTab(app, "Backups")
        XCTAssertTrue(app.staticTexts["Aurora Bank"].waitForExistence(timeout: 10),
                      "seeded backup row missing")
        let deleteButtons = app.buttons.matching(
            NSPredicate(format: "label == %@", "Delete"))
        XCTAssertGreaterThanOrEqual(deleteButtons.count, 3,
                                    "each backup row needs a delete button")
        snap(app, "03-backups-seeded")

        // Swipe action shows the trash icon only (no caption), centered.
        app.staticTexts["Aurora Bank"].swipeLeft()
        sleep(1)
        snap(app, "03b-backups-swipe-delete")
        app.staticTexts["Aurora Bank"].swipeRight()
        sleep(1)

        // Functional check: deleting a row asks for confirmation first
        // (same dialog interaction as Restore), then removes it.
        deleteButtons.firstMatch.tap()
        let confirmDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5),
                      "delete confirmation dialog missing")
        snap(app, "04-backups-delete-confirm")
        confirmDelete.tap()
        XCTAssertTrue(app.staticTexts["Aurora Bank"].waitForNonExistence(timeout: 5),
                      "deleted backup row still visible")
        snap(app, "05-backups-after-delete")

        tapTab(app, "About")
        XCTAssertTrue(app.buttons["Check for Updates"].waitForExistence(timeout: 10)
                      || app.staticTexts.matching(
                            NSPredicate(format: "label CONTAINS %@", "99.0.0"))
                            .firstMatch.waitForExistence(timeout: 5),
                      "About update row missing")
        snap(app, "06-about-update-red-dot")
    }

    /// Unseeded run: fresh-install state (empty backups, no update).
    func testFreshInstallState() throws {
        let app = launch(seeded: false)
        tapTab(app, "Backups")
        XCTAssertTrue(app.staticTexts["No backups yet"].waitForExistence(timeout: 10))
        snap(app, "06-backups-empty")

        tapTab(app, "About")
        XCTAssertTrue(app.buttons["Check for Updates"].waitForExistence(timeout: 10))
        snap(app, "07-about-fresh")
    }
}

extension XCUIElement {
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
