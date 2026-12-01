import Foundation
import CoreLocation

final class SpeedCameraManager: ObservableObject {
    @Published var cameras: [SpeedCamera] = []
    @Published var nearestCamera: SpeedCamera?
    @Published var nearestDistanceMeters: Double?
    @Published var isWarningActive: Bool = false
    @Published var isLoadingFromOSM: Bool = false
    @Published var warningDistanceThreshold: Double = 500.0

    private let userCamerasKey = "kokpitnav_user_speed_cameras_v1"
    private var lastFetchLocation: CLLocation?
    private var lastWarnedCameraID: String?
    private var lastWarningDate: Date = .distantPast

    private let defaultCameras: [SpeedCamera] = [
        SpeedCamera(id: "ank-eds-1", latitude: 39.9035, longitude: 32.7538, speedLimit: 70, name: "Dumlupınar Blv. EDS", isUserAdded: false),
        SpeedCamera(id: "ank-eds-2", latitude: 39.8980, longitude: 32.7465, speedLimit: 82, name: "Eskişehir Yolu EDS", isUserAdded: false),
        SpeedCamera(id: "ank-eds-3", latitude: 39.9142, longitude: 32.7965, speedLimit: 82, name: "Söğütözü EDS", isUserAdded: false),
        SpeedCamera(id: "ank-eds-4", latitude: 39.9178, longitude: 32.8112, speedLimit: 70, name: "Konya Yolu AŞTİ EDS", isUserAdded: false)
    ]

    init() {
        loadSavedAndDefaultCameras()
    }

    func loadSavedAndDefaultCameras() {
        var loaded = defaultCameras
        if let data = UserDefaults.standard.data(forKey: userCamerasKey),
           let saved = try? JSONDecoder().decode([SpeedCamera].self, from: data) {
            loaded.append(contentsOf: saved)
        }
        DispatchQueue.main.async {
            self.cameras = loaded
        }
    }

    func addUserCamera(at coordinate: CLLocationCoordinate2D, speedLimit: Int = 70, name: String = "Kayıtlı EDS") {
        let cam = SpeedCamera(
            id: "user-\(UUID().uuidString)",
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            speedLimit: speedLimit,
            name: name,
            isUserAdded: true
        )
        DispatchQueue.main.async {
            self.cameras.append(cam)
            let userOnly = self.cameras.filter { $0.isUserAdded }
            if let data = try? JSONEncoder().encode(userOnly) {
                UserDefaults.standard.set(data, forKey: self.userCamerasKey)
            }
        }
        SpeechService.shared.speak("Sabit hız kamerası konumu kaydedildi.", force: true)
    }

    func updateProximity(userLocation: CLLocation) {
        if lastFetchLocation == nil || userLocation.distance(from: lastFetchLocation!) > 8000 {
            lastFetchLocation = userLocation
            fetchNearbyCamerasFromOSM(center: userLocation.coordinate)
        }

        var closest: SpeedCamera?
        var minDist: Double = .greatestFiniteMagnitude

        for cam in cameras {
            let camLoc = CLLocation(latitude: cam.latitude, longitude: cam.longitude)
            let dist = userLocation.distance(from: camLoc)
            if dist < minDist {
                minDist = dist
                closest = cam
            }
        }

        DispatchQueue.main.async {
            if let cam = closest, minDist <= self.warningDistanceThreshold {
                self.nearestCamera = cam
                self.nearestDistanceMeters = minDist
                self.isWarningActive = true

                let shouldSpeak = (self.lastWarnedCameraID != cam.id) || (Date().timeIntervalSince(self.lastWarningDate) > 25)
                if shouldSpeak {
                    self.lastWarnedCameraID = cam.id
                    self.lastWarningDate = Date()
                    let rounded = Int((minDist / 50.0).rounded() * 50)
                    let distText = max(50, rounded)
                    SpeechService.shared.speak("Dikkat! \(distText) metre ileride sabit hız kamerası. Sınır \(cam.speedLimit) kilometre.", force: true)
                }
            } else {
                self.isWarningActive = false
                self.nearestCamera = closest
                self.nearestDistanceMeters = minDist < 10000 ? minDist : nil
            }
        }
    }

    func fetchNearbyCamerasFromOSM(center: CLLocationCoordinate2D) {
        let radius = 15000
        let query = "[out:json][timeout:12];node[\"highway\"=\"speed_camera\"](around:\(radius),\(center.latitude),\(center.longitude));out body;"
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://overpass-api.de/api/interpreter?data=\(encoded)") else {
            return
        }

        DispatchQueue.main.async {
            self.isLoadingFromOSM = true
        }

        let task = URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard let self = self else { return }
            defer {
                DispatchQueue.main.async { self.isLoadingFromOSM = false }
            }
            guard error == nil, let data = data else { return }

            do {
                if let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let elements = root["elements"] as? [[String: Any]] {
                    var osmCameras: [SpeedCamera] = []
                    for el in elements {
                        guard let idNum = el["id"] as? Int64 ?? (el["id"] as? Int).map({ Int64($0) }),
                              let lat = el["lat"] as? Double,
                              let lon = el["lon"] as? Double else { continue }
                        let tags = el["tags"] as? [String: Any]
                        let maxSpeedStr = tags?["maxspeed"] as? String ?? "70"
                        let digits = maxSpeedStr.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
                        let limit = Int(digits) ?? 70
                        let name = (tags?["name"] as? String) ?? "EDS / Hız Kamerası"
                        osmCameras.append(SpeedCamera(
                            id: "osm-\(idNum)",
                            latitude: lat,
                            longitude: lon,
                            speedLimit: limit,
                            name: name,
                            isUserAdded: false
                        ))
                    }

                    DispatchQueue.main.async {
                        let existingIDs = Set(self.cameras.map { $0.id })
                        let newOnes = osmCameras.filter { !existingIDs.contains($0.id) }
                        if !newOnes.isEmpty {
                            self.cameras.append(contentsOf: newOnes)
                        }
                    }
                }
            } catch {
            }
        }
        task.resume()
    }
}
