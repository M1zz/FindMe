//
//  ContentView.swift
//  FindMe
//
//  메인 탭 뷰
//  띵똥 받기, 누를 초인종(QR) 만들기가 중심.
//  누르는 것은 App Clip이 기본이고, 앱을 설치한 사람은 앱 안에서 누르고 기록에서 다시 누를 수 있다.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var dataManager: DataManager
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = Tab.inbox
    @State private var didPickInitialTab = false
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showingOnboarding = false
    /// 안내 마지막 단계에서 [내 초인종 만들기]를 누르면 만들기 화면으로 이어진다
    @State private var startCreatingDoorbell = false
    /// 새 화면 짜임(문패와 방문록). 기본은 꺼짐 → PlateViews.swift
    @AppStorage(NewDesign.key) private var newDesign = false
    /// 새 화면에서는 "Visited" 이 초인종 탭 안에 있다. 답장 알림으로 들어오면 그 목록을 연다.
    @State private var showVisitedInBells = false

    private enum Tab {
        case inbox, doorbells, visited, settings
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            if newDesign {
                PlateInboxView(onCreateDoorbell: { selectedTab = .doorbells })
                    .tabItem { Label("Rings", systemImage: "bell.fill") }
                    .tag(Tab.inbox)
                    .badge(notificationManager.unreadCount)

                PlateBellsView(startCreating: $startCreatingDoorbell, showVisited: $showVisitedInBells)
                    .tabItem { Label("Doorbells", systemImage: "qrcode") }
                    .tag(Tab.doorbells)

                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(Tab.settings)
            } else {
            NotificationsView(onCreateDoorbell: { selectedTab = .doorbells })
                .tabItem {
                    Label("Rings", systemImage: "bell.fill")
                }
                .tag(Tab.inbox)
                .badge(notificationManager.unreadCount)

            SavedLocationsView(startCreating: $startCreatingDoorbell)
                .tabItem {
                    Label("My Doorbells", systemImage: "qrcode")
                }
                .tag(Tab.doorbells)

            VisitedDoorbellsView()
                .tabItem {
                    Label("Visited", systemImage: "hand.tap")
                }
                .tag(Tab.visited)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(Tab.settings)
            }
        }
        // 남의 초인종 QR로 들어왔거나, 기록에서 다시 누르기
        .sheet(item: $dataManager.ringTarget) { target in
            RingSheetView(target: target)
        }
        // 처음 설치한 사람에게만 한 번 안내한다
        .fullScreenCover(isPresented: $showingOnboarding) {
            OnboardingView { createDoorbell in
                hasSeenOnboarding = true
                showingOnboarding = false
                if createDoorbell {
                    selectedTab = .doorbells
                    startCreatingDoorbell = true
                }
            }
        }
        .task {
            #if DEBUG
            // `-ForceOnboarding`: 쓰던 사람이어도 안내를 띄운다. 출시 빌드에는 없다.
            if ProcessInfo.processInfo.arguments.contains("-ForceOnboarding") {
                showingOnboarding = true
                return
            }
            #endif
            guard !hasSeenOnboarding, !OnboardingView.isAutomatedLaunch, dataManager.ringTarget == nil else { return }
            if await OnboardingView.isExistingUser(data: dataManager, notifications: notificationManager) {
                hasSeenOnboarding = true
            } else {
                showingOnboarding = true
            }
        }
        // 안내 도중 놓친 띵똥이 들어오거나 남의 초인종 QR로 열리면 안내를 닫는다
        .onChange(of: notificationManager.viewNotifications.isEmpty) { _, isEmpty in
            if !isEmpty { closeOnboarding() }
        }
        .onChange(of: dataManager.ringTarget) { _, target in
            if target != nil { closeOnboarding() }
        }
        // 스위치를 바꾸면 없는 탭에 서 있지 않게 한다
        .onChange(of: newDesign) { _, _ in
            if selectedTab == .visited { selectedTab = .doorbells }
        }
        .onAppear {
            // 초인종이 하나도 없으면 만드는 것부터 시작한다
            guard !didPickInitialTab else { return }
            didPickInitialTab = true
            #if DEBUG
            // 스토어 스크린샷: `-ScreenshotScene inbox|bells|qr|visited|ring`. 출시 빌드에는 없다.
            if let scene = ScreenshotScene.current {
                switch scene {
                case "bells", "qr": selectedTab = .doorbells
                case "visited": selectedTab = .visited
                case "ring":
                    if let bell = dataManager.visitedDoorbells.first { dataManager.ringTarget = RingTarget(data: bell.data) }
                default: selectedTab = .inbox
                }
                return
            }
            #endif
            if dataManager.savedLocations.isEmpty, dataManager.visitedDoorbells.isEmpty {
                selectedTab = .doorbells
            }
        }
        // 알림을 탭해서 들어오면 받은 띵똥을 바로 보여 준다
        .onChange(of: notificationManager.showNotificationsTab, initial: true) { _, show in
            if show {
                didPickInitialTab = true
                selectedTab = .inbox
                notificationManager.showNotificationsTab = false
            }
        }
        // 답장 알림을 탭해서 들어오면 누른 초인종 기록을 보여 준다
        .onChange(of: notificationManager.showVisitedTab, initial: true) { _, show in
            if show {
                didPickInitialTab = true
                if newDesign {
                    selectedTab = .doorbells
                    showVisitedInBells = true
                } else {
                    selectedTab = .visited
                }
                notificationManager.showVisitedTab = false
            }
        }
        // 답장이 도착하면 방문 기록에 반영한다
        .onChange(of: notificationManager.replyArrivals) { _, _ in
            Task { await dataManager.refreshVisitReplies() }
        }
        // 돌아올 때마다 초인종 상태를 다시 점검하고 놓친 호출을 가져온다
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await notificationManager.refreshDoorbell() }
            }
        }
    }

    private func closeOnboarding() {
        guard showingOnboarding else { return }
        hasSeenOnboarding = true
        showingOnboarding = false
    }
}

#Preview {
    ContentView()
        .environmentObject(DataManager())
        .environmentObject(NotificationManager.shared)
}

#if DEBUG
/// 스토어 스크린샷을 찍을 때 고르는 장면 (`scripts/capture_screenshots.sh`). 출시 빌드에는 없다.
enum ScreenshotScene {
    static var current: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ScreenshotScene"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}
#endif
