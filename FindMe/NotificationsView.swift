//
//  NotificationsView.swift
//  FindMe
//
//  위치 확인 알림 목록
//

import SwiftUI
import AppIntents
import LeeoKit

struct NotificationsView: View {
    @EnvironmentObject var notificationManager: NotificationManager
    @EnvironmentObject var dataManager: DataManager

    /// 초인종이 아직 없을 때 "내 초인종" 탭으로 보낸다
    var onCreateDoorbell: () -> Void = {}

    @State private var showingClearAlert = false
    @AppStorage(RingSiriTip.key) private var showsSiriTip = true
    
    var body: some View {
        NavigationStack {
            Group {
                if notificationManager.viewNotifications.isEmpty {
                    emptyState
                } else {
                    notificationsList
                }
            }
            .navigationTitle("Rings")
            .toolbar {
                if !notificationManager.viewNotifications.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Clear") {
                            showingClearAlert = true
                        }
                        .foregroundStyle(Color.warn)
                    }
                }
            }
            .alert("Clear All Rings", isPresented: $showingClearAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    notificationManager.clearNotifications()
                }
            } message: {
                Text("Delete your entire ring history?")
            }
            // 목록을 보고 있는 동안 도착한 호출도 읽음 처리
            .onAppear { notificationManager.markAllRead() }
            .onChange(of: notificationManager.viewNotifications.count) { _, _ in
                notificationManager.markAllRead()
            }
        }
    }
    
    // MARK: - Empty State
    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 20) {
                DoorbellStatusCard()

                Image(systemName: "bell.slash")
                    .font(.system(size: 60))
                    .foregroundStyle(.secondary)
                    .padding(.top, 24)

                Text("No rings yet")
                    .font(.title3)
                    .fontWeight(.semibold)

                if dataManager.savedLocations.isEmpty {
                    Text("First, make a doorbell and put it on your door.\nWhen visitors ring, it shows up here.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Button {
                        onCreateDoorbell()
                    } label: {
                        Label("Make a Doorbell", systemImage: "qrcode")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.bell)
                            .foregroundStyle(Color.onBell)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                } else {
                    Text("When a visitor scans your doorbell QR\nand rings, it's logged here")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Notifications List
    private var notificationsList: some View {
        List {
            // 초인종 상태 (지금 띵똥을 받을 수 있는지)
            Section {
                DoorbellStatusCard()
                    .listRowInsets(EdgeInsets())
            }

            // Siri 에게 오늘 온 사람을 물을 수 있다고 한 번 알린다
            if showsSiriTip {
                Section {
                    SiriTipView(intent: TodayRingsIntent(), isVisible: $showsSiriTip)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            // 오늘
            let todayNotifications = notificationsForDate(Date())
            if !todayNotifications.isEmpty {
                Section("Today") {
                    ForEach(todayNotifications) { notification in
                        NotificationRow(notification: notification)
                    }
                }
            }
            
            // 어제
            let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
            let yesterdayNotifications = notificationsForDate(yesterday)
            if !yesterdayNotifications.isEmpty {
                Section("Yesterday") {
                    ForEach(yesterdayNotifications) { notification in
                        NotificationRow(notification: notification)
                    }
                }
            }
            
            // 이전
            let olderNotifications = notificationManager.viewNotifications.filter { notification in
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
                let notificationDate = calendar.startOfDay(for: notification.viewedAt)
                return notificationDate < yesterday
            }
            if !olderNotifications.isEmpty {
                Section("Earlier") {
                    ForEach(olderNotifications) { notification in
                        NotificationRow(notification: notification)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
    
    private func notificationsForDate(_ date: Date) -> [ViewNotification] {
        let calendar = Calendar.current
        return notificationManager.viewNotifications.filter { notification in
            calendar.isDate(notification.viewedAt, inSameDayAs: date)
        }
    }
}

// MARK: - Notification Row
struct NotificationRow: View {
    @EnvironmentObject var notificationManager: NotificationManager

    let notification: ViewNotification

    @State private var showingReplyOptions = false
    @State private var replyFailed = false
    @State private var isSending = false

    var body: some View {
        Button {
            if notification.canReply { showingReplyOptions = true }
        } label: {
            HStack(spacing: 12) {
                // 아이콘
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.1))
                        .frame(width: 44, height: 44)

                    Image(systemName: "bell.fill")
                        .font(.title3)
                        .foregroundStyle(.blue)
                }

                // 정보
                VStack(alignment: .leading, spacing: 4) {
                    (notification.isAnonymous
                         ? Text("Someone rang")
                         : Text("\(notification.viewerName) rang"))
                        .font(.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Image(systemName: "mappin.circle")
                        Text(notification.locationName)
                        Text("·")
                        Text(notification.viewedAt, style: .relative)
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)

                    if let reply = notification.sentReply {
                        Label("Reply: \(reply.text)", systemImage: "arrowshape.turn.up.left.fill")
                            .font(.body)
                            .foregroundStyle(.green)
                    } else if notification.canReply {
                        Label {
                            Text("Tap to reply")
                        } icon: {
                            // 답장을 보내는 동안 도는 표시
                            LeeoPhaseIcon(isSending ? .loading : .idle, idle: "arrowshape.turn.up.left")
                        }
                            .font(.body)
                            .foregroundStyle(.blue)
                    }
                }

                Spacer()
            }
            .padding(.vertical, 4)
        }
        // 답장을 못 보내면 줄을 살짝 흔든다
        .leeoShake(trigger: replyFailed, when: replyFailed)
        .confirmationDialog("Reply to Visitor", isPresented: $showingReplyOptions, titleVisibility: .visible) {
            ForEach(RingReply.allCases, id: \.self) { reply in
                Button(reply.text) { send(reply) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't Send Reply", isPresented: $replyFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your network connection and iCloud sign-in.")
        }
    }

    private func send(_ reply: RingReply) {
        guard let recordName = notification.recordName else { return }
        isSending = true
        Task {
            let success = await notificationManager.reply(reply, toRing: recordName)
            isSending = false
            if !success { replyFailed = true }
        }
    }
}

// MARK: - Statistics Card
struct NotificationStatsCard: View {
    @EnvironmentObject var notificationManager: NotificationManager
    
    var body: some View {
        HStack(spacing: 20) {
            StatItem(
                title: "Today",
                count: todayCount,
                icon: "eye.fill",
                color: .blue
            )
            
            Divider()
            
            StatItem(
                title: "This Week",
                count: weekCount,
                icon: "calendar",
                color: .green
            )
            
            Divider()
            
            StatItem(
                title: "All",
                count: notificationManager.viewNotifications.count,
                icon: "chart.bar.fill",
                color: .orange
            )
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var todayCount: Int {
        let calendar = Calendar.current
        return notificationManager.viewNotifications.filter { notification in
            calendar.isDateInToday(notification.viewedAt)
        }.count
    }
    
    private var weekCount: Int {
        let calendar = Calendar.current
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return notificationManager.viewNotifications.filter { notification in
            notification.viewedAt > weekAgo
        }.count
    }
}

// MARK: - Stat Item
struct StatItem: View {
    let title: LocalizedStringKey
    let count: Int
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(color)
            
            Text("\(count)")
                .font(.title2)
                .fontWeight(.bold)
                .leeoRolling(count)
            
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    NotificationsView()
        .environmentObject(NotificationManager.shared)
        .environmentObject(DataManager())
}
