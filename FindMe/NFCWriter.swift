//
//  NFCWriter.swift
//  FindMe
//
//  초인종 링크를 NFC 카드에 써 넣는다.
//  카드에 iPhone을 대면 QR을 찍은 것과 같은 띵똥 화면이 열린다.
//

import CoreNFC

final class NFCWriter: NSObject, NFCNDEFReaderSessionDelegate {
    /// NFC를 쓸 수 있는 기기인지 (시뮬레이터 · iPad는 아니다)
    static var isAvailable: Bool { NFCNDEFReaderSession.readingAvailable }

    private var session: NFCNDEFReaderSession?
    private var message: NFCNDEFMessage?

    func write(_ url: URL) {
        guard let payload = NFCNDEFPayload.wellKnownTypeURIPayload(url: url) else { return }
        message = NFCNDEFMessage(records: [payload])

        let session = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: false)
        session.alertMessage = "NFC 카드를 iPhone 윗부분에 대 주세요"
        session.begin()
        self.session = session
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first, let message else { return }

        session.connect(to: tag) { error in
            guard error == nil else {
                session.invalidate(errorMessage: "카드를 읽지 못했어요. 다시 대 주세요")
                return
            }

            tag.queryNDEFStatus { status, capacity, _ in
                switch status {
                case .readWrite where message.length <= capacity:
                    tag.writeNDEF(message) { error in
                        if error == nil {
                            session.alertMessage = "카드에 넣었어요"
                            session.invalidate()
                        } else {
                            session.invalidate(errorMessage: "쓰지 못했어요. 다시 대 주세요")
                        }
                    }
                case .readWrite:
                    session.invalidate(errorMessage: "카드 용량이 모자라요. 메모를 줄이거나 더 큰 카드를 써 주세요")
                case .readOnly:
                    session.invalidate(errorMessage: "잠긴 카드라 쓸 수 없어요")
                default:
                    session.invalidate(errorMessage: "이 카드에는 쓸 수 없어요")
                }
            }
        }
    }

    // 쓰기만 하므로 읽은 내용은 쓰지 않는다 (프로토콜 필수 메서드)
    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        self.session = nil
    }
}
