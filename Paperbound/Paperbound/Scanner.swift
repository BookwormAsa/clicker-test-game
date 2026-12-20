import SwiftUI
import PhotosUI
import AVFoundation
import Vision
import CoreImage

struct ScanView: View {
    var sourceImage: UIImage? = nil
    var onImport: (Level) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var original: UIImage?
    @State private var camera = false
    @State private var issue: String?
    @State private var busy = false
    @State private var preview: Level?
    @State private var sensitivity = 0.65
    @State private var columns = 768
    @State private var left = 0.0
    @State private var top = 0.0
    @State private var right = 1.0
    @State private var bottom = 1.0
    @State private var overlay = false
    @State private var generation = 0
    @State private var sampling: Tile?
    @State private var markerMatches: [Int:MarkerColor] = [:]
    @State private var detectedColors = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Text("A drawing becomes a world.").font(.title.bold())
                    Text("Your actual drawing becomes the stage. Crop out the desk; invisible collision outlines follow the ink. Place start and finish in the editor.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        Button { requestCamera() } label: { Label("Camera",systemImage:"camera.fill").frame(maxWidth:.infinity).padding(14) }.buttonStyle(.borderedProminent)
                        PhotosPicker(selection:$photo,matching:.images) { Label("Photos",systemImage:"photo").frame(maxWidth:.infinity).padding(14) }.buttonStyle(.bordered)
                    }
                    if let image {
                        VStack(spacing:12) {
                            GeometryReader { geo in
                                Image(uiImage:image).resizable().scaledToFit()
                                    .frame(width:geo.size.width,height:geo.size.height)
                                    .overlay {
                                        GeometryReader { frame in
                                            let s = fitted(image.size,in:frame.size)
                                            let origin = CGPoint(x:(frame.size.width-s.width)/2,y:(frame.size.height-s.height)/2)
                                            Rectangle().stroke(Color.accent,lineWidth:3)
                                                .frame(width:s.width*(right-left),height:s.height*(bottom-top))
                                                .position(x:origin.x+s.width*(left+right)/2,y:origin.y+s.height*(top+bottom)/2)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .gesture(SpatialTapGesture().onEnded { sample($0.location,in:geo.size) })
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
                        VStack(alignment:.leading,spacing:10) {
                            Text(sampling.map { $0 == .empty ? "Tap clean, unmarked paper in the photo above." : "Tap your \($0.colorName.lowercased()) ink in the photo above." } ?? "Match paper and ink (optional)").font(.caption.bold())
                            ScrollView(.horizontal,showsIndicators:false) {
                                HStack(spacing:8) {
                                    ForEach(Tile.allCases) { tile in
                                        Button { sampling = tile } label: {
                                            Label(tile == .empty ? "Paper" : tile.colorName,systemImage:markerMatches[tile.rawValue] == nil ? "eyedropper" : "checkmark")
                                                .font(.caption.bold()).padding(10).background(tile.color.opacity(0.15),in:Capsule())
                                                .overlay(Capsule().stroke(sampling == tile ? tile.color : .clear,lineWidth:2))
                                        }
                                    }
                                }
                            }
                            if !markerMatches.isEmpty { Button("Reset marker matches") { markerMatches = [:]; sampling = nil; detect() }.font(.caption) }
                        }
                        Picker("Collision precision",selection:$columns) { Text("Fast").tag(512); Text("Balanced").tag(768); Text("Precise").tag(1024) }.pickerStyle(.segmented)
                        HStack { Text("Color sensitivity").font(.caption.bold()); Slider(value:$sensitivity,in:0...1,onEditingChanged:{ if !$0 { detect() } }) }
                        Button { detect() } label: { Label(busy ? "Reading colors…" : "Update preview",systemImage:"wand.and.stars").frame(maxWidth:.infinity) }.buttonStyle(.bordered).disabled(busy)
                    }
                    if let preview {
                        HStack { Text("Your paper stage").font(.headline); Spacer(); Toggle("Outlines",isOn:$overlay).font(.caption).fixedSize() }
                        LevelCanvas(level:preview,showGrid:overlay,showMarkers:false)
                            .overlay {
                                if detectedColors, let paper = preview.paper, let mask = PaperImages.detected(paper) {
                                    Image(uiImage:mask).resizable().opacity(0.65)
                                }
                            }
                            .aspectRatio(preview.aspect,contentMode:.fit).clipped().clipShape(RoundedRectangle(cornerRadius:12))
                        Toggle("Show detected colors",isOn:$detectedColors).font(.caption)
                        Text("Artwork preserved. Purple cutouts become movable objects; white paper is left behind them. Place your start and finish next.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button { onImport(preview) } label: { Label("Open in editor",systemImage:"arrow.right").font(.headline).frame(maxWidth:.infinity).padding(14) }.buttonStyle(.borderedProminent).disabled(busy)
                    } else if image == nil {
                        DrawingPalette()
                    }
                    if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
                        Button("Load test drawing") { receive(PaperFixture.image) }.accessibilityIdentifier("scan.fixture")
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
        .onAppear { if image == nil, let sourceImage { receive(sourceImage) } }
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
        let scale = min(1,4096/max(picked.size.width,picked.size.height))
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
        let detail = columns, tolerance = sensitivity, matches = markerMatches
        DispatchQueue.global(qos:.userInitiated).async {
            let result = DrawingReader.read(cg,columns:detail,sensitivity:tolerance,matches:matches)
            DispatchQueue.main.async {
                guard generation == token else { return }
                preview = result; busy = false
                if result == nil { issue = "Couldn't read that image." }
            }
        }
    }
    private func sample(_ point:CGPoint,in bounds:CGSize) {
        guard let tile = sampling, let image, let cg = image.cgImage else { return }
        let fit = fitted(image.size,in:bounds)
        let x = (point.x-(bounds.width-fit.width)/2)/fit.width
        let y = (point.y-(bounds.height-fit.height)/2)/fit.height
        guard (0...1).contains(x), (0...1).contains(y) else { return }
        let px = min(cg.width-1,Int(x*CGFloat(cg.width))), py = min(cg.height-1,Int(y*CGFloat(cg.height)))
        guard let crop = cg.cropping(to:CGRect(x:max(0,px-2),y:max(0,py-2),width:min(5,cg.width-max(0,px-2)),height:min(5,cg.height-max(0,py-2)))), let pixels = DrawingReader.rgba(crop) else { return }
        let count = pixels.count/4
        let rgb = (0..<3).map { c in (0..<count).reduce(0.0) { $0+Double(pixels[$1*4+c])/255 }/Double(count) }
        let color = MarkerColor(r:rgb[0],g:rgb[1],b:rgb[2])
        if tile == .empty {
            guard max(color.r,color.g,color.b) > 0.25 else { issue = "Tap unmarked paper rather than dark ink."; return }
        } else if tile == .solid {
            guard max(color.r,color.g,color.b) < 0.85 else { issue = "That looks like paper. Tap the middle of a black stroke."; return }
        } else {
            guard ColorClassifier.lab(r:color.r,g:color.g,b:color.b).chroma > 3 else { issue = "Tap the colored ink rather than the paper or a neutral mark."; return }
        }
        markerMatches[tile.rawValue] = color; sampling = nil; detect()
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
            Text("Your nine-color toolkit").font(.headline)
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

