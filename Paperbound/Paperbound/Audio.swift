import UIKit
import AVFoundation
import SpriteKit

enum HeroArt {
    static var image: UIImage {
        UIImage(contentsOfFile:Bundle.main.url(forResource:"hero",withExtension:"png",subdirectory:"GameAssets")?.path ?? "") ?? UIImage(systemName:"person.fill")!
    }
    static var texture: SKTexture { let t = SKTexture(image:image); t.filteringMode = .nearest; return t }
}

final class ImpactAudio {
    private var players: [AVAudioPlayer] = []
    private var lastIndex = -1
    var enabled = true
    init() {
        // Ambient audio respects the phone's silent switch and other playing audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient,mode:.default)
        try? AVAudioSession.sharedInstance().setActive(true)
        for i in 1...12 {
            if let url = Bundle.main.url(forResource:String(format:"impact-%02d",i),withExtension:"wav",subdirectory:"GameAssets"),
               let player = try? AVAudioPlayer(contentsOf:url) {
                player.prepareToPlay(); players.append(player)
            }
        }
    }
    func hit(strength:CGFloat) {
        guard enabled, !players.isEmpty else { return }
        var index = Int.random(in:0..<players.count)
        if index == lastIndex && players.count > 1 { index = (index+1)%players.count }
        lastIndex = index
        let player = players[index]
        player.currentTime = 0; player.volume = Float(min(1,max(0.65,strength/12)))
        player.play()
    }
    func stop() { players.forEach { $0.stop() } }
}
