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

    /// 무료 앱. 파는 것이 없다.
    static let monetization = LeeoMonetization.free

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
