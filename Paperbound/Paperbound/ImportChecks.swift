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
        guard let cg = image.cgImage, let level = DrawingReader.read(cg,columns:640,sensitivity:0.5), let paper = level.paper else { preconditionFailure("Image conversion failed") }
        precondition(level.rows == 36 && level.isValid && level.tiles.allSatisfy { $0 == 0 },"Photos must not become visible tiles")
        for (i,tile) in [Tile.solid,.hazard,.crate,.bounce,.ice].enumerated() {
            let pixel = 40*paper.maskWidth+40+i*90
            precondition(paper.mask[pixel] == UInt8(tile.rawValue),"Photo raster orientation or color classification failed at \(tile)")
        }
        precondition(level.starCount == 1,"A yellow drawing must collapse to one collectible")
        precondition(paper.mask[0] == 0 && paper.mask[300*paper.maskWidth+40] == 0,"White background must stay empty")
        guard let background = UIImage(data:paper.backgroundPNG)?.cgImage, let originalPixels = DrawingReader.rgba(cg), let cleanPixels = DrawingReader.rgba(background) else { preconditionFailure("Paper PNG missing") }
        precondition(background.width == cg.width && background.height == cg.height,"Original artwork resolution must be retained")
        let redIndex = (40*640+130)*4
        precondition(Array(originalPixels[redIndex..<redIndex+4]) == Array(cleanPixels[redIndex..<redIndex+4]),"Static red ink must remain exactly unchanged")
        let purpleIndex = (40*640+220)*4
        precondition(cleanPixels[purpleIndex] == 255 && cleanPixels[purpleIndex+1] == 255 && cleanPixels[purpleIndex+2] == 255,"Physics-object source pixels must become white paper")
        precondition(paper.objects.filter { $0.kind == 3 }.count == 1 && paper.objects.filter { $0.kind == 6 }.count == 1)
        precondition(paper.shapes.contains { $0.kind == 1 } && paper.shapes.contains { $0.kind == 2 } && paper.shapes.contains { $0.kind == 4 } && paper.shapes.contains { $0.kind == 5 })
        precondition(HeroArt.image.size.width > 100,"Character asset missing")
        for n in 1...12 {
            guard let url = Bundle.main.url(forResource:String(format:"impact-%02d",n),withExtension:"wav",subdirectory:"GameAssets"), let clip = try? AVAudioPlayer(contentsOf:url) else { preconditionFailure("Missing impact audio") }
            precondition(clip.duration > 0.1 && clip.duration < 1.5)
        }
        print("Native import checks passed: image orientation, all six colors, connected stars, character, twelve audio clips")
    }
}

enum PaperFixture {
    static var image: UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:768,height:432),format:format).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x:0,y:0,width:768,height:432))
            let ground = UIBezierPath(); ground.move(to:CGPoint(x:0,y:340)); ground.addLine(to:CGPoint(x:100,y:340))
            ground.addCurve(to:CGPoint(x:240,y:320),controlPoint1:CGPoint(x:140,y:340),controlPoint2:CGPoint(x:180,y:290))
            ground.addLine(to:CGPoint(x:768,y:340)); ground.addLine(to:CGPoint(x:768,y:432)); ground.addLine(to:CGPoint(x:0,y:432)); ground.close()
            UIColor.black.setFill(); ground.fill()
            UIColor.purple.setFill(); UIBezierPath(ovalIn:CGRect(x:380,y:110,width:55,height:70)).fill()
            UIColor.yellow.setFill(); UIBezierPath(ovalIn:CGRect(x:300,y:250,width:24,height:24)).fill()
            UIColor.red.setFill(); UIBezierPath(roundedRect:CGRect(x:610,y:318,width:90,height:22),cornerRadius:9).fill()
            UIColor.blue.setFill(); UIBezierPath(roundedRect:CGRect(x:490,y:312,width:50,height:20),cornerRadius:10).fill()
            UIColor.green.setFill(); UIBezierPath(roundedRect:CGRect(x:250,y:310,width:45,height:15),cornerRadius:5).fill()
            // Non-gameplay orange marks must stay in the visible photograph too.
            let doodle = UIBezierPath(); doodle.move(to:CGPoint(x:70,y:110)); doodle.addCurve(to:CGPoint(x:180,y:130),controlPoint1:CGPoint(x:110,y:50),controlPoint2:CGPoint(x:140,y:190))
            UIColor.orange.setStroke(); doodle.lineWidth = 7; doodle.stroke()
        }
    }
}
