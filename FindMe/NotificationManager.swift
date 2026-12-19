//
//  NotificationManager.swift
//  FindMe
//
//  초인종(띵똥) 수신 관리: 권한, CloudKit 구독, 호출 기록, 답장
//

import Foundation
import LeeoKit
import UserNotifications
import UIKit
import CloudKit
import Security

/// 지금 띵똥을 받을 수 있는 상태인지
enum DoorbellStatus: Equatable {
    case checking
    case ready
    case notificationsOff
    case noICloud
    case failed
}

@MainActor
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()

    /// 호출 푸시의 알림 카테고리 (답장 액션이 붙는다)
    static let ringCategory = "RING"
    /// 앱 번들에 든 초인종 소리
    static let ringSound = "dingdong.caf"
    private static let ringTitleKey = "RING_TITLE"
    private static let ringBodyKey = "RING_BODY"
    private static let replyTitleKey = "REPLY_TITLE"
    private static let replyBodyKey = "REPLY_BODY"
    private static let recordType = "ViewNotification"

    @Published var isAuthorized = false
    @Published var ownerID: String = ""
    @Published var viewNotifications: [ViewNotification] = []
    @Published var doorbellStatus: DoorbellStatus = .checking
    /// 알림을 탭해서 들어왔을 때 알림 탭으로 보내기 위한 신호
    @Published var showNotificationsTab = false
    /// 답장 알림을 탭해서 들어왔을 때 "누른 초인종" 탭으로 보내기 위한 신호
    @Published var showVisitedTab = false
    /// 내가 누른 호출에 답장이 도착할 때마다 올라간다 (방문 기록 갱신 신호)
    @Published var replyArrivals = 0

    var unreadCount: Int {
        viewNotifications.filter { $0.isRead == false }.count
    }

    private let ownerIDKey = "ownerID"
    private let notificationsKey = "viewNotifications"
    private let lastSyncKey = "lastRingSyncDate"
    private let subscriptionID = "findme-view-notification"
    private let replySubscriptionID = "findme-reply-notification"
    /// CKContainer(identifier:) 는 처음 만들 때 메인 스레드를 오래 붙잡아, 실행 직후 워치독에 앱이 죽을 수 있다.
    /// 쓸 때 메인 밖에서 한 번만 만든다.
    private var cachedContainer: CKContainer?
    private func cloudContainer() async -> CKContainer {
        if let cachedContainer { return cachedContainer }
        let made = await Task.detached { CKContainer(identifier: "iCloud.com.leeo.FindMe") }.value
        cachedContainer = made
        return made
    }
    private var isRefreshing = false
    private var refreshQueued = false

    override init() {
        super.init()
        loadData()
        _ = generateOwnerID()
    }

    // MARK: - Request Permission
    func requestPermission() async -> Bool {
        #if DEBUG
        // 스토어 스크린샷: 권한 팝업이 화면을 가리지 않게 묻지 않는다. 출시 빌드에는 없다.
        if ScreenshotScene.current != nil { return true }
        #endif
        // 구독 푸시(백그라운드 갱신)는 알림 권한과 무관하게 등록해 둔다
        UIApplication.shared.registerForRemoteNotifications()

        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            return granted
        } catch {
            print("[RING] 알림 권한 에러: \(error)")
            return false
        }
    }

    // MARK: - Owner ID
    /// 인쇄한 QR에 박혀 있는 값이라 절대 바뀌면 안 된다.
    /// UserDefaults는 앱을 지우면 사라지므로 키체인(iCloud 키체인 동기화)에도 보관한다.
    func generateOwnerID() -> String {
        if let saved = UserDefaults.standard.string(forKey: ownerIDKey), !saved.isEmpty {
            ownerID = saved
            if OwnerIDKeychain.read() != saved { OwnerIDKeychain.write(saved) }
            return saved
        }

        if let restored = OwnerIDKeychain.read(), !restored.isEmpty {
            ownerID = restored
            UserDefaults.standard.set(restored, forKey: ownerIDKey)
            return restored
        }

        let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        ownerID = id
        UserDefaults.standard.set(id, forKey: ownerIDKey)
        OwnerIDKeychain.write(id)
        return id
    }

    // MARK: - Doorbell Setup
    /// 띵똥을 받을 수 있는 상태인지 점검하고, 구독을 맞추고, 놓친 호출을 가져온다.
    /// 앱 실행 시와 포그라운드로 돌아올 때마다 부른다.
    func refreshDoorbell() async {
        #if DEBUG
        // 스토어 스크린샷: 시뮬레이터에는 iCloud 가 없으니 준비된 상태로 보인다. 출시 빌드에는 없다.
        if ScreenshotScene.current != nil { doorbellStatus = .ready; return }
        #endif
        guard !ownerID.isEmpty else { return }
        // 점검 도중에 권한이 바뀔 수 있으므로(첫 실행의 권한 팝업) 버리지 않고 한 번 더 돈다
        if isRefreshing {
            refreshQueued = true
            return
        }
        isRefreshing = true
        repeat {
            refreshQueued = false
            await performRefresh()
        } while refreshQueued
        isRefreshing = false
    }

    private func performRefresh() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let allowed = [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
        isAuthorized = allowed

        // 공용 DB 구독은 iCloud에 로그인한 사용자만 만들 수 있다
        guard (try? await cloudContainer().accountStatus()) == .available else {
            doorbellStatus = .noICloud
            return
        }

        do {
            try await ensureSubscription()
            try await ensureReplySubscription()
        } catch {
            print("[RING] 구독 설정 실패: \(error.localizedDescription)")
            doorbellStatus = .failed
            return
        }

        doorbellStatus = allowed ? .ready : .notificationsOff
        await fetchMissedRings()
    }

    /// 내 초인종이 눌렸을 때의 푸시
    private func ensureSubscription() async throws {
        // 앱이 꺼져 있어도 "띵똥! 현관 / 방문자: 홍길동"으로 보이게 서버가 문구를 조립한다
        let info = CKSubscription.NotificationInfo()
        info.titleLocalizationKey = Self.ringTitleKey
        info.titleLocalizationArgs = ["locationName"]
        info.alertLocalizationKey = Self.ringBodyKey
        info.alertLocalizationArgs = ["viewerName"]
        info.soundName = Self.ringSound
        info.category = Self.ringCategory
        // content-available 을 실으면 CloudKit 이 낮은 우선순위로 보내 늦거나 조용히 올 수 있다.
        // 놓친 호출은 앱을 열 때 fetchMissedRings 가, 앱을 보고 있을 때는 willPresent 가 기록에 넣는다.
        info.desiredKeys = ["locationName", "viewerName", "timestamp"]

        try await ensureSubscription(
            id: subscriptionID,
            ownerValue: ownerID,
            options: .firesOnRecordCreation,
            info: info
        )
    }

    /// 내가 (앱에서) 누른 호출에 답장이 달렸을 때의 푸시: "답장이 왔어요 / 김멘토: 30분 후에 가능해요"
    private func ensureReplySubscription() async throws {
        let info = CKSubscription.NotificationInfo()
        info.titleLocalizationKey = Self.replyTitleKey
        info.alertLocalizationKey = Self.replyBodyKey
        info.alertLocalizationArgs = ["viewerName", "locationName"]
        info.soundName = "default"

        try await ensureSubscription(
            id: replySubscriptionID,
            ownerValue: NotificationService.replyOwnerID(forVisitor: ownerID),
            // 답장을 바꿔 보내면 같은 레코드가 수정된다
            options: [.firesOnRecordCreation, .firesOnRecordUpdate],
            info: info
        )
    }

    private func ensureSubscription(
        id: String,
        ownerValue: String,
        options: CKQuerySubscription.Options,
        info: CKSubscription.NotificationInfo
    ) async throws {
        let database = await cloudContainer().publicCloudDatabase

        do {
            let existing = try await database.subscription(for: id)
            if let query = existing as? CKQuerySubscription,
               let current = query.notificationInfo,
               query.predicate.predicateFormat.contains("\"\(ownerValue)\""),
               current.titleLocalizationKey == info.titleLocalizationKey,
               current.alertLocalizationKey == info.alertLocalizationKey,
               current.soundName == info.soundName,
               current.category == info.category,
               current.shouldSendContentAvailable == info.shouldSendContentAvailable {
                return
            }
            // ownerID가 다르거나 예전 형식의 구독 → 지우고 다시 만든다
            try await database.deleteSubscription(withID: id)
        } catch let error as CKError where error.code == .unknownItem {
            // 구독 없음 → 새로 만든다
        }

        let subscription = CKQuerySubscription(
            recordType: Self.recordType,
            predicate: NSPredicate(format: "ownerID == %@", ownerValue),
            subscriptionID: id,
            options: options
        )
        subscription.notificationInfo = info
        _ = try await database.save(subscription)
    }

    // MARK: - Missed Rings
    /// 앱이 완전히 꺼져 있으면 백그라운드 푸시가 앱에 전달되지 않는다.
    /// 그 사이의 호출을 CloudKit에서 직접 가져와 기록에 채운다.
    private func fetchMissedRings() async {
        let defaults = UserDefaults.standard
        let now = Date()

        guard let lastSync = defaults.object(forKey: lastSyncKey) as? Date else {
            defaults.set(now, forKey: lastSyncKey)
            return
        }

        // 타임스탬프는 방문자 기기 시계라 여유를 둔다 (중복은 레코드 이름으로 걸러진다)
        let sinceMs = Int64(lastSync.addingTimeInterval(-600).timeIntervalSince1970 * 1000)
        let database = await cloudContainer().publicCloudDatabase

        var records: [CKRecord]
        do {
            records = try await queryRings(
                in: database,
                predicate: NSPredicate(format: "ownerID == %@ AND timestamp > %lld", ownerID, sinceMs)
            )
        } catch {
            // timestamp에 쿼리 인덱스가 없는 스키마일 수 있다 → ownerID만으로 조회 후 직접 거른다
            guard let all = try? await queryRings(
                in: database,
                predicate: NSPredicate(format: "ownerID == %@", ownerID)
            ) else { return }
            records = all.filter { (($0["timestamp"] as? Int64) ?? 0) > sinceMs }
        }

        for record in records {
            ingest(
                recordName: record.recordID.recordName,
                locationName: record["locationName"] as? String,
                viewerName: record["viewerName"] as? String,
                timestampMs: record["timestamp"] as? Int64
            )
        }
        defaults.set(now, forKey: lastSyncKey)
    }

    private func queryRings(in database: CKDatabase, predicate: NSPredicate) async throws -> [CKRecord] {
        let query = CKQuery(recordType: Self.recordType, predicate: predicate)
        let (results, _) = try await database.records(matching: query, resultsLimit: 100)
        return results.compactMap { try? $0.1.get() }
    }

    // MARK: - Handle CloudKit Notification
    /// 푸시로 도착한 호출을 기록에 넣는다. 배너와 소리는 시스템이 푸시 자체로 처리하므로
    /// 여기서 로컬 알림을 또 띄우지 않는다 (예전에는 두 번 울렸다).
    /// - Returns: 호출 레코드 이름
    @discardableResult
    func handleCloudKitNotification(userInfo: [AnyHashable: Any]) -> String? {
        if isReplyNotification(userInfo: userInfo) {
            // 내가 누른 호출에 온 답장 → 방문 기록이 답장을 다시 가져오게 한다
            replyArrivals += 1
            return nil
        }

        guard let notification = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKQueryNotification,
              notification.queryNotificationReason == .recordCreated,
              let recordName = notification.recordID?.recordName else {
            return nil
        }

        if recordName.hasPrefix(Self.checkPrefix) {
            arrivedChecks.insert(recordName)
            return nil
        }

        let fields = notification.recordFields
        ingest(
            recordName: recordName,
            locationName: fields?["locationName"] as? String,
            viewerName: fields?["viewerName"] as? String,
            timestampMs: (fields?["timestamp"] as? NSNumber)?.int64Value
        )
        return recordName
    }

    /// 내 초인종 호출이 아니라, 내가 누른 호출에 달린 답장 푸시인지
    func isReplyNotification(userInfo: [AnyHashable: Any]) -> Bool {
        CKNotification(fromRemoteNotificationDictionary: userInfo)?.subscriptionID == replySubscriptionID
    }

    private func ingest(recordName: String, locationName: String?, viewerName: String?, timestampMs: Int64?) {
        guard !recordName.hasPrefix(Self.checkPrefix),
              !viewNotifications.contains(where: { $0.recordName == recordName }) else { return }

        // 방문자 기기 시계가 앞서 있어도 미래 시각으로 기록하지 않는다
        let ringDate = timestampMs.map { Date(timeIntervalSince1970: TimeInterval($0) / 1000) } ?? Date()
        let notification = ViewNotification(
            locationName: locationName ?? String(localized: "Doorbell"),
            viewerName: viewerName ?? "",
            viewedAt: min(ringDate, Date()),
            recordName: recordName,
            isRead: false
        )

        viewNotifications.append(notification)
        // 누가 띵똥을 눌렀다 — 이 앱이 할 일을 해낸 순간. 리뷰를 물어도 되는 때의 근거 (LeeoKit)
        LeeoEngagement.shared.registerSignificantEvent()
        viewNotifications.sort { $0.viewedAt > $1.viewedAt }
        if viewNotifications.count > 100 {
            viewNotifications = Array(viewNotifications.prefix(100))
        }
        saveData()
    }

    // MARK: - Reply
    /// 방문자에게 답장을 보낸다. App Clip이 이 레코드를 조회해서 화면에 보여 준다.
    func reply(_ reply: RingReply, toRing recordName: String) async -> Bool {
        let record = CKRecord(
            recordType: Self.recordType,
            recordID: CKRecord.ID(recordName: NotificationService.replyRecordName(forRing: recordName))
        )
        // 방문자가 앱에서 눌렀다면 그 사람의 답장 구독에 걸리게 해서 푸시가 가게 한다
        record["ownerID"] = NotificationService.visitorID(fromRing: recordName)
            .map(NotificationService.replyOwnerID(forVisitor:)) ?? NotificationService.replyOwnerID
        // 푸시 문구 "보낸 사람: 답장"에 그대로 들어간다
        record["locationName"] = reply.text
        record["viewerName"] = replySenderName(forRing: recordName)
        record["timestamp"] = Int64(Date().timeIntervalSince1970 * 1000)

        do {
            // 답장을 바꿔 보낼 수 있게 덮어쓴다
            let result = try await cloudContainer().publicCloudDatabase.modifyRecords(
                saving: [record],
                deleting: [],
                savePolicy: .allKeys
            )
            for (_, saveResult) in result.saveResults {
                _ = try saveResult.get()
            }
        } catch {
            print("[RING] 답장 전송 실패: \(error.localizedDescription)")
            return false
        }

        if let index = viewNotifications.firstIndex(where: { $0.recordName == recordName }) {
            viewNotifications[index].reply = reply.rawValue
            viewNotifications[index].isRead = true
            saveData()
        }
        return true
    }

    /// 답장 푸시에 표시할 내 이름. 없으면 호출된 장소 이름.
    private func replySenderName(forRing recordName: String) -> String {
        let myName = (UserDefaults.standard.string(forKey: "ownerName") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !myName.isEmpty { return myName }

        let place = viewNotifications.first { $0.recordName == recordName }?.locationName ?? ""
        return place.isEmpty ? String(localized: "RingRong") : place
    }

    // MARK: - Test Ring
    /// 점검 띵똥의 레코드 이름 앞머리. 호출 기록에는 남기지 않고 도착 확인에만 쓴다.
    private static let checkPrefix = "check-"
    /// 이 기기에 실제로 도착한 점검 띵똥
    private var arrivedChecks: Set<String> = []

    enum TestRingResult {
        case arrived
        case notReady(DoorbellStatus)
        case sendFailed
        case noPush
    }

    /// 방문자와 똑같은 경로로 나에게 띵똥을 보내고, 푸시가 이 기기에 실제로 도착하는지까지 본다.
    /// 알림 문구도 실제 호출과 같다 ("띵똥! 현관 / 방문자: 익명").
    func sendTestRing(placeName: String) async -> TestRingResult {
        // 구독이 빠져 있었다면 여기서 다시 만든다
        await refreshDoorbell()
        while isRefreshing { try? await Task.sleep(for: .milliseconds(200)) }
        guard doorbellStatus == .ready else { return .notReady(doorbellStatus) }

        let ringID: String
        do {
            ringID = try await NotificationService.notifyOwner(
                ownerID: ownerID,
                locationName: placeName,
                recordPrefix: Self.checkPrefix
            )
        } catch {
            print("[RING] 점검 띵똥 실패: \(error.localizedDescription)")
            return .sendFailed
        }

        // 보통 몇 초 안에 온다. 20초를 넘기면 이 기기까지 오는 길에 문제가 있다.
        for _ in 0..<40 {
            if arrivedChecks.contains(ringID) { return .arrived }
            try? await Task.sleep(for: .milliseconds(500))
        }
        return .noPush
    }

    // MARK: - Read State
    func markAllRead() {
        guard unreadCount > 0 else { return }
        for index in viewNotifications.indices where viewNotifications[index].isRead == false {
            viewNotifications[index].isRead = true
        }
        saveData()
    }

    // MARK: - Load/Save Notifications
    func loadData() {
        if let saved = UserDefaults.standard.string(forKey: ownerIDKey) {
            ownerID = saved
        }

        if let data = UserDefaults.standard.data(forKey: notificationsKey),
           let notifications = try? JSONDecoder().decode([ViewNotification].self, from: data) {
            viewNotifications = notifications
        }
    }

    func saveData() {
        if let data = try? JSONEncoder().encode(viewNotifications) {
            UserDefaults.standard.set(data, forKey: notificationsKey)
        }
        RingSpotlight.update(viewNotifications)
    }

    // MARK: - Clear Notifications
    func clearNotifications() {
        viewNotifications.removeAll()
        saveData()
        // 지운 호출이 다음 동기화 때 되살아나지 않게 기준 시각을 당긴다
        UserDefaults.standard.set(Date().addingTimeInterval(600), forKey: lastSyncKey)
    }
}

// MARK: - Owner ID Keychain
private enum OwnerIDKeychain {
    private static let service = "com.leeo.FindMe.ownerID"
    private static let account = "ownerID"

    private static var baseQuery: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny
        ]
    }

    static func read() -> String? {
        var query = baseQuery
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne

        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ value: String) {
        SecItemDelete(baseQuery as CFDictionary)

        var attributes = baseQuery
        attributes[kSecAttrSynchronizable] = true
        attributes[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        attributes[kSecValueData] = Data(value.utf8)
        SecItemAdd(attributes as CFDictionary, nil)
    }
}

// MARK: - View Notification Model (호출 기록 한 건)
struct ViewNotification: Codable, Identifiable {
    let id: UUID
    let locationName: String
    let viewerName: String
    let viewedAt: Date
    /// CloudKit 호출 레코드 이름. 중복 제거와 답장에 쓴다. (예전 기록에는 없다)
    var recordName: String?
    /// nil은 이 필드가 생기기 전의 기록 → 읽은 것으로 본다
    var isRead: Bool?
    /// 보낸 답장 (RingReply rawValue)
    var reply: String?

    init(
        id: UUID = UUID(),
        locationName: String,
        viewerName: String = "",
        viewedAt: Date = Date(),
        recordName: String? = nil,
        isRead: Bool? = nil,
        reply: String? = nil
    ) {
        self.id = id
        self.locationName = locationName
        self.viewerName = viewerName
        self.viewedAt = viewedAt
        self.recordName = recordName
        self.isRead = isRead
        self.reply = reply
    }

    var isAnonymous: Bool {
        LocationData.isAnonymous(viewerName)
    }

    var sentReply: RingReply? {
        reply.flatMap(RingReply.init(rawValue:))
    }

    /// 방문자의 App Clip이 답장을 기다리는 동안(넉넉히 10분)만 답장할 수 있다
    var canReply: Bool {
        recordName != nil && viewedAt > Date().addingTimeInterval(-600)
    }
}
