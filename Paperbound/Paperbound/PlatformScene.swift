import SpriteKit
import UIKit

private enum Body {
    static let ground: UInt32 = 1, hero: UInt32 = 2, hazard: UInt32 = 4, box: UInt32 = 8
    static let bounce: UInt32 = 16, ice: UInt32 = 32, star: UInt32 = 64, goal: UInt32 = 128, rag: UInt32 = 256
    static let speed: UInt32 = 512, lowGravity: UInt32 = 1024, checkpoint: UInt32 = 2048
    static let surfaces = ground | box | bounce | ice | speed
}

final class PlatformScene: SKScene, SKPhysicsContactDelegate {
    let level: Level
    let status: RunStatus
    let audio = ImpactAudio()
    var leftHeld = false
    var rightHeld = false
    private var jumpHeld = false
    private var jumpBuffer: Double = 0
    private var coyote: Double = 0
    private var jumpLock: Double = 0
    private var lastTime: Double = 0
    private var frameDelta: Double = 1.0/60
    private var elapsed: Double = 0
    private var lastSound: Double = -1
    private var clock: Double = 0
    private var bounceLock: Double = 0
    private var dead = false
    private var won = false
    private var pendingDeath = false
    private var pendingBounce = false
    private var pendingWin = false
    private var pendingStars: [SKNode] = []
    private var root = SKNode()
    private var actor = SKNode()
    private var artwork = SKSpriteNode()
    private var follow = SKCameraNode()
    private var ragParts: [SKNode] = []
    private var facing = 1
    private var diagnosticClock = 0.0
    private var checkpointPosition: CGPoint?
    private var pendingCheckpoint = false
    private var speedTime = 0.0
    private let tileSize: CGFloat = 24
    private var worldWidth: CGFloat { CGFloat(level.columns)*tileSize }
    private var worldHeight: CGFloat { worldWidth/level.aspect }
    private var tileHeight: CGFloat { worldHeight/CGFloat(level.rows) }

    init(level:Level,status:RunStatus) {
        self.level = level; self.status = status
        super.init(size:CGSize(width:960,height:540))
        scaleMode = .resizeFill
        backgroundColor = UIColor(red:0.97,green:0.96,blue:0.93,alpha:1)
    }
    required init?(coder:NSCoder) { fatalError("Not supported") }
    override func didMove(to view:SKView) {
        physicsWorld.gravity = CGVector(dx:0,dy:-12)
        physicsWorld.contactDelegate = self
        if root.parent == nil { restart() }
    }
    func releaseControls() { leftHeld = false; rightHeld = false; jumpHeld = false; jumpBuffer = 0 }
    func setJump(_ down:Bool) {
        if down && !jumpHeld { jumpBuffer = 0.14 }
        if !down, let body = actor.physicsBody, body.velocity.dy > 210 { body.velocity.dy = 210 }
        jumpHeld = down
    }
    func restart(fromCheckpoint:Bool = false) {
        if !fromCheckpoint { checkpointPosition = nil }
        physicsWorld.removeAllJoints(); removeAllActions(); removeAllChildren()
        root = SKNode(); addChild(root)
        follow = SKCameraNode(); addChild(follow); camera = follow
        dead = false; won = false; pendingDeath = false; pendingBounce = false; pendingWin = false; pendingStars.removeAll(); ragParts.removeAll()
        status.dead = false; status.won = false; status.stars = 0; status.message = ""
        elapsed = 0; status.elapsed = 0; lastTime = 0; jumpLock = 0; coyote = 0; bounceLock = 0
        speedTime = 0; pendingCheckpoint = false
        releaseControls(); audio.stop()
        facing = 1
        buildBackground(); buildPaper(); buildTiles(); buildMarkers(); spawn()
        updateCamera(snap:true)
    }
    private func point(_ cell:Cell) -> CGPoint { CGPoint(x:(CGFloat(cell.x)+0.5)*tileSize,y:(CGFloat(level.rows-cell.y)-0.5)*tileHeight) }
    private func color(_ tile:Tile) -> UIColor {
        let hex = tile.hex
        return UIColor(red:CGFloat((hex>>16)&255)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
    }
    private func buildBackground() {
        if let paper = level.paper, let image = PaperImages.image(paper.backgroundPNG,id:paper.id) {
            backgroundColor = .white
            let texture = SKTexture(image:image); texture.filteringMode = .linear
            let photo = SKSpriteNode(texture:texture,size:CGSize(width:worldWidth,height:worldHeight))
            photo.position = CGPoint(x:worldWidth/2,y:worldHeight/2); photo.zPosition = -20; root.addChild(photo)
            for (index,_) in level.paperEdits ?? [:] {
                let patch = SKSpriteNode(color:.white,size:CGSize(width:tileSize+0.1,height:tileHeight+0.1))
                patch.position = point(Cell(x:index%level.columns,y:index/level.columns)); patch.zPosition = -19; root.addChild(patch)
            }
        }
        let path = CGMutablePath()
        for x in stride(from:CGFloat(0),through:worldWidth,by:48) { path.move(to:CGPoint(x:x,y:0)); path.addLine(to:CGPoint(x:x,y:worldHeight)) }
        for y in stride(from:CGFloat(0),through:worldHeight,by:48) { path.move(to:CGPoint(x:0,y:y)); path.addLine(to:CGPoint(x:worldWidth,y:y)) }
        let grid = SKShapeNode(path:path); grid.strokeColor = UIColor.black.withAlphaComponent(0.04); grid.lineWidth = 1; grid.zPosition = -20; if level.paper == nil { root.addChild(grid) }
        let border = SKShapeNode(rect:CGRect(x:0,y:0,width:worldWidth,height:worldHeight)); border.strokeColor = UIColor.black.withAlphaComponent(0.10); border.lineWidth = 3; root.addChild(border)
        for x in [-tileSize/2,worldWidth+tileSize/2] {
            let wall = SKNode(); wall.position = CGPoint(x:x,y:worldHeight/2)
            wall.physicsBody = SKPhysicsBody(rectangleOf:CGSize(width:tileSize,height:worldHeight+400))
            wall.physicsBody?.isDynamic = false; wall.physicsBody?.categoryBitMask = Body.ground
            root.addChild(wall)
        }
    }
    private func buildPaper() {
        guard let paper = level.paper else { return }
        for shape in PaperGeometry.shapes(for:level) {
            guard let first = shape.points.first else { continue }
            let path = CGMutablePath()
            path.move(to:CGPoint(x:first.x*worldWidth,y:(1-first.y)*worldHeight))
            for p in shape.points.dropFirst() { path.addLine(to:CGPoint(x:p.x*worldWidth,y:(1-p.y)*worldHeight)) }; path.closeSubpath()
            let node = SKNode(); let body = SKPhysicsBody(edgeLoopFrom:path); node.physicsBody = body
            body.isDynamic = false; body.restitution = 0
            switch Tile(rawValue:shape.kind) ?? .solid {
            case .hazard: body.categoryBitMask = Body.hazard
            case .bounce: body.categoryBitMask = Body.bounce
            case .ice: body.categoryBitMask = Body.ice
            case .speed: body.categoryBitMask = Body.speed
            case .lowGravity: body.categoryBitMask = Body.lowGravity
            case .checkpoint: body.categoryBitMask = Body.checkpoint
            default: body.categoryBitMask = Body.ground
            }
            body.friction = shape.kind == Tile.ice.rawValue ? 0 : 0.35
            body.collisionBitMask = (shape.kind == Tile.lowGravity.rawValue || shape.kind == Tile.checkpoint.rawValue) ? 0 : Body.hero | Body.box | Body.rag
            body.contactTestBitMask = Body.hero | Body.rag
            // Geometry is intentionally invisible: only the original photo shows.
            root.addChild(node)
        }
        for object in paper.objects {
            guard let image = PaperImages.image(object.imagePNG,id:object.id) else { continue }
            let b = object.bounds, texture = SKTexture(image:image); texture.filteringMode = .linear
            let size = CGSize(width:b.width*worldWidth,height:b.height*worldHeight)
            let node = SKSpriteNode(texture:texture,size:size)
            node.position = CGPoint(x:(b.x+b.width/2)*worldWidth,y:(1-b.y-b.height/2)*worldHeight); node.zPosition = 2
            if object.kind == Tile.crate.rawValue {
                let body = SKPhysicsBody(texture:texture,alphaThreshold:0.12,size:size); node.physicsBody = body
                body.mass = max(0.25,size.width*size.height/2200); body.friction = 0.4; body.restitution = 0.06
                body.linearDamping = 0.2; body.angularDamping = 1.5; body.usesPreciseCollisionDetection = true
                body.categoryBitMask = Body.box; body.collisionBitMask = Body.surfaces | Body.hero | Body.rag | Body.hazard
                body.contactTestBitMask = Body.hero | Body.rag
            } else {
                let body = SKPhysicsBody(texture:texture,alphaThreshold:0.12,size:size); node.physicsBody = body
                body.isDynamic = false; body.categoryBitMask = Body.star; body.collisionBitMask = 0; body.contactTestBitMask = Body.hero
            }
            root.addChild(node)
        }
    }
    private func buildTiles() {
        var used = Set<Int>()
        for y in 0..<level.rows { for x in 0..<level.columns {
            let tile = level.tile(x,y), index = y*level.columns+x
            guard tile != .empty, !used.contains(index) else { continue }
            if tile == .star { addStar(at:point(Cell(x:x,y:y))); continue }
            var width = 1, height = 1
            let maxSpan = tile == .crate ? 4 : level.columns
            while width < maxSpan && x+width < level.columns && level.tile(x+width,y) == tile && !used.contains(index+width) { width += 1 }
            let maxHeight = tile == .crate ? 4 : level.rows
            while height < maxHeight && y+height < level.rows {
                let matches = (x..<x+width).allSatisfy { level.tile($0,y+height) == tile && !used.contains((y+height)*level.columns+$0) }
                if !matches { break }; height += 1
            }
            for yy in y..<y+height { for xx in x..<x+width { used.insert(yy*level.columns+xx) } }
            let size = CGSize(width:CGFloat(width)*tileSize,height:CGFloat(height)*tileHeight)
            let position = CGPoint(x:(CGFloat(x)+CGFloat(width)/2)*tileSize,y:(CGFloat(level.rows-y)-CGFloat(height)/2)*tileHeight)
            addBlock(tile,size:size,position:position)
        } }
    }
    private func addBlock(_ tile:Tile,size:CGSize,position:CGPoint) {
        let inset: CGFloat = tile == .crate ? 2 : 0
        let actual = CGSize(width:size.width-inset,height:size.height-inset)
        let node = SKShapeNode(rectOf:actual,cornerRadius:tile == .crate ? 4 : 2)
        node.position = position; node.fillColor = color(tile); node.strokeColor = .clear; node.zPosition = 1
        let body = SKPhysicsBody(rectangleOf:actual); node.physicsBody = body
        body.isDynamic = tile == .crate; body.friction = tile == .ice ? 0 : 0.35; body.restitution = tile == .crate ? 0.08 : 0
        switch tile {
        case .solid: body.categoryBitMask = Body.ground
        case .hazard: body.categoryBitMask = Body.hazard
        case .crate:
            body.categoryBitMask = Body.box; body.mass = max(0.35,actual.width*actual.height/1800)
            body.linearDamping = 0.25; body.angularDamping = 1.5; body.usesPreciseCollisionDetection = true
        case .bounce: body.categoryBitMask = Body.bounce
        case .ice: body.categoryBitMask = Body.ice
        case .speed: body.categoryBitMask = Body.speed
        case .lowGravity: body.categoryBitMask = Body.lowGravity
        case .checkpoint: body.categoryBitMask = Body.checkpoint
        default: break
        }
        body.collisionBitMask = Body.surfaces | Body.hero | Body.rag | Body.hazard
        if tile == .lowGravity || tile == .checkpoint { body.collisionBitMask = 0 }
        body.contactTestBitMask = Body.hero | Body.rag
        root.addChild(node)
        let line = SKShapeNode(rectOf:CGSize(width:max(2,actual.width-6),height:2),cornerRadius:1)
        line.fillColor = UIColor.white.withAlphaComponent(0.32); line.strokeColor = .clear; line.position.y = actual.height/2-3; node.addChild(line)
        if tile == .crate {
            let path = CGMutablePath(); let hw = actual.width/2-5, hh = actual.height/2-5
            path.move(to:CGPoint(x:-hw,y:-hh)); path.addLine(to:CGPoint(x:hw,y:hh)); path.move(to:CGPoint(x:-hw,y:hh)); path.addLine(to:CGPoint(x:hw,y:-hh))
            let cross = SKShapeNode(path:path); cross.strokeColor = UIColor.white.withAlphaComponent(0.45); cross.lineWidth = 2; node.addChild(cross)
        }
        if [.bounce,.ice,.hazard,.speed,.lowGravity,.checkpoint].contains(tile) {
            let label = SKLabelNode(fontNamed:"AvenirNext-Bold"); label.text = tile == .bounce ? "↑" : tile == .hazard ? "!" : tile == .speed ? "»" : tile == .lowGravity ? "↓" : tile == .checkpoint ? "⚑" : "≈"
            label.fontSize = min(18,actual.height-2); label.fontColor = .white; label.verticalAlignmentMode = .center; node.addChild(label)
        }
    }
    private func addStar(at position:CGPoint) {
        let path = CGMutablePath()
        for i in 0..<10 {
            let angle = CGFloat(i) * .pi/5 + .pi/2, radius:CGFloat = i%2 == 0 ? 10 : 4.5
            let p = CGPoint(x:cos(angle)*radius,y:sin(angle)*radius)
            if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
        }
        path.closeSubpath()
        let star = SKShapeNode(path:path); star.fillColor = color(.star); star.strokeColor = .white; star.lineWidth = 1.5
        star.position = position; star.zPosition = 3
        star.physicsBody = SKPhysicsBody(circleOfRadius:11); star.physicsBody?.isDynamic = false; star.physicsBody?.categoryBitMask = Body.star; star.physicsBody?.collisionBitMask = 0; star.physicsBody?.contactTestBitMask = Body.hero
        star.run(.repeatForever(.sequence([.scale(to:1.12,duration:0.55),.scale(to:0.94,duration:0.55)])))
        root.addChild(star)
    }
    private func buildMarkers() {
        let start = SKShapeNode(ellipseOf:CGSize(width:32,height:8)); start.position = point(level.spawn); start.position.y -= 10
        start.fillColor = color(.crate).withAlphaComponent(0.2); start.strokeColor = .clear; root.addChild(start)
        let finish = SKNode(); finish.position = point(level.goal); finish.zPosition = 2
        let pole = SKShapeNode(rectOf:CGSize(width:3,height:48)); pole.position.y = 12; pole.fillColor = color(.solid); pole.strokeColor = .clear; finish.addChild(pole)
        let flag = SKShapeNode(rectOf:CGSize(width:25,height:18),cornerRadius:3); flag.position = CGPoint(x:13,y:27); flag.fillColor = color(.crate); flag.strokeColor = .white; flag.lineWidth = 2; finish.addChild(flag)
        let label = SKLabelNode(fontNamed:"AvenirNext-Bold"); label.text = "✓"; label.fontSize = 14; label.verticalAlignmentMode = .center; label.position = flag.position; label.fontColor = .white; finish.addChild(label)
        finish.physicsBody = SKPhysicsBody(rectangleOf:CGSize(width:36,height:60),center:CGPoint(x:8,y:12)); finish.physicsBody?.isDynamic = false; finish.physicsBody?.categoryBitMask = Body.goal; finish.physicsBody?.collisionBitMask = 0; finish.physicsBody?.contactTestBitMask = Body.hero
        root.addChild(finish)
    }
    private func spawn() {
        actor = SKNode(); actor.position = point(level.spawn); actor.position.y += 13; actor.zPosition = 10
        if let checkpointPosition { actor.position = checkpointPosition }
        artwork = SKSpriteNode(texture:HeroArt.texture); artwork.size = CGSize(width:30,height:52); artwork.xScale = -1; actor.addChild(artwork)
        let body = SKPhysicsBody(bodies:[
            SKPhysicsBody(rectangleOf:CGSize(width:22,height:24)),
            SKPhysicsBody(circleOfRadius:11,center:CGPoint(x:0,y:-12)),
            SKPhysicsBody(circleOfRadius:11,center:CGPoint(x:0,y:12))
        ])
        body.mass = 0.65; body.allowsRotation = false; body.friction = 0; body.restitution = 0; body.linearDamping = 0
        body.usesPreciseCollisionDetection = true; body.categoryBitMask = Body.hero
        body.collisionBitMask = Body.surfaces | Body.hazard; body.contactTestBitMask = Body.hazard | Body.bounce | Body.star | Body.goal | Body.box
        actor.physicsBody = body; root.addChild(actor)
    }
    override func update(_ currentTime:TimeInterval) {
        let dt = lastTime == 0 ? 1.0/60 : min(1.0/30,max(0,currentTime-lastTime)); lastTime = currentTime; clock += dt
        frameDelta = dt
        guard !won else { return }
        if pendingDeath { pendingDeath = false; die() }
        if !dead {
            elapsed += dt
            let seconds = Int(elapsed); if status.elapsed != seconds { status.elapsed = seconds }
            if actor.position.y < -80 || actor.position.y > worldHeight+500 { die() }
        }
        if !dead, let body = actor.physicsBody {
            let ground = supportingBody()
            coyote = ground != nil && jumpLock <= 0 ? 0.12 : max(0,coyote-dt)
            jumpBuffer = max(0,jumpBuffer-dt); jumpLock = max(0,jumpLock-dt); bounceLock = max(0,bounceLock-dt)
            let direction: CGFloat = (rightHeld ? 1 : 0) - (leftHeld ? 1 : 0)
            let icy = ground?.categoryBitMask == Body.ice
            speedTime = ground?.categoryBitMask == Body.speed ? 0.45 : max(0,speedTime-dt)
            let lowGravity = material(at:actor.position) == .lowGravity
            body.affectedByGravity = !lowGravity
            if lowGravity { body.velocity.dy -= CGFloat(dt)*500 }
            let target: CGFloat = direction*(speedTime > 0 ? 380 : 235)
            if direction != 0 && (ground != nil || coyote > 0) && jumpLock <= 0 && body.velocity.dy < 180 {
                assistOverInk(direction:direction)
            }
            let acceleration: CGFloat = direction == 0 ? (ground == nil ? 450 : icy ? 120 : 2500) : (ground == nil ? 1450 : icy ? 700 : 2600)
            let change = acceleration*CGFloat(dt)
            if !icy { body.velocity.dx = target }
            else if body.velocity.dx < target { body.velocity.dx = min(target,body.velocity.dx+change) }
            else { body.velocity.dx = max(target,body.velocity.dx-change) }
            if direction != 0 { facing = direction < 0 ? -1 : 1; artwork.xScale = -CGFloat(facing) }
            if jumpBuffer > 0 && coyote > 0 {
                body.velocity.dy = 620; jumpBuffer = 0; coyote = 0; jumpLock = 0.14
                puff(at:CGPoint(x:actor.position.x,y:actor.position.y-23),color:color(.solid),count:5)
            }
            if pendingBounce {
                pendingBounce = false; body.velocity.dy = 860; bounceLock = 0.2; jumpLock = 0.2; coyote = 0
                puff(at:CGPoint(x:actor.position.x,y:actor.position.y-23),color:color(.bounce),count:9)
            }
            body.velocity.dy = max(-950,body.velocity.dy)
            let tilt = -body.velocity.dx/235*0.14
            artwork.zRotation += (tilt-artwork.zRotation)*min(1,CGFloat(dt)*14)
            artwork.yScale += ((ground != nil && abs(body.velocity.dx)>30 ? 0.97 : body.velocity.dy>100 ? 1.04 : 1)-artwork.yScale)*min(1,CGFloat(dt)*10)
            for node in pendingStars where node.parent != nil {
                node.removeFromParent(); status.stars += 1; puff(at:node.position,color:color(.star),count:6)
            }
            pendingStars.removeAll()
            if pendingWin { pendingWin = false; finish() }
            if pendingCheckpoint {
                pendingCheckpoint = false; checkpointPosition = actor.position
                status.message = "Checkpoint saved"
                puff(at:actor.position,color:color(.checkpoint),count:8)
                run(.sequence([.wait(forDuration:2),.run { [weak self] in self?.status.message = "" }]),withKey:"message")
            }
        }
        updateCamera(snap:false)
        if ProcessInfo.processInfo.arguments.contains("--ui-testing"), clock-diagnosticClock > 0.1 {
            diagnosticClock = clock
            status.diagnostic = "x=\(Int(actor.position.x));facing=\(facing);mirror=\(Int(artwork.xScale));sounds=\(audio.playCount);paper=\(level.paper != nil);checkpoint=\(checkpointPosition != nil)"
        }
    }
    private func supportingBody() -> SKPhysicsBody? {
        guard let body = actor.physicsBody, body.velocity.dy < 180 else { return nil }
        var result: SKPhysicsBody?
        for x in [CGFloat(-8),0,8] {
            let from = CGPoint(x:actor.position.x+x,y:actor.position.y-21)
            let to = CGPoint(x:from.x,y:from.y-7)
            physicsWorld.enumerateBodies(alongRayStart:from,end:to) { candidate,_,normal,_ in
                if candidate.categoryBitMask & Body.surfaces != 0 && normal.dy > 0.35 { result = candidate }
            }
        }
        return result
    }
    private func material(at position:CGPoint) -> Tile {
        let nx = position.x/worldWidth, ny = 1-position.y/worldHeight
        guard nx >= 0, ny >= 0, nx < 1, ny < 1 else { return .empty }
        let x = Int(nx*CGFloat(level.columns)), y = Int(ny*CGFloat(level.rows))
        if level.paperEdits?[y*level.columns+x] != nil || level.paper == nil { return level.tile(x,y) }
        guard let paper = level.paper else { return .empty }
        let px = min(paper.maskWidth-1,Int(nx*CGFloat(paper.maskWidth))), py = min(paper.maskHeight-1,Int(ny*CGFloat(paper.maskHeight)))
        return Tile(rawValue:Int(paper.mask[py*paper.maskWidth+px])) ?? .empty
    }
    private func walkablePoint(x:CGFloat,from:CGFloat,to:CGFloat) -> CGPoint? {
        var best: CGPoint?
        physicsWorld.enumerateBodies(alongRayStart:CGPoint(x:x,y:from),end:CGPoint(x:x,y:to)) { body,point,normal,_ in
            if body.categoryBitMask & (Body.ground | Body.ice | Body.bounce | Body.speed) != 0 && normal.dy > 0.5 {
                if best == nil || point.y > best!.y { best = point }
            }
        }
        return best
    }
    private func assistOverInk(direction:CGFloat) {
        guard let body = actor.physicsBody else { return }
        let feet = actor.position.y-23
        if let top = walkablePoint(x:actor.position.x+direction*13,from:feet+12.5,to:feet-4) {
            let rise = top.y-feet
            if rise > 0.5 && rise <= 12 {
                var blocked = false
                physicsWorld.enumerateBodies(alongRayStart:CGPoint(x:actor.position.x,y:actor.position.y+22),end:CGPoint(x:actor.position.x,y:actor.position.y+23+rise)) { candidate,_,_,_ in
                    if candidate.categoryBitMask & (Body.surfaces | Body.hazard) != 0 { blocked = true }
                }
                if !blocked { actor.position.y += rise+0.15; body.velocity.dy = max(0,body.velocity.dy); return }
            }
        }
        if body.velocity.dy <= 0, let top = walkablePoint(x:actor.position.x,from:feet+1,to:feet-8), feet-top.y > 0.5 {
            actor.position.y = top.y+23.15; body.velocity.dy = 0
        }
    }
    func didBegin(_ contact:SKPhysicsContact) {
        let a = contact.bodyA, b = contact.bodyB
        if a.categoryBitMask == Body.rag || b.categoryBitMask == Body.rag {
            let surface = a.categoryBitMask == Body.rag ? b : a
            if surface.categoryBitMask & (Body.surfaces | Body.hazard) != 0 && clock-lastSound > 0.12 {
                lastSound = clock; audio.hit(strength:12)
            }
            return
        }
        guard !dead, !won, a.categoryBitMask == Body.hero || b.categoryBitMask == Body.hero else { return }
        let other = a.categoryBitMask == Body.hero ? b : a
        switch other.categoryBitMask {
        case Body.checkpoint: pendingCheckpoint = true
        case Body.hazard: pendingDeath = true
        case Body.star: if let node = other.node, !pendingStars.contains(where:{$0 === node}) { pendingStars.append(node) }
        case Body.goal: pendingWin = true
        case Body.bounce:
            if bounceLock <= 0, contact.contactPoint.y <= actor.position.y-12, (actor.physicsBody?.velocity.dy ?? 0) < 160 { pendingBounce = true }
        case Body.box:
            if let node = other.node, node.position.y > actor.position.y+22, other.velocity.dy < -100 { pendingDeath = true }
        default: break
        }
    }
    private func die() {
        guard !dead, !won else { return }
        dead = true; status.dead = true; status.deaths += 1; releaseControls()
        let position = actor.position, velocity = actor.physicsBody?.velocity ?? .zero
        actor.removeFromParent()
        let texture = HeroArt.texture
        let sections: [(CGRect,CGSize,CGFloat,SKPhysicsBody)] = [
            (CGRect(x:0,y:0.56,width:1,height:0.44),CGSize(width:30,height:22.88),14.56,SKPhysicsBody(circleOfRadius:10.4)),
            (CGRect(x:0,y:0.28,width:1,height:0.28),CGSize(width:30,height:14.56),-4.16,SKPhysicsBody(rectangleOf:CGSize(width:9,height:13))),
            (CGRect(x:0,y:0,width:1,height:0.28),CGSize(width:30,height:14.56),-18.72,SKPhysicsBody(rectangleOf:CGSize(width:17,height:13)))
        ]
        for (crop,size,offset,body) in sections {
            let part = SKSpriteNode(texture:SKTexture(rect:crop,in:texture)); part.texture?.filteringMode = .nearest
            part.size = size; part.position = CGPoint(x:position.x,y:position.y+offset); part.zPosition = 11
            body.mass = 0.20; body.categoryBitMask = Body.rag; body.collisionBitMask = Body.surfaces | Body.hazard
            body.contactTestBitMask = Body.surfaces | Body.hazard; body.friction = 0.38; body.restitution = 0.42
            body.linearDamping = 0.12; body.angularDamping = 0.2; body.usesPreciseCollisionDetection = true
            part.physicsBody = body; root.addChild(part); ragParts.append(part)
            body.velocity = CGVector(dx:velocity.dx + (velocity.dx < 0 ? 1 : -1)*150,dy:max(400,abs(velocity.dy)*0.3))
            body.angularVelocity = CGFloat.random(in:-12...12)
        }
        for i in 0..<2 {
            let joint = SKPhysicsJointPin.joint(withBodyA:ragParts[i].physicsBody!,bodyB:ragParts[i+1].physicsBody!,anchor:CGPoint(x:position.x,y:position.y+(i == 0 ? 3 : -11.5)))
            joint.shouldEnableLimits = true; joint.lowerAngleLimit = -1.35; joint.upperAngleLimit = 1.35; joint.frictionTorque = 0.02; physicsWorld.add(joint)
        }
        ragParts[0].physicsBody?.applyImpulse(CGVector(dx:CGFloat.random(in:-0.7...0.7),dy:0.5))
        puff(at:position,color:color(.hazard),count:12)
    }
    private func finish() {
        if level.requireStars && status.stars < level.starCount {
            status.message = "Find \(level.starCount-status.stars) more stars to finish."
            removeAction(forKey:"message"); run(.sequence([.wait(forDuration:2),.run { [weak self] in self?.status.message = "" }]),withKey:"message")
            return
        }
        won = true; status.won = true; releaseControls(); actor.physicsBody?.velocity = .zero
        puff(at:actor.position,color:color(.star),count:24)
    }
    private func updateCamera(snap:Bool) {
        let target = dead ? ragParts.first?.position ?? actor.position : actor.position
        let scale:CGFloat = size.width < size.height ? 0.95 : 1.05
        follow.setScale(scale)
        let halfW = size.width*scale/2, halfH = size.height*scale/2
        let look = dead ? 0 : (actor.physicsBody?.velocity.dx ?? 0)*0.4
        let x = worldWidth < 2*halfW ? worldWidth/2 : max(halfW,min(worldWidth-halfW,target.x+look))
        // Leave room below the player for touch controls instead of pinning the
        // world's bottom edge to the screen and hiding the character behind them.
        let lower = min(worldHeight/2,halfH*0.25)
        let upper = max(lower,worldHeight-halfH*0.25)
        let y = max(lower,min(upper,target.y+size.height*scale*0.12))
        if snap { follow.position = CGPoint(x:x,y:y) }
        else {
            follow.position.x += (x-follow.position.x)*CGFloat(1-exp(-8*frameDelta))
            follow.position.y += (y-follow.position.y)*CGFloat(1-exp(-6*frameDelta))
        }
    }
    private func puff(at point:CGPoint,color:UIColor,count:Int) {
        for _ in 0..<count {
            let p = SKShapeNode(rectOf:CGSize(width:3,height:3),cornerRadius:1); p.position = point; p.fillColor = color; p.strokeColor = .clear; p.zPosition = 15; root.addChild(p)
            let move = SKAction.moveBy(x:CGFloat.random(in:-45...45),y:CGFloat.random(in:-10...55),duration:0.45); move.timingMode = .easeOut
            p.run(.sequence([.group([move,.fadeOut(withDuration:0.45),.rotate(byAngle:.pi,duration:0.45)]),.removeFromParent()]))
        }
    }
}
