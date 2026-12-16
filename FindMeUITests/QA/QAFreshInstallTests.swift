import XCTest

/// 새로 깐 상태에서만 의미 있는 것. 돌리기 전에 앱을 지운다(devicectl uninstall).
/// 이름 앞 숫자 순서대로 돈다.
final class QAFreshInstallTests: QABase {

    func launchRaw() {
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    }

    /// 첫 실행 안내: 방문자처럼 눌러 보기 → 알림 켜기 → 내 초인종 만들기로 이어진다.
    func test1_OnboardingWalksToCreate() throws {
        launchRaw()
        guard app.buttons["건너뛰기"].waitForExistence(timeout: 5) else { throw XCTSkip("새로 깐 상태가 아님") }
        app.buttons["방문자처럼 띵똥 눌러 보기"].tap()
        XCTAssertTrue(app.staticTexts["띵똥! 현관"].waitForExistence(timeout: 5), "눌러 보기 뒤 예시 띵똥이 보이지 않음")
        app.buttons["다음"].tap()
        let enable = app.buttons["알림 켜기"]
        XCTAssertTrue(enable.waitForExistence(timeout: 5), "알림 켜기 화면이 없음")
        enable.tap()
        sleep(2)
        for l in ["Allow", "허용"] where springboard.alerts.buttons[l].exists { springboard.alerts.buttons[l].tap() }
        XCTAssertTrue(app.staticTexts["준비됐어요. 띵똥이 오면 바로 울려요."].waitForExistence(timeout: 8), "알림 허용 뒤 준비 완료가 표시되지 않음")
        app.buttons["다음"].tap()
        let make = app.buttons["내 초인종 만들기"]
        XCTAssertTrue(make.waitForExistence(timeout: 5), "마지막 안내 화면이 없음")
        make.tap()
        XCTAssertTrue(app.textFields["예: 현관, 3층 사무실"].waitForExistence(timeout: 5), "안내 끝의 내 초인종 만들기가 만들기 화면으로 이어지지 않음")
        app.navigationBars["새 초인종"].buttons["취소"].tap()
    }

    /// 빈 띵똥 탭의 '초인종 만들러 가기' 가 만들기로 이어진다.
    func test2_EmptyRingsLeadsToCreate() throws {
        launch()
        tab(0).tap()
        let go = app.buttons["초인종 만들러 가기"]
        guard go.waitForExistence(timeout: 3) else { throw XCTSkip("빈 상태가 아님") }
        go.tap()
        // 만들기 화면이 바로 열리거나, 만들기 버튼이 있는 내 초인종 탭으로 간다.
        let ok = app.textFields["예: 현관, 3층 사무실"].waitForExistence(timeout: 4)
            || (tab(1).isSelected && app.buttons["초인종 만들기"].exists)
        shot("empty-go-create")
        XCTAssertTrue(ok, "초인종 만들러 가기를 눌러도 만들 곳으로 가지 않음")
    }

    /// Siri 안내 카드(새로 깐 뒤 처음 몇 번만 뜬다)의 모두 보기 · 닫기.
    func test2b_SiriCard() throws {
        launchRaw()
        skipOnboarding()
        let all = app.buttons["모두 보기"]
        guard all.waitForExistence(timeout: 10) else { throw XCTSkip("Siri 안내 카드가 보이지 않음") }
        let before = Set(allLabels())
        all.tap(); sleep(2)
        shot("siri-all")
        let added = Set(allLabels()).subtracting(before)
        print("QA [모두 보기] new: \(added.sorted().prefix(20))")
        XCTAssertFalse(added.isEmpty, "모두 보기를 눌러도 반응이 없음")
        let close = app.buttons.matching(NSPredicate(format: "label IN {'닫기','완료'}")).firstMatch
        if close.exists && close.isHittable { close.tap() } else if app.navigationBars.buttons.element(boundBy: 0).exists { app.navigationBars.buttons.element(boundBy: 0).tap() } else { app.swipeDown(velocity: .fast) }
        sleep(1)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 3) && app.tabBars.firstMatch.isHittable, "단축어 화면에서 돌아올 길이 없음")
    }

    /// 안내를 한 번 지나면 다시 켜도 나오지 않는다.
    func test3_OnboardingNotShownAgain() {
        launchRaw()
        skipOnboarding()
        app.terminate(); app.launch()
        XCTAssertFalse(app.buttons["건너뛰기"].waitForExistence(timeout: 4), "다시 켜니 첫 실행 안내가 또 나옴")
    }
}
