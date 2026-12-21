import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct Figure: View {
    var picture: String
    var active = true
    var paired = false
    var body: some View {
        if picture == "custom" {
            Image(systemName: "dumbbell.fill").resizable().scaledToFit().foregroundStyle(Color.berry).padding(12)
        } else {
            Canvas { context, size in
                let pose = Pose(picture, active: active)
                let frame = paired ? pose.frame.union(Pose(picture, active: !active).frame) : pose.frame
                let scale = min(size.width / frame.width, size.height / frame.height)
                context.translateBy(x: size.width/2, y: size.height/2)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -frame.midX, y: -frame.midY)
                Painter(c: context, p: pose).draw()
            }.accessibilityHidden(true)
        }
    }
}

private struct Painter {
    let c: GraphicsContext
    let p: Pose
    let skin = 0xF0AA87, shade = 0xCD7A62, leg = 0x83385B, dark = 0x53233E
    let shoe = 0xFFF6EC, hair = 0x492539, top = 0xEB527F, steel = 0x49364A

    func dot(_ at: Point, _ x: CGFloat, _ y: CGFloat, _ fill: Int) {
        c.fill(Path(ellipseIn: CGRect(x: at.x-x, y: at.y-y, width: 2*x, height: 2*y)), with: .color(Color(hex: fill)))
    }
    func line(_ a: Point, _ b: Point, _ width: CGFloat, _ color: Int) {
        var path = Path()
        path.move(to: a.cg); path.addLine(to: b.cg)
        c.stroke(path, with: .color(Color(hex: color)), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
    func taper(_ a: Point, _ b: Point, _ r: CGFloat, _ s: CGFloat, _ color: Int, bulge: CGFloat = 0) {
        let d = b - a, n = d.unit.cross, middle = a + d * 0.45, rad = (s+r)/2 + bulge
        var path = Path()
        path.move(to: (a+n*r).cg)
        path.addQuadCurve(to: (b+n*s).cg, control: (middle+n*rad).cg)
        path.addLine(to: (b-n*s).cg)
        path.addQuadCurve(to: (a-n*r).cg, control: (middle-n*rad).cg)
        path.closeSubpath()
        c.fill(path, with: .color(Color(hex: color)))
        dot(a,r,r,color); dot(b,s,s,color)
    }
    func drawLeg(_ l: Limb, foot: Point, near: Bool) {
        let n: CGFloat = near ? 1 : -1
        let start = p.hip + (p.shoulder-p.hip).unit.cross * (p.front ? n*7 : n*2.5)
        let color = near ? leg : dark
        taper(start, l.joint, 10.4, 6, color, bulge: 2)
        taper(l.joint, l.end, 5.7, 3.3, color, bulge: 3.8)
        if near {
            let h = (l.joint-start).unit
            line(start+h*9+h.cross*5, l.joint-h*4+h.cross*3, 1.7, 0xA54A71)
            line(l.joint+(l.end-l.joint)*0.22, l.joint+(l.end-l.joint)*0.62, 2, 0x9D4166)
        }
        let toe = l.end + foot
        let heel = l.end - foot.unit*2
        let tint = near ? shoe : 0xE1B0B5
        taper(heel, toe, 4.8, 3.9, dark)
        taper(heel, toe, 4, 3.1, p.ballet ? 0xFFB2BE : tint)
        let along = (l.joint-l.end).unit
        line(l.end+along*2,l.end+along*(p.ballet ? 13 : 7),7.8,tint)
        if p.ballet {
            line(l.end+Point(-3,-3),l.end+along*10+Point(3,0),1.3,top)
            line(l.end+Point(3,-3),l.end+along*10-Point(3,0),1.3,top)
        } else {
            line(l.end + foot*0.2, l.end + foot*0.55,1.8,top)
        }
    }
    func drawArm(_ arm: Limb, near: Bool) {
        let n: CGFloat = near ? 1 : -1
        let start = p.shoulder + (p.shoulder-p.hip).unit.cross * (p.front ? n*13 : n * -2)
        let color = near ? skin : shade
        taper(start,arm.joint,5.1,3.7,color,bulge: 0.8)
        taper(arm.joint,arm.end,3.7,2.5,color,bulge: 0.9)
        if p.weights.isEmpty && p.bar == nil {
            let direction = (arm.end - arm.joint).unit
            let hand = arm.end.y > 180 ? Point(8, 0) : direction*7
            taper(arm.end,arm.end+hand,2.8,1.7,color)
        } else { dot(arm.end,4,4,color) }
    }

    func torso() {
        let up = (p.shoulder - p.hip).unit, n = up.cross
        let width: CGFloat = p.front ? 14 : 11
        let waist = p.hip + up*17
        let bust = p.shoulder - up*12
        taper(waist,bust,width-3,width-1,skin)
        taper(p.hip,waist-up*8,width+1,width-2,leg)
        line(p.hip+up*13-n*(width-3),p.hip+up*13+n*(width-3),4,0xA13E68)
        taper(p.shoulder-up*3,bust,width,width+1,top)
        line(bust-up*9-n*(width-1),bust-up*9+n*(width-1),4,0xBD2E5B)
        line(bust-up*6-n*(width-2),bust-up*6+n*(width-2),1,0xFFA4BE)
        if p.ballet {
            taper(bust,waist,width,width-3,top)
            taper(waist-up*6,p.hip-up*7,width-3,width+2,0xB72956)
        }
        taper(p.shoulder,p.shoulder+up*14,4.6,4,skin)
    }

    func head() {
        var ctx = c
        let axis = p.headLevel ? Point(-1,0) : p.shoulder - p.hip
        ctx.translateBy(x: p.scalp.x, y: p.scalp.y)
        ctx.rotate(by: .radians(atan2(axis.y, axis.x) + .pi/2))
        let brush = Painter(c: ctx, p: p)
        let center: CGFloat = p.front ? 0 : -6
        brush.dot(Point(center, -11), 6, 6.3, hair)
        brush.dot(Point(center-2, -13), 2.1, 1.7, 0x7A4052)
        brush.line(Point(center-5,-9),Point(center+4,-10),2.3,top)
        brush.dot(Point(-1,-1.5), 10, 10.7, hair)
        brush.dot(Point(p.front ? 0 : 2, 1), 8.3, 9.6, skin)
        brush.dot(Point(-5.5,-4.3),5.2,6.9,hair)
        brush.dot(Point(-2,-7.8),7.9,3.7,hair)
        if p.front {
            brush.dot(Point(5,-5.5),4.9,4.2,hair)
            brush.line(Point(-5,1),Point(-3,1.4),1,hair)
            brush.line(Point(5,1),Point(3,1.4),1,hair)
            brush.line(Point(-1.5,6),Point(1.5,6),1.1,0xB74357)
        } else {
            brush.dot(Point(9.5,2),1.9,1.5,skin)
            brush.line(Point(6.3,0.4),Point(8,0),1.1,hair)
            brush.line(Point(6.6,5.9),Point(8,5.5),1,0xB74357)
            brush.dot(Point(-4,2),2.1,2.7,skin)
            brush.dot(Point(-4,4),1,1,shoe)
        }
        brush.dot(Point(p.front ? -5 : 4, 3.8),1.9,1.1,0xF19180)
        brush.dot(Point(center-5,-8),2.7,2,0xFF97AF)
        brush.dot(Point(center-2,-10.5),1.7,2.5,0xFF97AF)
    }
    func draw() {
        let b = p.frame
        dot(Point(b.midX,188),b.width*0.44,3.2,0xF2D5DC)
        if p.mat { line(Point(b.minX+6,187),Point(b.maxX-6,187),3.5,0xC989A6) }
        if let (x,y,w) = p.bench {
            for legX in [x+6,x+w-6] {
                line(Point(legX,y),Point(legX,185),5.5,0x88617A)
            }
            line(Point(x,y+4), Point(x+w,y+4),9,steel)
            line(Point(x,y+1), Point(x+w,y+1),4,0xA9728C)
        }
        if p.rail {
            line(Point(145,78),Point(145,185),3,0xB98076)
            line(Point(126,78),Point(159,78),5,0xD4977F)
        }
        if p.machine == "ski" {
            line(Point(171,185),Point(171,2),6,steel)
            line(Point(159,2),Point(174,2),6,steel)
            dot(Point(169,151),18,18,steel)
            dot(Point(169,151),12,12,0xB98096)
            for handle in [p.arm.end,p.backArm.end] {
                line(Point(160,3),handle,1.8,steel)
                dot(handle,4,4,dark)
            }
        }
        if p.machine == "elliptical" {
            dot(Point(54,160),24,24,steel)
            dot(Point(54,160),17,17,0xB98096)
            line(Point(36,186),Point(178,186),5,steel)
            for (handle,pedal) in [(p.arm.end,p.leg.end),(p.backArm.end,p.backLeg.end)] {
                line(Point(54,pedal.y+7),Point(164,pedal.y+7),4,steel)
                line(Point(164,pedal.y+7),handle,5,steel)
            }
        }
        drawArm(p.backArm,near: false)
        drawLeg(p.backLeg,foot: p.backFoot,near: false)
        drawLeg(p.leg,foot: p.foot,near: true)
        torso()
        head()
        drawArm(p.arm,near: true)
        for w in p.weights {
            line(w-Point(9,0),w+Point(9,0),4,steel)
            for side: CGFloat in [-1,1] {
                let a = w + Point(8*side,0)
                line(a-Point(0,5),a+Point(0,5),7,steel)
                line(a-Point(1,5),a-Point(1,1),1.6,0xA999AA)
            }
            dot(w,3.5,3.5,skin)
        }
        if let bar = p.bar {
            dot(bar,15,15,steel)
            dot(bar,11,11,0x89617F)
            dot(bar,9,9,steel)
            dot(bar,4,4,0xE1D3D8)
            dot(bar,2,2,steel)
        }
    }
}

