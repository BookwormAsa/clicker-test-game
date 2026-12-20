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
        print("Level checks passed: serialization, validation, brush, flood fill, bounds, markers, six-color classifier")
    }
}
