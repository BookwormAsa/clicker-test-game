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
    // Optional so worlds saved before 1.3 continue to decode.
    var sourcePNG: Data?
    var inkSamples: [InkSample]?
    var scanSensitivity: Double?
    var isValid: Bool {
        (1...12288).contains(imageWidth) && (1...12288).contains(imageHeight) &&
        (1...2048).contains(maskWidth) && (1...2048).contains(maskHeight) && mask.count == maskWidth*maskHeight &&
        backgroundPNG.count <= 64_000_000 && (sourcePNG?.count ?? 0) <= 64_000_000 && objects.count <= 1024 && shapes.count <= 4096 &&
        (inkSamples?.count ?? 0) <= 100 && (inkSamples?.allSatisfy { (0...9).contains($0.kind) && [$0.color.r,$0.color.g,$0.color.b].allSatisfy { $0.isFinite && (0...1).contains($0) } } ?? true) &&
        (scanSensitivity.map { $0.isFinite && (0...1).contains($0) } ?? true) &&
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

struct InkSample: Codable, Equatable, Identifiable {
    var id = UUID()
    var color: MarkerColor
    var kind: Int
}

// Match a marker's chroma direction as well as its actual Lab color.
// Mixing ink with white paper changes its strength much more than its direction.
// Several independent samples can describe the same marker under uneven light.
enum InkMatcher {
    static func distance(_ color:MarkerColor,_ sample:MarkerColor) -> Double {
        let p = ColorClassifier.lab(r:color.r,g:color.g,b:color.b)
        let s = ColorClassifier.lab(r:sample.r,g:sample.g,b:sample.b)
        let chroma = hypot(p.a-s.a,p.b-s.b)
        return hypot(chroma,0.25*(p.l-s.l))
    }
    static func classify(_ color:MarkerColor,samples:[InkSample],tolerance:Double) -> Tile? {
        let p = ColorClassifier.lab(r:color.r,g:color.g,b:color.b)
        var winner: (kind:Int,score:Double)?
        for sample in samples where (0...9).contains(sample.kind) {
            let s = ColorClassifier.lab(r:sample.color.r,g:sample.color.g,b:sample.color.b)
            let d = distance(color,sample.color)
            var score = d
            var accepted = d < 4+6*tolerance
            if sample.kind == 0 { accepted = d < 3 && abs(p.l-s.l) < 10 }
            if s.chroma < 4 && p.chroma > 6 { accepted = false }
            if s.chroma < 4 && abs(p.l-s.l) > 12 { accepted = false }
            if sample.kind != 0 && s.chroma >= 4 && p.chroma < max(2,s.chroma*0.15) { accepted = false }
            if sample.kind != 0 && p.chroma > 4 && s.chroma > 4 {
                let cosine = (p.a*s.a+p.b*s.b)/(p.chroma*s.chroma)
                let ratio = p.chroma/s.chroma
                // Paper/gray cannot become a sampled colored object.
                if cosine > 0.97 && ratio > 0.20 && ratio < 3.5 && abs(p.l-s.l) < 45 {
                    accepted = true
                    score = min(score,8*(1-cosine)+abs(log(ratio))*2+abs(p.l-s.l)*0.03)
                }
            }
            if accepted && (winner == nil || score < winner!.score) { winner = (sample.kind,score) }
        }
        return winner.flatMap { Tile(rawValue:$0.kind) }
    }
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
    static func lab(r:Double,g:Double,b:Double) -> (l:Double,a:Double,b:Double,chroma:Double) {
        func linear(_ c:Double) -> Double { c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4) }
        let r = linear(max(0,min(1,r))), g = linear(max(0,min(1,g))), b = linear(max(0,min(1,b)))
        func f(_ c:Double) -> Double { c > 0.008856 ? cbrt(c) : 7.787*c+16.0/116 }
        let x = f((0.4124564*r+0.3575761*g+0.1804375*b)/0.95047)
        let y = f(0.2126729*r+0.7151522*g+0.072175*b)
        let z = f((0.0193339*r+0.119192*g+0.9503041*b)/1.08883)
        let a = 500*(x-y), bb = 200*(y-z)
        return (116*y-16,a,bb,hypot(a,bb))
    }
    static func classify(r:Double,g:Double,b:Double,tolerance:Double,matches:[Int:MarkerColor] = [:]) -> Tile {
        let c = hsv(r:r,g:g,b:b)
        if c.v > 0.9 && c.s < 0.025 { return .empty }
        let p = lab(r:r,g:g,b:b)

        // Learned black and learned ink are evaluated using actual color signal,
        // before default hue bands. Neutral shadows must never be forced into
        // orange merely because orange happens to be the nearest hue.
        var blackScore: Double?
        if let black = matches[Tile.solid.rawValue] {
            let s = lab(r:black.r,g:black.g,b:black.b)
            let distance = hypot(p.a-s.a,p.b-s.b)
            if p.l <= min(82,s.l+16) && distance < max(12,s.chroma*0.6) { blackScore = distance*0.15+abs(p.l-s.l)*0.08 }
        }
        var learned: (tile:Tile,score:Double)?
        for (key,sample) in matches where key >= 2 {
            guard let tile = Tile(rawValue:key) else { continue }
            let s = lab(r:sample.r,g:sample.g,b:sample.b), hue = hsv(r:sample.r,g:sample.g,b:sample.b).h
            let angle = hueDistance(c.h,hue), colorDistance = hypot(p.a-s.a,p.b-s.b)
            if p.chroma >= max(3.5,s.chroma*0.13) && angle < 16+tolerance*14 && colorDistance < max(12,s.chroma*0.8) {
                let score = angle+colorDistance*0.15+abs(p.l-s.l)*0.08
                if learned == nil || score < learned!.score { learned = (tile,score) }
            }
        }
        if let blackScore {
            if let learned, learned.score < blackScore*0.5 { return learned.tile }
            return .solid
        }
        if let learned { return learned.tile }

        let warmNeutral = (10...85).contains(c.h) && p.chroma < 26 && p.l < 65
        if (p.l < 60 && p.chroma < 13) || (p.l < 68 && p.chroma < 6) || warmNeutral { return .solid }
        if p.chroma < 5 || c.v < 0.035 { return .empty }

        let tile: Tile
        switch c.h {
        case 0..<15, 345...360: tile = .hazard
        case 15..<42: tile = .speed
        case 42..<80: tile = .star
        case 80..<170: tile = .ice
        case 170..<200: tile = .lowGravity
        case 200..<242: tile = .bounce
        case 242..<312: tile = .crate
        default: tile = .checkpoint
        }
        let minimum: Double
        switch tile {
        case .speed: minimum = 28
        case .hazard,.star: minimum = 17
        case .ice: minimum = 8.5
        case .crate: minimum = 10
        default: minimum = 11
        }
        // Sensitivity changes the confidence gate slightly, not the distinction
        // between black ink and a gameplay color.
        guard p.chroma >= minimum*(1.08-0.16*tolerance) else { return p.l < 50 ? .solid : .empty }
        if tile == .speed && p.l < 35 && c.s < 0.65 { return .solid }
        return tile
    }
}

