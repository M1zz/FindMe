//
//  SavedLocationsView.swift
//  FindMe
//
//  내 초인종 목록 (방문자가 누를 QR 만들기 · 다시 보기)
//

import SwiftUI
import LeeoKit

struct SavedLocationsView: View {
    @EnvironmentObject var dataManager: DataManager
    /// 첫 실행 안내에서 바로 만들기로 넘어올 때 켜진다
    @Binding var startCreating: Bool

    @State private var selectedLocation: SavedLocation?
    @State private var showingEditor = false
    /// 방금 만든 초인종. 만들기 시트가 닫힌 뒤 QR · 문패 화면으로 이어진다.
    @State private var justCreated: SavedLocation?
    /// 별표를 켤 때마다 올라간다 — 목록 위에서 별이 터진다
    @State private var starBursts = 0

    var body: some View {
        NavigationStack {
            Group {
                if dataManager.savedLocations.isEmpty {
                    emptyState
                } else {
                    locationsList
                }
            }
            .leeoDepth(showingEditor || selectedLocation != nil)
            .navigationTitle("My Doorbells")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingEditor = true
                    } label: {
                        Label("New Doorbell", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingEditor, onDismiss: {
                selectedLocation = justCreated
                justCreated = nil
            }) {
                DoorbellEditorView { created in
                    justCreated = created
                }
            }
            .sheet(item: $selectedLocation) { location in
                QRDetailView(locationData: location.data)
            }
            .onChange(of: startCreating, initial: true) { _, start in
                guard start else { return }
                startCreating = false
                showingEditor = true
            }
            #if DEBUG
            // 스토어 스크린샷: `-ScreenshotScene qr` 이면 첫 초인종의 QR · 문패 화면을 연다. 출시 빌드에는 없다.
            .onAppear {
                if ScreenshotScene.current == "qr" { selectedLocation = dataManager.savedLocations.first }
            }
            #endif
        }
    }

    // MARK: - Empty State
    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "qrcode")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("No doorbells yet")
                .font(.title3)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 12) {
                GuideRow(number: 1, text: "Make a doorbell (QR)")
                GuideRow(number: 2, text: "Print the sign and put it on your door")
                GuideRow(number: 3, text: "Visitors scan it and ring")
            }

            Button {
                showingEditor = true
            } label: {
                Label("Create a Doorbell", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.bell)
                    .foregroundStyle(Color.onBell)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Locations List
    private var locationsList: some View {
        List {
            // 즐겨찾기
            if !dataManager.favoriteLocations.isEmpty {
                Section("Favorites") {
                    ForEach(dataManager.favoriteLocations) { location in
                        LocationRow(location: location) {
                            selectedLocation = location
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                dataManager.toggleFavorite(location)
                            } label: {
                                Image(systemName: "star.slash")
                            }
                            .tint(Color.brass)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                dataManager.deleteLocation(location)
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                }
            }

            // 최근
            if !dataManager.recentLocations.isEmpty {
                Section("Recent") {
                    ForEach(dataManager.recentLocations) { location in
                        LocationRow(location: location) {
                            selectedLocation = location
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                starBursts += 1
                                dataManager.toggleFavorite(location)
                            } label: {
                                Image(systemName: "star.fill")
                            }
                            .tint(Color.brass)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                dataManager.deleteLocation(location)
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .leeoBurst(trigger: starBursts, symbol: "star.fill", color: Color.star)
    }
}

// MARK: - Location Row
struct LocationRow: View {
    let location: SavedLocation
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // 아이콘
                ZStack {
                    Circle()
                        .fill(Color.bell.opacity(0.12))
                        .frame(width: 44, height: 44)

                    Image(systemName: "bell.fill")
                        .font(.title3)
                        .foregroundStyle(Color.bell)
                }

                // 정보
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(location.data.name.isEmpty ? String(localized: "Doorbell") : location.data.name)
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)

                        if location.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundStyle(Color.star)
                        }
                    }

                    if !location.data.memo.isEmpty {
                        Text(location.data.memo)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Text(location.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.body)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                Image(systemName: "qrcode")
                    .foregroundStyle(Color.bell)
            }
            .padding(.vertical, 4)
        }
        .tint(.primary) // 줄 글자는 앱 색이 아닌 기본 글자색으로
    }
}

#Preview {
    SavedLocationsView(startCreating: .constant(false))
        .environmentObject(DataManager())
}
