//
//  PlateViews.swift
//  FindMe
//
//  새 화면 짜임 "문패와 방문록". 설정의 "새 화면 미리 써 보기"(design.new)를 켰을 때만 보인다.
//  꺼져 있으면 지금 화면(NotificationsView · SavedLocationsView · VisitedDoorbellsView) 그대로다.
//
//  - 띵똥: 방문록 한 줄(시각 · 이름 · 장소 · 답장). 상태는 띵똥을 못 받을 때만 한 줄.
//  - 초인종: 문패 한 줄(이름 · 안내 글). 내가 누른 초인종은 아래 한 줄 안으로 옮겼다.
//  - 주황은 누를 수 있는 것에만 쓴다.
//

import SwiftUI
import AppIntents
import LeeoKit

enum NewDesign {
    /// 켜면 새 화면 짜임. 기본은 꺼짐.
    static let key = "design.new"
}

// MARK: - 띵똥 (받은 것)

struct PlateInboxView: View {
    @EnvironmentObject var notificationManager: NotificationManager
    @EnvironmentObject var dataManager: DataManager

    var onCreateDoorbell: () -> Void = {}

    @State private var showingClearAlert = false
    @AppStorage(RingSiriTip.key) private var showsSiriTip = true

    private struct Day: Identifiable {
        let id: Date
        let rings: [ViewNotification]
    }

    /// 날짜별 묶음, 새 날이 위로
    private var days: [Day] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: notificationManager.viewNotifications) {
            calendar.startOfDay(for: $0.viewedAt)
        }
        return grouped.keys.sorted(by: >).map { day in
            Day(id: day, rings: (grouped[day] ?? []).sorted { $0.viewedAt > $1.viewedAt })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let problem = PlateProblem(notificationManager.doorbellStatus) {
                    Section { PlateProblemRow(problem: problem) }
                }

                if notificationManager.viewNotifications.isEmpty {
                    Section {
                        Text("No one has rung yet")
                            .foregroundStyle(.secondary)
                        if dataManager.savedLocations.isEmpty {
                            Button("Create a Doorbell", action: onCreateDoorbell)
                                .fontWeight(.semibold)
                        }
                    }
                } else {
                    // Siri 에게 오늘 온 사람을 물을 수 있다고 한 번 알린다
                    if showsSiriTip {
                        Section {
                            SiriTipView(intent: TodayRingsIntent(), isVisible: $showsSiriTip)
                                .listRowSeparator(.hidden)
                        }
                    }
                    ForEach(days) { day in
                        Section(dayTitle(day.id)) {
                            ForEach(day.rings) { PlateRingRow(notification: $0) }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Rings")
            .toolbar {
                if !notificationManager.viewNotifications.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Clear") { showingClearAlert = true }
                    }
                }
            }
            .alert("Clear All Rings", isPresented: $showingClearAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) { notificationManager.clearNotifications() }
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

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Today") }
        if calendar.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(.dateTime.month().day().weekday())
    }
}

/// 방문록 한 줄: 시각 · 이름 · 장소 · 답장
private struct PlateRingRow: View {
    @EnvironmentObject var notificationManager: NotificationManager

    let notification: ViewNotification

    @State private var showingReplyOptions = false
    @State private var replyFailed = false
    @State private var isSending = false

    var body: some View {
        Button {
            if notification.canReply { showingReplyOptions = true }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(notification.viewedAt, style: .time)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(notification.isAnonymous ? String(localized: "Anonymous") : notification.viewerName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(notification.locationName)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let reply = notification.sentReply {
                    Text(reply.text)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                } else if notification.canReply {
                    HStack(spacing: 6) {
                        // 답장을 보내는 동안 도는 표시
                        LeeoPhaseIcon(isSending ? .loading : .idle)
                        Text("Reply")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.bell)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // 답장을 못 보내면 줄을 살짝 흔든다
        .leeoShake(trigger: replyFailed, when: replyFailed)
        .accessibilityElement(children: .combine)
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

/// 띵똥을 못 받는 상태. 잘 될 때는 아무것도 띄우지 않는다.
private enum PlateProblem {
    case notificationsOff, noICloud, failed

    init?(_ status: DoorbellStatus) {
        switch status {
        case .checking, .ready: return nil
        case .notificationsOff: self = .notificationsOff
        case .noICloud: self = .noICloud
        case .failed: self = .failed
        }
    }

    var title: String {
        switch self {
        case .notificationsOff: return String(localized: "Notifications are off, so rings won't sound")
        case .noICloud: return String(localized: "Sign in to iCloud to receive rings")
        case .failed: return String(localized: "Couldn't connect to your doorbell")
        }
    }

    var action: String { self == .failed ? String(localized: "Try Again") : String(localized: "Open Settings") }
}

private struct PlateProblemRow: View {
    @EnvironmentObject var notificationManager: NotificationManager
    let problem: PlateProblem

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Label(problem.title, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.warn)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(problem.action) {
                if problem == .failed {
                    Task { await notificationManager.refreshDoorbell() }
                } else if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderless)
            .fontWeight(.semibold)
        }
    }
}

// MARK: - 초인종 (내 것)

struct PlateBellsView: View {
    @EnvironmentObject var dataManager: DataManager
    /// 첫 실행 안내에서 바로 만들기로 넘어올 때 켜진다
    @Binding var startCreating: Bool
    /// 답장 알림으로 들어오면 내가 누른 초인종 목록을 바로 연다
    @Binding var showVisited: Bool

    @State private var selectedLocation: SavedLocation?
    @State private var showingEditor = false
    /// 방금 만든 초인종. 만들기 시트가 닫힌 뒤 문패 화면으로 이어진다.
    @State private var justCreated: SavedLocation?
    /// 별표를 켤 때마다 올라간다 — 목록 위에서 별이 터진다
    @State private var starBursts = 0

    /// 별표한 것이 위로 오는 한 목록
    private var plates: [SavedLocation] {
        dataManager.favoriteLocations + dataManager.recentLocations
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if plates.isEmpty {
                        Text("Make a doorbell to put on your door")
                            .foregroundStyle(.secondary)
                        Button("Create a Doorbell") { showingEditor = true }
                            .fontWeight(.semibold)
                    }
                    ForEach(plates) { location in
                        Button { selectedLocation = location } label: {
                            PlateRow(location: location)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .leading) {
                            Button {
                                if !location.isFavorite { starBursts += 1 }
                                dataManager.toggleFavorite(location)
                            } label: {
                                Image(systemName: location.isFavorite ? "star.slash" : "star.fill")
                            }
                            .tint(Color.brass)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) { dataManager.deleteLocation(location) } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                }

                // 탭에서 옮겨 온 자리. 누른 적이 있을 때만 보인다.
                if !dataManager.visitedDoorbells.isEmpty {
                    Section {
                        NavigationLink(value: Route.visited) {
                            HStack {
                                Text("Doorbells I Rang")
                                Spacer()
                                Text("\(dataManager.visitedDoorbells.count) places")
                                    .foregroundStyle(.secondary)
                                    .leeoRolling(dataManager.visitedDoorbells.count)
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .leeoBurst(trigger: starBursts, symbol: "star.fill", color: Color.star)
            .leeoDepth(showingEditor || selectedLocation != nil)
            .navigationTitle("Doorbells")
            .navigationDestination(for: Route.self) { _ in PlateVisitedView() }
            .navigationDestination(isPresented: $showVisited) { PlateVisitedView() }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingEditor = true } label: {
                        Label("New Doorbell", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingEditor, onDismiss: {
                selectedLocation = justCreated
                justCreated = nil
            }) {
                DoorbellEditorView { justCreated = $0 }
            }
            .sheet(item: $selectedLocation) { location in
                QRDetailView(locationData: location.data, plain: true)
            }
            .onChange(of: startCreating, initial: true) { _, start in
                guard start else { return }
                startCreating = false
                showingEditor = true
            }
        }
    }

    private enum Route: Hashable { case visited }
}

/// 문패 한 줄: 이름과 방문자에게 보일 안내 글
private struct PlateRow: View {
    let location: SavedLocation

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(location.data.name.isEmpty ? String(localized: "Doorbell") : location.data.name)
                        .font(.body.weight(.semibold))
                    if location.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(Color.star)
                            .accessibilityLabel("Favorite")
                    }
                }
                if !location.data.memo.isEmpty {
                    Text(location.data.memo)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 내가 누른 초인종 (초인종 탭 안)

struct PlateVisitedView: View {
    @EnvironmentObject var dataManager: DataManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        List {
            if dataManager.visitedDoorbells.isEmpty {
                Text("You haven't rung any doorbells yet")
                    .foregroundStyle(.secondary)
            }
            ForEach(dataManager.visitedDoorbells) { visit in
                Button { dataManager.ringTarget = RingTarget(data: visit.data) } label: {
                    row(visit)
                }
                .buttonStyle(.plain)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) { dataManager.deleteVisit(visit) } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Doorbells I Rang")
        .navigationBarTitleDisplayMode(.inline)
        // 들어올 때, 누르기 화면을 닫았을 때, 앱으로 돌아올 때 답장을 확인한다
        .task { await dataManager.refreshVisitReplies() }
        .onChange(of: dataManager.ringTarget) { _, target in
            if target == nil { Task { await dataManager.refreshVisitReplies() } }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await dataManager.refreshVisitReplies() } }
        }
        .refreshable { await dataManager.refreshVisitReplies() }
    }

    private func row(_ visit: VisitedDoorbell) -> some View {
        let place = visit.data.name.isEmpty ? String(localized: "Doorbell") : visit.data.name
        let title = visit.data.ownerName.isEmpty ? place : String(localized: "\(visit.data.ownerName) · \(place)")
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                if let reply = visit.receivedReply {
                    Text("Reply: \(reply.text)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text(visit.lastRungAt, style: .relative)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("Ring Again")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.bell)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 쓰는 방법 (지금 앱에 맞춘 세 줄)

struct PlateHowToView: View {
    var body: some View {
        List {
            Label("Create a doorbell and get a door sign with its QR code", systemImage: "1.circle")
            Label("Print the sign and post it on your door", systemImage: "2.circle")
            Label("Visitors scan it with their camera, tap, and your phone rings", systemImage: "3.circle")
        }
        .listStyle(.plain)
        .navigationTitle("How It Works")
        .navigationBarTitleDisplayMode(.inline)
    }
}
