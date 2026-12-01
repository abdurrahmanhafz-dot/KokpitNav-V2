import SwiftUI
import MapKit

struct SearchSheetView: View {
    @ObservedObject var nav: NavigationManager
    @ObservedObject var location: LocationManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("Adres, mekan veya şarj istasyonu ara...", text: $nav.searchQuery)
                        .textFieldStyle(.plain)
                        .submitLabel(.search)
                        .onSubmit {
                            performSearch()
                        }
                    if !nav.searchQuery.isEmpty {
                        Button(action: {
                            nav.searchQuery = ""
                            nav.searchResults = []
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                    Button("Ara") {
                        performSearch()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        quickChip("EV Şarj İstasyonu", icon: "bolt.car.fill")
                        quickChip("Trugo Şarj", icon: "bolt.fill")
                        quickChip("Akaryakıt", icon: "fuelpump.fill")
                        quickChip("Hastane", icon: "cross.case.fill")
                        quickChip("AVM", icon: "bag.fill")
                    }
                    .padding(.horizontal)
                }

                if nav.isSearching {
                    ProgressView("Aranıyor...")
                        .padding()
                }

                List(nav.searchResults, id: \.self) { item in
                    Button(action: {
                        let origin = location.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
                        nav.startNavigation(from: origin, to: item)
                        dismiss()
                    }) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name ?? "Bilinmeyen Konum")
                                .font(.headline)
                                .foregroundColor(.primary)
                            let addr = [item.placemark.thoroughfare, item.placemark.subLocality, item.placemark.locality]
                                .compactMap { $0 }
                                .joined(separator: ", ")
                            if !addr.isEmpty {
                                Text(addr)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Hedef Seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    private func quickChip(_ title: String, icon: String) -> some View {
        Button(action: {
            nav.searchQuery = title
            performSearch()
        }) {
            Label(title, systemImage: icon)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.blue.opacity(0.12))
                .foregroundColor(.blue)
                .clipShape(Capsule())
        }
    }

    private func performSearch() {
        let center = location.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
        nav.searchPlaces(query: nav.searchQuery, regionCenter: center)
    }
}
