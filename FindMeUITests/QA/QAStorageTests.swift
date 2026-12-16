import XCTest

/// 저장: 만든 것 · 지운 것 · 설정이 강제 종료 뒤에도 남는가.
final class QAStorageTests: QABase {

    func testCreatedDoorbellSurvivesRelaunch() {
        launch()
        let name = uniqueName("저장QA")
        createDoorbell(name)
        XCTAssertTrue(row(name).waitForExistence(timeout: 5))
        relaunch()
        tab(1).tap()
        XCTAssertTrue(row(name).waitForExistence(timeout: 5), "다시 켠 뒤 만든 초인종이 사라짐")
    }

    func testDeletedDoorbellStaysDeleted() {
        launch()
        let name = uniqueName("삭제QA")
        createDoorbell(name)
        let r = row(name)
        XCTAssertTrue(r.waitForExistence(timeout: 5))
        r.swipeLeft()
        let trash = app.buttons.matching(NSPredicate(format: "identifier == 'trash' OR label IN {'삭제','휴지통'}")).firstMatch
        XCTAssertTrue(trash.waitForExistence(timeout: 3), "밀어도 지우기 버튼이 없음")
        trash.tap()
        // 확인 창이 뜨면 지운다
        let confirm = app.buttons.matching(NSPredicate(format: "label IN {'삭제','지우기'}")).firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        sleep(1)
        XCTAssertFalse(row(name).exists, "지웠는데 목록에 남음")
        relaunch()
        tab(1).tap(); sleep(1)
        XCTAssertFalse(row(name).exists, "다시 켜니 지운 초인종이 되살아남")
    }

    func testMyNameSettingSurvivesRelaunch() {
        launch()
        tab(3).tap()
        let field = app.textFields["이름을 입력하세요"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let name = uniqueName("큐에이")
        clear(field)
        field.typeText(name + "\n")
        sleep(1)
        relaunch()
        tab(3).tap()
        let after = app.textFields["이름을 입력하세요"]
        XCTAssertTrue(after.waitForExistence(timeout: 5))
        XCTAssertEqual(after.value as? String, name, "다시 켠 뒤 내 이름이 남지 않음")
    }

    func testQRSizeSettingSurvivesRelaunch() {
        launch()
        tab(3).tap()
        let size = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'QR 크기'")).firstMatch
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        let before = size.label
        size.tap(); sleep(1)
        let options = app.buttons.allElementsBoundByAccessibilityElement.map(\.label)
        print("QA size options: \(options)")
        shot("qr-size-menu")
        let pick = ["크게", "큰", "작게", "작은"].first { o in app.buttons[o].exists }
        guard let p = pick else { XCTFail("QR 크기 선택지가 보이지 않음: \(options)"); return }
        let choose = before.contains(p) ? (["작게", "작은"].first { app.buttons[$0].exists } ?? p) : p
        app.buttons[choose].tap(); sleep(1)
        let changed = size.label
        XCTAssertNotEqual(changed, before, "QR 크기를 골랐는데 바뀌지 않음")
        relaunch()
        tab(3).tap()
        let after = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'QR 크기'")).firstMatch
        XCTAssertTrue(after.waitForExistence(timeout: 5))
        XCTAssertEqual(after.label, changed, "다시 켠 뒤 QR 크기 설정이 되돌아감")
    }
}
