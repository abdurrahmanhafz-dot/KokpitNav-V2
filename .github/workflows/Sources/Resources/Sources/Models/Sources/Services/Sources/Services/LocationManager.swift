import Foundation
import CoreLocation
import Combine

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    @Published var currentLocation: CLLocation?
    @Published var speedKmh: Int = 0
    @Published var headingDegrees: Double = 0
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isGPSActive: Bool = false

    @Published var tripDistanceKm: Double = 0.0
    @Published var maxSpeedKmh: Int = 0
    @Published var avgSpeedKmh: Int = 0
    @Published var tripDurationSeconds: Int = 0

    @Published var speedLimitWarningKmh: Int = 82
    @Published var isOverSpeedLimit: Bool = false

    @Published var isDemoMode: Bool = false
    private var demoTimer: Timer?
    private var tripTimer: Timer?
    private var demoRoutePoints: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538),
        CLLocationCoordinate2D(latitude: 39.9068, longitude: 32.7537),
        CLLocationCoordinate2D(latitude: 39.9049, longitude: 32.7536),
        CLLocationCoordinate2D(latitude: 39.9032, longitude: 32.7539),
        CLLocationCoordinate2D(latitude: 39.9016, longitude: 32.7545),
        CLLocationCoordinate2D(latitude: 39.9001, longitude: 32.7521),
        CLLocationCoordinate2D(latitude: 39.8984, longitude: 32.7475),
        CLLocationCoordinate2D(latitude: 39.8965, longitude: 32.7420),
        CLLocationCoordinate2D(latitude: 39.8942, longitude: 32.7355)
    ]
    private var demoStep: Double = 0.0
    private var lastRecordedLocation: CLLocation?
    private var lastSpeedAlertTime: Date = .distantPast

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        authorizationStatus = manager.authorizationStatus
        startTripTimer()
    }

    func requestPermissionAndStart() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        manager.startUpdatingHeading()
    }

    func resetTrip() {
        tripDistanceKm = 0.0
        maxSpeedKmh = 0
        avgSpeedKmh = 0
        tripDurationSeconds = 0
        lastRecordedLocation = currentLocation
    }

    func toggleDemoMode() {
        if isDemoMode {
            stopDemoMode()
        } else {
            startDemoMode()
        }
    }

    func startDemoMode() {
        isDemoMode = true
        demoStep = 0.0
        isGPSActive = true
        SpeechService.shared.speak("Test sürüşü başlatıldı.", force: true)
        demoTimer?.invalidate()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            self?.tickDemo()
        }
    }

    func stopDemoMode() {
        isDemoMode = false
        demoTimer?.invalidate()
        demoTimer = nil
        speedKmh = 0
        isOverSpeedLimit = false
    }

    private func startTripTimer() {
        tripTimer?.invalidate()
        tripTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.speedKmh > 2 {
                self.tripDurationSeconds += 1
                let hours = Double(self.tripDurationSeconds) / 3600.0
                if hours > 0 {
                    self.avgSpeedKmh = Int(self.tripDistanceKm / hours)
                }
            }
        }
    }

    private func tickDemo() {
        guard demoRoutePoints.count >= 2 else { return }
        let totalSegments = demoRoutePoints.count - 1
        let segmentIndex = Int(demoStep) % totalSegments
        let frac = demoStep - floor(demoStep)

        let p1 = demoRoutePoints[segmentIndex]
        let p2 = demoRoutePoints[segmentIndex + 1]
        let lat = p1.latitude + (p2.latitude - p1.latitude) * frac
        let lon = p1.longitude + (p2.longitude - p1.longitude) * frac

        let simulatedSpeed = Int(58 + 30 * sin(demoStep * 1.4))
        let course = calculateBearing(from: p1, to: p2)

        let loc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            altitude: 920,
            horizontalAccuracy: 5,
            verticalAccuracy: 5,
            course: course,
            speed: Double(simulatedSpeed) / 3.6,
            timestamp: Date()
        )
        processLocation(loc)
        demoStep += 0.08
    }

    private func calculateBearing(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lon1 = from.longitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let lon2 = to.longitude * .pi / 180
        let dLon = lon2 - lon1
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let rad = atan2(y, x)
        let deg = rad * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    private func processLocation(_ location: CLLocation) {
        DispatchQueue.main.async {
            self.currentLocation = location
            self.isGPSActive = true

            let rawSpeed = location.speed
            let kmh = rawSpeed >= 0 ? Int(round(rawSpeed * 3.6)) : 0
            self.speedKmh = kmh

            if kmh > self.maxSpeedKmh {
                self.maxSpeedKmh = kmh
            }

            if location.course >= 0 {
                self.headingDegrees = location.course
            }

            if let prev = self.lastRecordedLocation {
                let delta = location.distance(from: prev)
                if delta > 2 && delta < 500 {
                    self.tripDistanceKm += delta / 1000.0
                    self.lastRecordedLocation = location
                }
            } else {
                self.lastRecordedLocation = location
            }

            let over = self.speedLimitWarningKmh > 0 && kmh > self.speedLimitWarningKmh
            self.isOverSpeedLimit = over
            if over && Date().timeIntervalSince(self.lastSpeedAlertTime) > 15 {
                self.lastSpeedAlertTime = Date()
                SpeechService.shared.speak("Hız sınırını aştınız. Şu an saatte \(kmh) kilometre.")
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
                manager.startUpdatingLocation()
                manager.startUpdatingHeading()
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !isDemoMode, let latest = locations.last else { return }
        processLocation(latest)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard !isDemoMode else { return }
        if speedKmh < 5 && newHeading.trueHeading >= 0 {
            DispatchQueue.main.async {
                self.headingDegrees = newHeading.trueHeading
            }
        }
    }
}
