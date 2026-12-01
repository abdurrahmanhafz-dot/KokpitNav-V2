import Foundation
import AVFoundation

final class SpeechService {
    static let shared = SpeechService()

    private let synthesizer = AVSpeechSynthesizer()
    var isVoiceEnabled: Bool = true
    private var lastSpokenText: String = ""
    private var lastSpokenTime: Date = .distantPast

    private init() {}

    func speak(_ text: String, force: Bool = false) {
        guard isVoiceEnabled else { return }
        let now = Date()
        if !force && text == lastSpokenText && now.timeIntervalSince(lastSpokenTime) < 12 {
            return
        }
        lastSpokenText = text
        lastSpokenTime = now

        DispatchQueue.main.async {
            if self.synthesizer.isSpeaking {
                self.synthesizer.stopSpeaking(at: .immediate)
            }
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "tr-TR")
            utterance.rate = 0.51
            utterance.pitchMultiplier = 1.0
            utterance.volume = 1.0
            self.synthesizer.speak(utterance)
        }
    }
}
