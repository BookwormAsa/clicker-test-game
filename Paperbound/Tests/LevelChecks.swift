import Foundation

@main struct LevelChecks {
    static func main() throws {
        let demo = Level.demo()
        precondition(demo.isValid && demo.warnings.isEmpty && demo.starCount == 5)
        let copy = try JSONDecoder().decode(Level.self,from:JSONEncoder().encode(demo))
        precondition(copy == demo,"Levels must round-trip without losing markers or settings")
        var invalid = demo; invalid.columns = 1000; precondition(!invalid.isValid)
        invalid = demo; invalid.tiles[0] = 100; precondition(!invalid.isValid)
        invalid = demo; invalid.spawn.x = -1; precondition(!invalid.isValid)
        var level = Level.blank()
        level.line(from:Cell(x:2,y:2),to:Cell(x:6,y:6),tile:.hazard)
        for i in 2...6 { precondition(level.tile(i,i) == .hazard,"Brush interpolation must not leave gaps") }
        level.flood(.bounce,at:Cell(x:0,y:0))
        precondition(level.tile(0,0) == .bounce && level.tile(4,4) == .hazard && level.tile(0,35) == .solid)
        let before = level; level.set(.star,-1,0); precondition(level == before)
        level.spawn = level.goal; precondition(!level.warnings.isEmpty)
        let colors: [(Double,Double,Double,Tile)] = [(0.05,0.05,0.05,.solid),(0.9,0.1,0.1,.hazard),(0.65,0.2,0.9,.crate),(0.1,0.3,0.9,.bounce),(0.1,0.8,0.3,.ice),(0.95,0.8,0.1,.star),(1,0.5,0,.speed),(0.1,0.8,0.9,.lowGravity),(1,0.4,0.75,.checkpoint),(0.10,0.04,0.15,.crate),(0.04,0.14,0.07,.ice),(0.82,0.90,0.84,.ice),(0.70,0.65,0.78,.crate),(1,1,1,.empty),(0.8,0.8,0.8,.empty)]
        for (r,g,b,tile) in colors {
            precondition(ColorClassifier.classify(r:r,g:g,b:b,tolerance:0.5) == tile,"Nine colors, including dark and faded ink, must classify correctly: \(tile)")
        }
        let customPurple = MarkerColor(r:0.28,g:0.35,b:0.76)
        precondition(ColorClassifier.classify(r:customPurple.r,g:customPurple.g,b:customPurple.b,tolerance:0.5,matches:[3:customPurple]) == .crate)
        let customGreen = MarkerColor(r:0.2,g:0.7,b:0.62)
        precondition(ColorClassifier.classify(r:customGreen.r,g:customGreen.g,b:customGreen.b,tolerance:0.5,matches:[5:customGreen]) == .ice)
        let warmBlacks = [MarkerColor(r:0.20,g:0.16,b:0.13),MarkerColor(r:0.38,g:0.34,b:0.30),MarkerColor(r:0.32,g:0.24,b:0.18),MarkerColor(r:0.50,g:0.40,b:0.30)]
        for sensitivity in [0.0,0.5,1.0] { for ink in warmBlacks {
            precondition(ColorClassifier.classify(r:ink.r,g:ink.g,b:ink.b,tolerance:sensitivity) == .solid,"Warm/washed-out black must never become orange")
        } }
        precondition(ColorClassifier.classify(r:0.8,g:0.7,b:0.6,tolerance:1) == .empty,"Weak paper-like color must not be forced into orange")
        let grayInk = MarkerColor(r:0.60,g:0.60,b:0.60)
        let white = MarkerColor(r:1,g:1,b:1)
        let paleInk = MarkerColor(r:0.85,g:0.88,b:0.85)
        let lightGray = MarkerColor(r:0.8,g:0.8,b:0.8)
        precondition(InkMatcher.classify(white,samples:[InkSample(color:lightGray,kind:1),InkSample(color:paleInk,kind:5)],tolerance:1) == nil,"Learned faint ink must never capture white paper")
        precondition(InkMatcher.classify(paleInk,samples:[InkSample(color:paleInk,kind:3)],tolerance:0.5) == .crate,"A learned shade can map to any behavior")
        let faintGreen = MarkerColor(r:0.52,g:0.58,b:0.54), faintPurple = MarkerColor(r:0.58,g:0.55,b:0.62)
        precondition(ColorClassifier.classify(r:faintGreen.r,g:faintGreen.g,b:faintGreen.b,tolerance:0.5,matches:[1:grayInk,5:faintGreen]) == .ice,"Sampling black must not swallow an explicitly sampled faint green")
        precondition(ColorClassifier.classify(r:faintPurple.r,g:faintPurple.g,b:faintPurple.b,tolerance:0.5,matches:[1:grayInk,3:faintPurple]) == .crate,"Sampling black must not swallow an explicitly sampled faint purple")
        var mask = [UInt8](repeating:0,count:100)
        for y in 2..<8 { for x in 2..<4 { mask[y*10+x] = 1 } }
        for y in 6..<8 { for x in 4..<8 { mask[y*10+x] = 1 } }
        let outlines = PaperGeometry.contours(mask:mask,width:10,height:10)
        precondition(outlines.count == 1 && outlines[0].points.count == 6,"Concave ink must retain its L-shaped boundary")
        mask = [UInt8](repeating:0,count:100)
        for y in 1..<9 { for x in 1..<9 where x == 1 || x == 8 || y == 1 || y == 8 { mask[y*10+x] = 1 } }
        precondition(PaperGeometry.contours(mask:mask,width:10,height:10).count == 2,"Interior holes need separate boundaries")
        mask = [UInt8](repeating:0,count:100); mask[11] = 1; mask[22] = 1
        precondition(PaperGeometry.contours(mask:mask,width:10,height:10).count == 2,"Diagonal marks must not become one self-crossing path")
        let legacy = try JSONSerialization.jsonObject(with:JSONEncoder().encode(demo)) as! [String:Any]
        let legacyData = try JSONSerialization.data(withJSONObject:legacy.filter { $0.key != "paper" && $0.key != "paperEdits" })
        let decodedLegacy = try JSONDecoder().decode(Level.self,from:legacyData)
        precondition(decodedLegacy.isValid,"Older levels must remain loadable")
        print("Level checks passed: serialization, contour geometry, old-level compatibility, nine colors, dark/faded ink and marker calibration")
    }
}

