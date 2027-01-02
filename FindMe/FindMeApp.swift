//
//  FindMeApp.swift
//  FindMe
//
//  내 위치를 QR로 공유하는 앱
//  상대방은 App Clip으로 위치 확인
//

import SwiftUI
import UserNotifications
import CloudKit
import CoreSpotlight
import LeeoKit

@main
struct FindMeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var dataManager = DataManager.shared
    @StateObject private var notificationManager = NotificationManager.shared
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    init() {
        // 사용량 기록 · 분석 싱크 · 크래시 진단 · 사용현황 스냅샷. 전부 실패해도 앱은 그대로 돈다.
        LeeoKit.bootstrap(FindMeSpec.self)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(dataManager)
                .environmentObject(notificationManager)
                // 감사 · 축하 · 새 버전 안내 (LeeoKit)
                .leeoCelebrations(appName: FindMeSpec.displayName)
                // 보낸 의견에 답장이 오면 앱을 열 때 알려 준다
                .leeoFeedbackReplyNotice(FindMeSpec.self)
                // 띵똥을 받아 본 뒤 즐겁게 쓰는지 한 번 묻는다 (만족 → 리뷰, 아쉬움 → 의견, LeeoKit)
                .leeoSatisfactionCheck(FindMeSpec.self)
                // 팁 상품을 불러오고 끝나지 않은 팁을 마저 센다.
                .task { await FindMeSpec.tipJar.startStandalone() }
                // 앱이 설치돼 있으면 초인종 QR이 App Clip 대신 앱으로 열린다
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL { dataManager.openDoorbell(from: url) }
                }
                // 아이폰 검색에서 방문자 이름을 누르면 받은 띵똥을 보여 준다
                .onContinueUserActivity(CSSearchableItemActionType) { _ in
                    notificationManager.showNotificationsTab = true
                }
                .task(priority: .utility) { RingSpotlight.update(notificationManager.viewNotifications) }
                .onOpenURL { url in
                    dataManager.openDoorbell(from: url)
                }
                .task {
                    // 처음 설치면 알림은 안내의 알림 단계에서 이유와 함께 묻는다
                    if hasSeenOnboarding { _ = await notificationManager.requestPermission() }
                    await notificationManager.refreshDoorbell()
                }
                // 안내를 건너뛰었거나 이미 쓰던 사람으로 판정되면 지금처럼 묻는다
                .onChange(of: hasSeenOnboarding) { _, seen in
                    guard seen else { return }
                    Task {
                        _ = await notificationManager.requestPermission()
                        await notificationManager.refreshDoorbell()
                    }
                }
        }
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        // 호출 알림을 길게 눌러 앱을 열지 않고 바로 답장할 수 있게 한다
        let replyActions = RingReply.quickReplies.map { reply in
            UNNotificationAction(identifier: reply.rawValue, title: reply.text, options: [])
        }
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: NotificationManager.ringCategory,
                actions: replyActions,
                intentIdentifiers: [],
                options: []
            )
        ])
        return true
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[RING] APNs 등록 실패: \(error.localizedDescription)")
    }

    // MARK: - Remote Notification (CloudKit)
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        Task { @MainActor in
            let handled = NotificationManager.shared.handleCloudKitNotification(userInfo: userInfo) != nil
            completionHandler(handled ? .newData : .noData)
        }
    }

    // MARK: - Foreground Notification
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // 앱을 보고 있을 때도 띵똥 배너와 소리를 낸다
        let userInfo = notification.request.content.userInfo
        Task { @MainActor in NotificationManager.shared.handleCloudKitNotification(userInfo: userInfo) }
        completionHandler([.banner, .list, .sound])
    }

    // MARK: - Notification Tap / Reply Action
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let actionIdentifier = response.actionIdentifier

        Task { @MainActor in
            let manager = NotificationManager.shared

            if manager.isReplyNotification(userInfo: userInfo) {
                manager.replyArrivals += 1
                manager.showVisitedTab = true
                completionHandler()
                return
            }

            // 앱이 꺼져 있다가 알림으로 깨어난 경우 기록에 아직 없을 수 있다
            let recordName = manager.handleCloudKitNotification(userInfo: userInfo)

            if let reply = RingReply(rawValue: actionIdentifier), let recordName {
                _ = await manager.reply(reply, toRing: recordName)
            } else if actionIdentifier == UNNotificationDefaultActionIdentifier {
                manager.showNotificationsTab = true
            }
            completionHandler()
        }
    }
}
