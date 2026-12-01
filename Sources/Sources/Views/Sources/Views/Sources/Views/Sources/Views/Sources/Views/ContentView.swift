import SwiftUI

struct ContentView: View {
    @StateObject private var location = LocationManager()
    @StateObject private var nav = NavigationManager()
    @StateObject private var speedCamera = SpeedCameraManager()
    @StateObject private var dashcam = DashcamManager()

    @State private var cockpitMode: CockpitMode = .speedAndTrip
    @State private var mapStyle: MapStyleOption = .hybrid
    @State private var is3DEnabled: Bool = true
    @State private var followUser: Bool = true
    @State private var expansion: SplitExpansionState = .split
    @State private var isDarkMode: Bool = false

    @State private var showSearchSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showLibrarySheet: Bool = false

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                if expansion != .rightFull {
                    LeftCockpitView(
                        location: location,
                        speedCamera: speedCamera,
                        dashcam: dashcam,
                        mode: $cockpitMode,
                        expansion: $expansion,
                        isDarkMode: $isDarkMode,
                        showSettings: $showSettingsSheet,
                        showLibrary: $showLibrarySheet
                    )
                    .frame(width: expansion == .leftFull ? geo.size.width : geo.size.width * 0.40)
                }

                if expansion != .leftFull {
                    RightMapView(
                        location: location,
                        nav: nav,
                        speedCamera: speedCamera,
                        dashcam: dashcam,
                        mapStyle: $mapStyle,
                        is3DEnabled: $is3DEnabled,
                        followUser: $followUser,
                        expansion: $expansion,
                        showSearchSheet: $showSearchSheet
                    )
                    .frame(width: expansion == .rightFull ? geo.size.width : geo.size.width * 0.60)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            location.requestPermissionAndStart()
            dashcam.setupAndStartCamera()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onReceive(location.$currentLocation) { loc in
            guard let loc = loc else { return }
            nav.updateProgress(userLocation: loc)
            speedCamera.updateProximity(userLocation: loc)
        }
        .sheet(isPresented: $showSearchSheet) {
            SearchSheetView(nav: nav, location: location)
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheetView(
                location: location,
                dashcam: dashcam,
                speedCamera: speedCamera,
                isDarkMode: $isDarkMode
            )
        }
        .sheet(isPresented: $showLibrarySheet) {
            DashcamLibraryView(dashcam: dashcam)
        }
    }
}
