//
//  HomeView.swift
//  FindMe
//
//  새 초인종 만들기 (누를 QR을 만드는 화면) + 초인종 상태 카드
//

import SwiftUI
import StoreKit

// MARK: - Doorbell Editor
/// 방문자가 누를 초인종(QR)을 만든다. 누르는 것은 App Clip에서 한다.
struct DoorbellEditorView: View {
    @EnvironmentObject var dataManager: DataManager
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview

    @AppStorage("ownerName") private var ownerName = ""
    @State private var name = ""
    @State private var memo = ""

    /// 만든 직후 QR · 문패 화면을 띄우기 위해 부모에게 넘긴다
    let onCreate: (SavedLocation) -> Void

    private let presets = ["현관", "사무실", "내 자리", "매장"]

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedMemo: String { memo.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("예: 현관, 3층 사무실", text: $name)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets, id: \.self) { preset in
                                Button(preset) { name = preset }
                                    .font(.body)
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                            }
                        }
                    }
                } header: {
                    Text("어디에 붙일 초인종인가요?")
                }

                Section {
                    TextField("예: 띵똥을 누르면 바로 나갈게요", text: $memo, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("방문자에게 보여 줄 안내")
                } footer: {
                    Text("QR을 스캔한 사람의 화면에 표시됩니다")
                        .font(.body)
                }

                Section {
                    TextField("예: 김멘토", text: $ownerName)
                } header: {
                    Text("내 이름")
                } footer: {
                    Text("방문자 화면에 \"OO님을 호출합니다\"로 표시됩니다")
                        .font(.body)
                }
            }
            .navigationTitle("새 초인종")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("만들기") { create() }
                        .disabled(trimmedName.isEmpty && trimmedMemo.isEmpty)
                }
            }
        }
    }

    private func create() {
        let data = LocationData(
            name: trimmedName,
            memo: trimmedMemo,
            ownerName: ownerName.trimmingCharacters(in: .whitespacesAndNewlines),
            ownerID: notificationManager.ownerID
        )
        dataManager.saveLocation(data)
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        // 만든 횟수 기반 리뷰 요청 (3, 10, 30번째)
        let saveCountKey = "saveCount"
        let count = UserDefaults.standard.integer(forKey: saveCountKey) + 1
        UserDefaults.standard.set(count, forKey: saveCountKey)
        if count == 3 || count == 10 || count == 30 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                requestReview()
            }
        }

        if let saved = dataManager.savedLocations.first {
            onCreate(saved)
        }
        dismiss()
    }
}

// MARK: - Doorbell Status Card
/// 띵똥을 실제로 받을 수 있는 상태인지 보여 주고, 안 되면 고치는 길을 안내한다.
struct DoorbellStatusCard: View {
    @EnvironmentObject var notificationManager: NotificationManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                    Text(message)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            actionButton
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private var actionButton: some View {
        switch notificationManager.doorbellStatus {
        case .checking, .ready:
            EmptyView()
        case .notificationsOff, .noICloud:
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("설정 열기")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(Color.warn)
                    .background(Color.warn.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        case .failed:
            Button {
                Task { await notificationManager.refreshDoorbell() }
            } label: {
                Text("다시 시도")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(Color.warn)
                    .background(Color.warn.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var icon: String {
        switch notificationManager.doorbellStatus {
        case .checking: return "bell"
        case .ready: return "bell.badge.fill"
        case .notificationsOff: return "bell.slash.fill"
        case .noICloud: return "icloud.slash.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var color: Color {
        switch notificationManager.doorbellStatus {
        case .checking: return .secondary
        case .ready: return .ready
        case .notificationsOff, .noICloud, .failed: return .warn
        }
    }

    private var title: String {
        switch notificationManager.doorbellStatus {
        case .checking: return "초인종 확인 중…"
        case .ready: return "초인종이 켜져 있어요"
        case .notificationsOff: return "알림이 꺼져 있어요"
        case .noICloud: return "iCloud 로그인이 필요해요"
        case .failed: return "초인종에 연결하지 못했어요"
        }
    }

    private var message: String {
        switch notificationManager.doorbellStatus {
        case .checking: return "띵똥을 받을 수 있는지 확인하고 있어요"
        case .ready: return "방문자가 띵똥을 누르면 이 기기로 알림이 옵니다"
        case .notificationsOff: return "알림을 허용해야 띵똥이 울립니다"
        case .noICloud: return "설정에서 iCloud에 로그인해야 띵똥을 받을 수 있어요"
        case .failed: return "네트워크 연결을 확인하고 다시 시도해주세요"
        }
    }
}

#Preview {
    DoorbellEditorView { _ in }
        .environmentObject(DataManager())
        .environmentObject(NotificationManager.shared)
}
