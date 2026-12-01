import Foundation
import AVFoundation
import CoreMotion
import Photos
import UIKit

final class DashcamManager: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate {
    let captureSession = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let sessionQueue = DispatchQueue(label: "com.kokpitnav.dashcam.session")
    private let motionManager = CMMotionManager()

    @Published var isCameraVisible: Bool = true
    @Published var isSessionRunning: Bool = false
    @Published var isRecording: Bool = false
    @Published var isCurrentClipLocked: Bool = false
    @Published var recordingSeconds: Int = 0
    @Published var statusMessage: String = ""

    @Published var clipDurationMinutes: Int = 3
    @Published var maxLoopClips: Int = 6
    @Published var autoSaveLockedToPhotos: Bool = true

    @Published var gSensorEnabled: Bool = true
    @Published var gSensorThreshold: Double = 2.4
    @Published var currentGForce: Double = 1.0

    @Published var clips: [DashcamClip] = []

    private var isConfigured: Bool = false
    private var shouldContinueLooping: Bool = false
    private var recordingTickTimer: Timer?
    private var currentClipURL: URL?

    private var clipsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("DashcamClips", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    override init() {
        super.init()
        refreshClipsList()
        startGSensorMonitoring()
    }

    func setupAndStartCamera() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            guard let self = self, granted else {
                DispatchQueue.main.async {
                    self?.statusMessage = "Kamera izni verilmedi"
                }
                return
            }
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                self.sessionQueue.async {
                    self.configureSessionIfNeeded()
                    if !self.captureSession.isRunning {
                        self.captureSession.startRunning()
                    }
                    DispatchQueue.main.async {
                        self.isSessionRunning = self.captureSession.isRunning
                    }
                }
            }
        }
    }

    func stopCameraSession() {
        stopRecording()
        sessionQueue.async {
            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
            }
            DispatchQueue.main.async {
                self.isSessionRunning = false
            }
        }
    }

    private func configureSessionIfNeeded() {
        guard !isConfigured else { return }
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .hd1280x720

        if let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
           captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
        }

        if let audioDevice = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
           captureSession.canAddInput(audioInput) {
            captureSession.addInput(audioInput)
        }

        if captureSession.canAddOutput(movieOutput) {
            captureSession.addOutput(movieOutput)
        }

        captureSession.commitConfiguration()
        isConfigured = true
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startLoopRecording()
        }
    }

    func startLoopRecording() {
        shouldContinueLooping = true
        sessionQueue.async {
            self.configureSessionIfNeeded()
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
            self.beginNextSegment()
        }
    }

    func stopRecording() {
        shouldContinueLooping = false
        DispatchQueue.main.async {
            self.recordingTickTimer?.invalidate()
            self.recordingTickTimer = nil
        }
        sessionQueue.async {
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            }
        }
    }

    func lockCurrentClip(reason: String = "Manuel Kilit") {
        guard isRecording else { return }
        DispatchQueue.main.async {
            if !self.isCurrentClipLocked {
                self.isCurrentClipLocked = true
                self.statusMessage = "Klip koruma altına alındı (\(reason))"
                SpeechService.shared.speak("Video kaydı koruma altına alındı.", force: true)
            }
        }
    }

    private func beginNextSegment() {
        guard !movieOutput.isRecording else { return }
        enforceLoopStorageLimit()

        if let connection = movieOutput.connection(with: .video) {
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

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let stamp = formatter.string(from: Date())
        let fileURL = clipsDirectory.appendingPathComponent("LOOP_\(stamp).mov")
        currentClipURL = fileURL

        DispatchQueue.main.async {
            self.isCurrentClipLocked = false
            self.recordingSeconds = 0
            self.isRecording = true
            self.startSegmentTimer()
        }

        movieOutput.startRecording(to: fileURL, recordingDelegate: self)
    }

    private func startSegmentTimer() {
        recordingTickTimer?.invalidate()
        let maxSeconds = max(30, clipDurationMinutes * 60)
        recordingTickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.recordingSeconds += 1
            if self.recordingSeconds >= maxSeconds {
                self.sessionQueue.async {
                    if self.movieOutput.isRecording {
                        self.movieOutput.stopRecording()
                    }
                }
            }
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        var finalURL = outputFileURL

        if isCurrentClipLocked {
            let lockedName = outputFileURL.lastPathComponent.replacingOccurrences(of: "LOOP_", with: "LOCKED_")
            let lockedURL = clipsDirectory.appendingPathComponent(lockedName)
            try? FileManager.default.moveItem(at: outputFileURL, to: lockedURL)
            finalURL = lockedURL

            if autoSaveLockedToPhotos {
                saveVideoToPhotos(url: finalURL)
            }
        }

        enforceLoopStorageLimit()
        refreshClipsList()

        if shouldContinueLooping {
            sessionQueue.async {
                self.beginNextSegment()
            }
        } else {
            DispatchQueue.main.async {
                self.isRecording = false
                self.isCurrentClipLocked = false
                self.recordingSeconds = 0
                self.recordingTickTimer?.invalidate()
                self.recordingTickTimer = nil
            }
        }
    }

    private func enforceLoopStorageLimit() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: clipsDirectory, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles) else {
            return
        }
        let unlocked = urls.filter { !$0.lastPathComponent.hasPrefix("LOCKED_") }
            .sorted { a, b in
                let dA = (try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                let dB = (try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return dA < dB
            }

        if unlocked.count >= maxLoopClips {
            let removeCount = unlocked.count - maxLoopClips + 1
            for i in 0..<min(removeCount, unlocked.count) {
                try? fm.removeItem(at: unlocked[i])
            }
        }
    }

    func refreshClipsList() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: clipsDirectory, includingPropertiesForKeys: [.creationDateKey, .fileSizeKey], options: .skipsHiddenFiles) else {
            DispatchQueue.main.async { self.clips = [] }
            return
        }

        let list: [DashcamClip] = urls.compactMap { url in
            guard url.pathExtension.lowercased() == "mov" else { return nil }
            let vals = try? url.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
            return DashcamClip(
                id: url.lastPathComponent,
                url: url,
                createdAt: vals?.creationDate ?? Date(),
                fileSizeBytes: Int64(vals?.fileSize ?? 0),
                isLocked: url.lastPathComponent.hasPrefix("LOCKED_")
            )
        }.sorted { $0.createdAt > $1.createdAt }

        DispatchQueue.main.async {
            self.clips = list
        }
    }

    func deleteClip(_ clip: DashcamClip) {
        try? FileManager.default.removeItem(at: clip.url)
        refreshClipsList()
    }

    func saveVideoToPhotos(url: URL, completion: ((Bool) -> Void)? = nil) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self.statusMessage = "Fotoğraflar izni gerekli"
                    completion?(false)
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { success, _ in
                DispatchQueue.main.async {
                    self.statusMessage = success ? "Fotoğraflar galerisine kaydedildi" : "Galeriye kayıt başarısız"
                    completion?(success)
                }
            }
        }
    }

    private func startGSensorMonitoring() {
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = 0.2
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let acc = data?.acceleration else { return }
            let magnitude = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
            self.currentGForce = magnitude
            if self.gSensorEnabled && self.isRecording && !self.isCurrentClipLocked && magnitude >= self.gSensorThreshold {
                self.lockCurrentClip(reason: String(format: "G-Sensör %.1fG", magnitude))
            }
        }
    }

    var formattedRecordingTime: String {
        let m = recordingSeconds / 60
        let s = recordingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
