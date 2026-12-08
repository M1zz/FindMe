//
//  RingIntents.swift
//  FindMe
//
//  Siri · 단축어 — 앱을 열지 않고 답한다.
//  "링롱 오늘 누가 왔었어" → 오늘 호출을 글로(String). 놓친 호출도 먼저 가져온다.
//  "링롱으로 지금 나갈게요 답장 보내줘" → 방금 온 호출에 답장(알림의 답장 버튼과 같은 일).
//  "링롱에서 연구실 초인종 QR 줘" → 그 초인종의 QR 그림(PNG) · 링크. 인쇄 · 공유로 이어진다.
//  호출 기록은 방문자 이름이 든 개인 정보라 잠금을 푼 뒤에만 답한다.
//  답장은 잠금 화면 알림의 답장 버튼과 같아 잠긴 폰에서도 보낸다.
//

import AppIntents
import CoreTransferable
import Foundation
import UIKit
import UniformTypeIdentifiers

// MARK: - 오늘 누가 왔었나

struct TodayRingsIntent: AppIntent {
    static let title: LocalizedStringResource = "Today's Visitors"
    static let description = IntentDescription("Tells who rang your doorbells today, newest first.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let manager = NotificationManager.shared
        // 앱이 꺼져 있던 동안의 호출도 가져온다 (앱을 열 때와 같은 길)
        await manager.refreshDoorbell()
        let today = manager.viewNotifications
            .filter { Calendar.current.isDateInToday($0.viewedAt) }
            .sorted { $0.viewedAt > $1.viewedAt }
        guard let last = today.first else {
            return .result(value: "", dialog: IntentDialog("No one rang today."))
        }
        let lines = today.map(RingText.line).joined(separator: "\n")
        let time = last.viewedAt.formatted(date: .omitted, time: .shortened)
        let who = RingText.visitor(last)
        return .result(
            value: lines,
            dialog: IntentDialog("\(today.count) rings today. The last was \(who) at \(last.locationName), \(time).")
        )
    }
}

/// 호출 한 건을 글 한 줄로: "14:20 · 홍길동 · 연구실"
enum RingText {
    static func visitor(_ ring: ViewNotification) -> String {
        ring.isAnonymous ? String(localized: "Someone") : ring.viewerName
    }

    static func line(_ ring: ViewNotification) -> String {
        [ring.viewedAt.formatted(date: .omitted, time: .shortened), visitor(ring), ring.locationName]
            .joined(separator: " · ")
    }
}

// MARK: - 답장

/// Siri 가 말로 고르는 답장. 방문자 화면 · 알림에 뜨는 문구는 앱의 RingReply.text 그대로다.
enum RingReplyChoice: String, AppEnum {
    case coming, later30, busy, available, leave

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Reply"
    static let caseDisplayRepresentations: [RingReplyChoice: DisplayRepresentation] = [
        .coming: "I'm coming out",
        .later30: "Free in 30 minutes",
        .busy: "Busy right now",
        .available: "Free to talk",
        .leave: "Leave it at the door"
    ]

    var reply: RingReply { RingReply(rawValue: rawValue) ?? .coming }
}

struct ReplyToRingIntent: AppIntent {
    static let title: LocalizedStringResource = "Reply to Visitor"
    static let description = IntentDescription("Replies to the latest ring. Visitors see the reply for 10 minutes after ringing.")
    /// 잠금 화면 알림의 답장 버튼과 같은 일이라 잠긴 폰에서도 보낸다
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Reply", requestValueDialog: IntentDialog("What should I reply?"))
    var reply: RingReplyChoice

    static var parameterSummary: some ParameterSummary {
        Summary("Reply \(\.$reply) to the latest visitor")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let manager = NotificationManager.shared
        await manager.refreshDoorbell()
        guard let ring = manager.viewNotifications.filter(\.canReply).max(by: { $0.viewedAt < $1.viewedAt }),
              let recordName = ring.recordName else {
            throw RingIntentError.nothingToReply
        }
        guard await manager.reply(reply.reply, toRing: recordName) else { throw RingIntentError.replyFailed }
        let who = RingText.visitor(ring)
        return .result(dialog: IntentDialog("Replied to \(who): \(reply.reply.text)"))
    }
}

// MARK: - 초인종 QR

/// 내가 만든 초인종 하나
struct DoorbellEntity: AppEntity {
    var id: UUID
    var name: String
    var memo: String
    var url: URL?

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Doorbell"
    static let defaultQuery = DoorbellQuery()

    var displayRepresentation: DisplayRepresentation {
        memo.isEmpty || memo == name
            ? DisplayRepresentation(title: "\(name)")
            : DisplayRepresentation(title: "\(name)", subtitle: "\(memo)")
    }

    init(_ saved: SavedLocation) {
        id = saved.id
        name = saved.data.name.isEmpty ? saved.data.memo : saved.data.name
        memo = saved.data.memo
        url = saved.data.toAppClipURL()
    }
}

/// 초인종 링크를 다음 동작에 넘긴다 (메시지 · 메모에 붙이면 누구나 누를 수 있다)
extension DoorbellEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { entity in entity.url ?? URL(string: "https://m1zz.github.io/FindMe")! }
        ProxyRepresentation { entity in [entity.name, entity.url?.absoluteString ?? ""].joined(separator: "\n") }
    }
}

struct DoorbellQuery: EntityStringQuery {
    @MainActor
    private func all() -> [DoorbellEntity] {
        DataManager.shared.savedLocations.filter(\.data.canRing).map(DoorbellEntity.init)
    }

    func entities(for identifiers: [UUID]) async throws -> [DoorbellEntity] {
        await all().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [DoorbellEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return await all().filter { $0.name.localizedCaseInsensitiveContains(needle) || $0.memo.localizedCaseInsensitiveContains(needle) }
    }

    func suggestedEntities() async throws -> [DoorbellEntity] {
        await all()
    }
}

struct DoorbellQRIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Doorbell QR"
    static let description = IntentDescription("Gives the QR image of one of your doorbells, ready to print or share.")

    @Parameter(title: "Doorbell", requestValueDialog: IntentDialog("Which doorbell?"))
    var doorbell: DoorbellEntity

    static var parameterSummary: some ParameterSummary {
        Summary("QR for \(\.$doorbell)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> & ProvidesDialog {
        guard let saved = DataManager.shared.savedLocations.first(where: { $0.id == doorbell.id }),
              let image = QRGenerator.shared.generateLocationQR(location: saved.data, size: 1024),
              let png = image.pngData() else {
            throw RingIntentError.noQR
        }
        let file = IntentFile(data: png, filename: "\(doorbell.name)-QR.png", type: .png)
        return .result(value: file, dialog: IntentDialog("Here's the QR for \(doorbell.name)."))
    }
}

enum RingIntentError: Error, CustomLocalizedStringResourceConvertible {
    case nothingToReply
    case replyFailed
    case noQR

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .nothingToReply: "There's no ring to reply to. You can reply within 10 minutes of a ring."
        case .replyFailed: "Couldn't send the reply. Check your internet and iCloud."
        case .noQR: "Couldn't make that QR. Check the doorbell in the app."
        }
    }
}

// MARK: - Siri 문구

struct RingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TodayRingsIntent(),
            phrases: [
                "Who came by today in \(.applicationName)",
                "Who rang \(.applicationName) today",
                "Show today's visitors in \(.applicationName)"
            ],
            shortTitle: "Today's Visitors",
            systemImageName: "bell.badge"
        )
        AppShortcut(
            intent: ReplyToRingIntent(),
            phrases: [
                "Reply \(\.$reply) with \(.applicationName)",
                "Tell the visitor \(\.$reply) with \(.applicationName)",
                "Reply to the visitor in \(.applicationName)"
            ],
            shortTitle: "Reply to Visitor",
            systemImageName: "arrowshape.turn.up.left"
        )
        AppShortcut(
            intent: DoorbellQRIntent(),
            phrases: [
                "Get the \(\.$doorbell) QR from \(.applicationName)",
                "Get a doorbell QR from \(.applicationName)"
            ],
            shortTitle: "Doorbell QR",
            systemImageName: "qrcode"
        )
    }
}

// MARK: - 첫 소개

/// 띵똥 목록 위에 '오늘 누가 왔었어'를 Siri 에게 물을 수 있다고 한 번 알린다.
/// 호출이 한 번이라도 온 뒤에만 보이므로 첫 실행 안내와 겹치지 않는다. 닫으면 다시 뜨지 않는다.
enum RingSiriTip {
    static let key = "siriTip.todayRings"
}

