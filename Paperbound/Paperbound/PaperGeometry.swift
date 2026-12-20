import Foundation

enum PaperGeometry {
    // Trace actual pixel boundaries, including concavities and holes. The photo
    // is rendered separately; these paths never replace the visible artwork.
    static func contours(mask:[UInt8],width:Int,height:Int) -> [PaperShape] {
        guard width > 0, height > 0, mask.count == width*height else { return [] }
        let stride = width+1
        var shapes: [PaperShape] = []
        for kind in [1,2,4,5,7,8,9] {
            var edges: [Int:[Int]] = [:]
            func same(_ x:Int,_ y:Int) -> Bool { x >= 0 && y >= 0 && x < width && y < height && mask[y*width+x] == UInt8(kind) }
            for y in 0..<height { for x in 0..<width where same(x,y) {
                let p = y*stride+x
                if !same(x,y-1) { edges[p,default:[]].append(p+1) }
                if !same(x+1,y) { edges[p+1,default:[]].append(p+1+stride) }
                if !same(x,y+1) { edges[p+stride+1,default:[]].append(p+stride) }
                if !same(x-1,y) { edges[p+stride,default:[]].append(p) }
            } }
            while let start = edges.keys.first {
                var path = [Int](), current = start, incoming = 0
                for _ in 0...max(16,width*height*4) {
                    path.append(current)
                    guard var choices = edges[current], !choices.isEmpty else { break }
                    func direction(_ target:Int) -> Int {
                        let dx = target%stride-current%stride, dy = target/stride-current/stride
                        return dx > 0 ? 0 : dy > 0 ? 1 : dx < 0 ? 2 : 3
                    }
                    // Right turns separate diagonally touching painted regions.
                    let preference = [1,0,3,2]
                    let choice = choices.indices.min { a,b in
                        preference.firstIndex(of:(direction(choices[a])-incoming+4)%4)! < preference.firstIndex(of:(direction(choices[b])-incoming+4)%4)!
                    } ?? 0
                    let next = choices.remove(at:choice); incoming = direction(next)
                    if choices.isEmpty { edges.removeValue(forKey:current) } else { edges[current] = choices }
                    current = next
                    if current == start { break }
                }
                guard current == start, path.count >= 4 else { continue }
                let points = path.map { PaperPoint(x:Double($0%stride)/Double(width),y:Double($0/stride)/Double(height)) }
                let reduced = simplifyClosed(points,width:width,height:height)
                if reduced.count >= 3 { shapes.append(PaperShape(kind:kind,points:reduced)) }
            }
        }
        return shapes
    }
    private static func simplifyClosed(_ points:[PaperPoint],width:Int,height:Int) -> [PaperPoint] {
        var corners: [PaperPoint] = []
        for i in points.indices {
            let a = points[(i+points.count-1)%points.count], b = points[i], c = points[(i+1)%points.count]
            if abs((b.x-a.x)*(c.y-b.y)-(b.y-a.y)*(c.x-b.x)) > 0.0000000001 { corners.append(b) }
        }
        guard corners.count > 6 else { return corners }
        // RDP on two open halves avoids a degenerate closed start/end segment.
        func simplify(_ p:[PaperPoint]) -> [PaperPoint] {
            guard p.count > 2 else { return p }
            let a = p[0], b = p[p.count-1]
            let dx = (b.x-a.x)*Double(width), dy = (b.y-a.y)*Double(height)
            let length = max(0.0001,dx*dx+dy*dy)
            var furthest = 0, distance = 0.0
            for i in 1..<p.count-1 {
                let px = (p[i].x-a.x)*Double(width), py = (p[i].y-a.y)*Double(height)
                let t = max(0,min(1,(px*dx+py*dy)/length))
                let d = pow(px-t*dx,2)+pow(py-t*dy,2)
                if d > distance { distance = d; furthest = i }
            }
            if distance <= 0.36 { return [a,b] }
            return Array(simplify(Array(p[0...furthest])).dropLast()) + simplify(Array(p[furthest...]))
        }
        let middle = corners.count/2
        return Array(simplify(Array(corners[0...middle])).dropLast()) + Array(simplify(Array(corners[middle...])+[corners[0]]).dropLast())
    }
    static func shapes(for level:Level) -> [PaperShape] {
        guard let paper = level.paper else { return [] }
        guard let edits = level.paperEdits, !edits.isEmpty else { return paper.shapes }
        var mask = [UInt8](paper.mask)
        for y in 0..<paper.maskHeight { for x in 0..<paper.maskWidth {
            let cellX = x*level.columns/paper.maskWidth, cellY = y*level.rows/paper.maskHeight
            if edits[cellY*level.columns+cellX] != nil { mask[y*paper.maskWidth+x] = 0 }
        } }
        return contours(mask:mask,width:paper.maskWidth,height:paper.maskHeight)
    }
}
