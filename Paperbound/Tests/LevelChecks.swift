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
        let colors: [(Double,Double,Double,Tile)] = [(0.05,0.05,0.05,.solid),(0.9,0.1,0.1,.hazard),(0.65,0.2,0.9,.crate),(0.1,0.3,0.9,.bounce),(0.1,0.8,0.3,.ice),(0.95,0.8,0.1,.star),(1,1,1,.empty),(0.8,0.8,0.8,.empty)]
        for (r,g,b,tile) in colors {
            precondition(ColorClassifier.classify(r:r,g:g,b:b,tolerance:0.5) == tile,"Drawing colors must map to the six documented objects")
        }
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
        print("Level checks passed: serialization, validation, brush, flood fill, bounds, markers, six-color classifier")
    }
}
