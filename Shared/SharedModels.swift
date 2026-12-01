//
//  SharedModels.swift
//  FindMe
//
//  메인 앱과 App Clip이 공유하는 모델
//

import Foundation
import SwiftUI

// MARK: - Location Data (QR에 담기는 데이터)
struct LocationData: Codable, Equatable {
    var name: String
    var memo: String
    var ownerName: String       // 멘토 이름
    var ownerID: String         // CloudKit 알림용 소유자 ID

    init(
        name: String = "",
        memo: String = "",
        ownerName: String = "",
        ownerID: String = ""
    ) {
        self.name = name
        self.memo = memo
        self.ownerName = ownerName
        self.ownerID = ownerID
    }

    var isValid: Bool {
        !name.isEmpty || !memo.isEmpty
    }

    /// 이름 없이 띵똥을 눌렀을 때 주인에게 전달되는 방문자 이름
    static let anonymousVisitor = "익명"

    /// 호출(띵똥)이 가능한 QR인지
    var canRing: Bool {
        !ownerID.isEmpty
    }

    // MARK: - URL 생성 (App Clip용)

    /// App Clip URL 생성
    /// 형식: https://m1zz.github.io/FindMe/l?owner=김멘토&memo=메모&name=제목&oid=xxx
    func toAppClipURL(baseURL: String = "https://m1zz.github.io/FindMe/l") -> URL? {
        var components = URLComponents(string: baseURL)
        components?.queryItems = [
            URLQueryItem(name: "owner", value: ownerName),
            URLQueryItem(name: "memo", value: memo),
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "oid", value: ownerID)
        ]
        return components?.url
    }

    // MARK: - URL 파싱 (App Clip에서 사용)

    /// URL에서 LocationData 파싱
    static func fromURL(_ url: URL) -> LocationData? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
              let queryItems = components.queryItems else {
            return nil
        }

        var data = LocationData()

        for item in queryItems {
            switch item.name {
            case "name":
                data.name = item.value ?? ""
            case "memo":
                data.memo = item.value ?? ""
            case "owner":
                data.ownerName = item.value ?? ""
            case "oid":
                data.ownerID = item.value ?? ""
            default:
                break
            }
        }

        return data.isValid ? data : nil
    }
}

// MARK: - Ring Reply (주인이 방문자에게 보내는 답장)
enum RingReply: String, CaseIterable, Codable {
    case available
    case busy
    case later30
    case coming
    case leave

    var text: String {
        switch self {
        case .available: return "연락 가능해요"
        case .busy: return "지금 바빠요"
        case .later30: return "30분 후에 가능해요"
        case .coming: return "지금 나갈게요"
        case .leave: return "문 앞에 두고 가세요"
        }
    }

    /// 알림을 길게 눌렀을 때 바로 고를 수 있는 답장 (시스템이 4개까지 보여 준다)
    static let quickReplies: [RingReply] = [.available, .busy, .later30, .coming]
}

// MARK: - Saved Location (메인 앱에서 저장)
struct SavedLocation: Codable, Identifiable, Equatable {
    let id: UUID
    var data: LocationData
    var createdAt: Date
    var updatedAt: Date
    var isFavorite: Bool

    init(
        id: UUID = UUID(),
        data: LocationData,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isFavorite: Bool = false
    ) {
        self.id = id
        self.data = data
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isFavorite = isFavorite
    }
}

// MARK: - Visited Doorbell (내가 눌렀던 남의 초인종)
struct VisitedDoorbell: Codable, Identifiable, Equatable {
    let id: UUID
    var data: LocationData
    var lastRungAt: Date
    var ringCount: Int
    /// 마지막 호출의 레코드 이름 (답장 조회용)
    var lastRingID: String?
    /// 마지막 호출에 받은 답장 (RingReply rawValue)
    var lastReply: String?

    init(
        id: UUID = UUID(),
        data: LocationData,
        lastRungAt: Date = Date(),
        ringCount: Int = 1,
        lastRingID: String? = nil,
        lastReply: String? = nil
    ) {
        self.id = id
        self.data = data
        self.lastRungAt = lastRungAt
        self.ringCount = ringCount
        self.lastRingID = lastRingID
        self.lastReply = lastReply
    }

    var receivedReply: RingReply? {
        lastReply.flatMap(RingReply.init(rawValue:))
    }
}

/// 띵똥 누르기 화면을 띄울 대상 (QR 스캔으로 들어왔거나, 기록에서 다시 누르기)
struct RingTarget: Identifiable, Equatable {
    let id = UUID()
    let data: LocationData
}

// MARK: - App Settings
struct AppSettings: Codable {
    var showMemoOnQR: Bool
    var qrSize: QRSize

    init(
        showMemoOnQR: Bool = true,
        qrSize: QRSize = .medium
    ) {
        self.showMemoOnQR = showMemoOnQR
        self.qrSize = qrSize
    }
}

enum QRSize: String, Codable, CaseIterable {
    case small = "small"
    case medium = "medium"
    case large = "large"

    var displayName: String {
        switch self {
        case .small: return "작게"
        case .medium: return "보통"
        case .large: return "크게"
        }
    }

    var points: CGFloat {
        switch self {
        case .small: return 150
        case .medium: return 200
        case .large: return 280
        }
    }
}
