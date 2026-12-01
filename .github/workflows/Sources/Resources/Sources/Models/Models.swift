import Foundation
import CoreLocation
import MapKit

enum CockpitMode: String, CaseIterable {
    case speedAndTrip = "123"
    case adasLane = "ADAS"
}

enum MapStyleOption: String, CaseIterable {
    case hybrid = "Uydu"
    case standard = "Standart"
    case satellite = "Saf Uydu"

    var mkMapType: MKMapType {
        switch self {
        case .hybrid: return .hybridFlyover
        case .standard: return .standard
        case .satellite: return .satelliteFlyover
        }
    }

    var next: MapStyleOption {
        switch self {
        case .hybrid: return .standard
        case .standard: return .satellite
        case .satellite: return .hybrid
        }
    }
}

enum SplitExpansionState {
    case split
    case leftFull
    case rightFull
}

struct SpeedCamera: Identifiable, Codable, Equatable {
    let id: String
    let latitude: Double
    let longitude: Double
    let speedLimit: Int
    let name: String
    let isUserAdded: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct EVChargerStation: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let address: String
    let coordinate: CLLocationCoordinate2D
    let distanceMeters: Double

    static func == (lhs: EVChargerStation, rhs: EVChargerStation) -> Bool {
        lhs.id == rhs.id
    }
}

struct DashcamClip: Identifiable, Equatable {
    let id: String
    let url: URL
    let createdAt: Date
    let fileSizeBytes: Int64
    let isLocked: Bool

    var formattedSize: String {
        let mb = Double(fileSizeBytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }

    var formattedDate: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "tr_TR")
        df.dateFormat = "dd MMM HH:mm:ss"
        return df.string(from: createdAt)
    }
}

class CockpitAnnotation: MKPointAnnotation {
    enum Kind {
        case speedCamera
        case evCharger
        case destination
    }
    var kind: Kind = .destination
    var speedLimit: Int = 70
}
