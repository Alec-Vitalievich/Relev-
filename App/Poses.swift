import Foundation
import CoreGraphics

// Coordinates describe joint centers in an unscaled illustration. Each pose
// has a separate camera so that horizontal and upright figures both fit.
struct Point {
    var x, y: CGFloat
    init(_ x: CGFloat, _ y: CGFloat) { self.x = x; self.y = y }
    var cg: CGPoint { CGPoint(x: x, y: y) }
    static func + (a: Self, b: Self) -> Self { Point(a.x + b.x, a.y + b.y) }
    static func - (a: Self, b: Self) -> Self { Point(a.x - b.x, a.y - b.y) }
    static func * (p: Self, d: CGFloat) -> Self { Point(p.x * d, p.y * d) }
    var unit: Self { self * (1 / max(0.001, hypot(x, y))) }
    var cross: Self { Point(-y, x) }
    var mirror: Self { Point(200 - x, y) }
}

struct Limb {
    var joint, end: Point
    init(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) {
        joint = Point(x, y)
        end = Point(a, b)
    }
    var mirror: Limb { Limb(200 - joint.x, joint.y, 200 - end.x, end.y) }
    func shift(_ x: CGFloat, _ y: CGFloat) -> Limb {
        Limb(joint.x+x, joint.y+y, end.x+x, end.y+y)
    }
}

struct Pose {
    var hip = Point(100, 94), shoulder = Point(100, 45)
    var leg = Limb(103, 137, 102, 180), backLeg = Limb(96, 137, 92, 180)
    var arm = Limb(99, 72, 106, 96), backArm = Limb(108, 71, 114, 95)
    var foot = Point(14, 4), backFoot = Point(14, 4)
    var front = false, ballet = false
    var bench: (CGFloat, CGFloat, CGFloat)?
    var rail = false
    var weights: [Point] = []
    var bar: Point?
    var headLevel = false
    let floor: CGFloat = 188
    var mat = false
    var machine = ""

    mutating func faceFront(stance: CGFloat = 15) {
        front = true
        leg = Limb(105 + stance/2, 137, 100+stance, 180)
        backLeg = leg.mirror
        arm = Limb(120, 72, 121, 97)
        backArm = arm.mirror
        foot = Point(10, 4)
        backFoot = Point(-10, 4)
    }
    mutating func supine() {
        mat = true
        hip = Point(108, 174)
        shoulder = Point(57, 174)
        leg = Limb(135, 141, 160, 180)
        backLeg = leg.shift(-10, -1)
        arm = Limb(83, 182, 108, 184)
        backArm = arm.shift(0, -7)
    }

    init(_ id: String, active: Bool) {
        let on = active
        switch id {
        case "goblet", "squat", "bodySquat":
            if on {
                hip = Point(74, 136)
                shoulder = Point(96, 90)
                leg = Limb(120, 140, 104, 180)
                backLeg = leg.shift(-13, -1)
            }
            let s = shoulder
            if id == "goblet" {
                arm = Limb(s.x+3, s.y+26, s.x+18, s.y+6)
                backArm = arm.shift(4, -4)
                weights = [arm.end]
            } else if id == "squat" {
                arm = Limb(s.x-14, s.y+18, s.x-7, s.y-2)
                backArm = arm.shift(4, 0)
                bar = arm.end
            } else {
                arm = Limb(s.x+27, s.y+3, s.x+52, s.y+1)
                backArm = arm.shift(-4, -5)
            }
        case "rdl", "dbRDL", "deadlift":
            let deep = id == "deadlift"
            if on != deep {
                hip = deep ? Point(68, 118) : Point(70, 104)
                shoulder = deep ? Point(106, 85) : Point(114, 81)
                leg = deep ? Limb(111, 139, 101, 180) : Limb(104, 136, 101, 180)
                backLeg = leg.shift(-10, -1)
                arm = Limb(116, 109, 118, 135)
                if deep {
                    hip = Point(68, 131)
                    shoulder = Point(108, 100)
                    arm = Limb(115, 127, 118, 151)
                }
            } else {
                arm = Limb(111, 72, 113, 97)
            }
            backArm = arm.shift(-12, -3)
            if id == "dbRDL" { weights = [backArm.end, arm.end] } else { bar = arm.end }
        case "row", "barRow", "bent", "fly":
            hip = Point(73, 105)
            shoulder = Point(116, 78)
            leg = Limb(103, 137, 92, 180)
            backLeg = leg.shift(-13, -1)
            arm = on ? Limb(89, 84, 100, 106) : Limb(118, 105, 120, 130)
            backArm = arm.shift(-11, -4)
            if id == "row" {
                backArm = Limb(134, 99, 150, 119)
                backLeg = Limb(60, 140, 46, 180)
                bench = (126, 122, 59)
                weights = [arm.end]
            } else if id == "barRow" {
                bar = arm.end
            } else {
                if id == "fly" && on {
                    arm = Limb(96, 58, 74, 47)
                    backArm = Limb(134, 98, 149, 118)
                }
                weights = [arm.end, backArm.end]
            }
        case "press", "curl", "lateral":
            faceFront()
            if id == "press" {
                // Wide enough to go round the dancer’s big head.
                arm = on ? Limb(145, 26, 141, -14) : Limb(143, 60, 144, 34)
            } else if id == "curl" {
                if on { arm = Limb(119, 71, 126, 48) }
            } else if on { arm = Limb(143, 50, 168, 46) }
            backArm = arm.mirror
            weights = [arm.end, backArm.end]
        case "reverse", "split":
            let elevated = id == "split"
            if elevated { bench = (3, 142, 41) }
            hip = on ? Point(87, 136) : Point(107, 98)
            shoulder = hip + Point(9, -49)
            leg = on ? Limb(131, 137, 126, 180) : Limb(127, 138, 126, 180)
            backLeg = elevated ? (on ? Limb(65, 170, 31, 137) : Limb(76, 133, 32, 137)) :
                (on ? Limb(63, 173, 21, 168) : Limb(107, 139, 107, 180))
            if elevated { backFoot = Point(-15, 1) }
            else if on { backFoot = Point(10, 15) }
            arm = Limb(shoulder.x+6, shoulder.y+26, shoulder.x+27, shoulder.y+13)
            backArm = arm.shift(6, -3)
        case "single":
            if on {
                hip = Point(103, 99)
                shoulder = Point(148, 80)
                leg = Limb(115, 138, 100, 180)
                backLeg = Limb(60, 100, 18, 106)
                backFoot = Point(-3, 15)
                arm = Limb(146, 107, 137, 131)
                backArm = arm.shift(-10, -5)
            } else { backLeg = Limb(93, 137, 77, 173) }
        case "step":
            bench = (108, 150, 62)
            hip = on ? Point(129, 57) : Point(91, 95)
            shoulder = hip + Point(7, -49)
            leg = on ? Limb(132, 100, 131, 142) : Limb(132, 101, 131, 142)
            backLeg = on ? Limb(111, 97, 113, 142) : Limb(82, 138, 80, 180)
            arm = Limb(shoulder.x-8, shoulder.y+26, shoulder.x+14, shoulder.y+40)
            backArm = arm.shift(17, -8)
        case "calf", "oneCalf", "soleus", "balance":
            let one = id == "oneCalf" || id == "balance"
            let bend = id == "soleus"
            let lift: CGFloat = on && id != "balance" ? 12 : 0
            hip = Point(bend ? 92 : 102, (bend ? 104 : 94)-lift)
            shoulder = hip + Point(4, -50)
            leg = Limb(bend ? 118 : 105, (bend ? 140 : 137)-lift, 100, 180-lift)
            if lift > 0 { foot = Point(13, 15) }
            backLeg = one ? Limb(95, 135-lift, 71, 167-lift) : leg.shift(-10, 0)
            if id == "balance" && !on { backLeg = leg.shift(-10, 0) }
            backFoot = one ? Point(13, 6) : foot
            arm = Limb(112, 68-lift, 138, 75)
            backArm = arm.shift(-8, -2)
            rail = true
        case "thrust", "bridge", "march":
            supine()
            let thrust = id == "thrust"
            headLevel = true
            if thrust {
                bench = (0, 134, 66)
                shoulder = Point(58, 122)
                hip = on ? Point(108, 126) : Point(98, 153)
                leg = on ? Limb(151, 136, 150, 180) : Limb(137, 137, 150, 180)
            } else if on || id == "march" {
                hip = Point(101, 151)
                leg = Limb(142, 136, 150, 180)
            }
            backLeg = leg.shift(-9, -1)
            if id == "march" {
                if on { leg = Limb(86, 111, 126, 128) }
            } else {
                arm = Limb(shoulder.x+22, shoulder.y+8, hip.x, hip.y-8)
                backArm = arm.shift(0, -6)
                bar = arm.end
            }
        case "chest":
            bench = (9, 135, 110)
            shoulder = Point(48, 121)
            hip = Point(99, 121)
            leg = Limb(140, 135, 151, 180)
            backLeg = leg.shift(-12, 0)
            arm = on ? Limb(52, 94, 53, 69) : Limb(67, 136, 65, 110)
            backArm = arm.shift(-15, -4)
            weights = [arm.end, backArm.end]
        case "bug", "heel", "hollow":
            supine()
            arm = Limb(55, 147, 55, 122)
            backArm = arm.shift(8, 2)
            leg = Limb(107, 131, 151, 131)
            backLeg = leg.shift(-9, 3)
            backFoot = Point(10, -10)
            foot = backFoot
            if id == "heel" {
                arm = Limb(83, 182, 108, 184)
                backArm = arm.shift(0, -9)
                if on { leg = Limb(143, 149, 165, 182) }
            } else if id == "hollow" {
                shoulder = Point(59, 160)
                arm = Limb(85, 153, 111, 149)
                backArm = arm.shift(1, -6)
                if on { leg = Limb(149, 161, 190, 149); backLeg = leg.shift(-1, -8) }
            } else if on {
                backArm = Limb(32, 163, 8, 156)
                leg = Limb(149, 160, 191, 150)
            }
        case "bird":
            mat = true
            hip = Point(74, 130)
            shoulder = Point(126, 130)
            leg = Limb(74, 175, 31, 178)
            backLeg = on ? Limb(30, 128, -13, 128) : leg.shift(9, 3)
            foot = Point(-14, 5)
            backFoot = foot
            arm = on ? Limb(152, 134, 178, 132) : Limb(128, 157, 130, 183)
            backArm = Limb(119, 157, 121, 183)
        case "plank", "push", "incline":
            mat = true
            let incline = id == "incline"
            let high = id == "plank" ? on : !on
            if incline { bench = (139, 134, 66) }
            let top: CGFloat = incline ? 82 : 132
            shoulder = Point(incline ? 144 : 154, id == "plank" ? 154 : top + (high ? 0 : 32))
            let ankle = Point(24, 169)
            hip = ankle + (shoulder - ankle) * 0.63
            leg = Limb((hip.x+24)/2, (hip.y+169)/2, 24, 169)
            if id == "plank" && !on {
                hip = Point(112, 161)
                leg = Limb(71, 179, 28, 172)
            }
            backLeg = leg.shift(-6, -2)
            foot = Point(2, 15); backFoot = foot
            let hand: CGFloat = incline ? 130 : 183
            arm = id == "plank" ? Limb(155, 182, 181, 182) :
                Limb(high ? 154 : 131, high ? hand-26 : hand-7, 156, hand)
            backArm = arm.shift(-9, -3)

        case "side", "copenhagen", "clam", "abduct":
            mat = true
            front = true
            let plank = id == "side" || id == "copenhagen"
            let raised = on && plank
            hip = Point(93, raised ? 147 : 174)
            shoulder = Point(44, plank ? 143 : 169)
            backArm = plank ? Limb(44, 182, 70, 183) : Limb(1, 182, 21, 166)
            arm = Limb(69, shoulder.y-16, 88, hip.y-11)
            leg = Limb(136, raised ? 159 : 174, 179, raised ? 169 : 177)
            backLeg = leg.shift(0, 4)
            foot = Point(9, -10); backFoot = foot
            if id == "abduct" && on { leg = Limb(130, 150, 166, 127) }
            if id == "clam" {
                backLeg = Limb(128, 155, 164, 179)
                leg = on ? Limb(130, 121, 164, 179) : backLeg.shift(0, -5)
            }
            if id == "copenhagen" {
                bench = (120, 145, 75)
                leg = Limb(133, 135, 175, 135)
                backLeg = Limb(136, raised ? 164 : 178, 178, 180)
            }
        case "walk", "elliptical", "ski":
            if id == "ski" {
                machine = id
                if on {
                    hip = Point(79, 100)
                    shoulder = Point(116, 67)
                    leg = Limb(107, 136, 100, 180)
                    backLeg = leg.shift(-13, 0)
                    arm = Limb(111, 93, 105, 116)
                } else { arm = Limb(123, 31, 135, 8) }
                backArm = arm.shift(-10, -5)
            } else {
                let elliptical = id == "elliptical"
                if elliptical { machine = id }
                let a = Limb(120, 129, 130, elliptical ? 159 : 180)
                let b = Limb(91, 136, 69, 174)
                leg = on ? a : b
                backLeg = on ? b : a
                let forward = elliptical ? Limb(115, 66, 139, 60) : Limb(113, 70, 134, 80)
                let back = elliptical ? Limb(125, 55, 151, 53) : Limb(80, 67, 71, 91)
                arm = on ? back : forward
                backArm = on ? forward : back
            }
        // These aren’t exercises. The dancer does them on covers and between sets.
        case "arabesque":
            ballet = true
            hip = Point(96, 88); shoulder = Point(90, 41)
            leg = Limb(97, 128, 98, 168); foot = Point(1, 16)
            backLeg = Limb(136, 80, 174, 62); backFoot = Point(13, -7)
            arm = Limb(62, 32, 38, 20)
            backArm = Limb(118, 52, 142, 60)
        case "fifth":
            faceFront(stance: 6)
            ballet = true
            leg = Limb(104, 126, 101, 168); backLeg = Limb(97, 126, 98, 168)
            foot = Point(4, 16); backFoot = Point(-4, 16)
            hip.y -= 12; shoulder.y -= 12
            arm = Limb(149, 2, 126, -44); backArm = arm.mirror
        case "cheer":
            faceFront()
            hip.y -= 12; shoulder.y -= 12
            leg = Limb(121, 119, 112, 153); foot = Point(10, 8)
            backLeg = Limb(80, 122, 74, 158); backFoot = Point(-10, 8)
            arm = Limb(134, 22, 154, -8); backArm = arm.mirror
        case "wave":
            faceFront(stance: 8)
            arm = Limb(135, 40, 152, 14)
            backArm = Limb(76, 68, 86, 90)
        case "sit":
            mat = true
            hip = Point(84, 174); shoulder = Point(80, 126)
            leg = Limb(118, 160, 154, 181); backLeg = Limb(116, 154, 148, 180)
            foot = Point(6, -13); backFoot = foot
            arm = Limb(88, 152, 112, 158); backArm = Limb(94, 148, 114, 154)
        case "front":
            ballet = true
            leg = on ? Limb(126, 132, 149, 169) : Limb(102, 137, 104, 180)
            foot = on ? Point(12, 15) : Point(15, 3)
            backFoot = Point(-14, 4)
            backLeg = Limb(97, 137, 96, 180)
            arm = Limb(123, 58, 148, 62)
            backArm = Limb(77, 58, 53, 62)
        default:
            faceFront(stance: id == "second" ? 38 : id == "parallel" ? 12 : 6)
            ballet = true
            foot = Point(14, 4)
            backFoot = Point(-14, 4)
            if on && (id == "first" || id == "second") {
                hip.y += 17
                shoulder.y += 17
                leg.joint = Point(id == "first" ? 132 : 146, 139)
                backLeg = leg.mirror
            }
            if on && ["rise", "parallel", "oneRise"].contains(id) {
                hip.y -= 12; shoulder.y -= 12
                leg = leg.shift(0, -12)
                backLeg = backLeg.shift(0, -12)
                foot = Point(9, 16)
                backFoot = Point(-9, 16)
            }
            if on && ["retire", "hold", "oneRise", "tendu", "brush"].contains(id) {
                hip.x -= 5; shoulder.x -= 5
                switch id {
                case "retire", "hold":
                    leg = Limb(137, 110, 104, 132)
                    foot = Point(-7, 14)
                case "oneRise":
                    leg = Limb(116, 121, 103, 148)
                    foot = Point(-3, 15)
                default:
                    leg = id == "brush" ? Limb(134, 126, 165, 155) : Limb(129, 133, 149, 170)
                    foot = Point(12, 14)
                }
            }
            let s = shoulder
            arm = Limb(s.x+40, s.y+5, s.x+65, s.y+12)
            backArm = Limb(s.x-40, s.y+5, s.x-65, s.y+12)
            if id == "first" || id == "second" {
                arm = Limb(131, s.y+20, 110, s.y+35)
                backArm = arm.mirror
            }
            if id == "hold" && on { arm = Limb(143, 20, 120, -24) }
        }
    }

    /// How much smaller the head’s drawing gets.
    static let headScale: CGFloat = 0.28
    /// Where the chin is, and how far the head leans. The face always looks at you.
    var head: (chin: Point, turn: CGFloat, middle: Point) {
        let up = headLevel ? Point(-1, 0) : (shoulder - hip).unit
        let lean = atan2(up.x, -up.y)
        var chin = shoulder + up * 7
        var turn = lean * 0.45
        if lean < -1.2 {            // On the back or a side.
            chin = shoulder + up * 5
            turn = lean * 0.8
        } else if lean > 1.2 {      // On hands and knees, or in a plank.
            chin = shoulder + up * 9 + Point(1, -3)
            turn = 0.42
        }
        var middle = chin + Point(sin(turn), -cos(turn)) * (135 * Pose.headScale)
        // The head stays above the floor.
        let low = middle.y + (abs(34 * sin(turn)) + abs(26 * cos(turn))) * Pose.headScale * 5
        if low > 187 {
            chin.y -= low - 187
            middle.y -= low - 187
        }
        return (chin, turn, middle)
    }

    var frame: CGRect {
        let (_, turn, face) = head
        let bun = face + Point(sin(turn), -cos(turn)) * 45
        var points = [bun+Point(-12,-10),bun+Point(12,10),face+Point(-46,-36),face+Point(46,36),leg.end+foot,backLeg.end+backFoot]
        for limb in [leg, backLeg, arm, backArm] {
            for joint in [limb.joint, limb.end] { points += [joint+Point(-7,0), joint+Point(7,0)] }
        }
        points += [arm.end-Point(0,8), backArm.end-Point(0,8)]
        if let bench { points += [Point(bench.0, bench.1), Point(bench.0+bench.2, bench.1)] }
        if let bar { points += [bar+Point(-15,-15),bar+Point(15,15)] }
        for w in weights { points += [w+Point(-13,-13), w+Point(13,13)] }
        if machine == "ski" { points.append(Point(178, -3)) }
        if machine == "elliptical" { points += [Point(182, 40), Point(30, 100)] }
        let left = points.map(\.x).min()! - 5, right = points.map(\.x).max()! + 5
        let top = points.map(\.y).min()! - 5
        return CGRect(x: left, y: top, width: right-left, height: floor+7-top)
    }
}
