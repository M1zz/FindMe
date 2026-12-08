//
//  NotificationsView.swift
//  FindMe
//
//  위치 확인 알림 목록
//

import SwiftUI
import AppIntents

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
            .navigationTitle("띵똥")
            .toolbar {
                if !notificationManager.viewNotifications.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("지우기") {
                            showingClearAlert = true
                        }
                        .foregroundStyle(Color.warn)
                    }
                }
            }
            .alert("알림 삭제", isPresented: $showingClearAlert) {
                Button("취소", role: .cancel) {}
                Button("삭제", role: .destructive) {
                    notificationManager.clearNotifications()
                }
            } message: {
                Text("모든 호출 기록을 삭제하시겠습니까?")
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

                Text("아직 띵똥이 없습니다")
                    .font(.title3)
                    .fontWeight(.semibold)

                if dataManager.savedLocations.isEmpty {
                    Text("먼저 초인종을 만들어 문 앞에 붙이세요.\n방문자가 누르면 여기로 옵니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Button {
                        onCreateDoorbell()
                    } label: {
                        Label("초인종 만들러 가기", systemImage: "qrcode")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.bell)
                            .foregroundStyle(Color.onBell)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                } else {
                    Text("방문자가 초인종 QR을 스캔해서\n띵똥을 누르면 여기에 기록됩니다")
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
                Section("오늘") {
                    ForEach(todayNotifications) { notification in
                        NotificationRow(notification: notification)
                    }
                }
            }
            
            // 어제
            let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
            let yesterdayNotifications = notificationsForDate(yesterday)
            if !yesterdayNotifications.isEmpty {
                Section("어제") {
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
                Section("이전") {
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
                    Text(notification.isAnonymous
                         ? "누군가 띵똥을 눌렀어요"
                         : "\(notification.viewerName)님이 띵똥을 눌렀어요")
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
                        Label("답장: \(reply.text)", systemImage: "arrowshape.turn.up.left.fill")
                            .font(.body)
                            .foregroundStyle(.green)
                    } else if notification.canReply {
                        Label("탭해서 답장하기", systemImage: "arrowshape.turn.up.left")
                            .font(.body)
                            .foregroundStyle(.blue)
                    }
                }

                Spacer()
            }
            .padding(.vertical, 4)
        }
        .confirmationDialog("방문자에게 답장", isPresented: $showingReplyOptions, titleVisibility: .visible) {
            ForEach(RingReply.allCases, id: \.self) { reply in
                Button(reply.text) { send(reply) }
            }
            Button("취소", role: .cancel) {}
        }
        .alert("답장을 보내지 못했어요", isPresented: $replyFailed) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("네트워크 연결과 iCloud 로그인을 확인해주세요")
        }
    }

    private func send(_ reply: RingReply) {
        guard let recordName = notification.recordName else { return }
        Task {
            let success = await notificationManager.reply(reply, toRing: recordName)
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
                title: "오늘",
                count: todayCount,
                icon: "eye.fill",
                color: .blue
            )
            
            Divider()
            
            StatItem(
                title: "이번 주",
                count: weekCount,
                icon: "calendar",
                color: .green
            )
            
            Divider()
            
            StatItem(
                title: "전체",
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
    let title: String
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
