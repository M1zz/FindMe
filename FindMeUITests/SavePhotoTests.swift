import XCTest

/// 문패를 사진에 저장할 때, 권한을 거절했으면 저장됐다고 말하지 않는다.
final class SavePhotoTests: XCTestCase {
    func testDeniedPhotoAccessIsNotReportedAsSaved() {
        continueAfterFailure = false
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let app = XCUIApplication()
        // 스토어 스크린샷 장면으로 켜면 안내 · 알림 권한 창 없이 바로 화면이 나온다
        app.launchArguments += ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-ScreenshotScene", "bells", "-hasSeenOnboarding", "YES"]
        app.launch()

        let create = app.navigationBars.buttons["새 초인종"]
        XCTAssertTrue(create.waitForExistence(timeout: 20))
        create.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Test")
        app.navigationBars["새 초인종"].buttons["만들기"].tap()

        let save = app.buttons["이미지 저장"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        let deny = springboard.buttons.matching(NSPredicate(format: "label IN {'허용 안 함', \"Don’t Allow\", \"Don't Allow\"}")).firstMatch
        // 앞서 거절한 기기에서는 묻지 않고 바로 실패한다
        _ = deny.waitForExistence(timeout: 5)
        // 창이 떠오르는 동안의 탭은 먹지 않는다 — 사라질 때까지 누른다
        for _ in 0..<5 where deny.exists { sleep(1); if deny.exists { deny.tap() } }
        XCTAssertFalse(deny.exists, "권한 창을 닫지 못함")

        XCTAssertTrue(app.alerts["사진에 저장하지 못했어요"].waitForExistence(timeout: 10), "거절했는데 안내가 없음")
        XCTAssertFalse(app.staticTexts["사진에 저장되었습니다"].exists)
    }
}
