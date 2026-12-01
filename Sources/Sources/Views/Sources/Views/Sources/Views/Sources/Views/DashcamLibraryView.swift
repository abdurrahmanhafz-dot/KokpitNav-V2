import SwiftUI
import AVKit

struct DashcamLibraryView: View {
    @ObservedObject var dashcam: DashcamManager
    @State private var selectedClip: DashcamClip?
    @State private var feedbackText: String = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack {
                if !feedbackText.isEmpty {
                    Text(feedbackText)
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.green)
                        .clipShape(Capsule())
                        .padding(.top, 6)
                }

                if dashcam.clips.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "video.slash")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("Henüz kaydedilmiş araç kamerası klibi yok.")
                            .foregroundColor(.secondary)
                        Text("Sağ üstteki kamera penceresinden 'Kaydet' butonuna basarak döngüsel kaydı başlatabilirsiniz.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(dashcam.clips) { clip in
                            HStack(spacing: 12) {
                                Image(systemName: clip.isLocked ? "lock.shield.fill" : "video.fill")
                                    .font(.title2)
                                    .foregroundColor(clip.isLocked ? .orange : .blue)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(clip.isLocked ? "Korumalı Kaza/Olay Klibi" : "Döngüsel Kayıt")
                                        .font(.headline)
                                    Text("\(clip.formattedDate) · \(clip.formattedSize)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                Button(action: { selectedClip = clip }) {
                                    Image(systemName: "play.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(.blue)
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    dashcam.saveVideoToPhotos(url: clip.url) { ok in
                                        feedbackText = ok ? "Fotoğraflar galerisine aktarıldı" : "Aktarım için Fotoğraflar izni gerekli"
                                    }
                                }) {
                                    Image(systemName: "square.and.arrow.down")
                                        .font(.title3)
                                        .foregroundColor(.green)
                                }
                                .buttonStyle(.plain)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    dashcam.deleteClip(clip)
                                } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Araç Kamerası Klipleri (\(dashcam.clips.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { dashcam.refreshClipsList() }) {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .sheet(item: $selectedClip) { clip in
                VideoPlayer(player: AVPlayer(url: clip.url))
                    .ignoresSafeArea()
            }
        }
        .onAppear {
            dashcam.refreshClipsList()
        }
    }
}
