//
//  QRDetailView.swift
//  FindMe
//
//  QR 코드 상세 보기 + 공유
//

import SwiftUI

struct QRDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let locationData: LocationData

    @State private var copiedURL = false
    @State private var savedToPhotos = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // QR 코드
                    qrCodeSection

                    // 메모 정보
                    locationInfoSection

                    // 공유 옵션
                    shareOptionsSection

                    // 사용 안내
                    usageGuideSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("QR 코드")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    // MARK: - QR Code Section
    private var qrCodeSection: some View {
        VStack(spacing: 16) {
            // QR 코드
            LocationQRView(location: locationData, size: 250)
                .padding(24)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .shadow(color: .black.opacity(0.1), radius: 10)

            // URL
            if let url = locationData.toAppClipURL() {
                HStack {
                    Text(url.absoluteString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Button {
                        copyURL()
                    } label: {
                        Image(systemName: copiedURL ? "checkmark" : "doc.on.doc")
                            .foregroundStyle(copiedURL ? .green : .blue)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(.systemGray6))
                .clipShape(Capsule())
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Location Info Section
    private var locationInfoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !locationData.name.isEmpty {
                HStack {
                    Image(systemName: "text.bubble.fill")
                        .foregroundStyle(.blue)
                    Text(locationData.name)
                        .font(.headline)
                }
            }

            if !locationData.memo.isEmpty {
                HStack(alignment: .top) {
                    Image(systemName: "note.text")
                        .foregroundStyle(.orange)
                    Text(locationData.memo)
                        .font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Share Options Section
    private var shareOptionsSection: some View {
        VStack(spacing: 12) {
            Text("공유하기")
                .font(.headline)

            // 버튼 그리드
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                // QR 이미지 저장
                ShareOptionButton(
                    icon: "square.and.arrow.down",
                    title: "이미지 저장",
                    color: .blue
                ) {
                    saveQRImage()
                }

                // 공유
                ShareOptionButton(
                    icon: "square.and.arrow.up",
                    title: "공유",
                    color: .green
                ) {
                    shareQR()
                }

                // 문에 붙일 문패 이미지 저장
                ShareOptionButton(
                    icon: "door.left.hand.closed",
                    title: "문패 저장",
                    color: .orange
                ) {
                    saveDoorSign()
                }

                // 문패 인쇄
                ShareOptionButton(
                    icon: "printer",
                    title: "문패 인쇄",
                    color: .purple
                ) {
                    printDoorSign()
                }
            }

            if savedToPhotos {
                Text("사진에 저장되었습니다")
                    .font(.body)
                    .foregroundStyle(.green)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Usage Guide Section
    private var usageGuideSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("사용 방법", systemImage: "info.circle")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                GuideRow(number: 1, text: "문패를 인쇄해서 문 앞에 붙이세요")
                GuideRow(number: 2, text: "방문자가 iPhone 카메라로 QR을 스캔하면")
                GuideRow(number: 3, text: "App Clip이 열리고 띵똥을 누를 수 있어요")
                GuideRow(number: 4, text: "알림이 오면 바로 답장할 수 있어요")
            }

            Divider()

            Text("명함에 인쇄하면 영구적으로 사용할 수 있어요")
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

    private func saveQRImage() {
        if let image = QRGenerator.shared.generateLocationQR(location: locationData, size: 600) {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)

            withAnimation { savedToPhotos = true }

            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)

            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation { savedToPhotos = false }
            }
        }
    }

    // MARK: - Door Sign (문에 붙이는 안내문)
    private func renderDoorSign() -> UIImage? {
        guard let qrImage = QRGenerator.shared.generateLocationQR(location: locationData, size: 900) else {
            return nil
        }
        let renderer = ImageRenderer(content: DoorSignView(locationData: locationData, qrImage: qrImage))
        renderer.scale = 3
        return renderer.uiImage
    }

    private func saveDoorSign() {
        guard let image = renderDoorSign() else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)

        withAnimation { savedToPhotos = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { savedToPhotos = false }
        }
    }

    private func printDoorSign() {
        guard let image = renderDoorSign() else { return }

        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .photo
        printInfo.jobName = locationData.name.isEmpty ? "초인종 문패" : locationData.name

        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = image
        controller.present(animated: true)
    }

    private func shareQR() {
        guard let image = QRGenerator.shared.generateLocationQR(location: locationData, size: 600),
              let url = locationData.toAppClipURL() else { return }

        let text = """
        메모를 확인하세요!

        \(locationData.name.isEmpty ? "메모" : locationData.name)
        \(locationData.memo.isEmpty ? "" : "메모: \(locationData.memo)")

        \(url.absoluteString)
        """

        let activityVC = UIActivityViewController(
            activityItems: [text, image],
            applicationActivities: nil
        )

        // iPad 지원
        activityVC.popoverPresentationController?.sourceView = UIView()

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            // Sheet에서 present 할 때는 최상위 VC를 찾아야 함
            var topVC = window.rootViewController
            while let presented = topVC?.presentedViewController {
                topVC = presented
            }
            topVC?.present(activityVC, animated: true)
        }
    }
}

// MARK: - Door Sign View
/// 인쇄해서 문에 붙이는 안내문. ImageRenderer로 이미지로 만든다.
struct DoorSignView: View {
    let locationData: LocationData
    let qrImage: UIImage

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bell.fill")
                .font(.system(size: 44))
                .foregroundStyle(.blue)

            Text("띵똥")
                .font(.system(size: 52, weight: .heavy))
                .foregroundStyle(.black)

            if !locationData.name.isEmpty {
                Text(locationData.name)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
            }

            Image(uiImage: qrImage)
                .resizable()
                .scaledToFit()
                .frame(width: 260, height: 260)
                .clipShape(Circle())

            Text("iPhone 카메라로 스캔하면\n초인종이 울립니다")
                .font(.title3.weight(.medium))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)

            if !locationData.ownerName.isEmpty {
                Text(locationData.ownerName)
                    .font(.body)
                    .foregroundStyle(.gray)
            }
        }
        .padding(36)
        .frame(width: 400)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Share Option Button
struct ShareOptionButton: View {
    let icon: String
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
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
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.blue)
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
