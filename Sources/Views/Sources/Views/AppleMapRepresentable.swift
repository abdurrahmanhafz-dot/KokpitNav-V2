import SwiftUI
import MapKit

struct AppleMapRepresentable: UIViewRepresentable {
    let userLocation: CLLocation?
    let heading: Double
    let mapStyle: MapStyleOption
    let is3DEnabled: Bool
    let followUser: Bool
    let route: MKRoute?
    let destinationCoordinate: CLLocationCoordinate2D?
    let destinationName: String
    let speedCameras: [SpeedCamera]
    let evChargers: [EVChargerStation]
    let onSelectCharger: (EVChargerStation) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectCharger: onSelectCharger)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.showsTraffic = true
        mapView.mapType = mapStyle.mkMapType

        let initialCoord = CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
        let camera = MKMapCamera(lookingAtCenter: initialCoord, fromDistance: 850, pitch: 55, heading: 180)
        mapView.setCamera(camera, animated: false)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        if mapView.mapType != mapStyle.mkMapType {
            mapView.mapType = mapStyle.mkMapType
        }

        if followUser, let loc = userLocation {
            let pitch: CGFloat = is3DEnabled ? 60 : 0
            let dist: CLLocationDistance = is3DEnabled ? 520 : 1200
            let cam = MKMapCamera(lookingAtCenter: loc.coordinate, fromDistance: dist, pitch: pitch, heading: heading)
            mapView.setCamera(cam, animated: true)
        } else if let loc = userLocation, !context.coordinator.didInitialCenter {
            context.coordinator.didInitialCenter = true
            let cam = MKMapCamera(lookingAtCenter: loc.coordinate, fromDistance: 900, pitch: is3DEnabled ? 55 : 0, heading: heading)
            mapView.setCamera(cam, animated: true)
        }

        let existingPolylines = mapView.overlays.compactMap { $0 as? MKPolyline }
        if let route = route {
            if context.coordinator.lastRouteDistance != route.distance || existingPolylines.isEmpty {
                mapView.removeOverlays(existingPolylines)
                mapView.addOverlay(route.polyline, level: .aboveRoads)
                context.coordinator.lastRouteDistance = route.distance
            }
        } else if !existingPolylines.isEmpty {
            mapView.removeOverlays(existingPolylines)
            context.coordinator.lastRouteDistance = -1
        }

        let pinSignature = "\(speedCameras.count)-\(evChargers.count)-\(destinationName)-\(destinationCoordinate?.latitude ?? 0)"
        if context.coordinator.lastPinSignature != pinSignature {
            context.coordinator.lastPinSignature = pinSignature
            let nonUser = mapView.annotations.filter { !($0 is MKUserLocation) }
            mapView.removeAnnotations(nonUser)

            var newAnnotations: [CockpitAnnotation] = []

            for cam in speedCameras {
                let ann = CockpitAnnotation()
                ann.coordinate = cam.coordinate
                ann.title = cam.name
                ann.subtitle = "Hız Sınırı: \(cam.speedLimit) km/s"
                ann.kind = .speedCamera
                ann.speedLimit = cam.speedLimit
                newAnnotations.append(ann)
            }

            for charger in evChargers {
                let ann = CockpitAnnotation()
                ann.coordinate = charger.coordinate
                ann.title = charger.name
                ann.subtitle = charger.address
                ann.kind = .evCharger
                newAnnotations.append(ann)
            }

            if let dest = destinationCoordinate {
                let ann = CockpitAnnotation()
                ann.coordinate = dest
                ann.title = destinationName
                ann.kind = .destination
                newAnnotations.append(ann)
            }

            context.coordinator.evChargersLookup = evChargers
            mapView.addAnnotations(newAnnotations)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var didInitialCenter = false
        var lastRouteDistance: CLLocationDistance = -1
        var lastPinSignature: String = ""
        var evChargersLookup: [EVChargerStation] = []
        let onSelectCharger: (EVChargerStation) -> Void

        init(onSelectCharger: @escaping (EVChargerStation) -> Void) {
            self.onSelectCharger = onSelectCharger
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = UIColor(red: 0.145, green: 0.48, blue: 0.98, alpha: 0.95)
                renderer.lineWidth = 8.0
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let cockpitAnn = annotation as? CockpitAnnotation else { return nil }
            let identifier = "CockpitPin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: cockpitAnn, reuseIdentifier: identifier)
            view.annotation = cockpitAnn
            view.canShowCallout = true

            switch cockpitAnn.kind {
            case .speedCamera:
                view.markerTintColor = .systemRed
                view.glyphImage = UIImage(systemName: "camera.metering.center.weighted")
            case .evCharger:
                view.markerTintColor = .systemGreen
                view.glyphImage = UIImage(systemName: "bolt.car.fill")
                let btn = UIButton(type: .detailDisclosure)
                view.rightCalloutAccessoryView = btn
            case .destination:
                view.markerTintColor = .systemBlue
                view.glyphImage = UIImage(systemName: "flag.fill")
            }
            return view
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
            guard let title = view.annotation?.title ?? nil else { return }
            if let station = evChargersLookup.first(where: { $0.name == title }) {
                onSelectCharger(station)
            }
        }
    }
}
