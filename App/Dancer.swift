import Foundation

/// How your dancer looks. Colours are plain numbers, so any colour can be picked.
/// It stays on this device, like the app’s colours, and isn’t part of a backup.
struct Dancer: Codable, Hashable {
    enum Hair: String, Codable, CaseIterable {
        case ballet, low, bob, long, waves, ringlets, braids, pigtails, pony, halfup, buns, puffs, curls, crop, shaved
        var name: String {
            switch self {
            case .ballet: "Ballet bun"
            case .low: "Low buns"
            case .halfup: "Half up"
            case .pony: "Side pony"
            default: rawValue.capitalized
            }
        }
    }
    enum Fringe: String, Codable, CaseIterable {
        case airy, parted, drift, swept, full, back, curly, crop
        var name: String {
            switch self {
            case .parted: "Curtain"
            case .drift: "Drifting"
            case .swept: "Side-swept"
            case .back: "Swept back"
            case .crop: "Short"
            default: rawValue.capitalized
            }
        }
    }
    enum Eyes: String, Codable, CaseIterable {
        case sparkly, lashes, inky, sleepy, dot, happy
        var name: String { self == .lashes ? "Long lashes" : self == .dot ? "Button" : self == .happy ? "Smiling" : rawValue.capitalized }
    }
    enum Gaze: String, Codable, CaseIterable {
        case together, ahead, down
        var name: String { rawValue.capitalized }
    }
    enum Brows: String, Codable, CaseIterable {
        case soft, worried, straight
        var name: String { rawValue.capitalized }
    }
    enum Mouth: String, Codable, CaseIterable {
        case smile, pout, cat, open, grin
        var name: String { self == .open ? "Oh!" : rawValue.capitalized }
    }
    enum Tie: String, Codable, CaseIterable {
        case top, bow, clips, headband, ribbons
        var name: String { self == .top ? "Top bow" : self == .bow ? "Side bow" : self == .ribbons ? "Two ribbons" : rawValue.capitalized }
    }
    enum Extra: String, Codable, CaseIterable {
        case tiara, crown, blossom, stars, ears, headphones
        var name: String { self == .crown ? "Flower crown" : self == .ears ? "Cat ears" : rawValue.capitalized }
    }
    struct Clothes: Codable, Hashable {
        enum Style: String, Codable, CaseIterable {
            case tee, leotard, skirt, tutu, warm
            var name: String { self == .tee ? "Tee" : self == .warm ? "Warm-ups" : rawValue.capitalized }
            /// These go with ballet shoes and bare arms.
            var ballet: Bool { [.leotard, .skirt, .tutu].contains(self) }
        }
        var style: Style
        var top: UInt32
        var legs: UInt32
        static let tights: UInt32 = 0xF7D3D0
    }

    var skin: UInt32 = 0xF9D3B4
    var face = 0
    var blush = true
    var freckles = true
    var eyes = Eyes.sparkly
    var iris: UInt32 = 0x33201A
    var gaze = Gaze.together
    var brows = Brows.soft
    var mouth = Mouth.smile
    var hair = Hair.ballet
    var fringe = Fringe.airy
    var color: UInt32 = 0x5A3324
    var tie: Tie? = .top
    var tieColor: UInt32 = 0xF2A3B5
    var extra: Extra?
    var glasses = false
    var training = Clothes(style: .tee, top: 0xE8829B, legs: 0x8E5A78)
    var ballet = Clothes(style: .skirt, top: 0xE8829B, legs: Clothes.tights)

    static let faces = ["Round", "Heart", "Soft square"]
    typealias Named = (name: String, color: UInt32)
    static let skins: [UInt32] = [0xFCE7D8, 0xF9D3B4, 0xF1C197, 0xE5AE82, 0xCF9161, 0xB5774B, 0x98593B, 0x7A4630, 0x5C3426]
    static let hairs: [Named] = [
        ("Black", 0x2E2629), ("Dark brown", 0x5A3324), ("Chestnut", 0x784332), ("Caramel", 0xA8703F), ("Honey", 0xD9A24B), ("Blonde", 0xEBC77C),
        ("Cream", 0xEFE3CC), ("Silver", 0xB9C2CF), ("Ginger", 0xC4552F), ("Cherry", 0xB13A3F), ("Rose", 0xD65F7E), ("Pink", 0xEE9CB0),
        ("Lilac", 0xB79AD6), ("Navy", 0x3B4A78), ("Sky", 0x7FA9DB), ("Mint", 0x97CDB5)]
    static let irises: [Named] = [
        ("Ink", 0x33201A), ("Brown", 0x7A4A2A), ("Hazel", 0x93793B), ("Amber", 0xC98A2E), ("Green", 0x4F8A4B), ("Teal", 0x3C8C8C),
        ("Blue", 0x4A7FB5), ("Grey", 0x75808C), ("Violet", 0x7B57A8), ("Rose", 0xC25B78)]
    static let ribbons: [Named] = [
        ("Pink", 0xF2A3B5), ("Red", 0xC9414F), ("Gold", 0xE8B64C), ("Mint", 0x93CDB4), ("Sky", 0x8DB9DE), ("Lilac", 0xBBA3DB), ("Cream", 0xF6E9D2), ("Black", 0x3A3035)]
    static let tops: [Named] = [
        ("Rose", 0xE8829B), ("Blush", 0xF3B7C2), ("Coral", 0xEE8F78), ("Peach", 0xF3B38F), ("Honey", 0xE6B455), ("Sage", 0x93B08A), ("Mint", 0x8FCDB6),
        ("Sky", 0x86B4DC), ("Lilac", 0xB79AD6), ("Berry", 0xB84F69), ("Navy", 0x4C5788), ("Cream", 0xF6E9D2), ("Charcoal", 0x544E58)]
    static let bottoms: [Named] = [
        ("Tights", Clothes.tights), ("Plum", 0x8E5A78), ("Berry", 0xB84F69), ("Lilac", 0xB79AD6), ("Navy", 0x4C5788), ("Slate", 0x5E6B80),
        ("Sage", 0x7D9A78), ("Cocoa", 0x8E624A), ("White", 0xF8F1EC), ("Charcoal", 0x544E58)]

    init() {}

    /// Someone completely new.
    static func surprise() -> Dancer {
        var one = Dancer()
        one.skin = skins.randomElement()!
        one.face = faces.indices.randomElement()!
        one.freckles = Bool.random()
        one.eyes = Eyes.allCases.randomElement()!
        one.iris = irises.randomElement()!.color
        one.brows = Brows.allCases.randomElement()!
        one.mouth = Mouth.allCases.randomElement()!
        one.hair = Hair.allCases.randomElement()!
        one.fringe = Fringe.allCases.randomElement()!
        one.color = hairs.randomElement()!.color
        one.tie = Bool.random() ? Tie.allCases.randomElement() : nil
        one.tieColor = ribbons.randomElement()!.color
        one.extra = one.tie == nil && Bool.random() ? Extra.allCases.randomElement() : nil
        one.glasses = Int.random(in: 0..<5) == 0
        let top = tops.randomElement()!.color
        one.training = Clothes(style: Bool.random() ? .tee : .warm, top: top, legs: bottoms.dropFirst().randomElement()!.color)
        one.ballet = Clothes(style: [.leotard, .skirt, .tutu].randomElement()!, top: top, legs: Clothes.tights)
        return one
    }

    /// Anything missing or unknown keeps its usual value, so a look from another version still opens.
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) {
            if let saved = try? c.decode(T.self, forKey: key) { value = saved }
        }
        read(.skin, &skin)
        read(.face, &face)
        if !Dancer.faces.indices.contains(face) { face = 0 }
        read(.blush, &blush)
        read(.freckles, &freckles)
        read(.eyes, &eyes)
        read(.iris, &iris)
        read(.gaze, &gaze)
        read(.brows, &brows)
        read(.mouth, &mouth)
        read(.hair, &hair)
        read(.fringe, &fringe)
        read(.color, &color)
        // Nil is left out when saving, so these are nil unless the look says otherwise.
        tie = try? c.decodeIfPresent(Tie.self, forKey: .tie)
        extra = try? c.decodeIfPresent(Extra.self, forKey: .extra)
        read(.tieColor, &tieColor)
        read(.glasses, &glasses)
        read(.training, &training)
        read(.ballet, &ballet)
    }
}
