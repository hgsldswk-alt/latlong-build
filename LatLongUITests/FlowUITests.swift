import XCTest

final class FlowUITests: XCTestCase {
    private enum StoreLanguage: String, CaseIterable {
        case ja, en, zhHans = "zh-Hans", de, ptBR = "pt-BR"

        var locale: String {
            switch self {
            case .ja: return "ja_JP"
            case .en: return "en_US"
            case .zhHans: return "zh_CN"
            case .de: return "de_DE"
            case .ptBR: return "pt_BR"
            }
        }
    }

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ args: [String] = [], language: StoreLanguage = .ja, reset: Bool = true,
                        showWelcome: Bool = false,
                        environment: [String: String] = [:]) {
        if app.state != .notRunning { app.terminate() }
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(\(language.rawValue))",
                               "-AppleLocale", language.locale] + (reset ? ["-reset"] : []) +
            (showWelcome ? [] : ["-skip-first-paywall"]) + args
        app.launchEnvironment = environment
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String) {
        let query = app.buttons.matching(identifier: id)
        let deadline = Date().addingTimeInterval(2)
        var enabledButton: XCUIElement?
        repeat {
            let buttons = query.allElementsBoundByIndex.filter { $0.exists && $0.isEnabled }
            if let button = buttons.first(where: { $0.isHittable }) {
                button.tap()
                return
            }
            enabledButton = buttons.first
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        } while Date() < deadline
        guard let button = enabledButton, button.exists, button.isEnabled else {
            XCTFail("Could not find an enabled button: \(id)")
            return
        }
        button.tap()
    }

    private func expect(_ id: String, timeout: TimeInterval = 8) {
        XCTAssertTrue(element(id).waitForExistence(timeout: timeout), id)
    }

    private func expectText(_ id: String, includes text: String) {
        let target = element(id)
        let predicate = NSPredicate { _, _ in
            target.exists && (target.label.contains(text) || (target.value as? String)?.contains(text) == true)
        }
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 8)
        var message = "\(id): \(text)"
        if result != .completed {
            message += target.exists ? " (label: \(target.label), value: \(target.value ?? "nil"))" : " (element missing)"
        }
        XCTAssertEqual(result, .completed, message)
    }

    private func shot(_ name: String) {
        let image = app.screenshot()
        let attachment = XCTAttachment(screenshot: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func toggle(_ id: String) {
        let control = app.switches[id].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 8))
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        XCTAssertEqual(control.value as? String, "1")
    }

    private func respondToSample(accept: Bool = true) {
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        XCTAssertTrue(alert.staticTexts["Use this Premium feature once for free"].exists)
        alert.buttons[accept ? "Use for Free" : "Cancel"].tap()
    }

    func testReadCopySaveRenameAndTwoTapExport() {
        launch(language: .en)
        expectText("reading.latitude", includes: "35.713842")
        XCTAssertEqual(app.alerts.count, 0)
        tap("home.copy")
        expectText("feedback.notice", includes: "Copied")
        tap("format.dms")
        expectText("reading.latitude", includes: "35°")
        tap("home.save")
        expect("home.saved")
        tap("saved.rename")
        let name = app.textFields["point.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        name.tap()
        name.typeText("Water stop")
        tap("name.save")
        expectText("home.saved", includes: "Water stop")
        tap("home.export")
        expectText("export.count", includes: "1")
        tap("export.csv")
        respondToSample()
        expect("share.requested")
        tap("sheet.done")
        tap("home.points")
        tap("point.row.1")
        expectText("point.title", includes: "Water stop")
    }

    func testLowAccuracyAndDeniedPermission() {
        launch(["-fix", "low"], language: .en)
        expectText("location.state", includes: "Low accuracy")
        expectText("home.save", includes: "Save at this accuracy")
        tap("home.save")
        expect("home.saved")

        launch(["-fix", "denied"], language: .en)
        expectText("location.state", includes: "Location access is off")
        XCTAssertFalse(app.buttons["home.copy"].isEnabled)
        XCTAssertFalse(app.buttons["home.save"].isEnabled)
        expect("location.settings")
        tap("home.points")
        expect("points.filters")
    }

    func testRecordsSurviveRelaunchInIsolatedSession() {
        let environment = ["LATLONG_TEST_SESSION": UUID().uuidString]
        launch(language: .en, reset: false, environment: environment)
        tap("home.save")
        expect("home.saved")
        launch(language: .en, reset: false, environment: environment)
        tap("home.points")
        expect("point.row.1")
    }

    func testCreateProjectFilterAndDelete() {
        launch(["-test-pro"], language: .en)
        tap("home.project")
        tap("project.new")
        let field = app.textFields["project.name"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText("North Trail")
        tap("name.save")
        expectText("home.project", includes: "North Trail")
        tap("home.save")
        expect("home.saved")
        tap("home.points")
        tap("points.filters")
        expect("points.quality")
        expect("points.source")
        tap("point.row.1")
        tap("point.delete")
        var alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        alert.buttons["Cancel"].tap()
        expect("point.title")
        tap("point.delete")
        alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        alert.buttons["Delete"].tap()
        expect("points.filters")
        XCTAssertFalse(app.buttons["point.row.1"].exists)
    }

    func testCodeImportAndDuplicateRejection() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "coordinate": ["latitude": 35.713842, "longitude": 139.772461],
            "name": "Meeting point", "accuracy": 6, "quality": "good"
        ])
        let code = "LL1:" + data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        launch(language: .en, environment: ["LATLONG_TEST_IMPORT": "\n" + code + "\n"])
        expect("home.importFile")
        for index in 0..<2 {
            tap("home.import")
            let paste = app.buttons["import.paste"]
            if paste.exists { tap("import.paste") }
            else { tap("Paste") }
            expectText("import.previewName", includes: "Meeting point")
            tap("import.add")
            expectText("feedback.notice", includes: index == 0 ? "added" : "already saved")
            tap("sheet.done")
        }
        tap("home.points")
        tap("point.row.1")
        tap("point.code")
        tap("code.copy")
        expectText("feedback.notice", includes: "Copied")
        tap("code.file")
        expect("share.requested")
    }

    func testPointListSharesInThreeTapsWithPrivateDefaults() {
        launch(["-demo", "-test-pro"], language: .en)
        tap("home.points")
        tap("point.share.1")
        expect("card.preview")
        XCTAssertEqual(app.switches["card.coordinates"].value as? String, "0")
        XCTAssertEqual(app.switches["card.name"].value as? String, "0")
        XCTAssertEqual(app.switches["card.accuracy"].value as? String, "0")
        tap("card.share")
        expect("share.requested")
    }

    func testWaypointFileFromHomePreviewsBeforeAdding() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "coordinate": ["latitude": 35.7, "longitude": 139.7], "name": "File waypoint"
        ])
        let code = "LL1:" + data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        launch(language: .en, environment: ["LATLONG_TEST_FILE": code])
        tap("home.importFile")
        expectText("import.previewName", includes: "File waypoint")
        tap("sheet.done")
        tap("home.points")
        expect("points.filters")
        XCTAssertFalse(app.buttons["point.row.1"].exists)
        tap("sheet.done")
        tap("home.importFile")
        tap("import.add")
        expectText("feedback.notice", includes: "added")
        tap("sheet.done")
        tap("home.points")
        expectText("point.row.1", includes: "File waypoint")
    }

    func testMilestoneAppearsAtTenAndCardCanBeClosed() {
        launch(["-demo", "-test-pro"], language: .en)
        XCTAssertFalse(app.buttons["home.milestone"].exists)
        tap("home.save")
        expect("home.saved")
        tap("home.milestone")
        expect("card.preview")
        tap("card.share")
        expect("share.requested")
        tap("sheet.done")
        expect("home.milestone")
    }

    func testExpiredKeepsOldPointsEditableAndGatesBatchExport() {
        launch(["-expired", "-demo"], language: .en)
        expectText("home.project", includes: "Unfiled")
        tap("home.save")
        expectText("home.saved", includes: "004")
        tap("home.project")
        let project = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "project.select.")).firstMatch
        XCTAssertTrue(project.waitForExistence(timeout: 8))
        project.tap()
        tap("point.row.1")
        expect("point.rename")
        tap("point.back")
        tap("points.export")
        expectText("export.count", includes: "3")
        tap("export.gpx")
        respondToSample()
        expect("share.requested")
        tap("sheet.done")
        tap("home.export")
        expect("paywall.title")
        tap("sheet.done")
        tap("home.project")
        tap("project.new")
        expect("paywall.title")
    }

    func testExportFilterCanExcludeLowAccuracyRows() {
        launch(["-demo", "-test-pro"], language: .en)
        tap("home.export")
        expectText("export.count", includes: "3")
        tap("export.filters")
        let filter = element("export.quality")
        XCTAssertTrue(filter.waitForExistence(timeout: 8))
        filter.tap()
        let good = app.buttons["Good accuracy"].firstMatch
        XCTAssertTrue(good.waitForExistence(timeout: 8))
        good.tap()
        expectText("export.count", includes: "2")
        tap("export.kml")
        expect("share.requested")
    }

    func testStoreScreenshotsJa() { storeScreenshots(.ja) }
    func testStoreScreenshotsEn() { storeScreenshots(.en) }
    func testStoreScreenshotsZhHans() { storeScreenshots(.zhHans) }
    func testStoreScreenshotsDe() { storeScreenshots(.de) }
    func testStoreScreenshotsPtBR() { storeScreenshots(.ptBR) }

    private func storeScreenshots(_ language: StoreLanguage) {
        do {
            launch(["-demo", "-test-pro"], language: language)
            expectText("reading.latitude", includes: "35.713842")
            let project: String
            switch language {
            case .ja: project = "上野公園"
            case .en: project = "Ueno Park"
            case .zhHans: project = "上野公园"
            case .de: project = "Stadtpark"
            case .ptBR: project = "parque"
            }
            expectText("home.project", includes: project)
            shot("store-\(language.rawValue)-01-home")
            tap("home.save")
            expect("home.saved")
            shot("store-\(language.rawValue)-02-save")

            launch(["-demo", "-test-pro", "-fix", "low", "-offline"], language: language)
            expectText("reading.latitude", includes: "35.713900")
            shot("store-\(language.rawValue)-03-low")

            launch(["-demo", "-test-pro"], language: language)
            tap("home.export")
            expectText("export.count", includes: "3")
            expect("export.gpx")
            shot("store-\(language.rawValue)-04-export")
            tap("sheet.done")
            tap("home.points")
            tap("point.row.1")
            tap("point.card")
            expect("card.preview")
            XCTAssertEqual(app.switches["card.coordinates"].value as? String, "0")
            XCTAssertEqual(app.switches["card.name"].value as? String, "0")
            XCTAssertEqual(app.switches["card.accuracy"].value as? String, "0")
            toggle("card.coordinates")
            expectText("card.preview", includes: "35.713842")
            shot("store-\(language.rawValue)-05-card")
        }
    }

    func testPaywallScreenshot() {
        launch(["-paywall", "-test-price", "US$2.99"], language: .zhHans)
        expectText("paywall.title", includes: "解锁高级版")
        expectText("paywall.buy", includes: "US$2.99")
        expect("paywall.restore")
        XCTAssertFalse(element("paywall.trial").exists)
        shot("paid-01-paywall")
    }

    func testWelcomePaywallShowsOnceAndSkipsExistingAccess() {
        let environment = ["LATLONG_TEST_SESSION": UUID().uuidString]
        launch(language: .en, reset: false, showWelcome: true, environment: environment)
        expect("paywall.title")
        XCTAssertFalse(element("reading.latitude").exists)
        expectText("sheet.done", includes: "Continue with Free")
        tap("sheet.done")
        expect("reading.latitude")
        launch(language: .en, reset: false, showWelcome: true, environment: environment)
        expect("reading.latitude")
        XCTAssertFalse(element("paywall.title").exists)

        for access in ["-test-pro", "-legacy-access", "-expired"] {
            launch([access], language: .en, showWelcome: true)
            expect("reading.latitude")
            XCTAssertFalse(element("paywall.title").exists)
            if access == "-legacy-access" {
                tap("home.settings")
                expectText("settings.purchase", includes: "Premium days remaining: 30")
            }
        }
    }

    func testPointLimitGoesStraightToPaywall() {
        launch(["-demo"], language: .en)
        for sequence in ["004", "005"] {
            tap("home.save")
            expectText("home.saved", includes: sequence)
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
        tap("home.save")
        expect("paywall.title")
        XCTAssertEqual(app.alerts.count, 0)
    }

    func testExportPreviewCancelAndUseCountPersistAcrossLaunches() {
        let environment = ["LATLONG_TEST_SESSION": UUID().uuidString]
        launch(language: .en, reset: false, environment: environment)
        tap("home.save")
        expect("home.saved")
        tap("home.export")
        tap("export.csv")
        respondToSample(accept: false)
        XCTAssertFalse(element("share.requested").exists)
        tap("export.gpx")
        respondToSample()
        expect("share.requested")

        launch(language: .en, reset: false, environment: environment)
        tap("home.export")
        expect("paywall.title")
        tap("sheet.done")
        tap("home.points")
        tap("points.statistics")
        respondToSample()
        expect("statistics.chart")
        tap("sheet.done")
        tap("home.points")
        tap("points.statistics")
        expect("paywall.title")
    }

    func testReviewDemo() {
        continueAfterFailure = true
        launch(language: .en, showWelcome: true)
        expect("paywall.title")
        tap("sheet.done")
        expectText("reading.latitude", includes: "35.713842")
        sleep(3)
        tap("home.copy"); sleep(2)
        tap("format.dms"); sleep(2)
        tap("home.save"); expect("home.saved"); sleep(2)
        tap("saved.rename")
        let name = app.textFields["point.name"]
        if name.waitForExistence(timeout: 8) {
            name.tap(); name.typeText("Water stop"); sleep(1)
            tap("name.save")
        }
        sleep(2)
        tap("home.save"); sleep(2)
        tap("home.export"); sleep(3)
        tap("export.csv"); respondToSample(); sleep(3)
        tap("sheet.done"); sleep(1)
        tap("home.points"); sleep(3)
        tap("point.row.1"); sleep(3)
        tap("point.back"); sleep(1)
        tap("sheet.done"); sleep(1)
        tap("home.settings"); sleep(2)
        tap("settings.purchase"); sleep(4)
    }
}
