# 링롱 QA 보고서

- 날짜: 2026-12-16
- 검사한 커밋: `0387dc4` (UI 테스트 타겟: 분리된 QA 세션이 테스트를 쓸 자리)
- 기기: 실기기 iPhone 16 Plus (POS-KJ29XWKT6H, 기기 언어 영어) — 사용자 지시로 시뮬레이터 대신 실기기
- 언어: ko, en-US
- **판정: 사람이 봐야 함** — 만들기 · 알림 · 저장 · 다국어는 통과했지만, 방문자가 QR로 띵똥을 누르고 답장을 받는 핵심 흐름은 자동으로 확인하지 못했다. 버그 4건(중간 3, 낮음 1)은 내기 전에 고치는 것을 권한다.

통과 20 · 실패 4 · 못 함 5

## 버그 (심한 것부터)

### 1. [중간] 스토어가 약속한 답장 '문 앞에 두고 가세요' 가 알림에 없다 — ko (en 설명도 같음)
- 한 일: 설정 ▸ 알림이 오는지 점검하기 → 온 띵똥 알림을 길게 누름
- 기대: 스토어 설명대로 "지금 나갈게요, 30분 후에 가능해요, 지금 바빠요, 문 앞에 두고 가세요"
- 실제: 연락 가능해요 · 지금 바빠요 · 30분 후에 가능해요 · 지금 나갈게요 — **문 앞에 두고 가세요가 없음**. 설명(ko · en "Leave it at the door")을 고치거나 답장을 더해야 한다.
- 스크린샷: `docs/qa/shots/bug-replies-missing-leave-at-door.jpg`
- 시험: `FindMeUITests/QACoreTests/testNotificationRepliesMatchStore`

### 2. [중간] 설정 ▸ 사용 방법이 다른 앱(메모 공유)을 설명한다 — ko
- 한 일: 설정 ▸ 도움말 ▸ 사용 방법
- 기대: 초인종 만들기 · 문패 붙이기 · 띵똥 받기 · 답장
- 실제: "제목 입력 · 메모 추가 · QR 생성 · 공유", 활용 팁 "명함에 인쇄 · 즐겨찾기 · 메모 업데이트" — 이 앱에 없는 기능
- 스크린샷: `docs/qa/shots/bug-help-describes-memo-app.jpg`
- 시험: `FindMeUITests/QAContentTests/testHowToUseDescribesDoorbell`

### 3. [중간] 설정 ▸ App Clip 설정 가이드가 개발자용 안내를 사용자에게 보여 준다 — ko
- 한 일: 설정 ▸ 도움말 ▸ App Clip 설정 가이드
- 실제: "App Store Connect에서 App Clip 등록 · Associated Domains 설정 · AASA 파일 서버에 호스팅", QR URL 형식(`owner=…&memo=…`) 과 "파라미터로 메모 정보를 전달" — 사용자에게 의미 없는 개발 문서
- 스크린샷: `docs/qa/shots/bug-appclip-developer-guide.jpg`
- 시험: `FindMeUITests/QAContentTests/testNoDeveloperSetupGuideForUsers`

### 4. [낮음] 설정 ▸ 기능 ▸ App Clip 지원 설명이 '메모 확인' 이라고 한다 — ko, en
- 실제: ko "QR 스캔 시 앱 설치 없이 바로 메모 확인!", en "Visitors scan the QR and see your note, no install needed." — 방문자는 띵똥을 누른다
- 스크린샷: `docs/qa/shots/ko-settings.jpg`, `docs/qa/shots/en-settings.jpg`
- 시험: `FindMeUITests/QAContentTests/testAppClipFeatureTextMatchesApp`

## 버그인지 설계인지 못 가린 것
- **사진 권한을 거절했는데 '사진에 저장되었습니다' 가 뜬다.** 이 QA가 사진 추가 권한 창에서 "허용 안 함" 을 누른 뒤 이미지 저장을 다시 누르니 이 안내가 떴다. 실제로 사진 앱에 저장됐는지는 사용자 사진 보관함을 건드리지 않으려고 보지 않았다. 저장이 안 됐는데 됐다고 하는 것이면 버그. (`docs/qa/shots/bug-save-image-toast-after-deny.jpg`, `QAButtonTests/testSaveImageGivesFeedback`)
- **복사한 초인종 링크를 열면 앱이 아니라 Safari 가 열린다.** 앱이 깔린 상태에서 링크 복사로 얻은 `https://m1zz.github.io/FindMe/l?...` 를 시스템으로 여니 Safari 의 웹 페이지("띵똥은 App Clip에서 누를 수 있어요")가 떴다. 스토어는 "앱을 설치한 방문자는 누른 초인종이 기록에 남아" 라고 하므로, 앱이 깔린 방문자가 QR을 찍었을 때 앱(또는 App Clip)이 열리는지 사람이 확인해야 한다. (QR 안의 주소가 복사 링크와 다를 수도 있다.)

## 확인한 것 (영역별 통과 / 전체)
- **핵심 기능 6 / 7** (못 함 4 따로): 초인종 만들기 → QR · 문패 · 공유 버튼 바로 나옴, 추천 이름(사무실) · 빈 이름이면 만들기 막힘, 점검 알림이 실제로 이 기기에 오고 앱이 "알림이 잘 도착했어요" 로 확인 · 띵똥 기록엔 안 남음, 알림 길게 눌러 답장 버튼 나옴, 첫 실행 안내(눌러 보기 → 알림 켜기 → 내 초인종 만들기), 빈 띵똥 화면의 "초인종 만들러 가기". 실패 1(버그 1).
- **저장 5 / 5**: 만든 초인종 · 지운 초인종 · 내 이름 · QR 크기가 강제 종료 후 다시 켜도 그대로, 첫 실행 안내는 한 번만.
- **다국어 3 / 3**: ko · en-US 로 각각 네 탭 · 새 초인종 · QR 화면 · 설정을 돌았다. 영어에 한글 없음(사용자가 넣은 이름 제외), 키 노출 없음, 죽음 없음, 스크린샷에서 잘리거나 겹친 글자 없음. 영어 실행에서 점검 알림도 영어("Ding-dong! … Visitor: Someone").
- **버튼 6 / 9** (못 함 1 따로): 링크 복사("링크를 복사했어요"), 공유(공유 시트), 문패 인쇄(인쇄 화면), NFC 카드에 넣기(시스템 "Ready to Scan" 창), 이미지 저장(안내 뜸), 사용 방법 · App Clip 설정 가이드 열고 돌아오기. 실패 3(버그 2 · 3 · 4 — 화면 내용).

## 사람이 볼 것
- **방문자가 QR을 찍어 띵똥 누르기 → 주인 폰에 알림**: 카메라 스캔과 App Clip 실행은 자동으로 못 한다. 다른 iPhone(앱 없음)으로 문패 QR을 찍어 띵똥 → 이 폰에 장소 · 방문자 이름이 담긴 알림이 오는지.
- **알림에서 고른 답장이 방문자 화면에 뜨는지, 방문자(앱 설치)에게도 알림이 가는지**.
- **누른 초인종에서 QR 없이 다시 누르기**: 방문자 기록이 생기려면 실제 스캔이 필요하다.
- **앱이 꺼져 있던 동안 온 호출이 다시 열면 모두 보이는지 · 안 읽은 수 배지**: 진짜 방문자 호출이 필요하다(점검 띵똥은 기록에 남지 않는 설계).
- **NFC 카드에 실제로 써지고, 카드에 대면 띵똥 화면이 열리는지**: 시스템 NFC 창까지만 확인했다.
- **문패 인쇄 결과물, 공유로 보내지는 것이 문패 카드 그림인지**(릴리즈 노트 2026.50.3): 공유 시트가 뜨는 것까지만 확인했다.
- **이미지 저장이 실제로 사진 앱에 들어가는지**(위 '못 가린 것' 참고).
- **Siri 안내 카드의 '모두 보기'**: 새로 깐 뒤 한 번 떴지만 다시 띄우지 못해 눌러 보지 못했다.

## 못 한 것
- 위 '사람이 볼 것' 의 자동 확인(카메라 · App Clip · 다른 기기 · NFC 실물).
- ko · en-US 밖의 언어: `deploy.env` LOCALES 는 ko, en 뿐이라 남은 언어 없음.
- 오른쪽에서 왼쪽 언어(ar): 앱이 지원하지 않음.

## 참고
- 개발 빌드에서는 초인종을 만들자마자 "Enjoying RingRong?" 평가 창이 QR 화면 위에 뜬다(출시 빌드는 Apple이 횟수를 줄인다). 시험은 이 창을 닫고 진행한다.
- 테스트: `FindMeUITests/QA/` (QASupport · QACoreTests · QAStorageTests · QALocalizationTests · QAButtonTests · QAContentTests · QAFreshInstallTests). QAFreshInstallTests 는 앱을 지운 뒤 따로 돌린다.
- 이 폰의 링롱 앱에 QA가 만든 초인종(QA로 끝나는 이름 · Lobby…)과 내 이름 "큐에이…" 가 남아 있다. 앱을 지우면 사라진다.
