//
//  RingSpotlight.swift
//  FindMe
//
//  아이폰 검색에서 방문자 이름으로 호출 기록을 찾는다. 기기 안에서만 색인한다. 무료.
//

import CoreSpotlight
import UniformTypeIdentifiers

enum RingSpotlight {
    private static let domain = "ring"
    /// 방문자 이름이 든 개인 정보라, 폰이 잠긴 동안에는 읽히지 않게 둔다.
    private static let searchIndex = CSSearchableIndex(name: "rings", protectionClass: .complete)

    /// 이름을 남긴 호출만 찾을 수 있다. 익명은 찾을 이름이 없다.
    static func items(for rings: [ViewNotification]) -> [CSSearchableItem] {
        rings.filter { !$0.isAnonymous }.map { ring in
            let attributes = CSSearchableItemAttributeSet(contentType: .text)
            attributes.title = ring.viewerName
            attributes.contentDescription = [
                ring.locationName,
                ring.viewedAt.formatted(date: .abbreviated, time: .shortened)
            ].joined(separator: " · ")
            attributes.contentCreationDate = ring.viewedAt
            return CSSearchableItem(uniqueIdentifier: ring.id.uuidString, domainIdentifier: domain, attributeSet: attributes)
        }
    }

    /// 앞의 맞추기가 끝난 뒤에 다음 것을 한다. 겹치면 방금 지운 기록이 되살아날 수 있다.
    @MainActor private static var last: Task<Void, Never>?

    /// 색인을 지금 기록과 똑같이 맞춘다. 지운 기록은 검색에서도 사라진다.
    @MainActor static func update(_ rings: [ViewNotification]) {
        let items = items(for: rings)
        last = Task { [last] in
            await last?.value
            try? await searchIndex.deleteSearchableItems(withDomainIdentifiers: [domain])
            if !items.isEmpty { try? await searchIndex.indexSearchableItems(items) }
        }
    }
}
