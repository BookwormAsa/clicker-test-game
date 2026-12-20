import Foundation

enum Tile: Int, Codable, CaseIterable, Identifiable {
    case empty, solid, hazard, crate, bounce, ice, star, speed, lowGravity, checkpoint
    var id: Int { rawValue }
    var colorName: String {
        switch self {
        case .empty: return "White"
        case .solid: return "Black"
        case .hazard: return "Red"
        case .crate: return "Purple"
        case .bounce: return "Blue"
        case .ice: return "Green"
        case .star: return "Yellow"
        case .speed: return "Orange"
        case .lowGravity: return "Cyan"
        case .checkpoint: return "Pink"
        }
    }
    var name: String {
        switch self {
        case .empty: return "Erase"
        case .solid: return "Ground"
        case .hazard: return "Danger"
        case .crate: return "Physics box"
        case .bounce: return "Bounce"
        case .ice: return "Slippery"
        case .star: return "Star"
        case .speed: return "Speed pad"
        case .lowGravity: return "Low gravity"
        case .checkpoint: return "Checkpoint"
        }
    }
    var symbol: String {
        switch self {
        case .empty: return "eraser"
        case .solid: return "square.fill"
        case .hazard: return "exclamationmark.triangle.fill"
        case .crate: return "shippingbox.fill"
        case .bounce: return "arrow.up.to.line"
        case .ice: return "wind"
        case .star: return "star.fill"
        case .speed: return "forward.fill"
        case .lowGravity: return "moon.stars.fill"
        case .checkpoint: return "flag.fill"
        }
    }
    var hex: UInt32 {
        switch self {
        case .empty: return 0xEAE8E1
        case .solid: return 0x273438
        case .hazard: return 0xED5961
        case .crate: return 0xAB6DE0
        case .bounce: return 0x428BEB
        case .ice: return 0x48AE76
        case .star: return 0xEABA38
        case .speed: return 0xF58225
        case .lowGravity: return 0x22CCDD
        case .checkpoint: return 0xF265B3
        }
    }
}

struct Cell: Codable, Equatable { var x: Int; var y: Int }

struct PaperPoint: Codable, Equatable { var x: Double; var y: Double }
struct PaperBounds: Codable, Equatable {
    var x: Double; var y: Double; var width: Double; var height: Double
    func contains(_ x:Double,_ y:Double) -> Bool { x >= self.x && y >= self.y && x <= self.x+width && y <= self.y+height }
}
struct PaperShape: Codable, Equatable {
    var kind: Int
    var points: [PaperPoint]
}
struct PaperObject: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: Int
    var bounds: PaperBounds
    var imagePNG: Data
}
struct PaperDrawing: Codable, Equatable {
    var id = UUID()
    var imageWidth: Int
    var imageHeight: Int
    var backgroundPNG: Data
    var maskWidth: Int
    var maskHeight: Int
    var mask: Data
    var shapes: [PaperShape]
    var objects: [PaperObject]
    var isValid: Bool {
        (1...12288).contains(imageWidth) && (1...12288).contains(imageHeight) &&
        (1...2048).contains(maskWidth) && (1...2048).contains(maskHeight) && mask.count == maskWidth*maskHeight &&
        backgroundPNG.count <= 64_000_000 && objects.count <= 1024 && shapes.count <= 4096 &&
        shapes.allSatisfy { [1,2,4,5,7,8,9].contains($0.kind) && $0.points.count >= 3 && $0.points.count <= 20000 && $0.points.allSatisfy { $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y) } } &&
        objects.allSatisfy { [3,6].contains($0.kind) && $0.imagePNG.count <= 16_000_000 && $0.bounds.x.isFinite && $0.bounds.y.isFinite && $0.bounds.width.isFinite && $0.bounds.height.isFinite && $0.bounds.width > 0 && $0.bounds.height > 0 && $0.bounds.x >= 0 && $0.bounds.y >= 0 && $0.bounds.x+$0.bounds.width <= 1.001 && $0.bounds.y+$0.bounds.height <= 1.001 }
    }
}

struct Level: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "Untitled world"
    var columns = 64
    var rows = 36
    var tiles = Array(repeating: 0, count: 64 * 36)
    var spawn = Cell(x: 4, y: 29)
    var goal = Cell(x: 58, y: 29)
    var requireStars = false
    var modified = Date()
    var paper: PaperDrawing?
    // Nil for old levels. Entries explicitly override the photographed artwork.
    var paperEdits: [Int:Int]?
    var aspect: Double { if let paper { return Double(paper.imageWidth)/Double(paper.imageHeight) }; return Double(columns)/Double(rows) }

    func contains(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < columns && y < rows }
    func tile(_ x: Int, _ y: Int) -> Tile {
        guard contains(x, y), tiles.indices.contains(y * columns + x) else { return .empty }
        return Tile(rawValue: tiles[y * columns + x]) ?? .empty
    }
    mutating func set(_ tile: Tile, _ x: Int, _ y: Int) {
        guard contains(x, y) else { return }
        tiles[y * columns + x] = tile.rawValue
        if paper != nil {
            if paperEdits == nil { paperEdits = [:] }
            paperEdits?[y*columns+x] = tile.rawValue
            let px = (Double(x)+0.5)/Double(columns), py = (Double(y)+0.5)/Double(rows)
            paper?.objects.removeAll { $0.bounds.contains(px,py) || (Int(($0.bounds.x+$0.bounds.width/2)*Double(columns)) == x && Int(($0.bounds.y+$0.bounds.height/2)*Double(rows)) == y) }
        }
    }
    var isValid: Bool {
        (24...128).contains(columns) && (16...72).contains(rows) && tiles.count == columns * rows &&
        tiles.allSatisfy { (0...9).contains($0) } && contains(spawn.x, spawn.y) && contains(goal.x, goal.y) && name.count <= 100 &&
        (paper?.isValid ?? true) && (paperEdits?.allSatisfy { $0.key >= 0 && $0.key < tiles.count && (0...9).contains($0.value) } ?? true)
    }
    var starCount: Int { tiles.filter { $0 == Tile.star.rawValue }.count + (paper?.objects.filter { $0.kind == Tile.star.rawValue }.count ?? 0) }
    var warnings: [String] {
        var result: [String] = []
        if spawn == goal { result.append("Start and finish are in the same spot.") }
        for (label, cell) in [("Start", spawn), ("Finish", goal)] {
            if [.solid, .hazard, .crate, .bounce, .ice].contains(tile(cell.x, cell.y)) {
                result.append("\(label) overlaps an object. Erase the tiles around it.")
            }
        }
        if !tiles.contains(Tile.solid.rawValue) && !tiles.contains(Tile.ice.rawValue) && !(paper?.shapes.contains { $0.kind == 1 || $0.kind == 5 } ?? false) { result.append("There is no solid ground yet.") }
        return result
    }
    mutating func flood(_ tile: Tile, at cell: Cell) {
        let old = self.tile(cell.x, cell.y)
        guard old != tile, contains(cell.x, cell.y) else { return }
        var queue = [cell]; set(tile, cell.x, cell.y)
        var index = 0
        while index < queue.count {
            let c = queue[index]; index += 1
            for n in [Cell(x: c.x-1, y:c.y), Cell(x:c.x+1,y:c.y), Cell(x:c.x,y:c.y-1), Cell(x:c.x,y:c.y+1)] {
                if contains(n.x,n.y) && self.tile(n.x,n.y) == old { set(tile,n.x,n.y); queue.append(n) }
            }
        }
    }
    mutating func line(from a: Cell, to b: Cell, tile: Tile, radius: Int = 0) {
        let count = max(abs(b.x-a.x), abs(b.y-a.y))
        for i in 0...max(count,1) {
            let t = Double(i)/Double(max(count,1))
            let x = Int((Double(a.x)+Double(b.x-a.x)*t).rounded())
            let y = Int((Double(a.y)+Double(b.y-a.y)*t).rounded())
            for dx in -radius...radius { for dy in -radius...radius { set(tile,x+dx,y+dy) } }
        }
    }
    static func blank() -> Level {
        var l = Level()
        for x in 0..<l.columns { l.set(.solid,x,33); l.set(.solid,x,34); l.set(.solid,x,35) }
        return l
    }
    static func demo() -> Level {
        var l = blank(); l.name = "First scribble"
        for x in 14...18 { l.set(.hazard,x,32) }
        for x in 9...13 { l.set(.solid,x,29) }
        for x in 21...26 { l.set(.ice,x,29) }
        for x in 29...32 { l.set(.bounce,x,32) }
        for x in 35...40 { l.set(.solid,x,26) }
        for x in 44...48 { l.set(.solid,x,29) }
        for x in 39...43 { l.set(.hazard,x,32) }
        for c in [Cell(x:11,y:27),Cell(x:24,y:27),Cell(x:37,y:24),Cell(x:47,y:27),Cell(x:55,y:30)] { l.set(.star,c.x,c.y) }
        for y in 30...32 { for x in 50...51 { l.set(.crate,x,y) } }
        l.spawn = Cell(x:4,y:31); l.goal = Cell(x:59,y:31)
        l.set(.checkpoint,8,32)
        return l
    }
}

struct MarkerColor: Codable, Equatable {
    var r: Double; var g: Double; var b: Double
}

enum ColorClassifier {
    static func hsv(r:Double,g:Double,b:Double) -> (h:Double,s:Double,v:Double,chroma:Double) {
        let high = max(r,g,b), low = min(r,g,b), d = high-low
        guard d > 0.00001 else { return (0,0,high,0) }
        var hue = high == r ? (g-b)/d : high == g ? 2+(b-r)/d : 4+(r-g)/d
        hue *= 60; if hue < 0 { hue += 360 }
        return (hue,d/max(high,0.00001),high,d)
    }
    static func hueDistance(_ a:Double,_ b:Double) -> Double { let d = abs(a-b); return min(d,360-d) }
    static func classify(r:Double,g:Double,b:Double,tolerance:Double,matches:[Int:MarkerColor] = [:]) -> Tile {
        let c = hsv(r:r,g:g,b:b)
        if c.v < 0.32 && c.chroma < 0.085 && c.s < 0.35 { return .solid }
        var minSaturation = 0.13-tolerance*0.09
        if let faintest = matches.values.map({ hsv(r:$0.r,g:$0.g,b:$0.b).s }).min() { minSaturation = min(minSaturation,max(0.025,faintest*0.45)) }
        guard c.s >= minSaturation, c.chroma > 0.025-tolerance*0.01, c.v > 0.045 else {
            return c.v < 0.22+tolerance*0.18 ? .solid : .empty
        }
        var hues: [(Tile,Double)] = [(.hazard,0),(.speed,30),(.star,55),(.ice,135),(.lowGravity,185),(.bounce,220),(.crate,280),(.checkpoint,325)]
        for i in hues.indices {
            if let sample = matches[hues[i].0.rawValue] { hues[i].1 = hsv(r:sample.r,g:sample.g,b:sample.b).h }
        }
        return hues.min { hueDistance(c.h,$0.1) < hueDistance(c.h,$1.1) }?.0 ?? .empty
    }
}

