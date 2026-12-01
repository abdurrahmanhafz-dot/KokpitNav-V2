import Foundation
import MapKit
import CoreLocation

final class NavigationManager: ObservableObject {
    @Published var searchQuery: String = ""
    @Published var searchResults: [MKMapItem] = []
    @Published var isSearching: Bool = false

    @Published var activeRoute: MKRoute?
    @Published var destinationName: String = ""
    @Published var destinationCoordinate: CLLocationCoordinate2D?

    @Published var currentInstruction: String = ""
    @Published var nextTurnDistanceMeters: Double = 0
    @Published var remainingDistanceKm: Double = 0
    @Published var remainingMinutes: Int = 0
    @Published var currentManeuverSymbol: String = "arrow.up"

    @Published var evChargers: [EVChargerStation] = []
    @Published var isLoadingEVChargers: Bool = false

    private var currentStepIndex: Int = 0
    private var lastAnnouncedStepIndex: Int = -1

    func searchPlaces(query: String, regionCenter: CLLocationCoordinate2D) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            DispatchQueue.main.async { self.searchResults = [] }
            return
        }

        DispatchQueue.main.async { self.isSearching = true }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        request.region = MKCoordinateRegion(
            center: regionCenter,
            latitudinalMeters: 40000,
            longitudinalMeters: 40000
        )

        let search = MKLocalSearch(request: request)
        search.start { [weak self] response, _ in
            DispatchQueue.main.async {
                self?.isSearching = false
                self?.searchResults = response?.mapItems ?? []
            }
        }
    }

    func searchNearbyEVChargers(near center: CLLocationCoordinate2D) {
        DispatchQueue.main.async { self.isLoadingEVChargers = true }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "EV Şarj İstasyonu"
        request.region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: 20000,
            longitudinalMeters: 20000
        )

        let search = MKLocalSearch(request: request)
        search.start { [weak self] response, _ in
            guard let self = self else { return }
            let userLoc = CLLocation(latitude: center.latitude, longitude: center.longitude)
            let items = response?.mapItems ?? []
            let stations: [EVChargerStation] = items.prefix(15).map { item in
                let coord = item.placemark.coordinate
                let dist = userLoc.distance(from: CLLocation(latitude: coord.latitude, longitude: coord.longitude))
                let addr = [item.placemark.thoroughfare, item.placemark.subLocality, item.placemark.locality]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                return EVChargerStation(
                    name: item.name ?? "Şarj İstasyonu",
                    address: addr.isEmpty ? "Elektrikli Araç Şarj Noktası" : addr,
                    coordinate: coord,
                    distanceMeters: dist
                )
            }.sorted { $0.distanceMeters < $1.distanceMeters }

            DispatchQueue.main.async {
                self.isLoadingEVChargers = false
                self.evChargers = stations
            }
        }
    }

    func startNavigation(from origin: CLLocationCoordinate2D, to destination: MKMapItem) {
        let name = destination.name ?? "Hedef"
        startNavigation(from: origin, toCoordinate: destination.placemark.coordinate, name: name)
    }

    func startNavigation(from origin: CLLocationCoordinate2D, toCoordinate: CLLocationCoordinate2D, name: String) {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: toCoordinate))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false

        let directions = MKDirections(request: request)
        directions.calculate { [weak self] response, _ in
            guard let self = self, let route = response?.routes.first else { return }
            DispatchQueue.main.async {
                self.activeRoute = route
                self.destinationName = name
                self.destinationCoordinate = toCoordinate
                self.remainingDistanceKm = route.distance / 1000.0
                self.remainingMinutes = max(1, Int(round(route.expectedTravelTime / 60.0)))
                self.currentStepIndex = 0
                self.lastAnnouncedStepIndex = -1
                self.applyStep(index: 0, userLocation: CLLocation(latitude: origin.latitude, longitude: origin.longitude))
                let kmStr = String(format: "%.1f", self.remainingDistanceKm)
                SpeechService.shared.speak("\(name) rotası başlatıldı. Mesafe \(kmStr) kilometre.", force: true)
            }
        }
    }

    func stopNavigation() {
        DispatchQueue.main.async {
            self.activeRoute = nil
            self.destinationName = ""
            self.destinationCoordinate = nil
            self.currentInstruction = ""
            self.nextTurnDistanceMeters = 0
            self.remainingDistanceKm = 0
            self.remainingMinutes = 0
            self.currentStepIndex = 0
            self.lastAnnouncedStepIndex = -1
        }
    }

    func updateProgress(userLocation: CLLocation) {
        guard let route = activeRoute, let destCoord = destinationCoordinate else { return }
        let destLoc = CLLocation(latitude: destCoord.latitude, longitude: destCoord.longitude)
        let distToDest = userLocation.distance(from: destLoc)

        if distToDest < 40 {
            SpeechService.shared.speak("Hedefinize ulaştınız.", force: true)
            stopNavigation()
            return
        }

        let steps = route.steps.filter { !$0.instructions.isEmpty }
        guard !steps.isEmpty else { return }

        var bestIndex = currentStepIndex
        if bestIndex >= steps.count { bestIndex = steps.count - 1 }

        let currentStep = steps[bestIndex]
        let stepEndCoord = currentStep.polyline.coordinate
        let distToStep = userLocation.distance(from: CLLocation(latitude: stepEndCoord.latitude, longitude: stepEndCoord.longitude))

        if distToStep < 35 && bestIndex + 1 < steps.count {
            bestIndex += 1
        }

        currentStepIndex = bestIndex
        applyStep(index: bestIndex, userLocation: userLocation)

        DispatchQueue.main.async {
            self.remainingDistanceKm = max(0.1, distToDest / 1000.0)
            let estSpeedMps = max(8.0, userLocation.speed > 3 ? userLocation.speed : 13.8)
            self.remainingMinutes = max(1, Int(round((distToDest / estSpeedMps) / 60.0)))
        }
    }

    private func applyStep(index: Int, userLocation: CLLocation) {
        guard let route = activeRoute else { return }
        let steps = route.steps.filter { !$0.instructions.isEmpty }
        guard index < steps.count else { return }

        let step = steps[index]
        let stepCoord = step.polyline.coordinate
        let dist = userLocation.distance(from: CLLocation(latitude: stepCoord.latitude, longitude: stepCoord.longitude))

        let instruction = step.instructions
        let symbol = maneuverSymbol(for: instruction)

        DispatchQueue.main.async {
            self.currentInstruction = instruction
            self.nextTurnDistanceMeters = dist > 5 ? dist : step.distance
            self.currentManeuverSymbol = symbol
        }

        if lastAnnouncedStepIndex != index && dist < 250 {
            lastAnnouncedStepIndex = index
            let rounded = max(20, Int((dist / 10.0).rounded() * 10))
            SpeechService.shared.speak("\(rounded) metre sonra \(instruction)")
        }
    }

    private func maneuverSymbol(for instruction: String) -> String {
        let lower = instruction.lowercased()
        if lower.contains("u dönüş") || lower.contains("u-turn") {
            return "arrow.uturn.down"
        } else if lower.contains("sol") || lower.contains("left") {
            return "arrow.turn.up.left"
        } else if lower.contains("sağ") || lower.contains("right") {
            return "arrow.turn.up.right"
        } else if lower.contains("döner") || lower.contains("kavşak") || lower.contains("roundabout") {
            return "arrow.triangle.2.circlepath"
        } else {
            return "arrow.up"
        }
    }
}
