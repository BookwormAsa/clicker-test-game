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
            for (i,color) in [UIColor.orange,.cyan,UIColor(red:1,green:0.4,blue:0.75,alpha:1)].enumerated() {
                color.setFill(); ctx.fill(CGRect(x:50+i*100,y:120,width:40,height:40))
            }
            UIColor(red:0.70,green:0.65,blue:0.78,alpha:1).setFill(); ctx.fill(CGRect(x:100,y:220,width:50,height:40))
            UIColor(red:0.82,green:0.90,blue:0.84,alpha:1).setFill(); ctx.fill(CGRect(x:230,y:220,width:50,height:40))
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
        precondition(paper.objects.filter { $0.kind == 3 }.count == 2 && paper.objects.filter { $0.kind == 6 }.count == 1)
        for (x,kind) in [(70,7),(170,8),(270,9)] { precondition(paper.mask[140*paper.maskWidth+x] == UInt8(kind)) }
        precondition(paper.mask[240*paper.maskWidth+120] == 3 && paper.mask[240*paper.maskWidth+250] == 5,"Faded purple and green must survive the full importer")
        precondition(paper.shapes.contains { $0.kind == 1 } && paper.shapes.contains { $0.kind == 2 } && paper.shapes.contains { $0.kind == 4 } && paper.shapes.contains { $0.kind == 5 })
        precondition(HeroArt.image.size.width > 100,"Character asset missing")
        for n in 1...12 {
            guard let url = Bundle.main.url(forResource:String(format:"impact-%02d",n),withExtension:"wav",subdirectory:"GameAssets"), let clip = try? AVAudioPlayer(contentsOf:url) else { preconditionFailure("Missing impact audio") }
            precondition(clip.duration > 0.1 && clip.duration < 1.5)
        }
        let warm = UIGraphicsImageRenderer(size:CGSize(width:320,height:180),format:format).image { ctx in
            UIColor(red:0.94,green:0.88,blue:0.78,alpha:1).setFill(); ctx.fill(CGRect(x:0,y:0,width:320,height:180))
            UIColor(red:0.52*0.94,green:0.28*0.88,blue:0.68*0.78,alpha:1).setFill(); ctx.fill(CGRect(x:30,y:40,width:60,height:50))
            UIColor(red:0.30*0.94,green:0.65*0.88,blue:0.38*0.78,alpha:1).setFill(); ctx.fill(CGRect(x:130,y:40,width:60,height:50))
        }
        guard let warmCG = warm.cgImage, let warmPaper = DrawingReader.read(warmCG,columns:320,sensitivity:0.65)?.paper else { preconditionFailure("Warm-light scan failed") }
        precondition(warmPaper.mask[60*320+50] == 3 && warmPaper.mask[60*320+150] == 5,"Lighting correction must recognize purple and green under a warm cast")
        neutralInkRegression()
        thinInkRegression()
        brightInkRegression()
        assignedInkRegression()
        print("Native import checks passed: nine colors, faded ink, warm lighting, original photo, white cutout holes, character and audio")
    }
    private static func assignedInkRegression() {
        let image = PaperFixture.image
        let purple = MarkerColor(r:0.5,g:0,b:0.5)
        // A purple marker can deliberately mean bounce instead of a crate.
        let samples = [InkSample(color:purple,kind:4),InkSample(color:MarkerColor(r:0.7,g:0.6,b:0.8),kind:4)]
        guard let cg = image.cgImage, let level = DrawingReader.read(cg,columns:768,sensitivity:0.65,inkSamples:samples), let paper = level.paper else { preconditionFailure("Assigned ink import failed") }
        precondition(paper.mask[145*768+407] == 4,"Explicit ink assignment must override automatic purple classification")
        precondition(!paper.objects.contains { $0.kind == 3 },"Reassigned purple must not leave an invisible crate behind")
        precondition(paper.mask[400*768+400] == 1,"Learning purple must not swallow black ground")
        guard let decoded = try? JSONDecoder().decode(Level.self,from:JSONEncoder().encode(level)), let saved = decoded.paper,
              let restored = PaperImages.restored(saved)?.cgImage else { preconditionFailure("Saved source photo round trip failed") }
        precondition(saved.inkSamples == samples && saved.scanSensitivity == 0.65 && saved.sourcePNG != nil)
        precondition(DrawingReader.rgba(restored) == DrawingReader.rgba(cg),"Recheck must recover the same original pixels after saving")
        // Older worlds have no stored source. Rebuild the original from cutouts.
        guard var legacy = DrawingReader.read(cg,columns:768,sensitivity:0.65)?.paper else { preconditionFailure("Legacy test failed") }
        legacy.sourcePNG = nil; legacy.inkSamples = nil; legacy.scanSensitivity = nil
        guard let oldPhoto = PaperImages.restored(legacy)?.cgImage else { preconditionFailure("Legacy photo restoration failed") }
        precondition(DrawingReader.rgba(oldPhoto) == DrawingReader.rgba(cg),"Recheck must also work on previously saved paper worlds")
        print("Assigned ink regression passed: arbitrary roles, source pixels, persisted multiple samples, legacy photo restoration")
    }
    private static func brightInkRegression() {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let image = UIGraphicsImageRenderer(size:CGSize(width:320,height:180),format:format).image { ctx in
            // The border is in shade while large pastel regions are more brightly lit.
            UIColor(white:0.82,alpha:1).setFill(); ctx.fill(CGRect(x:0,y:0,width:320,height:180))
            UIColor(red:0.90,green:0.85,blue:0.98,alpha:1).setFill(); ctx.fill(CGRect(x:30,y:30,width:120,height:120))
            UIColor(red:0.85,green:0.98,blue:0.88,alpha:1).setFill(); ctx.fill(CGRect(x:170,y:30,width:120,height:120))
        }
        guard let cg = image.cgImage, let paper = DrawingReader.read(cg,columns:320,sensitivity:0.65)?.paper else { preconditionFailure("Bright-ink scan failed") }
        precondition(paper.mask[90*320+90] == 3 && paper.mask[90*320+230] == 5,"Paper normalization must not clip bright pastel purple/green into white")
        precondition(paper.mask[10*320+10] == 0,"Shaded unmarked paper must stay background")
        print("Bright-ink regression passed: large pastel regions keep their color against shaded paper")
    }
    private static func thinInkRegression() {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let image = UIGraphicsImageRenderer(size:CGSize(width:640,height:320),format:format).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x:0,y:0,width:640,height:320))
            UIColor(red:0.70,green:0.65,blue:0.78,alpha:1).setFill(); ctx.fill(CGRect(x:40,y:61,width:500,height:1))
            UIColor(red:0.82,green:0.90,blue:0.84,alpha:1).setFill(); ctx.fill(CGRect(x:40,y:141,width:500,height:1))
        }
        guard let cg = image.cgImage, let paper = DrawingReader.read(cg,columns:160,sensitivity:0.65)?.paper else { preconditionFailure("Thin-ink scan failed") }
        let purple = (12..<132).filter { paper.mask[15*160+$0] == 3 }.count
        let green = (12..<132).filter { paper.mask[35*160+$0] == 5 }.count
        precondition(purple >= 118 && green >= 118,"Downsampling must not wash one-pixel purple or green strokes into white paper")
        print("Thin-ink regression passed: purple and green lines survive 4x downsampling")
    }
    private static func neutralInkRegression() {
        let w = 480, h = 300
        let swatches: [(x:Int,y:Int,width:Int,height:Int,color:MarkerColor,kind:Int)] = [
            (20,25,110,45,MarkerColor(r:0.20,g:0.16,b:0.13),1),
            (175,25,110,45,MarkerColor(r:0.38,g:0.34,b:0.30),1),
            (335,25,110,45,MarkerColor(r:0.50,g:0.40,b:0.30),1),
            (20,110,110,45,MarkerColor(r:0.36,g:0.51,b:0.40),5),
            (175,110,110,45,MarkerColor(r:0.55,g:0.39,b:0.68),3),
            (335,110,110,45,MarkerColor(r:0.95,g:0.50,b:0.08),7),
            (20,195,110,45,MarkerColor(r:0.82,g:0.90,b:0.84),5),
            (175,195,110,45,MarkerColor(r:0.70,g:0.65,b:0.78),3)
        ]
        var bytes = [UInt8](repeating:255,count:w*h*4)
        for y in 0..<h { for x in 0..<w {
            let swatch = swatches.first { x >= $0.x && x < $0.x+$0.width && y >= $0.y && y < $0.y+$0.height }
            let c = swatch?.color ?? MarkerColor(r:1,g:1,b:1)
            let shade = 0.86+0.14*Double(x)/Double(w)
            let noise = Double((x*13+y*17)%7-3)*0.001
            let rgb = [c.r*0.92*shade+noise,c.g*0.88*shade+noise,c.b*0.82*shade+noise]
            for channel in 0..<3 { bytes[(y*w+x)*4+channel] = UInt8(max(0,min(255,Int((rgb[channel]*255).rounded())))) }
        } }
        guard let data = DrawingReader.png(bytes,width:w,height:h), let cg = UIImage(data:data)?.cgImage,
              let paper = DrawingReader.read(cg,columns:w,sensitivity:0.65)?.paper else { preconditionFailure("Neutral ink regression scan failed") }
        var falseOrange = 0
        for swatch in swatches {
            var correct = 0, count = 0
            for y in swatch.y+4..<swatch.y+swatch.height-4 { for x in swatch.x+4..<swatch.x+swatch.width-4 {
                let found = paper.mask[y*w+x]; count += 1
                if found == UInt8(swatch.kind) { correct += 1 }
                if swatch.kind == 1 && found == 7 { falseOrange += 1 }
            } }
            precondition(Double(correct)/Double(count) > 0.97,"Realistic warm/noisy swatch misclassified: expected \(swatch.kind), got \(correct)/\(count)")
        }
        precondition(falseOrange == 0,"Warm black strokes must never become orange")
        print("Neutral ink regression passed: zero orange errors on warm black; green/purple retained under noise and shading")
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
            for x in stride(from:60,through:95,by:10) { ctx.fill(CGRect(x:x,y:335,width:6,height:5)) }
            UIColor.purple.setFill(); UIBezierPath(ovalIn:CGRect(x:380,y:110,width:55,height:70)).fill()
            UIColor.yellow.setFill(); UIBezierPath(ovalIn:CGRect(x:300,y:250,width:24,height:24)).fill()
            UIColor.red.setFill(); UIBezierPath(roundedRect:CGRect(x:610,y:318,width:90,height:22),cornerRadius:9).fill()
            UIColor.blue.setFill(); UIBezierPath(roundedRect:CGRect(x:490,y:312,width:50,height:20),cornerRadius:10).fill()
            UIColor.green.setFill(); UIBezierPath(roundedRect:CGRect(x:250,y:310,width:45,height:15),cornerRadius:5).fill()
            UIColor.cyan.setFill(); UIBezierPath(ovalIn:CGRect(x:210,y:230,width:75,height:80)).fill()
            UIColor(red:1,green:0.4,blue:0.75,alpha:1).setFill(); ctx.fill(CGRect(x:125,y:292,width:16,height:24))
            // Orange ink is preserved while also acting as a speed surface.
            let doodle = UIBezierPath(); doodle.move(to:CGPoint(x:70,y:110)); doodle.addCurve(to:CGPoint(x:180,y:130),controlPoint1:CGPoint(x:110,y:50),controlPoint2:CGPoint(x:140,y:190))
            UIColor.orange.setStroke(); doodle.lineWidth = 7; doodle.stroke()
        }
    }
}
