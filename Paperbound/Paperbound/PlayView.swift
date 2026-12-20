import SwiftUI
import SpriteKit
import Combine
import UIKit

final class RunStatus: ObservableObject {
    @Published var dead = false
    @Published var won = false
    @Published var stars = 0
    @Published var deaths = 0
    @Published var elapsed = 0
    @Published var message = ""
    @Published var diagnostic = ""
}

final class RunSession: ObservableObject {
    let scene: PlatformScene
    let status: RunStatus
    private var statusSubscription: AnyCancellable?
    init(level:Level) {
        let status = RunStatus(); self.status = status
        scene = PlatformScene(level:level,status:status)
        statusSubscription = status.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }
}

struct PlayView: View {
    let level: Level
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var run: RunSession
    @State private var paused = false
    @AppStorage("paperbound.sound") private var sound = true
    init(level:Level) { self.level = level; _run = StateObject(wrappedValue:RunSession(level:level)) }

    var body: some View {
        GeometryReader { bounds in
            ZStack {
                SpriteView(scene:run.scene,options:[.ignoresSiblingOrder]).ignoresSafeArea()
                VStack {
                    HStack(spacing:12) {
                        Button { pause(true) } label: { Image(systemName:"pause.fill").frame(width:44,height:44).background(.white.opacity(0.92),in:Circle()) }.accessibilityIdentifier("run.pause")
                        VStack(alignment:.leading,spacing:2) {
                            Text(level.name).font(.caption.bold()).lineLimit(1)
                            Text("\(run.status.deaths) falls · \(run.status.elapsed)s").font(.caption2).foregroundStyle(.secondary)
                                .accessibilityIdentifier("run.status").accessibilityValue(run.status.diagnostic)
                        }.padding(10).background(.white.opacity(0.9),in:RoundedRectangle(cornerRadius:14))
                        Spacer()
                        Label("\(run.status.stars)/\(level.starCount)",systemImage:"star.fill").font(.subheadline.bold()).padding(12).background(.white.opacity(0.92),in:Capsule())
                    }
                    if !run.status.message.isEmpty {
                        Text(run.status.message).font(.caption.bold()).padding(10).background(.white.opacity(0.9),in:Capsule())
                    }
                    Spacer()
                    if !run.status.dead && !run.status.won && !paused {
                        HStack(alignment:.bottom,spacing:12) {
                            HoldControl(symbol:"chevron.left",label:"Move left",color:.ink) { run.scene.leftHeld = $0 }.frame(width:66,height:66)
                            HoldControl(symbol:"chevron.right",label:"Move right",color:.ink) { run.scene.rightHeld = $0 }.frame(width:66,height:66)
                            Spacer()
                            HoldControl(symbol:"arrow.up",label:"Jump: hold for height",color:.accent,diameter:78) { down in run.scene.setJump(down) }.frame(width:78,height:78)
                        }
                    }
                }.padding(.horizontal,max(20,bounds.safeAreaInsets.leading+12)).padding(.top,12).padding(.bottom,max(20,bounds.safeAreaInsets.bottom))
                if run.status.dead && !paused {
                    VStack(spacing:12) {
                        Text("A little paper tumble.").font(.title3.bold())
                        Button { run.scene.restart(fromCheckpoint:true) } label: { Label("Try again",systemImage:"arrow.clockwise").font(.headline).foregroundStyle(.white).padding(.horizontal,28).padding(.vertical,14) }.buttonStyle(.borderedProminent)
                        Button("Back to editor / worlds") { leave() }.font(.caption.bold())
                    }.padding(24).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:24))
                        .frame(maxHeight:.infinity,alignment:.bottom).padding(.bottom,40)
                }
                if paused { pauseCard }
                if run.status.won { winCard }
            }.foregroundStyle(Color.ink)
        }
        .statusBarHidden(true)
        .onAppear { run.scene.audio.enabled = sound }
        .onDisappear { run.scene.releaseControls(); run.scene.audio.stop(); run.scene.isPaused = true }
        .onChange(of:phase) { if $0 != .active { pause(true) } }
        .onChange(of:sound) { run.scene.audio.enabled = $0 }
    }
    private var pauseCard: some View {
        VStack(spacing:18) {
            Text("Take a breather.").font(.title2.bold())
            Button("Keep playing") { pause(false) }.buttonStyle(.borderedProminent)
            Button("Restart level") { run.scene.restart(); pause(false) }
            Toggle("Impact sounds",isOn:$sound).frame(width:220)
            Button("Test sound") { run.scene.audio.hit(strength:12) }.disabled(!sound)
            Text("Uses media volume, including in Silent Mode.").font(.caption).foregroundStyle(.secondary)
            Button("Back to editor / worlds") { leave() }
        }.padding(30).background(.regularMaterial,in:RoundedRectangle(cornerRadius:26))
    }
    private var winCard: some View {
        VStack(spacing:16) {
            Image(systemName:"flag.checkered").font(.system(size:42)).foregroundStyle(Color.accent)
            Text("That's a wrap!").font(.largeTitle.bold())
            Text("\(run.status.stars) stars · \(run.status.deaths) falls · \(run.status.elapsed) seconds").font(.subheadline)
            Button("Play again") { run.scene.restart() }.buttonStyle(.borderedProminent)
            Button("Back to editor / worlds") { leave() }
        }.padding(30).background(.regularMaterial,in:RoundedRectangle(cornerRadius:26))
    }
    private func pause(_ value:Bool) { paused = value; run.scene.releaseControls(); run.scene.isPaused = value; if value { run.scene.audio.stop() } }
    private func leave() { run.scene.releaseControls(); run.scene.audio.stop(); dismiss() }
}

struct HoldControl: UIViewRepresentable {
    let symbol:String
    let label:String
    let color:Color
    var diameter:CGFloat = 66
    var action:(Bool)->Void
    func makeUIView(context:Context) -> InstantTouchControl {
        let view = InstantTouchControl(frame:.zero); configure(view); return view
    }
    func updateUIView(_ view:InstantTouchControl,context:Context) { configure(view) }
    private func configure(_ view:InstantTouchControl) {
        view.action = action; view.diameter = diameter; view.ink = UIColor(color)
        view.icon.image = UIImage(systemName:symbol,withConfiguration:UIImage.SymbolConfiguration(pointSize:25,weight:.black))
        view.accessibilityLabel = label; view.accessibilityIdentifier = label
        view.refresh()
    }
    static func dismantleUIView(_ view:InstantTouchControl,coordinator:()) { view.action(false) }
}

final class InstantTouchControl: UIControl {
    let icon = UIImageView()
    var action:(Bool)->Void = { _ in }
    var diameter:CGFloat = 66
    var ink = UIColor.darkGray
    override var intrinsicContentSize: CGSize { CGSize(width:diameter,height:diameter) }
    override init(frame:CGRect) {
        super.init(frame:frame)
        isExclusiveTouch = false; isMultipleTouchEnabled = false
        isAccessibilityElement = true; accessibilityTraits = .button
        icon.tintColor = .white; icon.contentMode = .center; icon.isUserInteractionEnabled = false; addSubview(icon)
        layer.borderColor = UIColor.white.withAlphaComponent(0.5).cgColor; layer.borderWidth = 2
    }
    required init?(coder:NSCoder) { fatalError("Not supported") }
    override func layoutSubviews() { super.layoutSubviews(); layer.cornerRadius = bounds.height/2; icon.frame = bounds }
    func refresh() { backgroundColor = ink.withAlphaComponent(isHighlighted ? 1 : 0.85) }
    override func beginTracking(_ touch:UITouch,with event:UIEvent?) -> Bool {
        isHighlighted = true; refresh(); action(true); return true
    }
    override func endTracking(_ touch:UITouch?,with event:UIEvent?) { isHighlighted = false; refresh(); action(false) }
    override func cancelTracking(with event:UIEvent?) { isHighlighted = false; refresh(); action(false) }
    override func accessibilityActivate() -> Bool {
        action(true); DispatchQueue.main.asyncAfter(deadline:.now()+0.15) { [weak self] in self?.action(false) }; return true
    }
}
