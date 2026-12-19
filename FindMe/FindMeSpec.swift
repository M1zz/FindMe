//
//  FindMeSpec.swift
//  FindMe
//

import Foundation
import LeeoKit

/// LeeoKit 계약 — 의견 · 리뷰 요청 · 사용 통계 · 크래시 진단 · 새 버전 안내가 여기서 켜진다.
///
/// 의견과 사용 통계는 다른 앱들과 같은 허브 컨테이너(public DB)로 가고, `appIdentifier` 로 나뉜다.
/// 초인종 호출은 앱 자신의 컨테이너(iCloud.com.leeo.FindMe)를 그대로 쓴다.
enum FindMeSpec: LeeoAppSpec {
    static let appName = "링롱"
    static let developerEmail = "leeo@kakao.com"
    static let appStoreID: String? = "6758373947"

    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.leeo.FindMe"
    )

    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/FindMe/privacy")!,
        supportURL: URL(string: "https://m1zz.github.io/FindMe/support")!,
        createsAccounts: false
    )

    /// 무료 앱. 기능은 팔지 않고 응원(팁)만 받는다.
    static let monetization = LeeoMonetization.free

    /// 개발자 응원(팁). 소모성 세 가지, 작은 것부터. 기능을 열지 않는다 — 무료 앱이라 혼자 돈다(`startStandalone`).
    @MainActor static let tipJar = LeeoTipJar(config: LeeoTipJarConfig(productIDs: [
        "com.leeo.FindMe.tip.small", "com.leeo.FindMe.tip.medium", "com.leeo.FindMe.tip.large",
    ]))

    /// 기본(no-op)에서 실제 싱크로 바꾸는 것이 사용 통계를 켠다.
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: FindMeSpec.self)

    static let capabilities = LeeoCapabilities(
        implemented: [
            .crashReporting,       // LeeoDiagnostics (MetricKit)
            .analytics,
            .feedbackChannel,
            .policyLinks,
            .supportPage,
            .pushNotifications     // 띵똥 호출 · 답장 알림
        ],
        notApplicable: [
            .accountDeletion: "계정이 없다. 로그인도 회원가입도 없다."
        ]
    )
}

// MARK: - 앞으로 만들 것
//
// 설정 ▸ 앞으로 만들 기능(`LeeoRoadmapView`)이 이 목록을 그대로 보여 준다.
// 개발하다 "이건 다음에" 가 생기면 여기에 한 줄을 더한다. 새 항목은 `.planned`, 손대기 시작하면 `.building`,
// 내보내면 `.shipped("버전")`. id 는 한 번 정하면 바꾸지 않는다. 문구는 사용자 말로, 앱의 모든 언어로 채운다.
extension FindMeSpec {
    static var roadmap: [LeeoRoadmapItem] {[
        .init(id: "reply.custom", status: .planned,
              title: String(localized: "Write your own replies", comment: "Roadmap item: reply.custom"),
              detail: String(localized: "Add replies in your own words, next to the ready-made ones.", comment: "Roadmap item detail: reply.custom")),
        .init(id: "quiet.hours", status: .planned,
              title: String(localized: "Quiet hours", comment: "Roadmap item: quiet.hours"),
              detail: String(localized: "Pick times when rings stay silent, and visitors see that you're away.", comment: "Roadmap item detail: quiet.hours")),
        .init(id: "doorbell.shared", status: .planned,
              title: String(localized: "Share a doorbell", comment: "Roadmap item: doorbell.shared"),
              detail: String(localized: "Let family or teammates get rings from the same doorbell.", comment: "Roadmap item detail: doorbell.shared")),
    ]}
}
