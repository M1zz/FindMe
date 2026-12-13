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

    private var presets: [String] {
        [String(localized: "Front Door"), String(localized: "Office"), String(localized: "My Desk"), String(localized: "Shop")]
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedMemo: String { memo.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("e.g. Front Door, Office 301", text: $name)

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
                    Text("Where will this doorbell go?")
                }

                Section {
                    TextField("e.g. Ring and I'll be right out", text: $memo, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Note for Visitors")
                } footer: {
                    Text("Shown to anyone who scans the QR")
                        .font(.body)
                }

                Section {
                    TextField("e.g. Alex Kim", text: $ownerName)
                } header: {
                    Text("Your Name")
                } footer: {
                    Text("Visitors see \"Ringing [your name]\"")
                        .font(.body)
                }
            }
            .navigationTitle("New Doorbell")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }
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
                Text("Open Settings")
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
                Text("Try Again")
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
        case .checking: return String(localized: "Checking your doorbell…")
        case .ready: return String(localized: "Your doorbell is on")
        case .notificationsOff: return String(localized: "Notifications are off")
        case .noICloud: return String(localized: "iCloud sign-in needed")
        case .failed: return String(localized: "Couldn't connect to your doorbell")
        }
    }

    private var message: String {
        switch notificationManager.doorbellStatus {
        case .checking: return String(localized: "Making sure you can receive rings")
        case .ready: return String(localized: "When a visitor rings, this device gets a notification")
        case .notificationsOff: return String(localized: "Allow notifications so rings can sound")
        case .noICloud: return String(localized: "Sign in to iCloud in Settings to receive rings")
        case .failed: return String(localized: "Check your network connection and try again")
        }
    }
}

#Preview {
    DoorbellEditorView { _ in }
        .environmentObject(DataManager())
        .environmentObject(NotificationManager.shared)
}
