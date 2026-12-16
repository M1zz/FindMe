import XCTest

/// 설정 ▸ 도움말 · 기능 칸이 지금의 앱(문 앞 QR 초인종)을 사용자 말로 설명하는가 (한국어 고정).
final class QAContentTests: QABase {

    func openSettingsRow(_ label: String) {
        tab(3).tap()
        let el = app.buttons[label]
        if !el.isHittable { app.swipeUp(); sleep(1) }
        XCTAssertTrue(el.waitForExistence(timeout: 3))
        el.tap(); sleep(2)
    }

    /// 사용 방법이 초인종 쓰는 법을 말해야 한다(예전 '메모 공유' 앱 설명이면 안 된다).
    func testHowToUseDescribesDoorbell() {
        launch()
        openSettingsRow("사용 방법")
        let text = allLabels().joined(separator: " | ")
        print("QA howto: \(text.prefix(1500))")
        for old in ["메모 추가", "메모 업데이트", "명함에 인쇄", "즐겨찾기"] {
            XCTAssertFalse(text.contains(old), "사용 방법에 이 앱에 없는 '\(old)' 설명이 있음")
        }
        XCTAssertTrue(text.contains("초인종") || text.contains("띵똥"), "사용 방법이 초인종 · 띵똥을 말하지 않음")
    }

    /// 사용자 설정 화면에 개발자용 설정 안내(App Store Connect · AASA)가 나오면 안 된다.
    func testNoDeveloperSetupGuideForUsers() {
        launch()
        openSettingsRow("App Clip 설정 가이드")
        let text = allLabels().joined(separator: " | ")
        for dev in ["App Store Connect", "AASA", "Associated Domains"] {
            XCTAssertFalse(text.contains(dev), "사용자 화면에 개발자용 안내 '\(dev)' 가 보임")
        }
    }

    /// 설정 ▸ 기능 ▸ App Clip 지원 설명이 띵똥(호출)을 말해야 한다.
    func testAppClipFeatureTextMatchesApp() {
        launch()
        tab(3).tap(); sleep(1)
        let text = allLabels().joined(separator: " | ")
        XCTAssertFalse(text.contains("메모 확인"), "App Clip 지원 설명이 '메모 확인' 이라고 함(방문자는 띵똥을 누른다)")
    }
}
