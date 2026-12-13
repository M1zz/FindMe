//
//  NotificationService.swift
//  FindMe
//
//  알림 전송 서비스 (App Clip + 메인 앱 공유)
//  CloudKit Server-to-Server Key 인증으로 공용 DB에 레코드 저장
//

import Foundation
import CryptoKit

enum RingError: LocalizedError {
    case missingOwner
    case badResponse
    case server(status: Int)
    case rejected(code: String)

    var errorDescription: String? {
        switch self {
        case .missingOwner: return String(localized: "This QR doesn't say whose doorbell it is.")
        case .badResponse: return String(localized: "Couldn't read the server's response.")
        case .server(let status): return "CloudKit API error: \(status)"
        case .rejected(let code): return "CloudKit rejected: \(code)"
        }
    }
}

struct NotificationService {

    private static let recordType = "ViewNotification"

    /// 답장 레코드의 ownerID. 방문자가 앱 사용자면 "reply-<방문자 ID>"가 되어
    /// 그 사람의 답장 구독에 걸리고(푸시), 아니면 누구의 구독에도 걸리지 않는 "reply".
    static let replyOwnerID = "reply"

    static func replyOwnerID(forVisitor visitorID: String) -> String {
        "reply-\(visitorID)"
    }

    /// 호출 레코드 이름에 붙여 둔 방문자 ID ("<UUID>~<방문자 ID>"). App Clip 호출에는 없다.
    static func visitorID(fromRing ringID: String) -> String? {
        let parts = ringID.split(separator: "~")
        return parts.count == 2 ? String(parts[1]) : nil
    }

    /// 호출 레코드 이름 → 그 호출에 대한 답장 레코드 이름
    static func replyRecordName(forRing ringID: String) -> String {
        "reply-\(ringID)"
    }



    // EC Private Key (DER format, base64 encoded)
    private static let privateKeyBase64 = "MHcCAQEEIM8NjqwL5q8DkD6T6BivterW+AULt24r7xoy/5zgmnVaoAoGCCqGSM49AwEHoUQDQgAEGpZUe/W9ir6aqnbpgY0anf+HmepjjeEla81XjZacEHMjlMTG1FT5kocZ8Mkv1ae41fbFPuSlB9WPY74U6sqtLg=="

    private static let containerID = "iCloud.com.leeo.FindMe"

    // CloudKit Server-to-Server Key ID — 같은 키라도 환경마다 따로 등록하고 ID도 다르게 나온다.
    // 개발용 ID로 운영에 보내면 401(AUTHENTICATION_FAILED)로 띵똥이 전부 실패한다.
    #if DEBUG
    private static let environment = "development"
    private static let keyID = "a0f254028114af9b3598da0c512c2acf16374137420190552c2b55f054659329"
    #else
    private static let environment = "production"
    private static let keyID = "5bb70bd29bae42120cef7bec37ed21c8d9cffb941b56bca449ffc9d1645b3324"
    #endif

    /// 띵똥: 소유자에게 알림 전송 (CloudKit Web Services API로 ViewNotification 레코드 생성)
    /// - Returns: 생성된 호출 레코드 이름. 답장을 조회할 때 쓴다.
    @discardableResult
    static func notifyOwner(
        ownerID: String,
        locationName: String,
        viewerName: String = "",
        replyTo visitorID: String? = nil,
        recordPrefix: String = ""
    ) async throws -> String {
        guard !ownerID.isEmpty else { throw RingError.missingOwner }

        // 앱에서 누른 호출은 답장 푸시를 받을 수 있게 방문자 ID를 레코드 이름에 실어 보낸다
        var ringID = recordPrefix + UUID().uuidString
        if let visitorID, !visitorID.isEmpty { ringID += "~\(visitorID)" }
        let timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        let trimmedName = viewerName.trimmingCharacters(in: .whitespacesAndNewlines)
        // 푸시 문구("방문자: %@")에 그대로 들어가므로 비워 두지 않는다
        let visitor = trimmedName.isEmpty ? LocationData.anonymousVisitor : String(trimmedName.prefix(30))

        let body: [String: Any] = [
            "operations": [[
                "operationType": "create",
                "record": [
                    "recordName": ringID,
                    "recordType": recordType,
                    "fields": [
                        "ownerID": ["value": ownerID],
                        "locationName": ["value": String(locationName.prefix(60))],
                        "viewerName": ["value": visitor],
                        "timestamp": ["value": timestamp, "type": "INT64"]
                    ]
                ]
            ]]
        ]

        let json = try await post(endpoint: "records/modify", body: body)

        // HTTP 200이어도 레코드 단위로 실패할 수 있다
        if let record = (json["records"] as? [[String: Any]])?.first,
           let code = record["serverErrorCode"] as? String {
            throw RingError.rejected(code: code)
        }
        return ringID
    }

    /// 호출에 대한 주인의 답장 조회. 아직 답장이 없으면 nil.
    static func fetchReply(ringID: String) async throws -> RingReply? {
        let body: [String: Any] = [
            "records": [["recordName": replyRecordName(forRing: ringID)]]
        ]
        let json = try await post(endpoint: "records/lookup", body: body)

        guard let record = (json["records"] as? [[String: Any]])?.first,
              record["serverErrorCode"] == nil,
              let fields = record["fields"] as? [String: Any],
              let value = (fields["locationName"] as? [String: Any])?["value"] as? String else {
            return nil
        }
        // 답장 푸시 본문에 그대로 쓰이도록 문구로 저장한다 (예전 형식은 코드값)
        return RingReply.matching(value)
    }

    // MARK: - Request

    private static func post(endpoint: String, body: [String: Any]) async throws -> [String: Any] {
        let subpath = "/database/1/\(containerID)/\(environment)/public/\(endpoint)"
        guard let url = URL(string: "https://api.apple-cloudkit.com\(subpath)") else {
            throw RingError.badResponse
        }

        let bodyData = try JSONSerialization.data(withJSONObject: body)

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime]
        let dateString = dateFormatter.string(from: Date())

        let signature = try signRequest(date: dateString, body: bodyData, subpath: subpath)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = bodyData
        // 문 앞에서 기다리는 사람이 있으므로 오래 붙잡지 않는다
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(keyID, forHTTPHeaderField: "X-Apple-CloudKit-Request-KeyID")
        request.setValue(dateString, forHTTPHeaderField: "X-Apple-CloudKit-Request-ISO8601Date")
        request.setValue(signature, forHTTPHeaderField: "X-Apple-CloudKit-Request-SignatureV1")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw RingError.badResponse
        }
        guard httpResponse.statusCode == 200 else {
            #if DEBUG
            print("[RING] ❌ \(endpoint) 상태 코드 \(httpResponse.statusCode): \(String(data: data, encoding: .utf8) ?? "")")
            #endif
            throw RingError.server(status: httpResponse.statusCode)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RingError.badResponse
        }
        return json
    }

    /// CloudKit S2S 요청 서명 생성
    /// 서명 대상: "[ISO8601 날짜]:[Base64(SHA256(본문))]:[URL subpath]"
    private static func signRequest(date: String, body: Data, subpath: String) throws -> String {
        let bodyHashBase64 = Data(SHA256.hash(data: body)).base64EncodedString()
        let message = "\(date):\(bodyHashBase64):\(subpath)"

        guard let keyData = Data(base64Encoded: privateKeyBase64) else {
            throw NSError(domain: "NotificationService", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Private key decoding failed"])
        }
        let privateKey = try P256.Signing.PrivateKey(derRepresentation: keyData)
        let signature = try privateKey.signature(for: Data(message.utf8))
        return signature.derRepresentation.base64EncodedString()
    }
}
