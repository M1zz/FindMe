//
//  QRDetailView.swift
//  FindMe
//
//  QR 코드 상세 보기 + 공유
//

import Photos
import SwiftUI
import LeeoKit

struct QRDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let locationData: LocationData
    /// 새 화면 짜임: 문패 그림과 단추 하나("Print or Send Door Sign")만 둔다
    var plain = false

    @State private var qrImage: UIImage?
    @State private var copiedURL = false
    @State private var savedToPhotos = false
    @State private var savingToPhotos = false
    @State private var photoSaveFailed = false
    @State private var nfcWriter = NFCWriter()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // QR 코드
                    qrCodeSection
                        .leeoScrollDepth(0.7)

                    if plain {
                        plainActions
                    } else {
                        // 메모
                        if !locationData.memo.isEmpty {
                            memoSection
                        }

                        // 공유 옵션
                        shareOptionsSection

                        // 사용 안내
                        usageGuideSection
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .task {
                qrImage = QRGenerator.shared.generateLocationQR(location: locationData, size: 900)
            }
            .navigationTitle(plain ? "" : String(localized: "QR Code"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Couldn't Save to Photos", isPresented: $photoSaveFailed) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("Allow photo access in Settings ▸ RingRong ▸ Photos, then try again.")
            }
        }
    }

    // MARK: - QR Code Section
    /// 주황 바탕 위의 초인종 패널 — 앱 아이콘을 그대로 펼친 모양
    private var qrCodeSection: some View {
        VStack(spacing: 22) {
            DoorbellPlate(locationData: locationData, qrImage: qrImage, qrSize: 232)
                .leeoBlurIn(qrImage != nil)

            Label("Point an iPhone camera here to ring", systemImage: "camera.viewfinder")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 30)
        .padding(.bottom, 24)
        .background(Color(DoorbellPalette.orange))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    // MARK: - 새 화면: 단추 하나
    /// 인쇄 · 사진 저장 · 메시지 · 링크 복사는 시스템 공유 창에서 고른다.
    private var plainActions: some View {
        VStack(spacing: 4) {
            Button {
                shareDoorSign()
            } label: {
                Text("Print or Send Door Sign")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.bell)
                    .foregroundStyle(Color.onBell)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if NFCWriter.isAvailable {
                Button {
                    if let url = locationData.toAppClipURL() { nfcWriter.write(url) }
                } label: {
                    Text("Write to NFC Card")
                        .font(.body)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
    }

    private func shareDoorSign() {
        guard let image = renderDoorSign(), let url = locationData.toAppClipURL() else { return }
        let activityVC = UIActivityViewController(activityItems: [image, url], applicationActivities: nil)
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }
        var topVC = window.rootViewController
        while let presented = topVC?.presentedViewController { topVC = presented }
        // iPad 에서는 말풍선의 기준 자리가 있어야 한다
        if let view = topVC?.view {
            activityVC.popoverPresentationController?.sourceView = view
            activityVC.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        }
        topVC?.present(activityVC, animated: true)
    }

    // MARK: - Memo Section
    private var memoSection: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "note.text")
                .foregroundStyle(Color(DoorbellPalette.orange))
            Text(locationData.memo)
                .font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Share Options Section
    private var shareOptionsSection: some View {
        VStack(spacing: 12) {
            Text("Share This Doorbell")
                .font(.headline)

            // 버튼 그리드
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                // 문패 카드 이미지 저장
                ShareOptionButton(
                    icon: "square.and.arrow.down",
                    title: "Save Image",
                    color: .bell,
                    phase: savingToPhotos ? .loading : savedToPhotos ? .done : .idle
                ) {
                    saveDoorSign()
                }
                // 사진에 저장하지 못하면 살짝 흔든다
                .leeoShake(trigger: photoSaveFailed, when: photoSaveFailed)

                // 문패 카드 + 링크 공유
                ShareOptionButton(
                    icon: "square.and.arrow.up",
                    title: "Share",
                    color: .ready
                ) {
                    shareDoorSign()
                }

                // 문패 인쇄
                ShareOptionButton(
                    icon: "printer",
                    title: "Print Sign",
                    color: .purple
                ) {
                    printDoorSign()
                }
            }

            if NFCWriter.isAvailable {
                Button {
                    if let url = locationData.toAppClipURL() { nfcWriter.write(url) }
                } label: {
                    Label("Write to NFC Card", systemImage: "wave.3.right")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(DoorbellPalette.orange))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            Button {
                copyURL()
            } label: {
                Label(copiedURL ? String(localized: "Link Copied") : String(localized: "Copy Link"),
                      systemImage: copiedURL ? "checkmark" : "link")
                    .font(.body)
            }
            .padding(.top, 4)

            if savedToPhotos {
                Text("Saved to Photos")
                    .font(.body)
                    .foregroundStyle(Color.ready)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Usage Guide Section
    private var usageGuideSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("How to Use", systemImage: "info.circle")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                GuideRow(number: 1, text: "Print the door sign and stick it on your door")
                GuideRow(number: 2, text: "A visitor scans the QR with their iPhone camera")
                GuideRow(number: 3, text: "The App Clip opens so they can ring")
                GuideRow(number: 4, text: "Reply right from the notification")
            }

            Divider()

            Text("Put it on an NFC card and an iPhone only needs to touch it to open the ring screen")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Actions
    private func copyURL() {
        guard let url = locationData.toAppClipURL() else { return }
        UIPasteboard.general.string = url.absoluteString

        withAnimation { copiedURL = true }

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { copiedURL = false }
        }
    }

    // MARK: - Door Sign (문에 붙이는 안내문)
    private func renderDoorSign() -> UIImage? {
        DoorSignView.image(for: locationData)
    }

    private func saveDoorSign() {
        guard let image = renderDoorSign() else { return }
        savingToPhotos = true
        Task {
            // 정말 저장된 뒤에만 저장됐다고 말한다 (사진 권한을 거절하면 저장되지 않는다)
            do {
                try await PHPhotoLibrary.shared().performChanges { @Sendable in
                    _ = PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
            } catch {
                savingToPhotos = false
                photoSaveFailed = true
                return
            }
            savingToPhotos = false
            withAnimation { savedToPhotos = true }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            try? await Task.sleep(for: .seconds(2))
            withAnimation { savedToPhotos = false }
        }
    }

    private func printDoorSign() {
        guard let image = renderDoorSign() else { return }

        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .photo
        printInfo.jobName = locationData.name.isEmpty ? String(localized: "Door Sign") : locationData.name

        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = image
        controller.present(animated: true)
    }

}

// MARK: - Doorbell Plate
/// QR이 든 초인종 패널. 화면과 인쇄용 문패가 같이 쓴다.
struct DoorbellPlate: View {
    let locationData: LocationData
    let qrImage: UIImage?
    var qrSize: CGFloat = 232

    private let shape = RoundedRectangle(cornerRadius: 46, style: .continuous)

    var body: some View {
        VStack(spacing: 18) {
            // 스피커 틈
            VStack(spacing: 7) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule()
                        .fill(Color(DoorbellPalette.ink))
                        .frame(width: 58, height: 8)
                }
            }

            Group {
                if let qrImage {
                    Image(uiImage: qrImage)
                        .interpolation(.high)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(width: qrSize, height: qrSize)

            if !locationData.name.isEmpty || !locationData.ownerName.isEmpty {
                VStack(spacing: 3) {
                    if !locationData.name.isEmpty {
                        Text(locationData.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color(DoorbellPalette.ink))
                    }
                    if !locationData.ownerName.isEmpty {
                        Text(locationData.ownerName)
                            .font(.body)
                            .foregroundStyle(Color(DoorbellPalette.ink).opacity(0.6))
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: qrSize)
            }
        }
        .padding(.top, 28)
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
        .background(Color(DoorbellPalette.cream), in: shape)
        // 아이콘처럼 아래로 살짝 보이는 두께
        .background(shape.fill(Color(DoorbellPalette.orangeShade)).offset(y: 7))
    }
}

// MARK: - Door Sign View
/// 인쇄해서 문에 붙이는 안내문. ImageRenderer로 이미지로 만든다.
struct DoorSignView: View {
    let locationData: LocationData
    let qrImage: UIImage

    /// 공유 · 저장 · 인쇄에 쓰는 카드 한 장
    @MainActor
    static func image(for locationData: LocationData) -> UIImage? {
        guard let qrImage = QRGenerator.shared.generateLocationQR(location: locationData, size: 900) else {
            return nil
        }
        let renderer = ImageRenderer(content: DoorSignView(locationData: locationData, qrImage: qrImage))
        renderer.scale = 3
        return renderer.uiImage
    }

    var body: some View {
        VStack(spacing: 30) {
            Text("Ding-dong")
                .font(.system(size: 60, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)

            DoorbellPlate(locationData: locationData, qrImage: qrImage, qrSize: 260)

            Text("Scan the QR with your iPhone camera\nand tap to ring")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 44)
        .frame(width: 420)
        .background(Color(DoorbellPalette.orange))
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Share Option Button
struct ShareOptionButton: View {
    let icon: String
    let title: LocalizedStringKey
    let color: Color
    /// 기다리는 일이 있는 단추만 준다 — 도는 표시, 끝나면 체크
    var phase: LeeoButtonPhase = .idle
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    // 그림이 바뀌어도 자리 크기는 그대로
                    Image(systemName: icon).hidden()
                    LeeoPhaseIcon(phase, idle: icon)
                }
                .font(.title2)
                .foregroundStyle(color)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Guide Row
struct GuideRow: View {
    let number: Int
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(Color.onBell)
                .frame(width: 20, height: 20)
                .background(Color.bell)
                .clipShape(Circle())

            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    QRDetailView(locationData: LocationData(
        name: "스타벅스 강남역점",
        memo: "2층 창가 자리"
    ))
}
