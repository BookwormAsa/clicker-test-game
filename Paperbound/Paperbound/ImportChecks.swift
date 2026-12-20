import UIKit
import AVFoundation

// Runs only under the simulator UI-test launch argument; no test screen in the app.
enum ImportChecks {
    static func run() {
        let size = CGSize(width:640,height:360)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let image = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(origin:.zero,size:size))
            for (i,color) in [UIColor.black,.red,.purple,.blue,.green,.yellow].enumerated() {
                color.setFill(); ctx.fill(CGRect(x:20+i*90,y:20,width:50,height:50))
            }
        }
        guard let cg = image.cgImage, let level = DrawingReader.read(cg,columns:64,sensitivity:0.5) else { preconditionFailure("Image conversion failed") }
        precondition(level.rows == 36 && level.isValid)
        for (i,tile) in [Tile.solid,.hazard,.crate,.bounce,.ice].enumerated() {
            precondition(level.tile(4+i*9,4) == tile,"Photo raster orientation or color classification failed at \(tile)")
        }
        precondition(level.starCount == 1,"A yellow drawing must collapse to one collectible")
        precondition(level.tile(0,0) == .empty && level.tile(4,30) == .empty,"White background must stay empty")
        precondition(HeroArt.image.size.width > 100,"Character asset missing")
        for n in 1...12 {
            guard let url = Bundle.main.url(forResource:String(format:"impact-%02d",n),withExtension:"wav",subdirectory:"GameAssets"), let clip = try? AVAudioPlayer(contentsOf:url) else { preconditionFailure("Missing impact audio") }
            precondition(clip.duration > 0.1 && clip.duration < 1.5)
        }
        print("Native import checks passed: image orientation, all six colors, connected stars, character, twelve audio clips")
    }
}
