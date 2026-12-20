import UIKit

enum PaperImages {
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
    static func read(_ image:CGImage,columns detail:Int,sensitivity:Double) -> Level? {
        let scale = min(1,Double(detail)/Double(max(image.width,image.height)))
        let w = max(8,Int((Double(image.width)*scale).rounded())), h = max(8,Int((Double(image.height)*scale).rounded()))
        guard let pixels = rgba(image,width:w,height:h), let full = rgba(image) else { return nil }
        var mask = [UInt8](repeating:0,count:w*h)
        for i in 0..<w*h {
            mask[i] = UInt8(ColorClassifier.classify(r:Double(pixels[i*4])/255,g:Double(pixels[i*4+1])/255,b:Double(pixels[i*4+2])/255,tolerance:sensitivity).rawValue)
        }
        // Label purple and yellow components at contour resolution. Their visible
        // cutouts are taken from the ORIGINAL pixels, not the classification map.
        var labels = [Int](repeating:-1,count:w*h)
        var regions: [(kind:Int,minX:Int,minY:Int,maxX:Int,maxY:Int)] = []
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
            regions.append((Int(kind),max(0,minX-1),max(0,minY-1),min(w-1,maxX+1),min(h-1,maxY+1)))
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
                let r = Double(full[source])/255, g = Double(full[source+1])/255, b = Double(full[source+2])/255
                let high = max(r,g,b), low = min(r,g,b), d = high-low
                var hue = d == 0 ? -1 : high == r ? (g-b)/d : high == g ? 2+(b-r)/d : 4+(r-g)/d
                if hue >= -6 && d > 0 { hue *= 60; if hue < 0 { hue += 360 } }
                let matches = region.kind == 3 ? (250...330).contains(hue) : (30...80).contains(hue)
                guard matches, d > 0.015 else { continue }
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
