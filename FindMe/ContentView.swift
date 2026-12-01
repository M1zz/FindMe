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

    private enum Tab {
        case inbox, doorbells, visited, settings
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NotificationsView(onCreateDoorbell: { selectedTab = .doorbells })
                .tabItem {
                    Label("띵똥", systemImage: "bell.fill")
                }
                .tag(Tab.inbox)
                .badge(notificationManager.unreadCount)

            SavedLocationsView()
                .tabItem {
                    Label("내 초인종", systemImage: "qrcode")
                }
                .tag(Tab.doorbells)

            VisitedDoorbellsView()
                .tabItem {
                    Label("누른 초인종", systemImage: "hand.tap")
                }
                .tag(Tab.visited)

            SettingsView()
                .tabItem {
                    Label("설정", systemImage: "gearshape")
                }
                .tag(Tab.settings)
        }
        // 남의 초인종 QR로 들어왔거나, 기록에서 다시 누르기
        .sheet(item: $dataManager.ringTarget) { target in
            RingSheetView(target: target)
        }
        .onAppear {
            // 초인종이 하나도 없으면 만드는 것부터 시작한다
            guard !didPickInitialTab else { return }
            didPickInitialTab = true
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
                selectedTab = .visited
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
}

#Preview {
    ContentView()
        .environmentObject(DataManager())
        .environmentObject(NotificationManager.shared)
}
