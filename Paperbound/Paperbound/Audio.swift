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
    private(set) var playCount = 0
    init() {
        // Game effects use media volume even when the ringer is silenced.
        try? AVAudioSession.sharedInstance().setCategory(.playback,mode:.default,options:[.mixWithOthers])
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
        try? AVAudioSession.sharedInstance().setActive(true)
        player.currentTime = 0; player.volume = 1
        player.prepareToPlay()
        if player.play() { playCount += 1 }
    }
    func stop() { players.forEach { $0.stop() } }
}
