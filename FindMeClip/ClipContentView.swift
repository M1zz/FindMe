//
//  ClipContentView.swift
//  FindMeClip
//
//  App Clip 메인 화면 - 초인종(띵똥) + 메모 표시
//

import SwiftUI
import StoreKit
import AVFoundation

struct ClipContentView: View {
    @Binding var locationData: LocationData?

    /// App Clip에서만 전체 앱 설치를 권한다 (전체 앱 안에서 재사용할 때는 끈다)
    var showsAppPromo = true
    /// 띵똥에 성공했을 때 (전체 앱이 방문 기록을 남기는 데 쓴다)
    var onRing: ((LocationData, String) -> Void)? = nil
    /// 전체 앱에서 누를 때의 내 ID. 답장이 오면 푸시로 받기 위해 호출에 실어 보낸다.
    var visitorID: String? = nil

    /// 한 번 입력한 이름은 다음 방문에도 채워 둔다
    @AppStorage("viewerName") private var viewerName = ""

    @State private var phase: RingPhase = .idle
    @State private var reply: RingReply?
    /// 답장을 기다리는 중인 호출. 기다림이 끝나면(3분) 비운다.
    @State private var waitingRingID: String?
    @State private var cooldownEnd: Date = .distantPast
    @State private var loadTimedOut = false
    @State private var showingAppStoreOverlay = false
    @FocusState private var nameFocused: Bool

    /// 연타 방지: 한 번 누르면 이 시간 동안 다시 누를 수 없다
    private static let cooldown: TimeInterval = 20
    private static let lastRingAtKey = "lastRingAt"
    private static let lastRingOwnerKey = "lastRingOwner"

    private enum RingPhase: Equatable {
        case idle
        case sending
        case sent(ringID: String)
        case failed
    }

    private var sentRingID: String? {
        if case .sent(let ringID) = phase { return ringID }
        return nil
    }

    private var isWaitingForReply: Bool {
        sentRingID != nil && waitingRingID == sentRingID
    }

    var body: some View {
        Group {
            if let data = locationData {
                doorbellView(data)
            } else if loadTimedOut {
                loadFailedView
            } else {
                loadingView
            }
        }
        .task {
            // URL이 끝내 전달되지 않으면 무한 로딩 대신 안내를 보여 준다
            try? await Task.sleep(for: .seconds(6))
            if locationData == nil { loadTimedOut = true }
        }
    }

    // MARK: - Doorbell View
    private func doorbellView(_ data: LocationData) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                header(data)

                if !data.memo.isEmpty {
                    Text(data.memo)
                        .font(.body)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if data.canRing {
                    statusCard(data)

                    TextField("Your name (optional)", text: $viewerName)
                        .font(.body)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .focused($nameFocused)
                        .padding()
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                    ringButton(data)

                    Text("Leave it blank to ring anonymously")
                        .font(.body)
                        .foregroundStyle(.secondary)
                } else {
                    Text("This QR can't ring anyone")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                if showsAppPromo {
                    Button {
                        showingAppStoreOverlay = true
                    } label: {
                        Label("Make My Own Doorbell", systemImage: "arrow.down.app")
                            .font(.body)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.systemGray5))
                            .foregroundStyle(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .appStoreOverlay(isPresented: $showingAppStoreOverlay) {
            SKOverlay.AppClipConfiguration(position: .bottom)
        }
        .onAppear {
            restoreCooldown(for: data)
            // 전체 앱에서는 설정해 둔 내 이름을 기본값으로 쓴다
            if viewerName.isEmpty, let myName = UserDefaults.standard.string(forKey: "ownerName") {
                viewerName = myName
            }
        }
        .task(id: sentRingID) { await waitForReply() }
    }

    private func header(_ data: LocationData) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "bell.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color(DoorbellPalette.orange))

            Text(data.name.isEmpty ? String(localized: "Doorbell") : data.name)
                .font(.title)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            if !data.ownerName.isEmpty {
                Text("Ringing \(data.ownerName)")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 12)
    }

    // MARK: - Status Card
    @ViewBuilder
    private func statusCard(_ data: LocationData) -> some View {
        let owner = data.ownerName.isEmpty ? String(localized: "the owner") : data.ownerName

        if let reply {
            ReplyBubble(text: reply.text, owner: owner)
                .transition(.scale(scale: 0.5, anchor: .topLeading).combined(with: .opacity))
        } else {
            switch phase {
            case .idle, .sending:
                EmptyView()
            case .sent:
                statusBox(
                    icon: "checkmark.circle.fill",
                    color: .green,
                    title: String(localized: "Ding-dong! You rang"),
                    message: isWaitingForReply
                        ? String(localized: "Sent a notification to \(owner). Their reply will show up here.")
                        : String(localized: "Sent a notification to \(owner).")
                )
                if isWaitingForReply {
                    WaitingBubble(owner: owner)
                        .transition(.scale(scale: 0.5, anchor: .topLeading).combined(with: .opacity))
                }
            case .failed:
                statusBox(
                    icon: "exclamationmark.triangle.fill",
                    color: .red,
                    title: String(localized: "Couldn't ring"),
                    message: String(localized: "Check your connection and ring again.")
                )
            }
        }
    }

    private func statusBox(icon: String, color: Color, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title3)
                    .fontWeight(.bold)
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Ring Button
    private func ringButton(_ data: LocationData) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = Int(cooldownEnd.timeIntervalSince(context.date).rounded(.up))
            let isSending = phase == .sending
            let isLocked = isSending || remaining > 0

            Button {
                ring(data)
            } label: {
                HStack(spacing: 10) {
                    if isSending {
                        ProgressView()
                            .tint(.white)
                        Text("Ringing…")
                    } else if remaining > 0 {
                        Image(systemName: "hourglass")
                        Text("Ring again (\(remaining)s)")
                    } else {
                        Image(systemName: "bell.fill")
                        sentRingID == nil ? Text("Ring the Bell") : Text("Ring Once More")
                    }
                }
                .font(.title2.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .background(isLocked ? Color.gray : Color(DoorbellPalette.orange))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .disabled(isLocked)
        }
    }

    // MARK: - Loading / Failure
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)

            Text("Loading doorbell…")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private var loadFailedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "qrcode.viewfinder")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("Couldn't read the QR")
                .font(.title3)
                .fontWeight(.semibold)

            Text("Please scan the QR code again")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    // MARK: - Ring
    /// 누르는 사람 폰에서 나는 띵똥. 무음 스위치를 켜 두었으면 진동만 난다.
    private static let dingdong: AVAudioPlayer? = {
        guard let url = Bundle.main.url(forResource: "dingdong", withExtension: "caf") else { return nil }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        let player = try? AVAudioPlayer(contentsOf: url)
        player?.prepareToPlay()
        return player
    }()

    private func ring(_ data: LocationData) {
        guard phase != .sending, cooldownEnd <= Date() else { return }

        nameFocused = false
        reply = nil
        phase = .sending
        // 진짜 초인종처럼 누르는 순간 띵똥이 울린다
        Self.dingdong?.currentTime = 0
        Self.dingdong?.play()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        Task {
            do {
                let ringID = try await NotificationService.notifyOwner(
                    ownerID: data.ownerID,
                    locationName: data.name.isEmpty ? String(localized: "Doorbell") : data.name,
                    viewerName: viewerName,
                    replyTo: visitorID
                )
                phase = .sent(ringID: ringID)
                startCooldown(for: data)
                onRing?(data, ringID)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                phase = .failed
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    /// 호출 뒤 3분 동안 주인의 답장을 기다린다
    private func waitForReply() async {
        guard let ringID = sentRingID else { return }

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { waitingRingID = ringID }
        defer {
            // 다시 눌러 새 기다림이 시작됐으면 그쪽 것을 건드리지 않는다
            if waitingRingID == ringID { withAnimation { waitingRingID = nil } }
        }

        for _ in 0..<60 {
            try? await Task.sleep(for: .seconds(3))
            if Task.isCancelled { return }

            if let received = try? await NotificationService.fetchReply(ringID: ringID) {
                // 기다리던 말풍선이 그 자리에서 답장으로 튀어 오른다
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { reply = received }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                UIAccessibility.post(notification: .announcement, argument: String(localized: "Reply received. \(received.text)"))
                return
            }
        }
    }

    // MARK: - Cooldown
    private func startCooldown(for data: LocationData) {
        let now = Date()
        cooldownEnd = now.addingTimeInterval(Self.cooldown)
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Self.lastRingAtKey)
        UserDefaults.standard.set(data.ownerID, forKey: Self.lastRingOwnerKey)
    }

    /// App Clip을 닫았다 다시 열어도 쿨다운이 이어지게 한다
    private func restoreCooldown(for data: LocationData) {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: Self.lastRingOwnerKey) == data.ownerID else { return }

        let lastRingAt = Date(timeIntervalSince1970: defaults.double(forKey: Self.lastRingAtKey))
        let end = lastRingAt.addingTimeInterval(Self.cooldown)
        if end > cooldownEnd { cooldownEnd = end }
    }
}

// MARK: - Reply Bubbles

/// 답장을 기다리는 동안: 상대가 쓰고 있는 듯한 점 세 개
private struct WaitingBubble: View {
    let owner: String

    var body: some View {
        HStack(spacing: 12) {
            TypingDots()
            Text("Waiting for a reply from \(owner)")
                .font(.body)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private struct TypingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color(DoorbellPalette.orange))
                    .frame(width: 9, height: 9)
                    .offset(y: up ? -4 : 3)
                    .opacity(up ? 1 : 0.4)
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.5).repeatForever().delay(Double(index) * 0.16),
                        value: up
                    )
            }
        }
        .onAppear { up = true }
        .accessibilityHidden(true)
    }
}

/// 도착한 답장: 주황 말풍선이 튀어 오르고, 테두리가 세 번 퍼져 나간다
private struct ReplyBubble: View {
    let text: String
    let owner: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rippled = false

    private let shape = RoundedRectangle(cornerRadius: 22)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Reply from \(owner)", systemImage: "bubble.left.fill")
                .font(.body.weight(.semibold))
            Text(text)
                .font(.title.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(DoorbellPalette.orange), in: shape)
        .background {
            shape
                .stroke(Color(DoorbellPalette.orange), lineWidth: 4)
                .scaleEffect(x: rippled ? 1.06 : 1, y: rippled ? 1.3 : 1)
                .opacity(rippled ? 0 : 0.9)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1).delay(0.25).repeatCount(3, autoreverses: false)) {
                rippled = true
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ClipContentView(locationData: .constant(LocationData(
        name: "현관",
        memo: "띵똥을 누르면 바로 나갈게요",
        ownerName: "김멘토",
        ownerID: "test-owner-id-123"
    )))
}
