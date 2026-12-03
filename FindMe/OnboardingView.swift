//
//  OnboardingView.swift
//  FindMe
//
//  처음 설치한 사람에게 한 번만 보여 주는 3단계 안내.
//  1) 방문자처럼 띵똥을 눌러 보고  2) 알림을 켜고  3) 내 초인종을 만든다.
//

import SwiftUI
import AudioToolbox
import UserNotifications

struct OnboardingView: View {
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 끝났을 때 부른다. `createDoorbell` 이 true 면 바로 초인종 만들기로 이어진다.
    let onFinish: (_ createDoorbell: Bool) -> Void

    @State private var step = 0
    @State private var rang = false
    @State private var permission: Bool?

    private let lastStep = 2

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                Group {
                    switch step {
                    case 0: ringStep
                    case 1: notificationStep
                    default: createStep
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }

            footer
        }
        .background(Color(.systemGroupedBackground))
        .tint(Self.accent)
        .interactiveDismissDisabled()
    }

    // MARK: - Header
    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0...lastStep, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? Self.orange : Color(.systemGray4))
                        .frame(width: index == step ? 20 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(lastStep + 1)단계 중 \(step + 1)단계")

            Spacer()

            if step < lastStep {
                Button("건너뛰기") { onFinish(false) }
                    .font(.body)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    // MARK: - 1. 띵똥 눌러 보기
    private var ringStep: some View {
        VStack(spacing: 24) {
            title("문에 붙이는 초인종",
                  "방문자가 문 앞의 QR을 스캔해 띵똥을 누르면, 어디에 있든 내 iPhone이 울려요.")

            // 문 앞에 붙는 그 패널 그대로
            DoorbellPlate(locationData: Self.sample, qrImage: Self.sampleQR, qrSize: 168)
                .environment(\.colorScheme, .light)
                .padding(.top, 24)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
                .background(Self.orange)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("현관 초인종 QR")

            if rang {
                ringBanner
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            } else {
                Button(action: ring) {
                    Label("방문자처럼 띵똥 눌러 보기", systemImage: "hand.tap.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Self.orange.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    /// 실제 띵똥 알림과 같은 모양 · 같은 소리
    private var ringBanner: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "bell.fill")
                    .font(.title3)
                    .foregroundStyle(Self.ink)
                    .frame(width: 44, height: 44)
                    .background(Self.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text("띵똥! 현관")
                        .font(.body.weight(.semibold))
                    Text("방문자: 택배 기사님")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Text("알림을 길게 누르면 앱을 열지 않고 바로 답장할 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(RingReply.quickReplies, id: \.self) { reply in
                        Text(reply.text)
                            .font(.footnote)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(.systemGray6))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    private func ring() {
        Self.playDingdong()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.8)) {
            rang = true
        }
    }

    // MARK: - 2. 알림 켜기
    private var notificationStep: some View {
        VStack(spacing: 24) {
            Image(systemName: permission == false ? "bell.slash.fill" : "bell.badge.fill")
                .font(.system(size: 56))
                .foregroundStyle(permission == false ? Color.secondary : Self.orange)
                .accessibilityHidden(true)

            title("알림을 켜야 초인종이 울려요",
                  "방문자가 띵똥을 누르면 알림으로 알려 드려요. 알림이 꺼져 있으면 아무도 모르게 지나가요.")

            switch permission {
            case true?:
                Label("준비됐어요. 띵똥이 오면 바로 울려요.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case false?:
                Text("나중에 설정 앱에서 알림을 켜면 띵똥을 받을 수 있어요.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            case nil:
                EmptyView()
            }
        }
        .font(.body)
    }

    private func askPermission() {
        Task {
            permission = await notificationManager.requestPermission()
            await notificationManager.refreshDoorbell()
        }
    }

    // MARK: - 3. 내 초인종 만들기
    private var createStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "qrcode")
                .font(.system(size: 56))
                .foregroundStyle(Self.orange)
                .accessibilityHidden(true)

            title("내 초인종 만들기", "한 번 만들어 두면 계속 쓸 수 있어요.")

            VStack(alignment: .leading, spacing: 12) {
                GuideRow(number: 1, text: "어디에 붙일지 이름을 정하고")
                GuideRow(number: 2, text: "문패를 인쇄해 문 앞에 붙이면")
                GuideRow(number: 3, text: "방문자가 스캔해서 띵똥을 누릅니다")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }

    // MARK: - Footer
    private var footer: some View {
        VStack(spacing: 8) {
            switch step {
            case 1 where permission == nil:
                primaryButton("알림 켜기", action: askPermission)
            case lastStep:
                primaryButton("내 초인종 만들기") { onFinish(true) }
                Button("나중에") { onFinish(false) }
                    .font(.body)
                    .padding(.vertical, 8)
            default:
                primaryButton("다음") {
                    withAnimation(reduceMotion ? nil : .easeInOut) { step += 1 }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    // MARK: - Parts
    private func title(_ heading: String, _ message: String) -> some View {
        VStack(spacing: 8) {
            Text(heading)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func primaryButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Self.orange)
                .foregroundStyle(Self.ink)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    // MARK: - Sample
    /// 눌러 보기용 초인종. 소유자가 없어 실제로는 울리지 않고 저장하지도 않는다.
    private static let sample = LocationData(name: "현관", memo: "띵똥을 누르면 바로 나갈게요")

    private static let sampleQR = QRGenerator.shared.generateLocationQR(location: sample, size: 600)

    // 앱 아이콘 · 초인종 패널과 같은 색
    private static let orange = Color(DoorbellPalette.orange)
    private static let ink = Color(DoorbellPalette.ink)
    /// 글자로 쓰는 주황 — 밝은 바탕에서는 짙게, 어두운 바탕에서는 밝게
    private static let accent = Color(UIColor { $0.userInterfaceStyle == .dark ? DoorbellPalette.orange : DoorbellPalette.orangeShade })

    private static let dingdongSound: SystemSoundID = {
        var id: SystemSoundID = 0
        if let url = Bundle.main.url(forResource: "dingdong", withExtension: "caf") {
            AudioServicesCreateSystemSoundID(url as CFURL, &id)
        }
        return id
    }()

    private static func playDingdong() {
        AudioServicesPlaySystemSound(dingdongSound)
    }
}

// MARK: - Who sees it
extension OnboardingView {
    /// 스크린샷 · 데모 · 테스트로 띄운 실행에는 보여 주지 않는다
    static var isAutomatedLaunch: Bool {
        let info = ProcessInfo.processInfo
        let flags = ["-screenshot", "-ScreenshotScene", "-demo", "-UITests"]
        return info.environment["XCTestConfigurationFilePath"] != nil
            || info.arguments.contains { flags.contains($0) }
    }

    /// 이미 쓰던 사람인지 (초인종 · 기록이 있거나 알림을 이미 물어본 적이 있다)
    @MainActor
    static func isExistingUser(data: DataManager, notifications: NotificationManager) async -> Bool {
        if !data.savedLocations.isEmpty || !data.visitedDoorbells.isEmpty
            || !notifications.viewNotifications.isEmpty {
            return true
        }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status != .notDetermined
    }
}

#Preview {
    OnboardingView { _ in }
        .environmentObject(NotificationManager.shared)
}
