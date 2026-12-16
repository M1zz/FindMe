import XCTest

/// 버튼: 주요 화면의 누를 수 있는 것을 눌러 반응이 있는지, 돌아갈 길이 있는지 본다 (한국어 고정).
/// 사진 보관함 · 바깥 링크 같은 것은 시스템 창이 뜨는지까지만 보고 닫는다.
final class QAButtonTests: QABase {

    override func setUp() {
        continueAfterFailure = true
        // 사진 권한 같은 창은 허락하지 않는다 (사용자 사진 보관함을 건드리지 않게).
        addUIInterruptionMonitor(withDescription: "deny") { alert in
            for b in ["Don’t Allow", "Don't Allow", "허용 안 함"] where alert.buttons[b].firstMatch.exists { alert.buttons[b].firstMatch.tap(); return true }
            return false
        }
    }

    func snapshotLabels() -> Set<String> { Set(allLabels()) }

    /// 눌렀을 때 화면(앱 또는 시스템)이 달라졌는지.
    func reacted(after before: Set<String>, systemBefore: Int, wait: UInt32 = 8) -> Bool {
        for _ in 0..<(wait * 2) {
            usleep(500_000)
            if Set(allLabels()) != before { return true }
            if springboard.descendants(matching: .any).count != systemBefore { return true }
        }
        return false
    }

    func dismissSystemSheets() {
        for l in ["닫기", "Close", "취소", "Cancel", "완료", "Done"] {
            let b = app.buttons[l]
            if b.exists && b.isHittable { b.tap(); sleep(1); return }
            let s = springboard.buttons[l]
            if s.exists && s.isHittable { s.tap(); sleep(1); return }
        }
        app.swipeDown(velocity: .fast)
    }

    func testQRSheetButtons() {
        launch()
        let name = uniqueName("버튼QA")
        XCTAssertTrue(createDoorbell(name, closeSheet: false))
        let qrBar = app.navigationBars["QR 코드"]

        // 링크 복사: 눌렀다는 표시가 나온다
        let copy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '링크'")).firstMatch
        let copyBefore = copy.frame
        copy.tap(); sleep(1)
        print("QA copy label after: \(app.buttons.matching(NSPredicate(format: "label CONTAINS '복사'")).allElementsBoundByAccessibilityElement.map(\.label))")
        XCTAssertTrue(copy.frame != copyBefore || !app.buttons["링크 복사"].exists, "링크 복사를 눌러도 아무 표시가 없음")
        sleep(2)

        for b in ["공유", "문패 인쇄"] {
            guard qrBar.waitForExistence(timeout: 5) else { XCTFail("\(b) 앞에서 QR 화면이 사라짐"); return }
            let before = snapshotLabels(); let sys = springboard.descendants(matching: .any).count
            dismissReviewPrompt(wait: 1)
            app.buttons[b].tap()
            let ok = reacted(after: before, systemBefore: sys)
            shot("btn-\(b)")
            print("QA [\(b)] app: \(snapshotLabels().subtracting(before).sorted().prefix(15))")
            XCTAssertTrue(ok, "\(b) 를 눌러도 반응이 없음")
            dismissSystemSheets()
            sleep(1)
            if !qrBar.exists { print("QA [\(b)] 닫은 뒤 QR 화면이 아님") }
        }
        if qrBar.exists { qrBar.buttons["닫기"].tap() }
        XCTAssertTrue(row(name).waitForExistence(timeout: 5), "QR 화면을 닫고 목록으로 돌아오지 못함")
    }

    /// NFC 카드에 넣기: 실기기에서는 시스템 NFC 창(스캔 준비)이 떠야 한다.
    func testNFCWriteOpensSystemSheet() {
        launch()
        XCTAssertTrue(createDoorbell(uniqueName("NFCQA"), closeSheet: false))
        app.buttons["NFC 카드에 넣기"].tap()
        sleep(2)
        let full = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); full.name = "nfc-screen"; full.lifetime = .keepAlways; add(full)
        let sbLabels = springboard.descendants(matching: .any).allElementsBoundByAccessibilityElement.map(\.label).filter { !$0.isEmpty }
        let appAlerts = app.alerts.allElementsBoundByAccessibilityElement.map(\.label)
        print("QA NFC springboard: \(sbLabels.suffix(25))")
        print("QA NFC app alerts: \(appAlerts)")
        print("QA NFC app labels: \(allLabels().filter { $0.contains("NFC") || $0.contains("스캔") || $0.contains("카드") })")
        let nfcUI = sbLabels.contains { $0.contains("스캔") || $0.localizedCaseInsensitiveContains("Ready to Scan") || $0.contains("NFC") }
            || !appAlerts.isEmpty
        XCTAssertTrue(nfcUI, "NFC 카드에 넣기를 눌러도 NFC 창이나 안내가 뜨지 않음")
        for l in ["Cancel", "취소"] where springboard.buttons[l].exists { springboard.buttons[l].tap() }
    }

    /// 이미지 저장: 사진 권한을 거절한 상태(이 QA 가 거절함)에서도 무언가 알려 줘야 한다.
    func testSaveImageGivesFeedback() {
        launch()
        XCTAssertTrue(createDoorbell(uniqueName("저장버튼QA"), closeSheet: false))
        let before = snapshotLabels()
        app.buttons["이미지 저장"].tap()
        var seen = Set<String>()
        for i in 0..<6 {
            usleep(500_000)
            seen.formUnion(snapshotLabels().subtracting(before))
            seen.formUnion(allLabels(of: springboard).filter { $0.contains("사진") || $0.localizedCaseInsensitiveContains("photo") })
            if i == 1 { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "save-image"; a.lifetime = .keepAlways; add(a) }
        }
        print("QA [이미지 저장] seen: \(seen.sorted())")
        XCTAssertFalse(seen.isEmpty, "이미지 저장을 눌러도 저장됐다는 표시도, 권한 안내도 없음")
    }

    func testSettingsButtons() {
        launch()
        tab(3).tap()
        for b in ["사용 방법", "App Clip 설정 가이드"] {
            let el = app.buttons[b]
            if !el.isHittable { app.swipeUp(); sleep(1) }
            XCTAssertTrue(el.waitForExistence(timeout: 3), "\(b) 가 없음")
            let before = snapshotLabels()
            el.tap(); sleep(2)
            shot("settings-\(b)")
            let added = snapshotLabels().subtracting(before)
            print("QA [\(b)] new: \(added.sorted().prefix(20))")
            XCTAssertFalse(added.isEmpty, "\(b) 를 눌러도 반응이 없음")
            // 돌아가기
            let back = app.navigationBars.buttons.element(boundBy: 0)
            let close = app.buttons.matching(NSPredicate(format: "label IN {'닫기','완료','설정','Back','뒤로'}")).firstMatch
            if close.exists && close.isHittable { close.tap() } else if back.exists { back.tap() } else { app.swipeDown(velocity: .fast) }
            sleep(1)
            XCTAssertTrue(tab(3).isHittable && app.navigationBars["설정"].waitForExistence(timeout: 3), "\(b) 에서 설정으로 돌아올 길이 없음")
        }
    }
}
