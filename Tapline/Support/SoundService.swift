import AVFoundation
import Foundation

@MainActor
final class SoundService {
    var isEnabled = true
    private var players: [String: AVAudioPlayer] = [:]

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        preload()
    }

    func playHit() { play("hit") }
    func playDecoy() { play("decoy") }
    func playCountdown() { play("countdown") }
    func playFinish() { play("finish") }
    func playBeat() { play("beat") }

    private func play(_ name: String) {
        guard isEnabled else { return }
        players[name]?.currentTime = 0
        players[name]?.play()
    }

    private func preload() {
        for name in ["hit", "decoy", "countdown", "finish", "beat"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "aiff", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: name, withExtension: "aiff") {
                players[name] = try? AVAudioPlayer(contentsOf: url)
                players[name]?.prepareToPlay()
            }
        }
    }
}
