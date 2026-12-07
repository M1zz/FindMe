//
//  DataManager.swift
//  FindMe
//
//  데이터 관리 (저장된 위치들)
//

import Foundation

@MainActor
class DataManager: ObservableObject {
    /// 앱과 Siri · 단축어가 같은 저장소를 쓴다
    static let shared = DataManager()

    @Published var savedLocations: [SavedLocation] = []
    @Published var currentLocation: LocationData?
    @Published var settings: AppSettings = AppSettings()
    /// 내가 눌렀던 남의 초인종 (최근 순)
    @Published var visitedDoorbells: [VisitedDoorbell] = []
    /// 지금 띵똥 누르기 화면으로 띄울 초인종
    @Published var ringTarget: RingTarget?
    
    private let savedLocationsKey = "savedLocations"
    private let settingsKey = "appSettings"
    private let visitedDoorbellsKey = "visitedDoorbells"
    
    init() {
        loadData()
    }
    
    // MARK: - Load / Save
    func loadData() {
        if let data = UserDefaults.standard.data(forKey: savedLocationsKey),
           let locations = try? JSONDecoder().decode([SavedLocation].self, from: data) {
            savedLocations = locations
        }
        
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = settings
        }

        if let data = UserDefaults.standard.data(forKey: visitedDoorbellsKey),
           let visits = try? JSONDecoder().decode([VisitedDoorbell].self, from: data) {
            visitedDoorbells = visits
        }
    }
    
    // MARK: - Visited Doorbells
    /// QR(유니버설 링크)로 앱이 열렸을 때 띵똥 누르기 화면을 띄운다
    func openDoorbell(from url: URL) {
        guard let data = LocationData.fromURL(url), data.canRing else { return }
        // 같은 링크가 두 경로로 중복 전달될 수 있다
        guard ringTarget?.data != data else { return }
        ringTarget = RingTarget(data: data)
    }

    /// 띵똥에 성공하면 기록에 남겨, 다음에는 스캔 없이 다시 누를 수 있게 한다
    func recordVisit(_ data: LocationData, ringID: String) {
        let now = Date()
        if let index = visitedDoorbells.firstIndex(where: {
            $0.data.ownerID == data.ownerID && $0.data.name == data.name
        }) {
            var visit = visitedDoorbells.remove(at: index)
            visit.data = data
            visit.lastRungAt = now
            visit.ringCount += 1
            visit.lastRingID = ringID
            visit.lastReply = nil
            visitedDoorbells.insert(visit, at: 0)
        } else {
            visitedDoorbells.insert(VisitedDoorbell(data: data, lastRungAt: now, lastRingID: ringID), at: 0)
        }

        if visitedDoorbells.count > 50 {
            visitedDoorbells = Array(visitedDoorbells.prefix(50))
        }
        saveVisitedDoorbells()
    }

    /// 누르기 화면을 닫은 뒤에 온 답장(예: 30분 후에 가능해요)도 기록에서 볼 수 있게 가져온다
    func refreshVisitReplies() async {
        let dayAgo = Date().addingTimeInterval(-24 * 60 * 60)
        let pending = visitedDoorbells.filter {
            $0.lastRingID != nil && $0.lastReply == nil && $0.lastRungAt > dayAgo
        }

        for visit in pending {
            guard let ringID = visit.lastRingID,
                  let reply = try? await NotificationService.fetchReply(ringID: ringID),
                  let index = visitedDoorbells.firstIndex(where: { $0.id == visit.id }),
                  visitedDoorbells[index].lastRingID == ringID else { continue }
            visitedDoorbells[index].lastReply = reply.rawValue
            saveVisitedDoorbells()
        }
    }

    func deleteVisit(_ visit: VisitedDoorbell) {
        visitedDoorbells.removeAll { $0.id == visit.id }
        saveVisitedDoorbells()
    }

    private func saveVisitedDoorbells() {
        if let data = try? JSONEncoder().encode(visitedDoorbells) {
            UserDefaults.standard.set(data, forKey: visitedDoorbellsKey)
        }
    }

    func saveData() {
        if let data = try? JSONEncoder().encode(savedLocations) {
            UserDefaults.standard.set(data, forKey: savedLocationsKey)
        }
        
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }
    
    // MARK: - Location Operations
    func saveLocation(_ locationData: LocationData) {
        let saved = SavedLocation(data: locationData)
        savedLocations.insert(saved, at: 0)
        
        // 최대 50개만 유지
        if savedLocations.count > 50 {
            savedLocations = Array(savedLocations.prefix(50))
        }
        
        saveData()
    }
    
    func updateLocation(_ location: SavedLocation) {
        if let index = savedLocations.firstIndex(where: { $0.id == location.id }) {
            savedLocations[index] = location
            saveData()
        }
    }
    
    func deleteLocation(_ location: SavedLocation) {
        savedLocations.removeAll { $0.id == location.id }
        saveData()
    }
    
    func toggleFavorite(_ location: SavedLocation) {
        if let index = savedLocations.firstIndex(where: { $0.id == location.id }) {
            savedLocations[index].isFavorite.toggle()
            saveData()
        }
    }
    
    // MARK: - Favorites
    var favoriteLocations: [SavedLocation] {
        savedLocations.filter { $0.isFavorite }
    }
    
    var recentLocations: [SavedLocation] {
        savedLocations.filter { !$0.isFavorite }
    }
}
