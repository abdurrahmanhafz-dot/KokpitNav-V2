import SwiftUI
import MapKit

struct RightMapView: View {
    @ObservedObject var location: LocationManager
    @ObservedObject var nav: NavigationManager
    @ObservedObject var speedCamera: SpeedCameraManager
    @ObservedObject var dashcam: DashcamManager

    @Binding var mapStyle: MapStyleOption
    @Binding var is3DEnabled: Bool
    @Binding var followUser: Bool
    @Binding var expansion: SplitExpansionState
    @Binding var showSearchSheet: Bool

    var body: some View {
        ZStack {
            AppleMapRepresentable(
                userLocation: location.currentLocation,
                heading: location.headingDegrees,
                mapStyle: mapStyle,
                is3DEnabled: is3DEnabled,
                followUser: followUser,
                route: nav.activeRoute,
                destinationCoordinate: nav.destinationCoordinate,
                destinationName: nav.destinationName,
                speedCameras: speedCamera.cameras,
                evChargers: nav.evChargers,
                onSelectCharger: { station in
                    let origin = location.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
                    nav.startNavigation(from: origin, toCoordinate: station.coordinate, name: station.name)
                }
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    if dashcam.isCameraVisible {
                        FloatingDashcamPiPView(dashcam: dashcam)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Button(action: {
                            withAnimation(.spring()) {
                                dashcam.isCameraVisible = true
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: dashcam.isRecording ? "record.circle.fill" : "video.fill")
                                    .foregroundColor(dashcam.isRecording ? .red : .white)
                                Text(dashcam.isRecording ? dashcam.formattedRecordingTime : "Kamera")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Color.black.opacity(0.72))
                            .clipShape(Capsule())
                        }
                    }

                    Button(action: { showSearchSheet = true }) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.black.opacity(0.75))
                            Text(nav.destinationName.isEmpty ? "Hedef değiştir" : nav.destinationName)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.black.opacity(0.85))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.white.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)

                if nav.activeRoute != nil {
                    HStack(spacing: 14) {
                        Image(systemName: nav.currentManeuverSymbol)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(formatStepDistance(nav.nextTurnDistanceMeters))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text(nav.currentInstruction.isEmpty ? "Rotayı takip edin" : nav.currentInstruction)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white.opacity(0.95))
                                .lineLimit(1)
                            Text(formatRouteSummary())
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.85))
                                .lineLimit(1)
                        }

                        Spacer()

                        Button(action: {
                            withAnimation {
                                nav.stopNavigation()
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(red: 0.12, green: 0.42, blue: 0.96))
                                .frame(width: 28, height: 28)
                                .background(Color.white)
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(red: 0.12, green: 0.42, blue: 0.96).opacity(0.96))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.32), radius: 10, y: 5)
                    .padding(.horizontal, 18)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                if speedCamera.isWarningActive, let cam = speedCamera.nearestCamera, let dist = speedCamera.nearestDistanceMeters {
                    HStack(spacing: 10) {
                        Image(systemName: "camera.metering.center.weighted")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text("\(cam.name) · \(Int(dist)) m · Sınır \(cam.speedLimit) km/s")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.94))
                    .clipShape(Capsule())
                    .padding(.horizontal, 24)
                    .shadow(color: .red.opacity(0.45), radius: 8, y: 3)
                }

                Spacer()

                HStack(alignment: .bottom) {
                    HStack(spacing: 8) {
                        Button(action: {
                            let center = location.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
                            nav.searchNearbyEVChargers(near: center)
                            SpeechService.shared.speak("Yakındaki şarj istasyonları haritada gösteriliyor.")
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: "bolt.car.fill")
                                Text("Şarj")
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color.green.opacity(0.9))
                            .clipShape(Capsule())
                            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                        }

                        Button(action: {
                            let coord = location.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 39.9082, longitude: 32.7538)
                            speedCamera.addUserCamera(at: coord, speedLimit: max(50, location.speedLimitWarningKmh))
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: "plus.circle.fill")
                                Text("EDS Ekle")
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color.red.opacity(0.88))
                            .clipShape(Capsule())
                            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                        }
                    }

                    Spacer()

                    VStack(spacing: 8) {
                        mapRoundButton(icon: "globe.europe.africa.fill", active: mapStyle != .standard) {
                            mapStyle = mapStyle.next
                        }
                        mapRoundButton(icon: is3DEnabled ? "view.3d" : "map", active: is3DEnabled) {
                            is3DEnabled.toggle()
                        }
                        mapRoundButton(icon: "location.north.fill", active: followUser) {
                            followUser.toggle()
                        }
                        mapRoundButton(
                            icon: expansion == .rightFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                            active: expansion == .rightFull
                        ) {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                expansion = (expansion == .rightFull) ? .split : .rightFull
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private func mapRoundButton(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(active ? .blue : .black.opacity(0.85))
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.92))
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
        }
    }

    private func formatRouteSummary() -> String {
        let kmStr = String(format: "%.1f", nav.remainingDistanceKm)
        return "\(nav.destinationName) · \(kmStr) km · \(nav.remainingMinutes) dk"
    }

    private func formatStepDistance(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f km", meters / 1000.0)
        } else {
            return "\(Int(round(meters))) m"
        }
    }
}
