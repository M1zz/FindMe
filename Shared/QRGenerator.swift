//
//  QRGenerator.swift
//  FindMe
//
//  QR 코드 생성 (메인 앱 + App Clip 공유)
//

import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

class QRGenerator {
    static let shared = QRGenerator()
    
    private let context = CIContext()
    
    // MARK: - Generate QR Code
    func generateQRCode(from string: String, size: CGFloat = 200) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "H"  // 높은 오류 복구율
        
        guard let ciImage = filter.outputImage else { return nil }
        
        let scale = size / ciImage.extent.width
        let scaledImage = ciImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }
        
        return UIImage(cgImage: cgImage)
    }
    
    // MARK: - Generate Styled QR
    func generateStyledQRCode(
        from string: String,
        size: CGFloat = 200,
        foregroundColor: UIColor = .black,
        backgroundColor: UIColor = .white
    ) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "H"
        
        guard let ciImage = filter.outputImage else { return nil }
        
        // 색상 필터
        let colorFilter = CIFilter.falseColor()
        colorFilter.inputImage = ciImage
        colorFilter.color0 = CIColor(color: foregroundColor)
        colorFilter.color1 = CIColor(color: backgroundColor)
        
        guard let coloredImage = colorFilter.outputImage else { return nil }
        
        let scale = size / coloredImage.extent.width
        let scaledImage = coloredImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }
        
        return UIImage(cgImage: cgImage)
    }
    
    // MARK: - Doorbell QR
    /// 앱 아이콘과 같은 말투의 QR — 크림 바탕, 짙은 갈색 둥근 점, 가운데 초인종 버튼.
    /// 어두운 점을 밝은 바탕에 그려 카메라가 가장 잘 읽는 방향을 지킨다.
    func generateDoorbellQR(from string: String, size: CGFloat = 200) -> UIImage? {
        guard let modules = moduleMatrix(for: string) else { return nil }
        let count = modules.count
        let quiet: CGFloat = 4                       // 둘레 여백 (모듈 수, 규격이 정한 최소)
        let cell = size / (CGFloat(count) + quiet * 2)
        let origin = quiet * cell
        let codeWidth = CGFloat(count) * cell
        let center = CGPoint(x: size / 2, y: size / 2)
        let buttonRadius = codeWidth * 0.115         // 가운데 초인종 버튼
        let clearRadius = buttonRadius + cell * 1.2  // 버튼 둘레에 점을 비우는 범위

        func isEye(_ row: Int, _ col: Int) -> Bool {
            (row < 7 && col < 7) || (row < 7 && col >= count - 7) || (row >= count - 7 && col < 7)
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.image { ctx in
            let gc = ctx.cgContext
            DoorbellPalette.cream.setFill()
            gc.fill(CGRect(x: 0, y: 0, width: size, height: size))

            // 칸 — 꽉 채워 그리되, 이웃이 없는 모서리만 둥글린다.
            // 떨어진 점으로 그리면 예쁘지만 작게 보일 때 카메라가 못 읽는다.
            DoorbellPalette.ink.setFill()
            func isDark(_ row: Int, _ col: Int) -> Bool {
                guard row >= 0, col >= 0, row < count, col < count, !isEye(row, col) else { return false }
                let dx = origin + (CGFloat(col) + 0.5) * cell - center.x
                let dy = origin + (CGFloat(row) + 0.5) * cell - center.y
                return modules[row][col] && hypot(dx, dy) >= clearRadius
            }
            let radius = cell * 0.5
            let path = UIBezierPath()
            for row in 0..<count {
                for col in 0..<count where isDark(row, col) {
                    let up = isDark(row - 1, col), down = isDark(row + 1, col)
                    let left = isDark(row, col - 1), right = isDark(row, col + 1)
                    var corners: UIRectCorner = []
                    if !up && !left { corners.insert(.topLeft) }
                    if !up && !right { corners.insert(.topRight) }
                    if !down && !left { corners.insert(.bottomLeft) }
                    if !down && !right { corners.insert(.bottomRight) }
                    // 이웃 칸과 틈이 보이지 않게 살짝 겹친다
                    let rect = CGRect(x: origin + CGFloat(col) * cell, y: origin + CGFloat(row) * cell,
                                      width: cell, height: cell).insetBy(dx: -0.15, dy: -0.15)
                    path.append(UIBezierPath(roundedRect: rect, byRoundingCorners: corners,
                                             cornerRadii: CGSize(width: radius, height: radius)))
                }
            }
            path.fill()

            // 세 모서리의 눈 — 둥근 고리 안에 둥근 알
            for (row, col) in [(0, 0), (0, count - 7), (count - 7, 0)] {
                let outer = CGRect(x: origin + CGFloat(col) * cell, y: origin + CGFloat(row) * cell,
                                   width: cell * 7, height: cell * 7)
                let ring = UIBezierPath(roundedRect: outer, cornerRadius: cell * 2.2)
                ring.append(UIBezierPath(roundedRect: outer.insetBy(dx: cell, dy: cell), cornerRadius: cell * 1.3))
                ring.usesEvenOddFillRule = true
                ring.fill()
                UIBezierPath(roundedRect: outer.insetBy(dx: cell * 2, dy: cell * 2), cornerRadius: cell * 0.95).fill()
            }

            // 가운데 초인종 버튼 (아이콘의 그 버튼)
            func disc(_ radius: CGFloat, _ color: UIColor) {
                color.setFill()
                gc.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius,
                                          width: radius * 2, height: radius * 2))
            }
            disc(buttonRadius, DoorbellPalette.ink)
            disc(buttonRadius * 0.7, DoorbellPalette.orange)
            disc(buttonRadius * 0.27, DoorbellPalette.cream)
        }
    }

    /// QR의 모듈 배열 (true = 어두운 칸). 여백은 잘라 낸다.
    private func moduleMatrix(for string: String) -> [[Bool]]? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        // 가운데 버튼이 가리는 만큼만 복구하면 되므로 Q — H보다 점이 굵어져 멀리서도 잘 읽힌다
        filter.correctionLevel = "Q"
        guard let output = filter.outputImage else { return nil }

        let extent = output.extent.integral
        let width = Int(extent.width), height = Int(extent.height)
        guard width > 0, height > 0 else { return nil }
        var bitmap = [UInt8](repeating: 0, count: width * height * 4)
        context.render(output, toBitmap: &bitmap, rowBytes: width * 4, bounds: extent,
                       format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())

        var grid = (0..<height).map { row in
            (0..<width).map { col in bitmap[(row * width + col) * 4] < 128 }
        }

        // 여백 잘라 내기
        let rows = grid.indices.filter { grid[$0].contains(true) }
        let cols = (0..<width).filter { col in grid.contains { $0[col] } }
        guard let top = rows.first, let bottom = rows.last,
              let left = cols.first, let right = cols.last,
              bottom - top == right - left else { return nil }
        grid = grid[top...bottom].map { Array($0[left...right]) }

        // 비트맵의 위아래 방향은 믿지 않고, 눈이 없는 모서리가 오른쪽 아래에 오게 맞춘다
        let count = grid.count
        let topRightIsEye = (0..<7).allSatisfy { grid[0][count - 1 - $0] }
        if !topRightIsEye { grid.reverse() }
        return grid
    }

    // MARK: - Generate Location QR
    func generateLocationQR(location: LocationData, size: CGFloat = 200) -> UIImage? {
        guard let url = location.toAppClipURL() else { return nil }
        return generateDoorbellQR(from: url.absoluteString, size: size)
    }
}

// MARK: - Doorbell Palette (앱 아이콘의 세 가지 색)
enum DoorbellPalette {
    static let orange = UIColor(red: 1.0, green: 0.478, blue: 0.102, alpha: 1)
    static let orangeShade = UIColor(red: 0.80, green: 0.337, blue: 0.047, alpha: 1)
    static let cream = UIColor(red: 1.0, green: 0.957, blue: 0.894, alpha: 1)
    static let ink = UIColor(red: 0.231, green: 0.125, blue: 0.063, alpha: 1)
}

// MARK: - QR Code View
struct QRCodeView: View {
    let content: String
    let size: CGFloat
    let foregroundColor: Color
    let backgroundColor: Color
    
    @State private var qrImage: UIImage?
    
    init(
        content: String,
        size: CGFloat = 200,
        foregroundColor: Color = .black,
        backgroundColor: Color = .white
    ) {
        self.content = content
        self.size = size
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
    }
    
    var body: some View {
        Group {
            if let image = qrImage {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else {
                ProgressView()
                    .frame(width: size, height: size)
            }
        }
        .onAppear { generateQR() }
        .onChange(of: content) { _, _ in generateQR() }
    }
    
    private func generateQR() {
        qrImage = QRGenerator.shared.generateStyledQRCode(
            from: content,
            size: size * 3,
            foregroundColor: UIColor(foregroundColor),
            backgroundColor: UIColor(backgroundColor)
        )
    }
}
