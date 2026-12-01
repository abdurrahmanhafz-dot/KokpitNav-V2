import SwiftUI
import AVFoundation

struct CameraPreviewLayerView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if let connection = uiView.videoPreviewLayer.connection {
            if #available(iOS 17.0, *) {
                let angle: CGFloat = (UIDevice.current.orientation == .landscapeRight) ? 180 : 0
                if connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
            } else {
                if connection.isVideoOrientationSupported {
                    connection.videoOrientation = (UIDevice.current.orientation == .landscapeRight) ? .landscapeLeft : .landscapeRight
                }
            }
        }
    }
}

final class PreviewUIView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        return layer as! AVCaptureVideoPreviewLayer
    }
}

struct FloatingDashcamPiPView: View {
    @ObservedObject var dashcam: DashcamManager

    var body: some View {
        ZStack {
            if dashcam.isSessionRunning {
                CameraPreviewLayerView(session: dashcam.captureSession)
            } else {
                Color.black.opacity(0.85)
                VStack(spacing: 4) {
                    Image(systemName: "video.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white.opacity(0.8))
                    Text("Kamera Hazırlanıyor")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                }
            }

            VStack {
                HStack {
                    if dashcam.isRecording {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(dashcam.isCurrentClipLocked ? Color.yellow : Color.red)
                                .frame(width: 7, height: 7)
                            Text(dashcam.isCurrentClipLocked ? "KİLİTLİ \(dashcam.formattedRecordingTime)" : "REC \(dashcam.formattedRecordingTime)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.65))
                        .clipShape(Capsule())
                    } else {
                        Text("DASHCAM")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                    }

                    Spacer()

                    Button(action: {
                        withAnimation(.spring()) {
                            dashcam.isCameraVisible = false
                        }
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 22, height: 22)
                            .background(Color.black.opacity(0.65))
                            .clipShape(Circle())
                    }
                }
                .padding(6)

                Spacer()

                HStack(spacing: 6) {
                    Button(action: {
                        dashcam.toggleRecording()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: dashcam.isRecording ? "stop.circle.fill" : "record.circle")
                                .font(.system(size: 12, weight: .bold))
                            Text(dashcam.isRecording ? "Durdur" : "Kaydet")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(dashcam.isRecording ? Color.red.opacity(0.85) : Color.blue.opacity(0.85))
                        .clipShape(Capsule())
                    }

                    if dashcam.isRecording {
                        Button(action: {
                            dashcam.lockCurrentClip()
                        }) {
                            Image(systemName: dashcam.isCurrentClipLocked ? "lock.fill" : "lock.open")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(dashcam.isCurrentClipLocked ? .black : .white)
                                .frame(width: 24, height: 24)
                                .background(dashcam.isCurrentClipLocked ? Color.yellow : Color.black.opacity(0.65))
                                .clipShape(Circle())
                        }
                    }

                    Spacer()
                }
                .padding(6)
            }
        }
        .frame(width: 185, height: 112)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(dashcam.isCurrentClipLocked ? Color.yellow : Color.white.opacity(0.75), lineWidth: dashcam.isCurrentClipLocked ? 2.5 : 1.5)
        )
        .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 4)
    }
}
