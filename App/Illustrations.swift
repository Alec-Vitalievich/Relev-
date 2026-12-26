import SwiftUI
import Accelerate

extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// Keeps your dancer. A screen that draws the dancer updates when something changes.
@Observable final class DancerStore {
    static let shared = DancerStore()
    static let setting = "dancer"
    var dancer: Dancer {
        didSet {
            guard dancer != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(dancer), forKey: Self.setting)
        }
    }
    private init() {
        dancer = UserDefaults.standard.data(forKey: Self.setting).flatMap { try? JSONDecoder().decode(Dancer.self, from: $0) } ?? Dancer()
    }
}

/// The dancer doing an exercise. The names of the poses are in Poses.swift.
struct Figure: View {
    var picture: String
    var active = true
    var paired = false
    /// Your own dancer, unless another is given.
    var dancer: Dancer?
    var body: some View {
        if picture == "custom" {
            Image(systemName: "dumbbell.fill").resizable().scaledToFit().foregroundStyle(Color.berry).padding(12)
        } else {
            let look = dancer ?? DancerStore.shared.dancer
            GeometryReader { space in
                Image(uiImage: Paintbox.shared.figure(look, picture, active: active, paired: paired, size: space.size))
                    .resizable().frame(width: space.size.width, height: space.size.height)
            }.accessibilityHidden(true)
        }
    }
}

/// The dancer’s head, as wide as it is tall.
struct Portrait: View {
    var dancer: Dancer?
    let width: CGFloat
    var body: some View {
        Image(uiImage: Paintbox.shared.portrait(dancer ?? DancerStore.shared.dancer, width: width))
            .resizable().frame(width: width, height: width).accessibilityHidden(true)
    }
}

/// A painted room with your dancer in it. It fills the space it is given, and the left side stays quiet for a title.
struct RoutineCover: View {
    let name: String
    var body: some View {
        let look = DancerStore.shared.dancer
        GeometryReader { space in
            let size = space.size
            let picture = name == "Weights" ? "curl" : name == "Studio" ? "fifth" : "arabesque"
            let pose = Pose(picture, active: true), frame = pose.frame
            let scale = size.height * 0.94 / frame.height
            let place = CGSize(width: frame.width * scale, height: frame.height * scale)
            ZStack(alignment: .topLeading) {
                Image(name).resizable().scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .bottomTrailing).clipped()
                // The raised leg may leave the picture, but the face stays in it.
                Image(uiImage: Paintbox.shared.figure(look, picture, active: true, paired: false, size: place))
                    .resizable().frame(width: place.width, height: place.height)
                    .offset(x: size.width - size.height * 0.38 - (pose.hip.x - frame.minX) * scale, y: size.height * 0.98 - place.height)
            }.frame(width: size.width, height: size.height, alignment: .topLeading).clipped()
                // Clipping hides what sticks out, but it would still catch taps meant for the buttons around it.
                .contentShape(Rectangle())
        }.accessibilityHidden(true)
    }
}

// MARK: Colours

private extension UInt32 {
    var parts: [CGFloat] { [16, 8, 0].map { CGFloat(self >> UInt32($0) & 255) / 255 } }
    func mixed(_ other: UInt32, _ amount: CGFloat) -> UInt32 {
        zip(parts, other.parts).reduce(0) { $0 << 8 | UInt32((($1.0 * (1 - amount) + $1.1 * amount) * 255).rounded()) }
    }
    /// The pencil line around something in this colour.
    var ink: UInt32 { mixed(0x4A1D16, 0.65) }
    var shaded: UInt32 { mixed(0x4A1D16, 0.12) }
    func cg(_ alpha: CGFloat = 1) -> CGColor {
        let p = parts
        return CGColor(srgbRed: p[0], green: p[1], blue: p[2], alpha: alpha)
    }
}

/// Loads the painted layers of the head, colours them in, and keeps finished pictures.
@MainActor final class Paintbox {
    static let shared = Paintbox()
    private final class Key: NSObject {
        let value: AnyHashable
        init(_ value: AnyHashable) { self.value = value }
        override var hash: Int { value.hashValue }
        override func isEqual(_ other: Any?) -> Bool { (other as? Key)?.value == value }
    }
    private struct FigureKey: Hashable {
        var dancer: Dancer, picture: String, active: Bool, paired: Bool, width: Int, height: Int
    }
    private struct HeadKey: Hashable { var dancer: Dancer, happy: Bool }
    private struct PortraitKey: Hashable { var dancer: Dancer, width: Int }
    private final class Head {
        let back: UIImage, front: UIImage
        init(back: UIImage, front: UIImage) { (self.back, self.front) = (back, front) }
    }
    private let pictures = NSCache<Key, UIImage>()
    private let heads = NSCache<Key, Head>()
    private let layers = NSCache<NSString, CGImage>()
    private lazy var grain = load("grain")
    private init() {
        pictures.totalCostLimit = 60_000_000
        heads.countLimit = 12
        layers.countLimit = 40
    }
    private var scale: CGFloat { UIScreen.main.scale }
    private func format() -> UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.preferredRange = .standard
        return format
    }

    // MARK: Pictures

    func figure(_ dancer: Dancer, _ picture: String, active: Bool, paired: Bool, size: CGSize) -> UIImage {
        guard size.width >= 1, size.height >= 1 else { return UIImage() }
        let key = Key(FigureKey(dancer: dancer, picture: picture, active: active, paired: paired, width: Int(size.width * scale), height: Int(size.height * scale)))
        if let ready = pictures.object(forKey: key) { return ready }
        let pose = Pose(picture, active: active)
        let frame = paired ? pose.frame.union(Pose(picture, active: !active).frame) : pose.frame
        let head = self.head(dancer, happy: picture == "cheer")
        let made = UIGraphicsImageRenderer(size: size, format: format()).image { drawing in
            let c = drawing.cgContext, fit = min(size.width / frame.width, size.height / frame.height)
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: fit, y: fit)
            c.translateBy(x: -frame.midX, y: -frame.midY)
            var painter = FigurePainter(c: c, pose: pose, dancer: dancer, back: head.back, front: head.front, grain: grain)
            painter.draw()
        }
        pictures.setObject(made, forKey: key, cost: Int(size.width * size.height * scale * scale * 4))
        return made
    }
    func portrait(_ dancer: Dancer, width: CGFloat) -> UIImage {
        let key = Key(PortraitKey(dancer: dancer, width: Int(width * scale)))
        if let ready = pictures.object(forKey: key) { return ready }
        let head = self.head(dancer, happy: false)
        let made = UIGraphicsImageRenderer(size: CGSize(width: width, height: width), format: format()).image { _ in
            let whole = CGRect(x: 0, y: 0, width: width, height: width * 1.2)
            head.back.draw(in: whole)
            head.front.draw(in: whole)
        }
        pictures.setObject(made, forKey: key, cost: Int(width * width * scale * scale * 4))
        return made
    }

    // MARK: Head

    private struct Layer {
        var name: String
        var color: UInt32?
        var hair = false
    }
    /// The hair behind the shoulders, and the face with everything on it. Clothes don’t matter here.
    private func head(_ dancer: Dancer, happy: Bool) -> Head {
        var look = dancer
        look.training = Dancer().training
        look.ballet = Dancer().ballet
        let key = Key(HeadKey(dancer: look, happy: happy))
        if let ready = heads.object(forKey: key) { return ready }
        func hair(_ name: String) -> Layer { Layer(name: name, color: look.color, hair: true) }
        var back = [Layer]()
        switch look.hair {
        case .shaved: break
        case .braids: back = [hair("hair-crop")]
        default: back = [hair("hair-" + look.hair.rawValue)]
        }
        var front = [Layer(name: "head-\(look.face)", color: look.skin)]
        if look.blush { front.append(Layer(name: "blush")) }
        if look.freckles { front.append(Layer(name: "freckles")) }
        front.append(Layer(name: "brows-" + look.brows.rawValue))
        front.append(Layer(name: "mouth-" + (happy ? "grin" : look.mouth.rawValue)))
        if happy || look.eyes == .happy { front.append(Layer(name: "lids-happy")) }
        else {
            let eyes = look.eyes.rawValue, gaze = look.gaze.rawValue
            front += [Layer(name: "white-" + eyes), Layer(name: "iris-\(eyes)-\(gaze)", color: look.iris, hair: true), Layer(name: "lids-\(eyes)-\(gaze)")]
        }
        if look.glasses { front.append(Layer(name: "wear-glasses")) }
        if look.hair == .shaved { front.append(hair("shaved")) }
        else {
            if ![.curls, .crop].contains(look.hair) { front.append(hair([.bob, .long, .waves, .halfup].contains(look.hair) ? "sides-long" : "sides-thin")) }
            front.append(hair("fringe-" + look.fringe.rawValue))
        }
        if look.hair == .braids { front.append(hair("over-braids")) }
        if let tie = look.tie { front.append(Layer(name: "tie-" + tie.rawValue, color: look.tieColor)) }
        if let extra = look.extra { front.append(Layer(name: "wear-" + extra.rawValue)) }
        let made = Head(back: stack(back), front: stack(front))
        heads.setObject(made, forKey: key)
        return made
    }
    private func stack(_ parts: [Layer]) -> UIImage {
        guard let context = canvas(400, 480) else { return UIImage() }
        for part in parts {
            guard let plain = load(part.name) else { continue }
            let painted = part.color.flatMap { colour(plain, $0, hair: part.hair) } ?? plain
            context.draw(painted, in: CGRect(x: 0, y: 0, width: 400, height: 480))
        }
        return context.makeImage().map { UIImage(cgImage: $0) } ?? UIImage()
    }
    private func canvas(_ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
    private func load(_ name: String) -> CGImage? {
        if let ready = layers.object(forKey: name as NSString) { return ready }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Artwork/Dancer"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        // The greys are levels, not light, so they must not be converted on the way in.
        let grey = image.colorSpace?.model == .monochrome
        let plain = image.copy(colorSpace: grey ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!) ?? image
        guard let context = grey ? CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                : canvas(image.width, image.height) else { return nil }
        context.draw(plain, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let result = context.makeImage() else { return nil }
        layers.setObject(result, forKey: name as NSString)
        return result
    }
    /// Swaps each grey for its shade of the colour. 0 is the darkest line, 0.5 the colour itself and 1 the lightest pencil mark.
    private func colour(_ image: CGImage, _ color: UInt32, hair: Bool) -> CGImage? {
        let w = image.width, h = image.height
        // Same colour space as the grey layer, so its levels stay exact.
        guard let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var pixels = vImage_Buffer(data: data, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: context.bytesPerRow)
        vImageUnpremultiplyData_RGBA8888(&pixels, &pixels, vImage_Flags(kvImageNoFlags))
        let tables = shades(color, hair: hair)
        // The channels are red, green, blue and alpha. Alpha has no table, so it stays as it is.
        vImageTableLookUp_ARGB8888(&pixels, &pixels, tables[0], tables[1], tables[2], nil, vImage_Flags(kvImageNoFlags))
        vImagePremultiplyData_RGBA8888(&pixels, &pixels, vImage_Flags(kvImageNoFlags))
        return context.makeImage()?.copy(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    }
    private func shades(_ color: UInt32, hair: Bool) -> [[UInt8]] {
        let own = color.parts, line = UInt32(hair ? 0x2A120B : 0x4A1D16).parts, mark = UInt32(hair ? 0xFFE0C4 : 0xFFF8EE).parts
        // Fair hair gets softer lines, so it doesn’t look muddy.
        let light = 0.3 * own[0] + 0.59 * own[1] + 0.11 * own[2]
        let keep = hair ? 0.12 + 0.5 * pow(light, 1.6) : 0.18, pale: CGFloat = hair ? 0.45 : 0.35
        let depth = (1 - keep) * (hair ? 0.45 + keep : 1)
        return (0..<3).map { n in
            let middle = own[n], dark = middle * keep + line[n] * depth, bright = middle * pale + mark[n] * (1 - pale)
            return (0...255).map { level in
                let g = CGFloat(level) / 255
                let value = g < 0.5 ? dark + (middle - dark) * g * 2 : middle + (bright - middle) * (g - 0.5) * 2
                return UInt8(min(255, max(0, (value * 255).rounded())))
            }
        }
    }
}

// MARK: Body

/// Draws the body in crayon: a wobbly pencil line, a flat colour, a few pencil strokes and paper grain.
@MainActor private struct FigurePainter {
    typealias Station = (at: Point, r: CGFloat)
    let c: CGContext
    let pose: Pose
    let dancer: Dancer
    let back: UIImage, front: UIImage
    let grain: CGImage?
    /// Gives every part its own wobble, the same each time.
    private var part = 0
    private let steel: UInt32 = 0x5B4A5E, plate: UInt32 = 0xD9849C, wood: UInt32 = 0xA9805F

    init(c: CGContext, pose: Pose, dancer: Dancer, back: UIImage, front: UIImage, grain: CGImage?) {
        (self.c, self.pose, self.dancer, self.back, self.front, self.grain) = (c, pose, dancer, back, front, grain)
    }

    // MARK: Crayon

    private func smooth(_ stations: [Station], _ steps: Int = 9) -> [Station] {
        guard stations.count > 1, let first = stations.first, let last = stations.last else { return stations }
        if stations.count == 2 {
            return (0...steps).map { i in
                let t = CGFloat(i) / CGFloat(steps)
                return (first.at * (1 - t) + last.at * t, first.r * (1 - t) + last.r * t)
            }
        }
        let before: Station = (first.at * 2 - stations[1].at, first.r * 2 - stations[1].r)
        let n = stations.count
        let after: Station = (last.at * 2 - stations[n - 2].at, last.r * 2 - stations[n - 2].r)
        let all = [before] + stations + [after]
        var result = [Station]()
        for i in 1..<(all.count - 2) {
            let (a, b, d, e) = (all[i - 1], all[i], all[i + 1], all[i + 2])
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps), t2 = t * t, t3 = t2 * t
                let w = (2 * t3 - 3 * t2 + 1, (t3 - 2 * t2 + t) * 0.36, 3 * t2 - 2 * t3, (t3 - t2) * 0.36)
                let at = b.at * w.0 + (d.at - a.at) * w.1 + d.at * w.2 + (e.at - b.at) * w.3
                let r = b.r * w.0 + (d.r - a.r) * w.1 + d.r * w.2 + (e.r - b.r) * w.3
                result.append((at, r))
            }
        }
        return result + [last]
    }
    /// A line whose width changes along the way.
    private func line(_ points: [Point], _ widths: [CGFloat], _ color: CGColor) {
        c.setStrokeColor(color)
        for i in 0..<(points.count - 1) {
            c.setLineWidth(max(0.1, (widths[i] + widths[i + 1]) / 2))
            c.move(to: points[i].cg)
            c.addLine(to: points[i + 1].cg)
            c.strokePath()
        }
    }
    private func band(_ points: [Point], _ width: CGFloat, _ color: CGColor) {
        guard points.count > 1 else { return }
        c.setStrokeColor(color)
        c.setLineWidth(width)
        c.addLines(between: points.map(\.cg))
        c.strokePath()
    }
    /// Draws on its own sheet, then rubs paper grain over it.
    private func sheet(_ box: CGRect, _ alpha: CGFloat, _ work: () -> Void) {
        c.saveGState()
        c.clip(to: box)
        c.setAlpha(alpha)
        c.beginTransparencyLayer(in: box, auxiliaryInfo: nil)
        c.setAlpha(1)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        work()
        if let grain {
            c.setBlendMode(.sourceAtop)
            let side: CGFloat = 51.2
            c.draw(grain, in: CGRect(x: CGFloat(part * 37 % 51), y: CGFloat(part * 53 % 51), width: side, height: side), byTiling: true)
        }
        c.endTransparencyLayer()
        c.restoreGState()
    }
    private func box(_ points: [Point], _ room: CGFloat) -> CGRect {
        let x = points.map(\.x), y = points.map(\.y)
        return CGRect(x: x.min()! - room, y: y.min()! - room, width: x.max()! - x.min()! + room * 2, height: y.max()! - y.min()! + room * 2)
    }
    /// A limb, or anything else that is round along a line.
    private mutating func tube(_ stations: [Station], _ color: UInt32, alpha: CGFloat = 1, shade: CGFloat = 1, rib: CGFloat = 0, edge: CGFloat = 1) {
        part += 1
        let path = smooth(stations), points = path.map(\.at), radii = path.map(\.r), n = points.count, k = CGFloat(part)
        let ink = color.ink, average = radii.reduce(0, +) / CGFloat(n)
        let across = (0..<n).map { (points[min($0 + 1, n - 1)] - points[max($0 - 1, 0)]).unit.cross }
        // Light comes from the top left.
        let lit: CGFloat = across.reduce(0) { $0 + ($1.x + $1.y * 1.2 < 0 ? 1 : -1) } >= 0 ? 1 : -1
        func beside(_ o: CGFloat) -> [Point] { (0..<n).map { points[$0] + across[$0] * (radii[$0] * o * lit) } }
        sheet(box(points, radii.max()! + 3), alpha) {
            line(points, (0..<n).map { 2 * (radii[$0] + edge * (0.9 + 0.22 * sin(CGFloat($0) * 0.55 + k * 2.1))) }, ink.cg())
            line(points, radii.map { 2 * $0 }, color.cg())
            c.setBlendMode(.sourceAtop)
            if shade > 0 {
                band(beside(-0.8), average * 0.62, ink.cg(0.10 * shade))
                band(beside(-0.95), average * 0.4, ink.cg(0.13 * shade))
                band(beside(0.4), average * 0.45, UInt32(0xFFFFFF).cg(0.13 * shade))
                for (j, o) in [-0.8, -0.62, -0.4, -0.15, 0.15, 0.4, 0.7].enumerated() {
                    let from = Int(CGFloat(n) * (0.08 + 0.17 * CGFloat((j * 7 + part * 3) % 4) / 4))
                    let to = Int(CGFloat(n) * (0.7 + 0.25 * CGFloat((j * 5 + part) % 3) / 3))
                    if to > from + 1 { band(Array(beside(o)[from..<to]), 0.42, ink.cg(0.24 * shade)) }
                }
            }
            if rib > 0 {
                var length: CGFloat = 0
                for i in 1..<n {
                    let step = points[i] - points[i - 1]
                    length += hypot(step.x, step.y)
                    if length > rib {
                        length = 0
                        band([points[i] - across[i] * radii[i], points[i] + across[i] * radii[i]], 0.7, ink.cg(0.4))
                    }
                }
            }
        }
    }
    private mutating func ball(_ at: Point, _ r: CGFloat, _ color: UInt32) { tube([(at - Point(0.01, 0), r), (at + Point(0.01, 0), r)], color) }
    /// A closed piece of fabric with folds.
    private mutating func cloth(_ points: [Point], _ color: UInt32, folds: [[Point]], alpha: CGFloat, edge: CGFloat) {
        part += 1
        let ink = color.ink, k = CGFloat(part)
        sheet(box(points, 3), alpha) {
            c.addLines(between: points.map(\.cg))
            c.closePath()
            c.setFillColor(color.cg())
            c.fillPath()
            c.setBlendMode(.sourceAtop)
            band(points + [points[0]], 5, ink.cg(0.12))
            for fold in folds { band(fold, 0.7, ink.cg(0.38)) }
            c.setBlendMode(.normal)
            line(points + [points[0]], (0...points.count).map { edge * (0.95 + 0.3 * sin(CGFloat($0) * 0.7 + k)) }, ink.cg())
        }
    }
    private func stripe(_ a: Point, _ b: Point, _ width: CGFloat, _ color: UInt32) {
        c.setLineCap(.round)
        band([a, b], width, color.cg())
    }
    private func sprite(_ image: UIImage) {
        let (chin, turn, _) = pose.head, k = Pose.headScale
        c.saveGState()
        c.translateBy(x: chin.x, y: chin.y)
        c.rotate(by: turn)
        c.interpolationQuality = .high
        image.draw(in: CGRect(x: -200 * k, y: -340 * k, width: 400 * k, height: 480 * k))
        c.restoreGState()
    }

    // MARK: The dancer

    private var clothes: Dancer.Clothes { pose.ballet ? dancer.ballet : dancer.training }
    private var style: Dancer.Clothes.Style { clothes.style }
    private var up: Point { (pose.shoulder - pose.hip).unit }
    /// To the right, for someone standing.
    private var side: Point { up.cross }

    private mutating func arm(_ arm: Limb, near: Bool) {
        let shoulder = pose.shoulder - up * 3 + side * (pose.front ? (near ? 12 : -12) : 0)
        let along = arm.end - arm.joint, reach = arm.end.y < 178 ? along.unit : Point(1, 0)
        tube([(shoulder, 6), (arm.joint, 5.2), (arm.joint + along * 0.8, 4.3), (arm.end + reach * 0.8, 5), (arm.end + reach * 3, 4.6)], near ? dancer.skin : dancer.skin.shaded)
        let sleeve = near ? clothes.top : clothes.top.shaded
        if style == .warm { tube([(shoulder, 7), (arm.joint, 6.4), (arm.joint + along * 0.72, 6)], sleeve) }
        if style == .tee { tube([(shoulder, 7), (shoulder + (arm.joint - shoulder) * 0.3, 6.7)], sleeve, shade: 0.5) }
    }
    private mutating func leg(_ leg: Limb, foot: Point, near: Bool) {
        let hip = pose.hip + side * ((pose.front ? 6.5 : 1.5) * (near ? 1 : -1)), lit = near || pose.front
        func tone(_ color: UInt32) -> UInt32 { lit ? color : color.shaded }
        let shin = leg.end - leg.joint, calf = (leg.joint - leg.end).unit
        tube([(hip, 10.4), (hip + (leg.joint - hip) * 0.5, 9.6), (leg.joint, 7.7), (leg.joint + shin * 0.33, 7.7), (leg.end, 5.2)], tone(clothes.legs))
        if style == .warm { tube([(leg.joint + shin * 0.38, 7.3), (leg.joint + shin * 0.65, 7), (leg.joint + shin * 0.92, 6.4)], tone(0xFBEBDD), rib: 2.4) }
        let slippers = style.ballet || pose.ballet, shoe = tone(slippers ? 0xF4A9B8 : 0xFFF8F0)
        tube([(leg.end - foot.unit * 1.5 + calf * 0.8, 5.6), (leg.end + foot * 0.78, 4.6)], shoe)
        if slippers {
            for (a, b) in [(2.0, 8.0), (6.0, 11.0)] { stripe(leg.end + calf * a - calf.cross * 4.4, leg.end + calf * b + calf.cross * 4.2, 1.3, shoe.mixed(0, 0.1)) }
        } else { stripe(leg.end + foot * 0.25 + calf * 2.5, leg.end + foot * 0.5 + calf * 1.5, 1.4, clothes.top) }
    }
    private mutating func torso() {
        let hip = pose.hip, shoulder = pose.shoulder, up = self.up, side = self.side, w: CGFloat = pose.front ? 1.2 : 1.04
        if pose.front { tube([(shoulder - up * 4 - side * 9, 5.6), (shoulder - up * 4 + side * 9, 5.6)], style.ballet ? dancer.skin : clothes.top, shade: 0.3) }
        if style.ballet {
            tube([(shoulder + up, 6 * w), (shoulder - up * 6, 9.6 * w), (hip + up * 18, 8.6 * w)], dancer.skin)
            let end: Station = style == .tutu ? (hip + up * 11, 8.8 * w) : (hip + up * 3, 10.4 * w)
            tube([(shoulder - up * 10, 10 * w), (hip + up * 19, 8.8 * w), end], clothes.top)
            for x in pose.front ? [-1.0, 1.0] : [0.0] { stripe(shoulder - up * 10 + side * (6 * x), shoulder + up + side * (7 * x), 1.8, clothes.top.mixed(0, 0.08)) }
        } else {
            tube([(hip + up * 2, 11.4 * w), (hip + up * 13, 10 * w)], clothes.legs, shade: 0.3, edge: 0)
            tube([(shoulder - up * (style == .warm ? 2 : 4), 9.6 * w), (shoulder - up * 13, 10.4 * w), (hip + up * 17, 9 * w), (hip + up * (style == .tee ? 9 : 6), 9.8 * w)], clothes.top)
        }
        tube([(shoulder - up * 2, 4), (pose.head.chin + up, 4)], dancer.skin)
    }
    private mutating func tutu() {
        let up = self.up, side = self.side
        tube([(pose.hip + up * 12, 9.9), (pose.hip + up * 2, 11)], clothes.top)
        let petals = 17
        for (i, size) in [(33.0, 10.0), (30.0, 8.6), (26.0, 7.0)].enumerated() {
            let middle = pose.hip + up * (5.6 + CGFloat(i) * 1.6)
            func rim(_ t: CGFloat, _ f: CGFloat) -> Point { middle + side * (cos(t) * size.0 * f) + up * (sin(t) * size.1 * f) }
            let edge = (0..<petals * 6).map { j in
                let t = 2 * .pi * CGFloat(j) / CGFloat(petals * 6)
                return rim(t, 1 + 0.055 * abs(sin(t * CGFloat(petals) / 2)))
            }
            let folds = (0..<petals).map { j in
                let t = 2 * .pi * CGFloat(j) / CGFloat(petals)
                return [rim(t, 0.4), rim(t, 0.97)]
            }
            cloth(edge, clothes.top.mixed(0xFFF6F6, 0.45 + 0.17 * CGFloat(i)), folds: folds, alpha: 0.93, edge: 0.8)
        }
    }
    private mutating func skirt() {
        let hip = pose.hip, up = self.up, side = self.side
        let one = (pose.leg.joint - hip).unit, two = (pose.backLeg.joint - hip).unit
        // It falls between the legs.
        let down = (one + two - up * 0.9).unit
        var out = down.cross
        if out.x * side.x + out.y * side.y < 0 { out = out * -1 }
        let waist = hip + up * 12, w: CGFloat = pose.front ? 11.4 : 10
        let spread = 17 + 6 * abs((one.x - two.x) * out.x + (one.y - two.y) * out.y)
        let hem = (0...24).map { j in
            let t = 1 - 2 * CGFloat(j) / 24
            return hip + down * (17 + 4.4 * cos(t * 2) + 1.5 * sin(t * 15)) + out * (t * spread)
        }
        let right = smooth([(waist + side * w, 0), (hip + out * (w + 5), 0), (hem[0], 0)], 6).map(\.at)
        let left = smooth([(hem[24], 0), (hip - out * (w + 5), 0), (waist - side * w, 0)], 6).map(\.at)
        let folds = [-0.75, -0.4, 0, 0.35, 0.7].map { (t: CGFloat) in
            [waist + side * (w * t * 0.8), hip + out * (t * (w + 2)) + down * 4, hip + down * 16 + out * (t * spread)]
        }
        cloth(right + hem[1..<24] + left, clothes.top.mixed(0xFFF6F6, 0.4), folds: folds, alpha: 0.88, edge: 1)
        tube([(waist - side * (w - 0.5), 1.7), (waist + side * (w - 0.5), 1.7)], clothes.top.mixed(0xFFF6F6, 0.15), shade: 0.4)
    }
    private mutating func equipment(_ ends: ClosedRange<CGFloat>) {
        if pose.mat { tube([(Point(ends.lowerBound - 6, 188.5), 2.4), (Point(ends.upperBound + 8, 188.5), 2.4)], 0xB9A3D6) }
        if let (x, y, w) = pose.bench {
            for leg in [x + 7, x + w - 7] { tube([(Point(leg, y + 6), 2), (Point(leg, 186), 2.4)], wood) }
            tube([(Point(x + 4, y + 4), 4.4), (Point(x + w - 4, y + 4), 4.4)], 0xE7A9B6)
        }
        if pose.rail {
            tube([(Point(147, 80), 2), (Point(147, 186), 2.4)], 0xB98A66)
            tube([(Point(126, 78), 2.8), (Point(162, 78), 2.8)], 0xD5A67C)
        }
        if pose.machine == "ski" {
            tube([(Point(172, 186), 3.4), (Point(172, 0), 3.4)], steel)
            tube([(Point(158, 2), 2.8), (Point(174, 2), 2.8)], steel)
            ball(Point(169, 151), 16, 0xE7A9B6)
            ball(Point(169, 151), 6, steel)
            for hand in [pose.arm.end, pose.backArm.end] { stripe(Point(160, 3), hand, 1.2, steel.ink) }
        }
        if pose.machine == "elliptical" {
            ball(Point(54, 160), 22, 0xE7A9B6)
            ball(Point(54, 160), 8, steel)
            tube([(Point(36, 186), 2.6), (Point(178, 186), 2.6)], steel)
            for (hand, pedal) in [(pose.backArm.end, pose.backLeg.end), (pose.arm.end, pose.leg.end)] {
                tube([(Point(54, pedal.y + 9), 2), (Point(164, pedal.y + 9), 2)], steel)
                tube([(Point(164, pedal.y + 9), 2.2), (hand, 2.2)], steel)
            }
        }
    }
    mutating func draw() {
        let joints = [pose.hip, pose.shoulder] + [pose.leg, pose.backLeg, pose.arm, pose.backArm].flatMap { [$0.joint, $0.end] }
        let ends = joints.map(\.x).min()!...joints.map(\.x).max()!
        let middle = (ends.lowerBound + ends.upperBound) / 2, wide = max(40, ends.upperBound - ends.lowerBound)
        tube([(Point(middle - wide * 0.5, 189), 0.8), (Point(middle - wide * 0.25, 189), 2.6), (Point(middle + wide * 0.25, 189), 2.6), (Point(middle + wide * 0.5, 189), 0.8)],
             0xE9BCC8, alpha: 0.55, shade: 0, edge: 0)
        equipment(ends)
        sprite(back)
        arm(pose.backArm, near: false)
        leg(pose.backLeg, foot: pose.backFoot, near: false)
        leg(pose.leg, foot: pose.foot, near: true)
        // Skirts don’t go through the floor.
        c.saveGState()
        c.clip(to: CGRect(x: -400, y: -400, width: 1000, height: 587))
        if style == .tutu { tutu() }
        c.restoreGState()
        torso()
        c.saveGState()
        c.clip(to: CGRect(x: -400, y: -400, width: 1000, height: 587))
        if style == .skirt { skirt() }
        c.restoreGState()
        sprite(front)
        arm(pose.arm, near: true)
        for w in pose.weights {
            tube([(w - Point(9, 0), 1.8), (w + Point(9, 0), 1.8)], steel)
            for x in [-8.5, 8.5] { tube([(w + Point(x, -3.4), 3.6), (w + Point(x, 3.4), 3.6)], plate) }
            ball(w, 3.8, dancer.skin)
        }
        if let bar = pose.bar {
            ball(bar, 14.5, plate)
            ball(bar, 9.5, 0xEBAFBE)
            ball(bar, 3.4, steel)
        }
    }
}
