import SwiftUI

struct SettingsSheetView: View {
    @ObservedObject var location: LocationManager
    @ObservedObject var dashcam: DashcamManager
    @ObservedObject var speedCamera: SpeedCameraManager
    @Binding var isDarkMode: Bool
    @State private var voiceEnabled: Bool = SpeechService.shared.isVoiceEnabled
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Sürüş ve Simülasyon") {
                    Toggle("Test Sürüşü (Demo Modu)", isOn: Binding(
                        get: { location.isDemoMode },
                        set: { newVal in
                            if newVal { location.startDemoMode() } else { location.stopDemoMode() }
                        }
                    ))
                    Toggle("Gece Teması (Karanlık Kokpit)", isOn: $isDarkMode)
                    Toggle("Türkçe Sesli Yönlendirme & Uyarılar", isOn: $voiceEnabled)
                        .onChange(of: voiceEnabled) { val in
                            SpeechService.shared.isVoiceEnabled = val
                        }
                }

                Section("Döngüsel Araç Kamerası (Dashcam)") {
                    Picker("Klip Süresi", selection: $dashcam.clipDurationMinutes) {
                        Text("1 Dakika").tag(1)
                        Text("3 Dakika").tag(3)
                        Text("5 Dakika").tag(5)
                    }
                    Stepper("Maks. Döngü Klip Sayısı: \(dashcam.maxLoopClips)", value: $dashcam.maxLoopClips, in: 3...20)
                    Toggle("G-Sensör Darbe Kilidi", isOn: $dashcam.gSensorEnabled)
                    VStack(alignment: .leading) {
                        Text(String(format: "G-Sensör Hassasiyeti: %.1f G", dashcam.gSensorThreshold))
                            .font(.subheadline)
                        Slider(value: $dashcam.gSensorThreshold, in: 1.6...4.0, step: 0.2)
                    }
                    Toggle("Kilitli Klipleri Fotoğraflar'a Kaydet", isOn: $dashcam.autoSaveLockedToPhotos)
                }

                Section("Hız Sınırı & Sabit EDS Uyarıları") {
                    Stepper("Hız Alarm Sınırı: \(location.speedLimitWarningKmh) km/s", value: $location.speedLimitWarningKmh, in: 50...150, step: 2)
                    Stepper("EDS Uyarı Mesafesi: \(Int(speedCamera.warningDistanceThreshold)) m", value: $speedCamera.warningDistanceThreshold, in: 200...1000, step: 100)
                    HStack {
                        Text("Haritadaki Toplam EDS Noktası")
                        Spacer()
                        Text("\(speedCamera.cameras.count)")
                            .foregroundColor(.secondary)
                    }
                }

                Section("Yol Bilgisayarı") {
                    HStack {
                        Text("Mesafe")
                        Spacer()
                        Text(String(format: "%.2f km", location.tripDistanceKm))
                    }
                    HStack {
                        Text("Maksimum Hız")
                        Spacer()
                        Text("\(location.maxSpeedKmh) km/s")
                    }
                    HStack {
                        Text("Ortalama Hız")
                        Spacer()
                        Text("\(location.avgSpeedKmh) km/s")
                    }
                    Button("Yol Bilgisayarını Sıfırla", role: .destructive) {
                        location.resetTrip()
                    }
                }
            }
            .navigationTitle("Kokpit Ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { dismiss() }
                }
            }
        }
    }
}
