import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum EditTool: String, CaseIterable {
    case pan = "Zoom / Pan", brush = "Brush", line = "Line", rectangle = "Box", fill = "Fill", spawn = "Start", goal = "Finish"
    var symbol: String {
        switch self {
        case .brush: return "paintbrush.pointed"
        case .line: return "line.diagonal"
        case .rectangle: return "rectangle"
        case .fill: return "drop.fill"
        case .spawn: return "person.fill"
        case .goal: return "flag.checkered"
        case .pan: return "hand.pinch"
        }
    }
}

struct LevelDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var level: Level
    init(level:Level) { self.level = level }
    init(configuration:ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        level = try JSONDecoder().decode(Level.self,from:data)
        guard level.isValid else { throw CocoaError(.fileReadCorruptFile) }
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:try JSONEncoder().encode(level))
    }
}

private struct ScanRequest: Identifiable { var id = UUID(); var image: UIImage?; var samples: [InkSample] = []; var sensitivity = 0.65; var recheck = false }

struct EditorView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var level: Level
    @State private var tile: Tile = .solid
    @State private var tool: EditTool = .pan
    @State private var undo: [Level] = []
    @State private var redo: [Level] = []
    @State private var strokeBase: Level?
    @State private var first: Cell?
    @State private var previous: Cell?
    @State private var zoom = 1.0
    @State private var grid = true
    @State private var brushSize = 1
    @State private var play = false
    @State private var settings = false
    @State private var scanRequest: ScanRequest?
    @State private var showReplace = false
    @State private var pendingScan: Level?
    @State private var exporter = false
    @State private var importer = false
    @State private var issue: String?
    @State private var showGuide = false
    init(initial:Level) { _level = State(initialValue:initial); _grid = State(initialValue:initial.paper == nil) }

    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                HStack(spacing:12) {
                    Button { if let old = undo.popLast() { redo.append(level); level = old } } label: { Image(systemName:"arrow.uturn.backward") }.disabled(undo.isEmpty)
                    Button { if let next = redo.popLast() { undo.append(level); level = next } } label: { Image(systemName:"arrow.uturn.forward") }.disabled(redo.isEmpty)
                    Divider().frame(height:22)
                    Button { grid.toggle() } label: { Image(systemName:grid ? "grid.circle.fill" : "grid.circle") }
                    Image(systemName:"minus.magnifyingglass").font(.caption)
                    Slider(value:$zoom,in:0.5...5).frame(maxWidth:170).accessibilityLabel("Canvas zoom")
                    Image(systemName:"plus.magnifyingglass").font(.caption)
                    Spacer(minLength:0)
                    Button { settings = true } label: { Image(systemName:"slider.horizontal.3") }
                }.padding(.horizontal,18).frame(height:48)
                GeometryReader { geometry in
                    let width = max(180,geometry.size.width-32)
                    let height = width/level.aspect
                    ZoomCanvas(zoom:$zoom,size:CGSize(width:width,height:height),navigationEnabled:tool == .pan) {
                        LevelCanvas(level:level,showGrid:grid)
                            .frame(width:width,height:height)
                            .overlay {
                                if tool != .pan {
                                    Color.clear.contentShape(Rectangle())
                                        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                                            .onChanged { gesture in
                                                let c = Cell(x:Int(gesture.location.x/width*CGFloat(level.columns)),y:Int(gesture.location.y/height*CGFloat(level.rows)))
                                                change(c)
                                            }.onEnded { _ in finishStroke() })
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius:8))
                            .shadow(color:.black.opacity(0.08),radius:12,y:4)
                    }
                }
                VStack(spacing:12) {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:8) {
                            ForEach(EditTool.allCases,id:\.self) { item in
                                Button { finishStroke(); tool = item } label: {
                                    Label(item.rawValue,systemImage:item.symbol).font(.caption.bold()).padding(.horizontal,12).padding(.vertical,10)
                                        .foregroundStyle(tool == item ? .white : Color.ink)
                                        .background(tool == item ? Color.ink : Color.ink.opacity(0.05),in:Capsule())
                                }
                                .accessibilityIdentifier("tool.\(item.rawValue)")
                                .accessibilityAddTraits(tool == item ? .isSelected : [])
                            }
                        }
                    }
                    ScrollView(.horizontal,showsIndicators:false) { HStack(spacing:8) {
                        ForEach(Tile.allCases) { color in
                            Button { tile = color; if [.pan,.spawn,.goal].contains(tool) { tool = .brush } } label: {
                                Image(systemName:color.symbol).font(.system(size:17,weight:.bold))
                                    .frame(width:44,height:44)
                                    .foregroundStyle(color == .empty ? Color.ink : .white)
                                    .background(color.color,in:RoundedRectangle(cornerRadius:10))
                                    .overlay(RoundedRectangle(cornerRadius:10).stroke(tile == color ? Color.accent : .clear,lineWidth:3).padding(-3))
                            }.accessibilityLabel(color.name).accessibilityAddTraits(tile == color ? .isSelected : [])
                        }
                    }.padding(4) }
                    HStack {
                        Text(hint).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if tool == .brush { Picker("Brush size",selection:$brushSize) { Text("1×").tag(1); Text("3×").tag(3); Text("5×").tag(5) }.pickerStyle(.segmented).frame(width:130) }
                    }
                }.padding(16).background(.white)
            }.foregroundStyle(Color.ink).background(Color.paper)
                .navigationTitle(level.name).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.navigationBarLeading) { Button("Done") { finishStroke(); library.save(level); dismiss() }.accessibilityIdentifier("editor.done") }
                    ToolbarItemGroup(placement:.navigationBarTrailing) {
                        Menu {
                            Button { scanRequest = ScanRequest() } label: { Label("Scan drawing",systemImage:"camera") }
                            if let paper = level.paper {
                                Button {
                                    guard let image = PaperImages.restored(paper) else { issue = "The saved drawing could not be opened. Your level has not changed."; return }
                                    scanRequest = ScanRequest(image:image,samples:paper.inkSamples ?? [],sensitivity:paper.scanSensitivity ?? 0.65,recheck:true)
                                } label: { Label("Recheck drawing colors",systemImage:"eyedropper.halffull") }
                            }
                            Button { exporter = true } label: { Label("Export level",systemImage:"square.and.arrow.up") }
                            Button { importer = true } label: { Label("Import level JSON",systemImage:"square.and.arrow.down") }
                            Button { showGuide = true } label: { Label("Color guide",systemImage:"questionmark.circle") }
                        } label: { Image(systemName:"ellipsis.circle") }.accessibilityIdentifier("editor.menu")
                        Button { finishStroke(); library.save(level); play = true } label: { Label("Test",systemImage:"play.fill").font(.subheadline.bold()) }.accessibilityIdentifier("editor.test")
                    }
                }
        }
        .fullScreenCover(isPresented:$play) { PlayView(level:level) }
        .sheet(isPresented:$settings) { settingsSheet }
        .sheet(isPresented:$showGuide) { DrawingGuide() }
        .sheet(item:$scanRequest,onDismiss:{ if pendingScan != nil { showReplace = true } }) { request in
            ScanView(sourceImage:request.image,savedSamples:request.samples,savedSensitivity:request.sensitivity) { scanned in
                if request.recheck && scanned.paper?.imageWidth == level.paper?.imageWidth && scanned.paper?.imageHeight == level.paper?.imageHeight {
                    checkpoint()
                    // Keep editor markers, paint, name and goals when only colors change.
                    level.paper = scanned.paper
                    for (index,kind) in level.paperEdits ?? [:] {
                        level.set(Tile(rawValue:kind) ?? .empty,index%level.columns,index/level.columns)
                    }
                    library.save(level)
                    scanRequest = nil
                } else {
                    pendingScan = scanned; scanRequest = nil
                }
            }
        }
        .confirmationDialog("Replace this canvas with the scan? You can undo this.",isPresented:$showReplace,titleVisibility:.visible) {
            Button("Replace canvas") { if var scanned = pendingScan { checkpoint(); scanned.id = level.id; scanned.name = level.name; level = scanned; library.save(level) }; pendingScan = nil }
            Button("Cancel",role:.cancel) { pendingScan = nil }
        }
        .fileExporter(isPresented:$exporter,document:LevelDocument(level:level),contentType:.json,defaultFilename:level.name) { result in if case .failure(let error) = result { issue = error.localizedDescription } }
        .fileImporter(isPresented:$importer,allowedContentTypes:[.json]) { result in
            do {
                let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf:url)
                guard data.count < 96_000_000 else { throw CocoaError(.fileReadTooLarge) }
                var imported = try JSONDecoder().decode(Level.self,from:data)
                guard imported.isValid else { throw CocoaError(.fileReadCorruptFile) }
                checkpoint(); imported.id = level.id; level = imported; library.save(level)
            } catch { issue = "Couldn't import that level: \(error.localizedDescription)" }
        }
        .alert("Editor",isPresented:Binding(get:{issue != nil},set:{if !$0 { issue = nil }})) { Button("OK") { issue = nil } } message: { Text(issue ?? "") }
        .onChange(of:phase) { if $0 != .active { library.save(level) } }
    }
    private var hint: String {
        switch tool {
        case .spawn: return "Tap clear space above ground to place the start."
        case .goal: return "Tap clear space above ground to place the finish."
        case .pan: return "Pinch to zoom. Drag to pan. Choose a drawing tool when you're ready."
        case .fill: return "Tap an enclosed region to fill it."
        default: return "\(tile.name) · drag to \(tool.rawValue.lowercased()). Auto-saved after each stroke."
        }
    }
    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("World") {
                    TextField("Name",text:$level.name).onChange(of:level.name) { level.name = String($0.prefix(100)) }
                    Toggle("Collect all stars to finish",isOn:$level.requireStars)
                    Text(level.paper == nil ? "\(level.columns) × \(level.rows) cells · \(level.starCount) stars" : "Original paper artwork · \(level.starCount) stars").foregroundStyle(.secondary)
                }
                Section("Check before playing") {
                    if level.warnings.isEmpty { Label("Start and finish look clear",systemImage:"checkmark.circle").foregroundStyle(.green) }
                    ForEach(level.warnings,id:\.self) { Text($0).foregroundStyle(.orange) }
                    Text("Leave two empty cells above the start and finish. Gaps of about four cells are jumpable; hold jump for extra height.").font(.caption)
                }
            }.navigationTitle("World settings").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { library.save(level); settings = false } } }
        }
    }
    private func checkpoint() { undo.append(level); if undo.count > 50 { undo.removeFirst() }; redo.removeAll() }
    private func change(_ cell:Cell) {
        guard level.contains(cell.x,cell.y) else { return }
        if first == nil { checkpoint(); first = cell; previous = cell; strokeBase = level }
        guard let start = first else { return }
        switch tool {
        case .brush: level.line(from:previous ?? cell,to:cell,tile:tile,radius:brushSize/2)
        case .line: if let base = strokeBase { level = base }; level.line(from:start,to:cell,tile:tile)
        case .rectangle:
            if let base = strokeBase { level = base }
            for y in min(start.y,cell.y)...max(start.y,cell.y) { for x in min(start.x,cell.x)...max(start.x,cell.x) { level.set(tile,x,y) } }
        case .fill: if previous == first { level.flood(tile,at:cell) }
        case .spawn: level.spawn = cell
        case .goal: level.goal = cell
        case .pan: break
        }
        previous = cell
    }
    private func finishStroke() { if first != nil { library.save(level) }; first = nil; previous = nil; strokeBase = nil }
}

