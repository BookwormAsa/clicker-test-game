import UIKit

enum PaperImages {
    static func detected(_ paper:PaperDrawing) -> UIImage? {
        let key = (paper.id.uuidString+"-detected") as NSString
        if let cached = cache.object(forKey:key) { return cached }
        var pixels = [UInt8](repeating:0,count:paper.mask.count*4)
        for i in 0..<paper.mask.count {
            guard let tile = Tile(rawValue:Int(paper.mask[i])), tile != .empty else { continue }
            let h = tile.hex; pixels[i*4] = UInt8((h>>16)&255); pixels[i*4+1] = UInt8((h>>8)&255); pixels[i*4+2] = UInt8(h&255); pixels[i*4+3] = 255
        }
        guard let png = DrawingReader.png(pixels,width:paper.maskWidth,height:paper.maskHeight), let image = UIImage(data:png) else { return nil }
        cache.setObject(image,forKey:key,cost:pixels.count); return image
    }
    static func restored(_ paper:PaperDrawing) -> UIImage? {
        if let source = paper.sourcePNG, let original = UIImage(data:source) { return original }
        guard let background = image(paper.backgroundPNG,id:paper.id) else { return nil }
        let size = CGSize(width:paper.imageWidth,height:paper.imageHeight)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size:size,format:format).image { _ in
            background.draw(in:CGRect(origin:.zero,size:size))
            for object in paper.objects {
                if let cutout = image(object.imagePNG,id:object.id) {
                    let b = object.bounds
                    cutout.draw(in:CGRect(x:b.x*size.width,y:b.y*size.height,width:b.width*size.width,height:b.height*size.height))
                }
            }
        }
    }
    static let cache: NSCache<NSString,UIImage> = {
        let cache = NSCache<NSString,UIImage>(); cache.countLimit = 64; cache.totalCostLimit = 96_000_000; return cache
    }()
    static func image(_ data:Data,id:UUID) -> UIImage? {
        let key = id.uuidString as NSString
        if let cached = cache.object(forKey:key) { return cached }
        guard let image = UIImage(data:data) else { return nil }
        cache.setObject(image,forKey:key,cost:Int(image.size.width*image.size.height*4)); return image
    }
}

enum DrawingReader {
    static func rgba(_ image:CGImage,width:Int? = nil,height:Int? = nil) -> [UInt8]? {
        let w = width ?? image.width, h = height ?? image.height
        var pixels = [UInt8](repeating:255,count:w*h*4)
        let success = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data:buffer.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.setFillColor(UIColor.white.cgColor); context.fill(CGRect(x:0,y:0,width:w,height:h))
            context.interpolationQuality = .high; context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
            return true
        }
        return success ? pixels : nil
    }
    static func png(_ pixels:[UInt8],width:Int,height:Int) -> Data? {
        let data = Data(pixels)
        guard let provider = CGDataProvider(data:data as CFData), let cg = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else { return nil }
        return UIImage(cgImage:cg).pngData()
    }
    static func read(_ image:CGImage,columns detail:Int,sensitivity:Double,matches:[Int:MarkerColor] = [:],inkSamples:[InkSample] = []) -> Level? {
        let scale = min(1,Double(detail)/Double(max(image.width,image.height)))
        let w = max(8,Int((Double(image.width)*scale).rounded())), h = max(8,Int((Double(image.height)*scale).rounded()))
        guard let pixels = rgba(image,width:w,height:h), let full = rgba(image) else { return nil }
        // Neutralize lighting casts for recognition only. The displayed photo
        // continues to use its untouched source pixels.
        var paperPixels: [MarkerColor] = []
        var borderPixels: [MarkerColor] = []
        for i in stride(from:0,to:w*h,by:8) {
            let c = MarkerColor(r:Double(pixels[i*4])/255,g:Double(pixels[i*4+1])/255,b:Double(pixels[i*4+2])/255)
            let hsv = ColorClassifier.hsv(r:c.r,g:c.g,b:c.b)
            if hsv.v > 0.3 && hsv.s < 0.35 {
                paperPixels.append(c)
                let x = i%w, y = i/w
                if x < max(1,w/16) || x >= w-max(1,w/16) || y < max(1,h/16) || y >= h-max(1,h/16) { borderPixels.append(c) }
            }
        }
        var referencePixels = borderPixels.count >= 8 ? borderPixels : paperPixels
        referencePixels.sort { max($0.r,$0.g,$0.b) > max($1.r,$1.g,$1.b) }
        let bright = Array(referencePixels.prefix(max(1,referencePixels.count/6)))
        let reference: MarkerColor
        if let chosen = inkSamples.last(where: { sample in
            let p = ColorClassifier.lab(r:sample.color.r,g:sample.color.g,b:sample.color.b)
            return sample.kind == 0 && p.l > 70 && p.chroma < 18
        })?.color ?? matches[Tile.empty.rawValue] { reference = chosen }
        else if !bright.isEmpty {
            let count = Double(bright.count)
            reference = MarkerColor(r:bright.reduce(0){$0+$1.r}/count,g:bright.reduce(0){$0+$1.g}/count,b:bright.reduce(0){$0+$1.b}/count)
        } else { reference = MarkerColor(r:1,g:1,b:1) }
        let white = [reference.r,reference.g,reference.b].map { max(0.25,$0) }
        func normalized(_ r:Double,_ g:Double,_ b:Double) -> MarkerColor {
            let r = r/white[0], g = g/white[1], b = b/white[2]
            let scale = max(1,r,g,b)
            return MarkerColor(r:r/scale,g:g/scale,b:b/scale)
        }
        let samples = matches.filter { $0.key != Tile.empty.rawValue }.mapValues { normalized($0.r,$0.g,$0.b) }
        let learned = inkSamples.map { InkSample(color:normalized($0.color.r,$0.color.g,$0.color.b),kind:$0.kind) }
        // Discover the photo's actual ink shades, rather than assuming that its
        // markers are the saturated colors of a screen. Histogram bins prevent
        // large flat areas from overwhelming narrow marker lines.
        var bins: [Int:MarkerColor] = [:]
        for i in stride(from:0,to:w*h,by:max(1,w*h/40000)) {
            let c = normalized(Double(pixels[i*4])/255,Double(pixels[i*4+1])/255,Double(pixels[i*4+2])/255)
            let key = Int(c.r*15)*256+Int(c.g*15)*16+Int(c.b*15)
            bins[key] = c
        }
        var palette: [InkSample] = []
        for key in bins.keys.sorted() {
            let c = bins[key]!
            let kind = ColorClassifier.classify(r:c.r,g:c.g,b:c.b,tolerance:sensitivity,matches:samples)
            guard kind != .empty && kind != .solid else { continue }
            if palette.filter({ $0.kind == kind.rawValue }).count < 8 && !palette.contains(where: { $0.kind == kind.rawValue && InkMatcher.distance(c,$0.color) < 10 }) {
                palette.append(InkSample(color:c,kind:kind.rawValue))
            }
        }
        func classify(_ c:MarkerColor) -> Tile {
            if let chosen = InkMatcher.classify(c,samples:learned,tolerance:sensitivity) { return chosen }
            let automatic = ColorClassifier.classify(r:c.r,g:c.g,b:c.b,tolerance:sensitivity,matches:samples)
            // Neutral confidence is checked before adaptive color matching.
            // A warm shadow or faded black stroke cannot turn into orange.
            if automatic == .solid { return .solid }
            if automatic != .empty { return automatic }
            let p = ColorClassifier.lab(r:c.r,g:c.g,b:c.b)
            guard p.chroma > 6 else { return .empty }
            if let nearby = palette.min(by: { InkMatcher.distance(c,$0.color) < InkMatcher.distance(c,$1.color) }), InkMatcher.distance(c,nearby.color) < 5 {
                return Tile(rawValue:nearby.kind) ?? .empty
            }
            return .empty
        }
        var mask = [UInt8](repeating:0,count:w*h)
        for i in 0..<w*h {
            let c = normalized(Double(pixels[i*4])/255,Double(pixels[i*4+1])/255,Double(pixels[i*4+2])/255)
            let mx = i%w, my = i/w
            let x0 = mx*image.width/w, x1 = max(x0+1,(mx+1)*image.width/w)
            let y0 = my*image.height/h, y1 = max(y0+1,(my+1)*image.height/h)
            var darkest = c, strongest = c, darkestValue = (c.r+c.g+c.b)/3, strongestChroma = max(c.r,c.g,c.b)-min(c.r,c.g,c.b)
            // Preserve narrow marker strokes rather than averaging them away
            // with paper. Only two representatives need the expensive classifier.
            for y in y0..<min(image.height,y1) { for x in x0..<min(image.width,x1) {
                let j = (y*image.width+x)*4
                let p = normalized(Double(full[j])/255,Double(full[j+1])/255,Double(full[j+2])/255)
                let value = (p.r+p.g+p.b)/3, chroma = max(p.r,p.g,p.b)-min(p.r,p.g,p.b)
                if value < darkestValue { darkest = p; darkestValue = value }
                if chroma > strongestChroma { strongest = p; strongestChroma = chroma }
            } }
            let color = classify(strongest)
            if color != .empty && color != .solid { mask[i] = UInt8(color.rawValue) }
            else {
                let dark = classify(darkest)
                mask[i] = UInt8(dark == .solid ? Tile.solid.rawValue : classify(c).rawValue)
            }
        }
        let originalMask = mask
        if w > 2 && h > 2 { for y in 1..<h-1 { for x in 1..<w-1 where originalMask[y*w+x] == 0 {
            let neighbors = [originalMask[(y-1)*w+x],originalMask[(y+1)*w+x],originalMask[y*w+x-1],originalMask[y*w+x+1]]
            for ink in Set(neighbors) where ink != 0 { if neighbors.filter({ $0 == ink }).count >= 3 { mask[y*w+x] = ink; break } }
        } } }
        // Label purple and yellow components at contour resolution. Their visible
        // cutouts are taken from the ORIGINAL pixels, not the classification map.
        var labels = [Int](repeating:-1,count:w*h)
        var regions: [(kind:Int,minX:Int,minY:Int,maxX:Int,maxY:Int,hue:Double)] = []
        for i in 0..<w*h where mask[i] == 3 || mask[i] == 6 {
            guard labels[i] == -1 else { continue }
            let kind = mask[i], label = regions.count
            var queue = [i], cursor = 0, minX = i%w, maxX = i%w, minY = i/w, maxY = i/w
            labels[i] = label
            while cursor < queue.count {
                let p = queue[cursor]; cursor += 1; let x = p%w, y = p/w
                minX = min(minX,x); maxX = max(maxX,x); minY = min(minY,y); maxY = max(maxY,y)
                for (dx,dy) in [(-1,0),(1,0),(0,-1),(0,1)] {
                    let nx = x+dx, ny = y+dy
                    if nx >= 0 && ny >= 0 && nx < w && ny < h {
                        let next = ny*w+nx
                        if mask[next] == kind && labels[next] == -1 { labels[next] = label; queue.append(next) }
                    }
                }
            }
            if queue.count < 4 {
                for p in queue { labels[p] = -2; mask[p] = 0 }
            }
            let seed = normalized(Double(pixels[i*4])/255,Double(pixels[i*4+1])/255,Double(pixels[i*4+2])/255)
            regions.append((Int(kind),max(0,minX-1),max(0,minY-1),min(w-1,maxX+1),min(h-1,maxY+1),ColorClassifier.hsv(r:seed.r,g:seed.g,b:seed.b).h))
        }
        var background = full
        var objects: [PaperObject] = []
        for (label,region) in regions.enumerated() {
            let x0 = region.minX*image.width/w, y0 = region.minY*image.height/h
            let x1 = min(image.width,(region.maxX+1)*image.width/w), y1 = min(image.height,(region.maxY+1)*image.height/h)
            let cw = x1-x0, ch = y1-y0
            guard cw > 0, ch > 0 else { continue }
            var cutout = [UInt8](repeating:0,count:cw*ch*4), painted = 0
            for y in y0..<y1 { for x in x0..<x1 {
                let mx = min(w-1,x*w/image.width), my = min(h-1,y*h/image.height), source = (y*image.width+x)*4
                // A nearby component label includes the antialiased edge, while
                // full-resolution color keeps adjacent non-object ink intact.
                var belongs = false
                for dy in -1...1 { for dx in -1...1 {
                    let nx = mx+dx, ny = my+dy
                    if nx >= 0 && ny >= 0 && nx < w && ny < h && labels[ny*w+nx] == label { belongs = true }
                } }
                guard belongs else { continue }
                let c = normalized(Double(full[source])/255,Double(full[source+1])/255,Double(full[source+2])/255)
                let hsv = ColorClassifier.hsv(r:c.r,g:c.g,b:c.b)
                let kind = classify(c).rawValue
                guard kind == region.kind || (kind == Tile.empty.rawValue && ColorClassifier.lab(r:c.r,g:c.g,b:c.b).chroma > 3.5 && ColorClassifier.hueDistance(hsv.h,region.hue) < 20) else { continue }
                let dest = ((y-y0)*cw+x-x0)*4
                for c in 0..<4 { cutout[dest+c] = full[source+c]; background[source+c] = 255 }
                painted += 1
            } }
            if painted >= 4, let data = png(cutout,width:cw,height:ch) {
                objects.append(PaperObject(kind:region.kind,bounds:PaperBounds(x:Double(x0)/Double(image.width),y:Double(y0)/Double(image.height),width:Double(cw)/Double(image.width),height:Double(ch)/Double(image.height)),imagePNG:data))
            }
        }
        guard let backgroundPNG = png(background,width:image.width,height:image.height) else { return nil }
        let shapes = PaperGeometry.contours(mask:mask,width:w,height:h)
        var level = Level(); level.name = "Scanned world"
        level.rows = min(72,max(16,Int((64*Double(image.height)/Double(image.width)).rounded())))
        level.tiles = Array(repeating:0,count:level.columns*level.rows)
        level.paper = PaperDrawing(imageWidth:image.width,imageHeight:image.height,backgroundPNG:backgroundPNG,maskWidth:w,maskHeight:h,mask:Data(mask),shapes:shapes,objects:objects)
        level.paper?.sourcePNG = png(full,width:image.width,height:image.height)
        level.paper?.inkSamples = inkSamples
        level.paper?.scanSensitivity = sensitivity
        level.spawn = Cell(x:4,y:max(2,level.rows-5)); level.goal = Cell(x:level.columns-5,y:max(2,level.rows-5))
        func standingCell(_ x:Int) -> Cell {
            let column = min(w-1,x*w/level.columns)
            if let top = (0..<h).first(where:{ [UInt8(1),4,5].contains(mask[$0*w+column]) }) {
                return Cell(x:x,y:max(1,min(level.rows-3,top*level.rows/h-2)))
            }
            return Cell(x:x,y:level.rows-5)
        }
        level.spawn = standingCell(4); level.goal = standingCell(level.columns-5)
        return level
    }
}
