//
//  SettingsView.swift
//  FindMe
//
//  설정 화면
//

import SwiftUI
import LeeoKit

struct SettingsView: View {
    @EnvironmentObject var dataManager: DataManager

    @EnvironmentObject var notificationManager: NotificationManager

    @State private var ownerName = ""
    @State private var showingDeleteAlert = false
    @State private var testResult: String?
    @State private var isTesting = false
    /// 새 화면 짜임(문패와 방문록) 미리 써 보기 → PlateViews.swift
    @AppStorage(NewDesign.key) private var newDesign = false

    var body: some View {
        NavigationStack {
            Form {
                // 내 이름
                Section {
                    TextField("Enter your name", text: $ownerName)
                        .onChange(of: ownerName) { _, newValue in
                            UserDefaults.standard.set(newValue, forKey: "ownerName")
                        }
                } header: {
                    Text("Your Name")
                } footer: {
                    Text("Visitors see this name when they scan your QR.")
                }

                // 초인종 점검 (실제로 누르는 곳은 App Clip — 여기는 알림이 오는지 확인만)
                Section {
                    Button {
                        runTest()
                    } label: {
                        HStack {
                            Label("Test Notifications", systemImage: "checkmark.shield")
                            Spacer()
                            if isTesting { ProgressView() }
                        }
                    }
                    .disabled(isTesting)

                    if let testResult {
                        Text(testResult)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Doorbell Check")
                } footer: {
                    Text("Sends this device the same ring a visitor would, then checks that the notification really arrives. It won't appear in your history.")
                        .font(.body)
                }

                // App Clip 안내 (새 화면에서는 뺀다)
                if !newDesign {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "appclip")
                                .font(.title)
                                .foregroundStyle(Color.bell)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("App Clip Support")
                                    .font(.headline)
                                Text("Visitors scan the QR and see your note, no install needed.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("Features")
                }
                }

                // QR 설정
                Section {
                    Picker("QR Size", selection: $dataManager.settings.qrSize) {
                        ForEach(QRSize.allCases, id: \.self) { size in
                            Text(size.displayName).tag(size)
                        }
                    }
                    .onChange(of: dataManager.settings.qrSize) { _, _ in
                        dataManager.saveData()
                    }
                } header: {
                    Text("QR Settings")
                }

                // 사용 방법
                Section {
                    if newDesign {
                        NavigationLink {
                            PlateHowToView()
                        } label: {
                            Label("How It Works", systemImage: "questionmark.circle")
                        }
                    } else {
                        NavigationLink {
                            HowToUseView()
                        } label: {
                            Label("How to Use", systemImage: "questionmark.circle")
                        }

                        NavigationLink {
                            AppClipSetupGuideView()
                        } label: {
                            Label("App Clip Setup Guide", systemImage: "appclip")
                        }
                    }
                } header: {
                    Text("Help")
                }

                // 새 화면 짜임은 원하는 사람만 먼저 써 본다
                Section {
                    Toggle("Try the New Layout", isOn: $newDesign)
                } footer: {
                    Text("Three tabs and simpler lists. Turn it off to go back to the current layout.")
                }

                Section {
                    LeeoTipJarLink<FindMeSpec>(tipJar: FindMeSpec.tipJar)
                }

                // 의견 보내기 · 리뷰 남기기 · Siri와 단축어 · 개인정보 처리방침 · 지원 페이지 · 버전. 전부 LeeoKit 이 준다.
                Section {
                    LeeoSupportSection<FindMeSpec>()
                    LeeoShareAppLink<FindMeSpec>()
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<FindMeSpec>() }
                } header: {
                    Text("About")
                }

                // 데이터
                Section {
                    Button(role: .destructive) {
                        showingDeleteAlert = true
                    } label: {
                        Label("Delete All Data", systemImage: "trash")
                    }
                } header: {
                    Text("Data")
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                ownerName = UserDefaults.standard.string(forKey: "ownerName") ?? ""
            }
            .alert("Delete Data", isPresented: $showingDeleteAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    dataManager.savedLocations.removeAll()
                    dataManager.saveData()
                }
            } message: {
                Text("All your saved doorbells will be deleted.")
            }
        }
    }
}

extension SettingsView {
    private func runTest() {
        isTesting = true
        testResult = nil
        let place = dataManager.savedLocations.first?.data.name ?? ""
        Task {
            let result = await notificationManager.sendTestRing(placeName: place.isEmpty ? String(localized: "Doorbell") : place)
            isTesting = false
            testResult = switch result {
            case .arrived: String(localized: "The notification arrived. Rings from your door will sound just like this.")
            case .notReady(.notificationsOff): String(localized: "Notifications are off. Turn them on in Settings ▸ RingRong ▸ Notifications.")
            case .notReady(.noICloud): String(localized: "Sign in to iCloud to receive rings.")
            case .notReady: String(localized: "Couldn't connect your doorbell. Try the check again in a moment.")
            case .sendFailed: String(localized: "Couldn't send. Check your network connection.")
            case .noPush: String(localized: "Sent, but no notification arrived within 20 seconds. Check Focus and Settings ▸ RingRong ▸ Notifications.")
            }
        }
    }
}

// MARK: - How To Use View
struct HowToUseView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // 기본 사용법
                VStack(alignment: .leading, spacing: 16) {
                    Text("Basics")
                        .font(.headline)

                    StepView(number: 1, title: "Enter a Title", description: "Give your note a title.")
                    StepView(number: 2, title: "Add a Note", description: "Write the note you want to share\nFor example: 'Window seat, 2nd floor'")
                    StepView(number: 3, title: "Create a QR", description: "A QR code is created automatically.")
                    StepView(number: 4, title: "Share", description: "Save the QR image or send it in a message.")
                }

                Divider()

                // 활용 팁
                VStack(alignment: .leading, spacing: 16) {
                    Text("Tips")
                        .font(.headline)

                    TipView(icon: "creditcard", title: "Print on Business Cards", description: "Print the QR on your business cards for notes you use often.")
                    TipView(icon: "star", title: "Favorites", description: "Add notes you use often to Favorites.")
                    TipView(icon: "arrow.clockwise", title: "Update Notes", description: "Share a different note by QR each time.")
                }

                Divider()

                // 상대방 경험
                VStack(alignment: .leading, spacing: 16) {
                    Text("What Happens When Someone Scans?")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "1.circle.fill")
                                .foregroundStyle(Color.bell)
                            Text("They scan the QR with the Camera")
                        }

                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "2.circle.fill")
                                .foregroundStyle(Color.bell)
                            Text("An App Clip card appears")
                        }

                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "3.circle.fill")
                                .foregroundStyle(Color.bell)
                            Text("One tap and they see your note")
                        }
                    }
                    .font(.subheadline)

                    Text("Works right away, no install needed")
                        .font(.caption)
                        .foregroundStyle(Color.ready)
                        .padding(.top, 8)
                }
            }
            .padding()
        }
        .navigationTitle("How to Use")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Step View
struct StepView: View {
    let number: Int
    let title: LocalizedStringKey
    let description: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(Color.onBell)
                .frame(width: 28, height: 28)
                .background(Color.bell)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Tip View
struct TipView: View {
    let icon: String
    let title: LocalizedStringKey
    let description: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.bell)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - App Clip Setup Guide
struct AppClipSetupGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // 개요
                VStack(alignment: .leading, spacing: 12) {
                    Text("What's an App Clip?")
                        .font(.headline)

                    Text("An App Clip is a small part of an app that lets people use a feature right away, without installing the app.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.ready)
                        Text("Small, under 10 MB")
                    }

                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.ready)
                        Text("Opens from a QR code, NFC tag or link")
                    }

                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.ready)
                        Text("Instant use, no install")
                    }
                }
                .font(.subheadline)

                Divider()

                // 설정 방법
                VStack(alignment: .leading, spacing: 16) {
                    Text("App Store Connect Setup")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("1. Register the App Clip in App Store Connect")
                        Text("2. Set up Associated Domains")
                        Text("3. Host the AASA file on your server")
                        Text("4. Configure App Clip Experiences")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                Divider()

                // URL 형식
                VStack(alignment: .leading, spacing: 12) {
                    Text("QR URL Format")
                        .font(.headline)

                    Text(verbatim: "https://m1zz.github.io/FindMe/l?owner=…&memo=…&name=…&oid=…")
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    Text("This URL opens the App Clip and passes the note in its parameters.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("App Clip Setup")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    SettingsView()
        .environmentObject(DataManager())
        .environmentObject(NotificationManager.shared)
}
