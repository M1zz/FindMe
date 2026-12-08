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
                        Text("아직 아무도 누르지 않았어요")
                            .foregroundStyle(.secondary)
                        if dataManager.savedLocations.isEmpty {
                            Button("초인종 만들기", action: onCreateDoorbell)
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
            .navigationTitle("띵똥")
            .toolbar {
                if !notificationManager.viewNotifications.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("지우기") { showingClearAlert = true }
                    }
                }
            }
            .alert("알림 삭제", isPresented: $showingClearAlert) {
                Button("취소", role: .cancel) {}
                Button("삭제", role: .destructive) { notificationManager.clearNotifications() }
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

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "오늘" }
        if calendar.isDateInYesterday(day) { return "어제" }
        return day.formatted(.dateTime.month().day().weekday())
    }
}

/// 방문록 한 줄: 시각 · 이름 · 장소 · 답장
private struct PlateRingRow: View {
    @EnvironmentObject var notificationManager: NotificationManager

    let notification: ViewNotification

    @State private var showingReplyOptions = false
    @State private var replyFailed = false

    var body: some View {
        Button {
            if notification.canReply { showingReplyOptions = true }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(notification.viewedAt, style: .time)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(notification.isAnonymous ? "이름 없음" : notification.viewerName)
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
                    Text("답장")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.bell)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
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
        case .notificationsOff: return "알림이 꺼져 있어 띵똥이 울리지 않아요"
        case .noICloud: return "iCloud에 로그인해야 띵똥을 받을 수 있어요"
        case .failed: return "초인종에 연결하지 못했어요"
        }
    }

    var action: String { self == .failed ? "다시 시도" : "설정 열기" }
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

    /// 별표한 것이 위로 오는 한 목록
    private var plates: [SavedLocation] {
        dataManager.favoriteLocations + dataManager.recentLocations
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if plates.isEmpty {
                        Text("문 앞에 붙일 초인종을 만들어 보세요")
                            .foregroundStyle(.secondary)
                        Button("초인종 만들기") { showingEditor = true }
                            .fontWeight(.semibold)
                    }
                    ForEach(plates) { location in
                        Button { selectedLocation = location } label: {
                            PlateRow(location: location)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .leading) {
                            Button { dataManager.toggleFavorite(location) } label: {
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
                                Text("내가 누른 초인종")
                                Spacer()
                                Text("\(dataManager.visitedDoorbells.count)곳")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("초인종")
            .navigationDestination(for: Route.self) { _ in PlateVisitedView() }
            .navigationDestination(isPresented: $showVisited) { PlateVisitedView() }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingEditor = true } label: {
                        Label("새 초인종", systemImage: "plus")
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
                    Text(location.data.name.isEmpty ? "초인종" : location.data.name)
                        .font(.body.weight(.semibold))
                    if location.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(Color.star)
                            .accessibilityLabel("즐겨찾기")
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
                Text("아직 누른 초인종이 없어요")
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
        .navigationTitle("내가 누른 초인종")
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
        let place = visit.data.name.isEmpty ? "초인종" : visit.data.name
        let title = visit.data.ownerName.isEmpty ? place : "\(visit.data.ownerName)님 · \(place)"
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                if let reply = visit.receivedReply {
                    Text("답장: \(reply.text)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text(visit.lastRungAt, style: .relative)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("다시 누르기")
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
            Label("초인종을 만들면 QR이 든 문패가 나와요", systemImage: "1.circle")
            Label("문패를 인쇄해 문 앞에 붙여요", systemImage: "2.circle")
            Label("방문자가 카메라로 비추고 누르면 띵똥이 와요", systemImage: "3.circle")
        }
        .listStyle(.plain)
        .navigationTitle("쓰는 방법")
        .navigationBarTitleDisplayMode(.inline)
    }
}
