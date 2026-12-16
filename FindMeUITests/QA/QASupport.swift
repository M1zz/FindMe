import XCTest

/// QA 공용 도우미. 언어 고정 실행 · 온보딩 넘기기 · 시스템 알림 처리 · 기록.
class QABase: XCTestCase {
    var app: XCUIApplication!
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = false
        addUIInterruptionMonitor(withDescription: "system alert") { alert in
            // 알림 권한만 허락하고, 그 밖의 권한(사진 등)은 거절한다.
            let isNotification = alert.label.contains("Notification") || alert.label.contains("알림")
            let choices = isNotification ? ["Allow", "허용"] : ["Don’t Allow", "Don't Allow", "허용 안 함", "OK", "확인"]
            for b in choices where alert.buttons[b].firstMatch.exists { alert.buttons[b].firstMatch.tap(); return true }
            return false
        }
    }

    func launch(_ lang: String = "ko", region: String = "KR") {
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", "\(lang)_\(region)"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        skipOnboarding()
    }

    func relaunch() {
        app.terminate()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        skipOnboarding()
    }

    func skipOnboarding() {
        for label in ["건너뛰기", "Skip"] where app.buttons[label].waitForExistence(timeout: 2) {
            app.buttons[label].tap()
        }
        for label in ["나중에", "Later", "Not Now"] where app.buttons[label].waitForExistence(timeout: 1) {
            app.buttons[label].tap()
        }
    }

    /// 개발 빌드에서 뜨는 앱 평가 요청(Enjoying RingRong?)을 닫는다.
    func dismissReviewPrompt(wait: TimeInterval = 3) {
        for root in [app!, springboard] {
            let b = root.buttons.matching(NSPredicate(format: "label IN {'Not Now','나중에'}")).firstMatch
            if b.waitForExistence(timeout: wait) && b.isHittable { b.tap(); sleep(1); return }
        }
    }

    func uniqueName(_ prefix: String = "QA") -> String {
        "\(prefix)\(Int.random(in: 1000...9999))"
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func tab(_ index: Int) -> XCUIElement { app.tabBars.buttons.element(boundBy: index) }

    func row(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
    }

    /// (한국어 실행) 내 초인종 탭에서 새 초인종을 만든다. 만든 뒤 QR 시트가 열렸는지 돌려준다.
    @discardableResult
    func createDoorbell(_ name: String, closeSheet: Bool = true) -> Bool {
        tab(1).tap()
        app.navigationBars.buttons["새 초인종"].tap()
        let field = app.textFields["예: 현관, 3층 사무실"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "새 초인종 화면이 열리지 않음")
        field.tap(); field.typeText(name)
        app.navigationBars["새 초인종"].buttons["만들기"].tap()
        let qrBar = app.navigationBars["QR 코드"]
        let opened = qrBar.waitForExistence(timeout: 8)
        if opened { dismissReviewPrompt() }
        if closeSheet && opened { qrBar.buttons["닫기"].tap(); sleep(1) }
        return opened
    }

    func clear(_ field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let count = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count + 3))
    }

    func banner(timeout: TimeInterval = 15) -> XCUIElement {
        let b = springboard.descendants(matching: .any).matching(identifier: "NotificationShortLookView").firstMatch
        _ = b.waitForExistence(timeout: timeout)
        return b
    }

    /// 화면의 모든 라벨. 화면이 바뀌는 중에도 깨지지 않게 계층 글에서 읽는다.
    func allLabels(of root: XCUIApplication? = nil) -> [String] {
        let text = (root ?? app).debugDescription
        let re = try! NSRegularExpression(pattern: "label: '((?:[^'\\\\]|\\\\.)*)'")
        return re.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            Range($0.range(at: 1), in: text).map { String(text[$0]) }
        }
    }
}
