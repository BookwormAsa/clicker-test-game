import SwiftUI
import PhotosUI
import AVFoundation
import Vision
import CoreImage

struct ScanView: View {
    var onImport: (Level) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var original: UIImage?
    @State private var camera = false
    @State private var issue: String?
    @State private var busy = false
    @State private var preview: Level?
    @State private var sensitivity = 0.5
    @State private var columns = 64
    @State private var left = 0.0
    @State private var top = 0.0
    @State private var right = 1.0
    @State private var bottom = 1.0
    @State private var overlay = true
    @State private var generation = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Text("A drawing becomes a world.").font(.title.bold())
                    Text("Use bold colors on white paper. Crop out the desk, then preview the detected tiles. Start and finish are placed in the editor.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        Button { requestCamera() } label: { Label("Camera",systemImage:"camera.fill").frame(maxWidth:.infinity).padding(14) }.buttonStyle(.borderedProminent)
                        PhotosPicker(selection:$photo,matching:.images) { Label("Photos",systemImage:"photo").frame(maxWidth:.infinity).padding(14) }.buttonStyle(.bordered)
                    }
                    if let image {
                        VStack(spacing:12) {
                            GeometryReader { geo in
                                Image(uiImage:image).resizable().scaledToFit()
                                    .overlay {
                                        GeometryReader { frame in
                                            let s = fitted(image.size,in:frame.size)
                                            let origin = CGPoint(x:(frame.size.width-s.width)/2,y:(frame.size.height-s.height)/2)
                                            Rectangle().stroke(Color.accent,lineWidth:3)
                                                .frame(width:s.width*(right-left),height:s.height*(bottom-top))
                                                .position(x:origin.x+s.width*(left+right)/2,y:origin.y+s.height*(top+bottom)/2)
                                        }
                                    }
                            }.frame(height:240)
                            HStack {
                                Button("Auto-straighten") { straighten() }.disabled(busy)
                                Spacer()
                                Button("Reset photo") { self.image = original; resetCrop(); detect() }
                            }.font(.caption.bold())
                            Group {
                                cropSlider("Left",value:$left,range:0...max(0,right-0.1))
                                cropSlider("Right",value:$right,range:min(1,left+0.1)...1)
                                cropSlider("Top",value:$top,range:0...max(0,bottom-0.1))
                                cropSlider("Bottom",value:$bottom,range:min(1,top+0.1)...1)
                            }
                        }.padding(16).background(.white,in:RoundedRectangle(cornerRadius:20))
                        Picker("Grid detail",selection:$columns) { Text("48 · coarse").tag(48); Text("64 · balanced").tag(64); Text("96 · fine").tag(96) }.pickerStyle(.segmented)
                        HStack { Text("Color sensitivity").font(.caption.bold()); Slider(value:$sensitivity,in:0...1,onEditingChanged:{ if !$0 { detect() } }) }
                        Button { detect() } label: { Label(busy ? "Reading colors…" : "Update preview",systemImage:"wand.and.stars").frame(maxWidth:.infinity) }.buttonStyle(.bordered).disabled(busy)
                    }
                    if let preview {
                        HStack { Text("Detected world").font(.headline); Spacer(); Toggle("Overlay",isOn:$overlay).font(.caption).fixedSize() }
                        ZStack {
                            if overlay, let cropped = croppedImage() { Image(uiImage:cropped).resizable().scaledToFill().opacity(0.3) }
                            LevelCanvas(level:preview,showGrid:true,showMarkers:false).opacity(overlay ? 0.8 : 1)
                        }.aspectRatio(CGFloat(preview.columns)/CGFloat(preview.rows),contentMode:.fit).clipped().clipShape(RoundedRectangle(cornerRadius:12))
                        Text("\(preview.tiles.filter { $0 != 0 }.count) detected cells. You'll place the start and finish next, and can fix any missed colors.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button { onImport(preview) } label: { Label("Open in editor",systemImage:"arrow.right").font(.headline).frame(maxWidth:.infinity).padding(14) }.buttonStyle(.borderedProminent).disabled(busy)
                    } else if image == nil {
                        DrawingPalette()
                    }
                    if busy { ProgressView().frame(maxWidth:.infinity) }
                }.padding(24)
            }.background(Color.paper).navigationTitle("Scan drawing").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .sheet(isPresented:$camera) { CameraPicker { picked in camera = false; if let picked { receive(picked) } }.ignoresSafeArea() }
        .onChange(of:photo) { item in
            Task {
                if let data = try? await item?.loadTransferable(type:Data.self), let picked = UIImage(data:data) { receive(picked) }
                else if item != nil { issue = "Couldn't open that photo. Try another image." }
            }
        }
        .onChange(of:columns) { _ in detect() }
        .alert("Photo import",isPresented:Binding(get:{issue != nil},set:{if !$0 { issue = nil }})) { Button("OK") { issue = nil } } message: { Text(issue ?? "") }
    }
    private func cropSlider(_ title:String,value:Binding<Double>,range:ClosedRange<Double>) -> some View {
        HStack { Text(title).font(.caption).frame(width:48,alignment:.leading); Slider(value:value,in:range,onEditingChanged:{ if !$0 { detect() } }) }
    }
    private func fitted(_ source:CGSize,in bounds:CGSize) -> CGSize {
        let scale = min(bounds.width/source.width,bounds.height/source.height)
        return CGSize(width:source.width*scale,height:source.height*scale)
    }
    private func resetCrop() { left = 0; top = 0; right = 1; bottom = 1 }
    private func receive(_ picked:UIImage) {
        let scale = min(1,2048/max(picked.size.width,picked.size.height))
        let size = CGSize(width:picked.size.width*scale,height:picked.size.height*scale)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let normalized = UIGraphicsImageRenderer(size:size,format:format).image { _ in picked.draw(in:CGRect(origin:.zero,size:size)) }
        original = normalized; image = normalized; resetCrop(); detect()
    }
    private func croppedImage() -> UIImage? {
        guard let cg = image?.cgImage else { return nil }
        let rect = CGRect(x:Double(cg.width)*left,y:Double(cg.height)*top,width:Double(cg.width)*(right-left),height:Double(cg.height)*(bottom-top)).integral
        guard let crop = cg.cropping(to:rect) else { return nil }
        return UIImage(cgImage:crop)
    }
    private func detect() {
        guard let cropped = croppedImage(), let cg = cropped.cgImage else { return }
        generation += 1; let token = generation
        busy = true
        let detail = columns, tolerance = sensitivity
        DispatchQueue.global(qos:.userInitiated).async {
            let result = DrawingReader.read(cg,columns:detail,sensitivity:tolerance)
            DispatchQueue.main.async {
                guard generation == token else { return }
                preview = result; busy = false
                if result == nil { issue = "Couldn't read that image." }
            }
        }
    }
    private func straighten() {
        guard let cg = image?.cgImage else { return }
        busy = true
        DispatchQueue.global(qos:.userInitiated).async {
            let request = VNDetectRectanglesRequest(); request.maximumObservations = 1; request.minimumConfidence = 0.6; request.minimumAspectRatio = 0.2; request.minimumSize = 0.3
            var corrected: UIImage?
            do {
                try VNImageRequestHandler(cgImage:cg,options:[:]).perform([request])
                if let box = request.results?.first {
                    let input = CIImage(cgImage:cg), w = CGFloat(cg.width), h = CGFloat(cg.height)
                    func vector(_ p:CGPoint) -> CIVector { CIVector(x:p.x*w,y:p.y*h) }
                    let output = input.applyingFilter("CIPerspectiveCorrection",parameters:["inputTopLeft":vector(box.topLeft),"inputTopRight":vector(box.topRight),"inputBottomLeft":vector(box.bottomLeft),"inputBottomRight":vector(box.bottomRight)])
                    if let result = CIContext().createCGImage(output,from:output.extent) { corrected = UIImage(cgImage:result) }
                }
            } catch { }
            DispatchQueue.main.async {
                busy = false
                if let corrected { image = corrected; resetCrop(); detect() }
                else { issue = "No clear paper rectangle was found. You can still crop the photo with the four sliders." }
            }
        }
    }
    private func requestCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { issue = "A camera isn't available on this device. You can import a photo instead."; return }
        AVCaptureDevice.requestAccess(for:.video) { allowed in DispatchQueue.main.async {
            if allowed { camera = true }
            else { issue = "Camera access is off. Enable Paperbound in Settings → Privacy & Security → Camera, or choose Photos." }
        } }
    }
}

struct DrawingPalette: View {
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Your six-color toolkit").font(.headline)
            ForEach(Tile.allCases.filter { $0 != .empty }) { tile in
                Label(tile.name,systemImage:tile.symbol).foregroundStyle(tile.color).font(.subheadline.bold())
            }
            Text("Start & finish: place these in the editor.").font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(20).background(.white,in:RoundedRectangle(cornerRadius:20))
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onResult: (UIImage?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onResult:onResult) }
    func makeUIViewController(context:Context) -> UIImagePickerController {
        let picker = UIImagePickerController(); picker.sourceType = .camera; picker.cameraCaptureMode = .photo; picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller:UIImagePickerController,context:Context) { }
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onResult: (UIImage?) -> Void
        init(onResult:@escaping(UIImage?)->Void) { self.onResult = onResult }
        func imagePickerControllerDidCancel(_ picker:UIImagePickerController) { onResult(nil) }
        func imagePickerController(_ picker:UIImagePickerController,didFinishPickingMediaWithInfo info:[UIImagePickerController.InfoKey:Any]) { onResult(info[.originalImage] as? UIImage) }
    }
}

enum DrawingReader {
    static func read(_ image:CGImage,columns:Int,sensitivity:Double) -> Level? {
        let rows = min(72,max(16,Int((Double(columns)*Double(image.height)/Double(image.width)).rounded())))
        let w = columns*5, h = rows*5
        var pixels = [UInt8](repeating:255,count:w*h*4)
        guard let context = CGContext(data:&pixels,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(UIColor.white.cgColor); context.fill(CGRect(x:0,y:0,width:w,height:h))
        context.interpolationQuality = .high; context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        var level = Level(); level.name = "Scanned world"; level.columns = columns; level.rows = rows; level.tiles = Array(repeating:0,count:columns*rows)
        for y in 0..<rows { for x in 0..<columns {
            var votes = Array(repeating:0,count:7)
            for dy in 0..<5 { for dx in 0..<5 {
                let i = ((y*5+dy)*w+x*5+dx)*4
                let tile = ColorClassifier.classify(r:Double(pixels[i])/255,g:Double(pixels[i+1])/255,b:Double(pixels[i+2])/255,tolerance:sensitivity)
                votes[tile.rawValue] += 1
            } }
            let winner = (1...6).max { votes[$0] < votes[$1] } ?? 0
            if votes[winner] >= Int(12-sensitivity*7) { level.set(Tile(rawValue:winner) ?? .empty,x,y) }
        } }
        // A filled yellow shape creates one collectible, rather than dozens of stars.
        var visited = Set<Int>()
        for y in 0..<rows { for x in 0..<columns where level.tile(x,y) == .star {
            let index = y*columns+x; guard !visited.contains(index) else { continue }
            var region = [Cell(x:x,y:y)], cursor = 0; visited.insert(index)
            while cursor < region.count {
                let c = region[cursor]; cursor += 1
                for n in [Cell(x:c.x-1,y:c.y),Cell(x:c.x+1,y:c.y),Cell(x:c.x,y:c.y-1),Cell(x:c.x,y:c.y+1)] where level.contains(n.x,n.y) && level.tile(n.x,n.y) == .star {
                    if visited.insert(n.y*columns+n.x).inserted { region.append(n) }
                }
            }
            for c in region { level.set(.empty,c.x,c.y) }
            let center = region[region.count/2]; level.set(.star,center.x,center.y)
        } }
        level.spawn = Cell(x:3,y:max(2,rows-5)); level.goal = Cell(x:columns-4,y:max(2,rows-5))
        return level
    }
}
