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

    private func launchFlow(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest", "-uiTestSeedDownloadFlow"] + extra
            + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    /// Download -> apply flow, one screenshot per step.
    func testDownloadApplyFlow() throws {
        // 1. Community card detail with Download button.
        var app = launchFlow([])
        XCTAssertTrue(app.tabBars.buttons["Community"]
            .waitForExistence(timeout: 15))
        sleep(3)
        snap(app, "flow-01-community-download")
        app.terminate()

        // 2. Client downloading overlay.
        app = launchFlow(["-uiTestSeedDownloading"])
        XCTAssertTrue(app.staticTexts["Downloading…"]
            .waitForExistence(timeout: 15), "downloading overlay missing")
        sleep(1)
        snap(app, "flow-02-downloading")
        app.terminate()

        // 3. Downloaded: apply / save dialog -> card picker sheet
        //    -> crop editor -> done.
        app = launchFlow(["-uiTestSeedDownloaded"])
        let applyButton = app.buttons["Apply to Wallet Card"]
        XCTAssertTrue(applyButton.waitForExistence(timeout: 15),
                      "downloaded dialog missing")
        snap(app, "flow-03-downloaded-dialog")
        applyButton.tap()

        XCTAssertTrue(app.staticTexts["Choose a Card"]
            .waitForExistence(timeout: 10), "card picker missing")
        sleep(1)
        snap(app, "flow-04-choose-card")
        app.staticTexts["Aurora Bank Platinum"].firstMatch.tap()

        let writeButton = app.buttons["Write"]
        XCTAssertTrue(writeButton.waitForExistence(timeout: 10),
                      "crop editor missing")
        sleep(1)
        snap(app, "flow-05-crop-editor")
        writeButton.tap()

        XCTAssertTrue(app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Wrote"))
            .firstMatch.waitForExistence(timeout: 10),
            "done dialog missing")
        snap(app, "flow-06-done")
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
