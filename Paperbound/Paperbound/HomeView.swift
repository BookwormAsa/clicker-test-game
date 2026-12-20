import SwiftUI
import PhotosUI

struct HomeView: View {
    @EnvironmentObject private var library: Library
    @State private var editing: Level?
    @State private var playing: Level?
    @State private var showScanner = false
    @State private var pendingScan: Level?
    @State private var deleting: Level?
    @State private var showGuide = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:24) {
                    HStack {
                        Label("PAPERBOUND",systemImage:"scribble.variable").font(.caption.weight(.black)).tracking(3)
                        Spacer()
                        Button { showGuide = true } label: { Image(systemName:"questionmark.circle").font(.title2) }
                    }
                    HStack(alignment:.center) {
                        VStack(alignment:.leading,spacing:10) {
                            Text("Your paper.\nYour playground.").font(.system(size:38,weight:.heavy,design:.rounded))
                            Text("Draw it. Scan it. Jump into it.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength:0)
                        Image(uiImage: HeroArt.image).resizable().scaledToFit().frame(width:78,height:132).rotationEffect(.degrees(9))
                    }
                    Button { showScanner = true } label: {
                        HStack {
                            Image(systemName:"camera.fill").font(.title2)
                            VStack(alignment:.leading,spacing:3) {
                                Text("Scan a drawing").font(.headline)
                                Text("Use your camera or import a photo").font(.caption)
                            }
                            Spacer(); Image(systemName:"arrow.up.right")
                        }.padding(22).foregroundStyle(.white).background(Color.accent,in:RoundedRectangle(cornerRadius:24))
                    }
                    .accessibilityIdentifier("scanDrawing")
                    HStack {
                        Text("Your worlds").font(.title2.bold())
                        Spacer()
                        Button { editing = .blank() } label: { Label("New",systemImage:"plus").font(.subheadline.bold()) }.accessibilityIdentifier("newWorld")
                    }
                    ForEach(library.levels) { level in
                        VStack(alignment:.leading,spacing:14) {
                            LevelCanvas(level:level,showGrid:false).aspectRatio(level.aspect,contentMode:.fit)
                                .clipShape(RoundedRectangle(cornerRadius:16))
                            HStack {
                                VStack(alignment:.leading,spacing:3) {
                                    Text(level.name).font(.headline)
                                    Text(level.paper == nil ? "\(level.columns) × \(level.rows) · \(level.starCount) stars" : "Original paper · \(level.starCount) stars").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Menu {
                                    Button { library.duplicate(level) } label: { Label("Duplicate",systemImage:"square.on.square") }
                                    Button(role:.destructive) { deleting = level } label: { Label("Delete",systemImage:"trash") }
                                } label: { Image(systemName:"ellipsis").frame(width:40,height:40) }
                            }
                            HStack {
                                Button { editing = level } label: { Label("Edit world",systemImage:"slider.horizontal.3").frame(maxWidth:.infinity).padding(12) }
                                    .background(Color.ink.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
                                    .accessibilityIdentifier("editWorld")
                                Button { playing = level } label: { Label("Play",systemImage:"play.fill").frame(maxWidth:.infinity).padding(12) }
                                    .foregroundStyle(.white).background(Color.ink,in:RoundedRectangle(cornerRadius:12))
                                    .accessibilityIdentifier("playWorld")
                            }.font(.subheadline.bold())
                        }.padding(16).background(.white,in:RoundedRectangle(cornerRadius:26))
                    }
                    if library.levels.isEmpty {
                        Text("A blank page is a good place to start. Tap New or scan your first drawing.").foregroundStyle(.secondary).padding(.vertical,30)
                    }
                    Text("Made by you. Played by your little paper friend.")
                        .font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity).padding(.bottom,20)
                }.padding(24).frame(maxWidth:720).frame(maxWidth:.infinity)
            }.background(Color.paper).foregroundStyle(Color.ink)
                .toolbar(.hidden,for:.navigationBar)
        }
        .fullScreenCover(item:$editing) { level in EditorView(initial:level).environmentObject(library) }
        .fullScreenCover(item:$playing) { level in PlayView(level:level) }
        .sheet(isPresented:$showScanner,onDismiss:{
            if let level = pendingScan { pendingScan = nil; editing = level }
        }) { ScanView { level in pendingScan = level; showScanner = false } }
        .sheet(isPresented:$showGuide) { DrawingGuide() }
        .confirmationDialog("Delete this world?",isPresented:Binding(get:{deleting != nil},set:{if !$0 { deleting = nil }}),titleVisibility:.visible) {
            Button("Delete world",role:.destructive) { if let level = deleting { library.delete(level) }; deleting = nil }
        }
        .alert("Save issue",isPresented:Binding(get:{library.error != nil},set:{if !$0 { library.error = nil }})) {
            Button("OK") { library.error = nil }
        } message: { Text(library.error ?? "") }
    }
}

struct DrawingGuide: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Nine colors. A whole world.") {
                    ForEach(Tile.allCases.filter { $0 != .empty }) { tile in
                        Label { VStack(alignment:.leading) {
                            Text(tile.name).font(.headline)
                            Text(description(tile)).font(.caption).foregroundStyle(.secondary)
                        } } icon: { Image(systemName:tile.symbol).foregroundStyle(tile.color) }.padding(.vertical,5)
                    }
                }
                Section("Get a clean scan") {
                    Text("Use white paper and bold, filled-in shapes. Photograph it flat in even light. Keep shadows, words, and the edge of your desk outside the crop.")
                    Text("Your photo stays visible as the stage. The importer follows the ink with hidden collision outlines instead of replacing it with tiles. Purple ink is lifted into movable cutouts, leaving white paper underneath. Adjust crop, sensitivity, and collision precision before importing.")
                    Text("Start and finish are editor markers, not drawing colors. Place them in clear space above a platform after scanning.")
                }
                Section("Play") {
                    Text("Hold the arrows to move. Tap jump for a short hop; hold it for a higher jump. Blue pads launch you, green ground is slippery, and purple boxes fall and can be pushed. Red ends your run. Try again after your paper friend tumbles.")
                }
            }.navigationTitle("Drawing guide").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
    private func description(_ tile: Tile) -> String {
        switch tile {
        case .solid: return "Black · solid platforms and walls"
        case .hazard: return "Red · lethal ground"
        case .crate: return "Purple · movable objects affected by gravity"
        case .bounce: return "Blue · automatic spring pads"
        case .ice: return "Green · slippery solid ground"
        case .star: return "Yellow · collectible stars"
        case .speed: return "Orange · solid speed pads; hold an arrow for a burst of speed"
        case .lowGravity: return "Cyan · the player falls slowly inside the ink"
        case .checkpoint: return "Pink · touching it saves your retry position"
        default: return ""
        }
    }
}

struct LevelCanvas: View {
    var level: Level
    var showGrid = true
    var showMarkers = true
    var body: some View {
        Canvas { context,size in
            let w = size.width/CGFloat(level.columns), h = size.height/CGFloat(level.rows)
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(.paper))
            if let paper = level.paper {
                if let image = PaperImages.image(paper.backgroundPNG,id:paper.id) { context.draw(Image(uiImage:image),in:CGRect(origin:.zero,size:size)) }
                for object in paper.objects {
                    if let image = PaperImages.image(object.imagePNG,id:object.id) {
                        let b = object.bounds
                        context.draw(Image(uiImage:image),in:CGRect(x:b.x*size.width,y:b.y*size.height,width:b.width*size.width,height:b.height*size.height))
                    }
                }
                for (index,_) in level.paperEdits ?? [:] {
                    let rect = CGRect(x:CGFloat(index%level.columns)*w,y:CGFloat(index/level.columns)*h,width:w+0.25,height:h+0.25)
                    context.fill(Path(rect),with:.color(.white))
                }
                if showGrid {
                    for shape in paper.shapes {
                        guard let first = shape.points.first else { continue }
                        var path = Path(); path.move(to:CGPoint(x:first.x*size.width,y:first.y*size.height))
                        for p in shape.points.dropFirst() { path.addLine(to:CGPoint(x:p.x*size.width,y:p.y*size.height)) }; path.closeSubpath()
                        context.stroke(path,with:.color((Tile(rawValue:shape.kind) ?? .solid).color.opacity(0.65)),lineWidth:1.5)
                    }
                }
            }
            for y in 0..<level.rows { for x in 0..<level.columns {
                let tile = level.tile(x,y)
                guard tile != .empty else { continue }
                let rect = CGRect(x:CGFloat(x)*w,y:CGFloat(y)*h,width:w+0.25,height:h+0.25)
                if tile == .star {
                    var star = context.resolve(Image(systemName:"star.fill")); star.shading = .color(tile.color)
                    context.draw(star,in:rect.insetBy(dx:w*0.1,dy:h*0.1))
                } else {
                    context.fill(Path(rect),with:.color(tile.color))
                    if tile == .crate { context.stroke(Path(rect.insetBy(dx:2,dy:2)),with:.color(.white.opacity(0.5)),lineWidth:1) }
                }
            } }
            if showGrid {
                var path = Path()
                for x in 0...level.columns { path.move(to:CGPoint(x:CGFloat(x)*w,y:0)); path.addLine(to:CGPoint(x:CGFloat(x)*w,y:size.height)) }
                for y in 0...level.rows { path.move(to:CGPoint(x:0,y:CGFloat(y)*h)); path.addLine(to:CGPoint(x:size.width,y:CGFloat(y)*h)) }
                context.stroke(path,with:.color(.ink.opacity(0.09)),lineWidth:0.5)
            }
            if showMarkers {
                for (cell,symbol,color) in [(level.spawn,"person.fill",Color.accent),(level.goal,"flag.checkered",Color.ink)] {
                    let rect = CGRect(x:CGFloat(cell.x)*w-w*0.2,y:CGFloat(cell.y)*h-h*0.8,width:w*1.4,height:h*1.8)
                    context.fill(Path(roundedRect:rect.insetBy(dx:-2,dy:-2),cornerRadius:3),with:.color(.white.opacity(0.9)))
                    var marker = context.resolve(Image(systemName:symbol)); marker.shading = .color(color)
                    context.draw(marker,in:rect)
                }
            }
        }.accessibilityLabel("Level preview, \(level.columns) by \(level.rows) cells")
    }
}

