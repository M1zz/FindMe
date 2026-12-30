//
//  VisitedDoorbellsView.swift
//  FindMe
//
//  내가 눌렀던 남의 초인종 기록 — 다시 스캔하지 않고 또 누를 수 있다
//

import SwiftUI

struct VisitedDoorbellsView: View {
    @EnvironmentObject var dataManager: DataManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Group {
                if dataManager.visitedDoorbells.isEmpty {
                    emptyState
                } else {
                    visitsList
                }
            }
            .leeoDepth(dataManager.ringTarget != nil)
            .navigationTitle("Visited")
            // 탭에 들어올 때, 누르기 화면을 닫았을 때, 앱으로 돌아올 때 답장을 확인한다
            .task { await dataManager.refreshVisitReplies() }
            .onChange(of: dataManager.ringTarget) { _, target in
                if target == nil { Task { await dataManager.refreshVisitReplies() } }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await dataManager.refreshVisitReplies() } }
            }
            .refreshable { await dataManager.refreshVisitReplies() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "hand.tap")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("No visited doorbells yet")
                .font(.title3)
                .fontWeight(.semibold)

            Text("Scan someone's doorbell QR and ring,\nand it's saved here. Next time you can\nring again without scanning.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private var visitsList: some View {
        List {
            ForEach(dataManager.visitedDoorbells) { visit in
                Button {
                    dataManager.ringTarget = RingTarget(data: visit.data)
                } label: {
                    VisitedDoorbellRow(visit: visit)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        dataManager.deleteVisit(visit)
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - Row
struct VisitedDoorbellRow: View {
    let visit: VisitedDoorbell

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.1))
                    .frame(width: 44, height: 44)

                Image(systemName: "bell.fill")
                    .font(.title3)
                    .foregroundStyle(.blue)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    Text(visit.lastRungAt, style: .relative)
                    Text("·")
                    Text("Rang \(visit.ringCount) times")
                }
                .font(.body)
                .foregroundStyle(.secondary)

                if let reply = visit.receivedReply {
                    Label("Reply: \(reply.text)", systemImage: "bubble.left.fill")
                        .font(.body)
                        .foregroundStyle(.green)
                }
            }

            Spacer()

            Text("Ring Again")
                .font(.body.weight(.semibold))
                .foregroundStyle(.blue)
        }
        .padding(.vertical, 4)
    }

    private var title: String {
        let place = visit.data.name.isEmpty ? String(localized: "Doorbell") : visit.data.name
        return visit.data.ownerName.isEmpty ? place : String(localized: "\(visit.data.ownerName) · \(place)")
    }
}

// MARK: - Ring Sheet
/// 전체 앱 안에서 띵똥을 누르는 화면. App Clip과 같은 화면을 쓴다.
struct RingSheetView: View {
    @EnvironmentObject var dataManager: DataManager
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss

    let target: RingTarget

    var body: some View {
        NavigationStack {
            ClipContentView(
                locationData: .constant(target.data),
                showsAppPromo: false,
                onRing: { data, ringID in dataManager.recordVisit(data, ringID: ringID) },
                visitorID: notificationManager.ownerID
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    VisitedDoorbellsView()
        .environmentObject(DataManager())
}
