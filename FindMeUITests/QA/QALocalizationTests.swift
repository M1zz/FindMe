import XCTest

/// 다국어: 언어마다 주요 화면을 돌며 번역 안 된 글 · 키 노출 · 죽음을 잡는다.
/// 문구가 아니라 자리(탭 순서 · 내비게이션 막대 버튼 위치)로 움직인다.
final class QALocalizationTests: QABase {

    let hangul = try! NSRegularExpression(pattern: "[\\u3131-\\u318E\\uAC00-\\uD7A3]")
    let keyLike = try! NSRegularExpression(pattern: "^[a-z0-9_]+(\\.[a-zA-Z0-9_]+)+$")

    func has(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    /// 사용자가 넣은 자료(앞선 한국어 테스트가 만든 초인종 이름 등)는 번역 대상이 아니다.
    func isUserData(_ s: String) -> Bool {
        s.range(of: "QA[0-9]{4}", options: .regularExpression) != nil || s.contains("탐색방") || s.contains("큐에이")
    }

    var problems: [String] = []

    func scan(_ screen: String, lang: String) {
        sleep(2)
        shot("\(lang)-\(screen)")
        let labels = Set(allLabels())
        print("QALABELS[\(lang)][\(screen)] \(labels.sorted())")
        for l in labels {
            if has(keyLike, l) { problems.append("[\(lang)/\(screen)] 키가 그대로 보임: \(l)") }
            if lang != "ko" && has(hangul, l) && !isUserData(l) { problems.append("[\(lang)/\(screen)] 한글이 보임: \(l)") }
        }
    }

    func walk(_ lang: String, region: String) {
        launch(lang, region: region)
        for i in 0..<4 { tab(i).tap(); scan("tab\(i)", lang: lang) }
        // 새 초인종 화면 (내 초인종 탭 내비게이션 막대의 버튼)
        tab(1).tap()
        app.navigationBars.element(boundBy: 0).buttons.element(boundBy: app.navigationBars.element(boundBy: 0).buttons.count - 1).tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5), "[\(lang)] 새 초인종 화면이 안 뜸")
        scan("create", lang: lang)
        let f = app.textFields.firstMatch
        f.tap(); f.typeText("Lobby\(Int.random(in: 1000...9999))")
        let sheetBar = app.navigationBars.element(boundBy: app.navigationBars.count - 1)
        sheetBar.buttons.element(boundBy: sheetBar.buttons.count - 1).tap()
        sleep(3)
        scan("qr", lang: lang)
        let bar = app.navigationBars.element(boundBy: app.navigationBars.count - 1)
        bar.buttons.element(boundBy: bar.buttons.count - 1).tap()
        // 설정 ▸ 점검 알림의 문구
        tab(3).tap(); sleep(1)
        let checkButton = app.cells.buttons.element(boundBy: 0)
        checkButton.tap()
        let b = banner(timeout: 20)
        print("QABANNER[\(lang)] \(b.exists ? b.label : "없음")")
        if b.exists, lang != "ko", has(hangul, b.label) { problems.append("[\(lang)/알림] 한글이 보임: \(b.label)") }
        sleep(3)
        scan("settings-after-check", lang: lang)
    }

    func testKorean() {
        walk("ko", region: "KR")
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "\n"))
    }

    func testEnglishUS() {
        walk("en", region: "US")
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "\n"))
    }
}
