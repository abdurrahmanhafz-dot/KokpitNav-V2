import SwiftUI
import Combine

struct LeftCockpitView: View {
    @ObservedObject var location: LocationManager
    @ObservedObject var speedCamera: SpeedCameraManager
    @ObservedObject var dashcam: DashcamManager

    @Binding var mode: CockpitMode
    @Binding var expansion: SplitExpansionState
    @Binding var isDarkMode: Bool
    @Binding var showSettings: Bool
    @Binding var showLibrary: Bool

    @State private var roadPhase: CGFloat = 0

    var body: some View {
        ZStack {
            LinearGradient(
                colors: isDarkMode
                    ? [Color(red: 0.08, green: 0.10, blue: 0.14), Color(red: 0.12, green: 0.15, blue: 0.20)]
                    : [Color(red: 0.91, green: 0.92, blue: 0.95), Color(red: 0.98, green: 0.98, blue: 0.99)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    RoadVisualCanvas(
                        phase: roadPhase,
                        speed: location.speedKmh,
                        isADAS: mode == .adasLane,
                        isDarkMode: isDarkMode
                    )
                    .frame(width: geo.size.width, height: geo.size.height)

                    StylizedCarGraphic(
                        isBraking: location.currentGForce > 1.4,
                        isDarkMode: isDarkMode
                    )
                    .frame(width: 72, height: 110)
                    .position(x: geo.size.width * 0.54, y: geo.size.height * 0.78)
                }
            }

            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: -4) {
                        Text("\(location.speedKmh)")
                            .font(.system(size: 62, weight: .light, design: .rounded))
                            .foregroundColor(location.isOverSpeedLimit ? .red : (isDarkMode ? .white : Color(red: 0.14, green: 0.15, blue: 0.18)))
                            .monospacedDigit()
                        Text("km/s")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(isDarkMode ? .white.opacity(0.65) : .gray)
                    }

                    Spacer()

                    if speedCamera.isWarningActive, let cam = speedCamera.nearestCamera {
                        VStack(spacing: 2) {
                            ZStack {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 44, height: 44)
                                    .overlay(Circle().stroke(Color.red, lineWidth: 5))
                                Text("\(cam.speedLimit)")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                    .foregroundColor(.black)
                            }
                            if let dist = speedCamera.nearestDistanceMeters {
                                Text("EDS \(Int(dist))m")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red)
                                    .clipShape(Capsule())
                            }
                        }
                        .transition(.scale.combined(with: .opacity))
                    }

                    Button(action: {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            expansion = (expansion == .leftFull) ? .split : .leftFull
                        }
                    }) {
                        Image(systemName: expansion == .leftFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(isDarkMode ? .white : .black)
                            .frame(width: 38, height: 38)
                            .background(isDarkMode ? Color.white.opacity(0.14) : Color.white.opacity(0.9))
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                HStack(alignment: .center) {
                    VStack(spacing: 8) {
                        Circle()
                            .fill(dashcam.isRecording ? Color.red : Color.clear)
                            .frame(width: 7, height: 7)
                        Circle()
                            .fill(location.isGPSActive ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Circle()
                            .fill(speedCamera.isWarningActive ? Color.yellow : Color.clear)
                            .frame(width: 7, height: 7)
                    }
                    .frame(width: 30, height: 86)
                    .background(Color.black)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)

                    Spacer()

                    if mode == .speedAndTrip {
                        VStack(alignment: .trailing, spacing: 4) {
                            Label(String(format: "%.1f km", location.tripDistanceKm), systemImage: "road.lanes")
                            Label("Ort \(location.avgSpeedKmh) km/s", systemImage: "speedometer")
                            Label(String(format: "%.1f G", location.currentGForce), systemImage: "gyroscope")
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(isDarkMode ? .white.opacity(0.85) : .black.opacity(0.75))
                        .padding(8)
                        .background((isDarkMode ? Color.black : Color.white).opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)

                Spacer()

                HStack(spacing: 12) {
                    Spacer()

                    Button(action: { mode = .speedAndTrip }) {
                        Text("123")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(mode == .speedAndTrip ? .white : (isDarkMode ? .white : .black))
                            .frame(width: 38, height: 38)
                            .background(mode == .speedAndTrip ? Color.blue : (isDarkMode ? Color.white.opacity(0.15) : Color.white))
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                    }

                    Button(action: { mode = .adasLane }) {
                        Image(systemName: "road.lanes")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(mode == .adasLane ? .white : (isDarkMode ? .white : .black))
                            .frame(width: 38, height: 38)
                            .background(mode == .adasLane ? Color.blue : (isDarkMode ? Color.white.opacity(0.15) : Color.white))
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                    }

                    Button(action: { showLibrary = true }) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(isDarkMode ? .white : .black)
                            .frame(width: 38, height: 38)
                            .background(isDarkMode ? Color.white.opacity(0.15) : Color.white)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                    }

                    Button(action: { showSettings = true }) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(isDarkMode ? .white : .black)
                            .frame(width: 38, height: 38)
                            .background(isDarkMode ? Color.white.opacity(0.15) : Color.white)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
        }
        .onReceive(Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()) { _ in
            if location.speedKmh > 0 {
                let delta = CGFloat(location.speedKmh) * 0.0022
                roadPhase = (roadPhase + delta).truncatingRemainder(dividingBy: 1.0)
            }
        }
    }
}

struct RoadVisualCanvas: View {
    let phase: CGFloat
    let speed: Int
    let isADAS: Bool
    let isDarkMode: Bool

    var body: some View {
        Canvas { context, size in
            let horizonY = size.height * 0.36
            let centerX = size.width * 0.54

            let horizonRect = CGRect(x: 0, y: horizonY - 12, width: size.width, height: 24)
            context.fill(
                Path(horizonRect),
                with: .linearGradient(
                    Gradient(colors: [
                        (isDarkMode ? Color.white : Color.gray).opacity(0.0),
                        (isDarkMode ? Color.white : Color.gray).opacity(0.14),
                        (isDarkMode ? Color.white : Color.gray).opacity(0.0)
                    ]),
                    startPoint: CGPoint(x: 0, y: horizonY - 12),
                    endPoint: CGPoint(x: 0, y: horizonY + 12)
                )
            )

            var horizonLine = Path()
            horizonLine.move(to: CGPoint(x: 0, y: horizonY + 18))
            horizonLine.addLine(to: CGPoint(x: size.width, y: horizonY + 52))
            context.stroke(horizonLine, with: .color((isDarkMode ? Color.white : Color.gray).opacity(0.32)), lineWidth: 3)

            if isADAS || speed > 0 {
                let laneTopSpread: CGFloat = 24
                let laneBottomSpread: CGFloat = size.width * 0.36

                var leftLane = Path()
                leftLane.move(to: CGPoint(x: centerX - laneTopSpread, y: horizonY + 28))
                leftLane.addLine(to: CGPoint(x: centerX - laneBottomSpread, y: size.height))
                context.stroke(leftLane, with: .color(isADAS ? Color.blue.opacity(0.65) : Color.gray.opacity(0.35)), lineWidth: isADAS ? 4 : 2.5)

                var rightLane = Path()
                rightLane.move(to: CGPoint(x: centerX + laneTopSpread, y: horizonY + 28))
                rightLane.addLine(to: CGPoint(x: centerX + laneBottomSpread, y: size.height))
                context.stroke(rightLane, with: .color(isADAS ? Color.blue.opacity(0.65) : Color.gray.opacity(0.35)), lineWidth: isADAS ? 4 : 2.5)

                for i in 0..<5 {
                    let t = (CGFloat(i) / 5.0 + phase).truncatingRemainder(dividingBy: 1.0)
                    let y0 = horizonY + 32 + CGFloat(pow(Double(t), 1.7)) * (size.height - horizonY - 32)
                    let segLen = 10 + t * 28
                    var dash = Path()
                    dash.move(to: CGPoint(x: centerX, y: y0))
                    dash.addLine(to: CGPoint(x: centerX, y: y0 + segLen))
                    context.stroke(dash, with: .color((isDarkMode ? Color.white : Color.gray).opacity(0.45 * t)), lineWidth: 2 + t * 2)
                }
            }
        }
    }
}

struct StylizedCarGraphic: View {
    let isBraking: Bool
    let isDarkMode: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(isDarkMode ? 0.55 : 0.2))
                .blur(radius: 6)
                .offset(y: 8)

            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.85), Color(white: 0.68)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.black.opacity(0.25), lineWidth: 1)
                )

            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(red: 0.14, green: 0.16, blue: 0.20))
                    .frame(width: 50, height: 48)
                    .padding(.top, 10)

                Spacer()

                RoundedRectangle(cornerRadius: 2)
                    .fill(isBraking ? Color.red : Color.red.opacity(0.85))
                    .frame(width: 62, height: 5)
                    .shadow(color: Color.red.opacity(isBraking ? 0.95 : 0.4), radius: isBraking ? 8 : 3)
                    .padding(.bottom, 12)
            }
        }
    }
}
