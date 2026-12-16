import XCTest

/// 핵심 기능: 스토어 설명이 약속한 일을 첫 화면부터 결과까지 (한국어 고정).
final class QACoreTests: QABase {

    /// 초인종 만들기 → QR과 문패가 바로 나오고, 목록에 남는다.
    func testCreateDoorbellShowsQRAndSign() {
        launch()
        let name = uniqueName("현관QA")
        XCTAssertTrue(createDoorbell(name, closeSheet: false), "만들기 뒤 QR 화면이 열리지 않음")
        XCTAssertTrue(app.staticTexts[name].exists, "QR 화면에 장소 이름이 없음")
        XCTAssertTrue(app.images.count > 0, "QR 그림이 없음")
        for b in ["이미지 저장", "공유", "문패 인쇄", "NFC 카드에 넣기", "링크 복사"] {
            XCTAssertTrue(app.buttons[b].exists, "QR 화면에 \(b) 버튼이 없음")
        }
        app.navigationBars["QR 코드"].buttons["닫기"].tap()
        XCTAssertTrue(row(name).waitForExistence(timeout: 5), "만든 초인종이 목록에 없음")
    }

    /// 추천 이름(사무실)을 눌러도 만들 수 있다. 이름이 비면 만들기가 막힌다.
    func testCreateWithSuggestionAndEmptyGuard() {
        launch()
        tab(1).tap()
        app.navigationBars.buttons["새 초인종"].tap()
        let make = app.navigationBars["새 초인종"].buttons["만들기"]
        XCTAssertTrue(make.waitForExistence(timeout: 5))
        XCTAssertFalse(make.isEnabled, "이름이 비었는데 만들기가 눌림")
        app.buttons["사무실"].tap()
        XCTAssertTrue(make.isEnabled, "추천 이름을 눌렀는데 만들기가 안 켜짐")
        app.navigationBars["새 초인종"].buttons["취소"].tap()
    }

    /// 설정 ▸ 초인종 점검: 알림이 실제로 이 기기에 오고, 앱이 도착을 확인한다. 기록(띵똥 탭)에는 남지 않는다.
    func testNotificationCheckArrivesAndLeavesNoRecord() {
        launch()
        let name = uniqueName("점검QA")
        createDoorbell(name)
        tab(0).tap(); sleep(1)
        let before = app.cells.count
        tab(3).tap()
        app.buttons["알림이 오는지 점검하기"].tap()
        let b = banner(timeout: 20)
        XCTAssertTrue(b.exists, "점검 알림 배너가 오지 않음")
        print("QA banner: \(b.label)")
        XCTAssertTrue(app.staticTexts["알림이 잘 도착했어요. 문 앞에서 눌러도 똑같이 울립니다."].waitForExistence(timeout: 15),
                      "앱이 알림 도착을 확인했다고 말하지 않음")
        tab(0).tap(); sleep(1)
        XCTAssertEqual(app.cells.count, before, "점검 띵똥이 기록에 남음(설명: 기록에는 남지 않습니다)")
    }

    /// 알림을 길게 누르면 답장 목록(지금 나갈게요 등)이 나온다.
    func testNotificationOffersReplies() {
        launch()
        createDoorbell(uniqueName("답장QA"))
        tab(3).tap()
        let check = app.buttons["알림이 오는지 점검하기"]
        if !check.waitForExistence(timeout: 5) { print("QADUMP\n\(app.debugDescription)"); shot("settings-no-check") }
        check.tap()
        let b = banner(timeout: 20)
        XCTAssertTrue(b.exists, "점검 알림 배너가 오지 않음")
        b.press(forDuration: 1.2)
        sleep(2)
        let labels = springboard.buttons.allElementsBoundByAccessibilityElement.map(\.label)
        print("QA actions: \(labels)")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "notif-expanded"; shot.lifetime = .keepAlways; add(shot)
        let want = ["지금 나갈게요", "I'm coming out", "I’m coming out"]
        XCTAssertTrue(labels.contains { l in want.contains { l.contains($0) } }, "알림을 길게 눌러도 답장 버튼이 없음: \(labels)")
        XCUIDevice.shared.press(.home)
    }

    /// 스토어 설명이 이름을 들어 약속한 답장 네 가지가 알림에 모두 있다.
    func testNotificationRepliesMatchStore() {
        launch()
        createDoorbell(uniqueName("답장약속QA"))
        tab(3).tap()
        let check = app.buttons["알림이 오는지 점검하기"]
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        check.tap()
        let b = banner(timeout: 20)
        XCTAssertTrue(b.exists, "점검 알림 배너가 오지 않음")
        b.press(forDuration: 1.2)
        sleep(2)
        let labels = springboard.buttons.allElementsBoundByAccessibilityElement.map(\.label)
        let promised = ["지금 나갈게요", "30분 후에 가능해요", "지금 바빠요", "문 앞에 두고 가세요"]
        let missing = promised.filter { p in !labels.contains { $0.contains(p) } }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "notif-replies"; shot.lifetime = .keepAlways; add(shot)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(missing.isEmpty, "스토어가 말한 답장이 알림에 없음: \(missing) / 실제: \(labels)")
    }

}
