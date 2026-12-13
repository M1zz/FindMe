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
        session.alertMessage = String(localized: "Hold the NFC card near the top of your iPhone")
        session.begin()
        self.session = session
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first, let message else { return }

        session.connect(to: tag) { error in
            guard error == nil else {
                session.invalidate(errorMessage: String(localized: "Couldn't read the card. Hold it near your iPhone again."))
                return
            }

            tag.queryNDEFStatus { status, capacity, _ in
                switch status {
                case .readWrite where message.length <= capacity:
                    tag.writeNDEF(message) { error in
                        if error == nil {
                            session.alertMessage = String(localized: "Saved to the card")
                            session.invalidate()
                        } else {
                            session.invalidate(errorMessage: String(localized: "Couldn't write to the card. Hold it near your iPhone again."))
                        }
                    }
                case .readWrite:
                    session.invalidate(errorMessage: String(localized: "The card is too small. Shorten the note or use a larger card."))
                case .readOnly:
                    session.invalidate(errorMessage: String(localized: "This card is locked, so it can't be written to."))
                default:
                    session.invalidate(errorMessage: String(localized: "This card can't be written to."))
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
