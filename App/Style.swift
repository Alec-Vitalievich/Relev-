import SwiftUI

extension Color {
    // Berry for text and icons. Use berryFill behind white text.
    static var berry: Color { Color(light: 0xC52E61, dark: 0xFF94B4) }
    static var berryFill: Color { Color(light: 0xC52E61, dark: 0xC52E61) }
    static var rose: Color { Color(light: 0xE24577, dark: 0xFF6F9A) }
    static var ink: Color { Color(light: 0x412130, dark: 0xFBEAF0) }
    static var muted: Color { Color(light: 0x826671, dark: 0xCBABB8) }
    static var paper: Color { Color(light: 0xFFF8F9, dark: 0x1D1016) }
    static var surface: Color { Color(light: 0xFFFFFF, dark: 0x2B1922) }
    static var petal: Color { Color(light: 0xFCE4EB, dark: 0x472735) }
    static var blush: Color { Color(light: 0xFFF0F4, dark: 0x362029) }
    static var edge: Color { Color(light: 0xF4DFE6, dark: 0x5A3745) }
    static var shade: Color { Color(light: 0x412130, dark: 0x000000) }
    // The exercise figures have dark hair and clothes, so they stay on a light tile.
    static var tile: Color { Color(light: 0xFFF0F4, dark: 0xF3D9E1) }
}

enum Appearance: String, CaseIterable {
    case automatic = "Automatic", light = "Light", dark = "Dark"
    static let setting = "appearance"
    var style: UIUserInterfaceStyle {
        switch self {
        case .automatic: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Applies light or dark and the text size to the whole window, so sheets, full-screen covers, alerts
/// and the keyboard follow them too. A sheet that is already open can miss a change back to
/// Automatic with preferredColorScheme.
struct WindowAppearance: UIViewRepresentable {
    let appearance: Appearance
    let size: AppLook.Size
    final class Probe: UIView {
        var style = UIUserInterfaceStyle.unspecified
        var steps = 0
        override init(frame: CGRect) {
            super.init(frame: frame)
            NotificationCenter.default.addObserver(self, selector: #selector(sizeChanged), name: UIContentSizeCategory.didChangeNotification, object: nil)
        }
        required init?(coder: NSCoder) { fatalError("Not used in a storyboard") }
        @objc private func sizeChanged() { apply() }
        func apply() {
            guard let window else { return }
            if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
            guard steps != 0 else {
                if window.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                    window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
                }
                return
            }
            // The app’s own value is the phone’s setting, without this change.
            let phone = UIApplication.shared.preferredContentSizeCategory
            let sizes: [UIContentSizeCategory] = [.extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
                .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge]
            let index = (sizes.firstIndex(of: phone) ?? 3) + steps
            window.traitOverrides.preferredContentSizeCategory = sizes[min(sizes.count - 1, max(0, index))]
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }
    }
    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        view.style = appearance.style
        view.steps = size.steps
        return view
    }
    func updateUIView(_ view: Probe, context: Context) {
        view.style = appearance.style
        view.steps = size.steps
        // Wait until SwiftUI has finished this update before changing the window.
        DispatchQueue.main.async { view.apply() }
    }
}

/// Gives the whole app the chosen lettering, text size, accent colour and light or dark.
struct Dressed<Content: View>: View {
    let appearance: Appearance
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .fontDesign(LookStore.shared.look.text.design)
            .tint(Color.berry)
            .background(WindowAppearance(appearance: appearance, size: LookStore.shared.look.size))
    }
}

extension Font {
    static var tag: Font { .fixed(11, .bold, .chosen(or: .rounded)) }
    /// Text with a fixed size. It follows the text size in Settings.
    static func fixed(_ size: CGFloat, _ weight: Weight, _ design: Design? = nil) -> Font {
        .system(size: size * LookStore.shared.look.size.factor, weight: weight, design: design)
    }
}

extension View {
    /// Makes a menu again when the colour changes. An open page would keep its value in the old colour.
    func recoloured() -> some View {
        let look = LookStore.shared.look
        return self.id("\(look.theme.rawValue) \(look.custom ?? 0)")
    }
    /// A heading, in its own lettering or the same as the text.
    func display(_ size: CGFloat) -> some View {
        let look = LookStore.shared.look
        let design = look.headings == .original ? Font.Design.serif : .chosen(or: .default)
        return self.font(.fixed(size, .semibold, design)).fontDesign(design)
    }
    func panel(_ padding: CGFloat = 16, radius: CGFloat = 21, fill: Color = .surface) -> some View {
        self.padding(padding)
            .background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.edge.opacity(0.85), lineWidth: 0.8))
            .shadow(color: .shade.opacity(0.028), radius: 6, y: 3)
    }
    func iconButton(_ size: CGFloat = 40) -> some View {
        self.font(.system(size: 17, weight: .medium))
            .foregroundStyle(Color.ink).frame(width: size, height: size)
            .background(Color.surface, in: Circle()).overlay(Circle().strokeBorder(Color.edge))
    }
    func capsuleButton(solid: Bool = true) -> some View {
        self.font(.fixed(15, .bold, .chosen(or: .rounded)))
            .foregroundStyle(solid ? .white : Color.berry)
            .padding(.horizontal, 18).frame(minHeight: 46)
            .background(solid ? Color.berryFill : Color.petal, in: Capsule())
    }
    func contentWidth(_ max: CGFloat = 730) -> some View {
        self.frame(maxWidth: max).padding(.horizontal, 20).frame(maxWidth: .infinity)
    }
    func smallLabel() -> some View {
        self.font(.tag).tracking(1.15).textCase(.uppercase).foregroundStyle(Color.berry)
    }
    func sheetTheme() -> some View {
        self.tint(Color.berry)
            .foregroundStyle(Color.ink)
            .presentationBackground(Color.paper)
    }
    /// Gives form and list rows the app’s dark colour. Light mode keeps the system’s white rows.
    func warmRows(_ scheme: ColorScheme) -> some View {
        self.listRowBackground(scheme == .dark ? Color.surface : nil)
    }
}

struct Heading<Accessory: View>: View {
    var title: String
    var accessory: Accessory
    init(_ title: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title
        self.accessory = accessory()
    }
    var body: some View {
        HStack(spacing: 10) {
            Text(title).display(32).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            accessory
        }.padding(.top,10).frame(minHeight: 62)
    }
}

/// Fades a routine cover behind its title.
struct CoverShade: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var textSize
    let light: [Color]
    let end: CGFloat
    let dark: Color
    var body: some View {
        if scheme == .dark {
            ZStack {
                Color.paper.opacity(0.12)
                LinearGradient(stops: [
                    .init(color: dark, location: 0),
                    .init(color: dark.opacity(0.95), location: 0.5),
                    // Larger text can reach across the painting.
                    .init(color: dark.opacity(textSize > .xLarge ? 0.85 : 0), location: 0.86)
                ], startPoint: .leading, endPoint: .trailing)
            }
        } else {
            LinearGradient(colors: light, startPoint: .leading, endPoint: UnitPoint(x: end, y: 0.5))
        }
    }
}

struct PreviewTile: View {
    var exercise: Exercise
    var size: CGFloat = 62
    var body: some View {
        Figure(picture: exercise.picture)
            .environment(\.colorScheme, .light)
            .padding(3)
            .frame(width: size+8,height:size)
            .background(Color.tile, in: RoundedRectangle(cornerRadius: 15))
    }
}

struct MoveRow: View {
    @Environment(Studio.self) var studio
    let move: Move
    var showLast = true
    var body: some View {
        let ex = studio.data.exercise(move.id)
        HStack(spacing: 13) {
            PreviewTile(exercise: ex)
            VStack(alignment: .leading, spacing: 5) {
                Text(ex.name).font(.system(.body, design: .chosen(or: .rounded), weight: .semibold))
                    .foregroundStyle(Color.ink).multilineTextAlignment(.leading)
                if move.superset != nil { Label("Superset",systemImage:"link").font(.caption.bold()).foregroundStyle(Color.berry) }
                Text(move.target(ex)).font(.subheadline).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 0)
            if showLast, let w = studio.data.history(move.id).first?.entry.last?.kg, w > 0 {
                VStack(alignment: .trailing,spacing: 2) {
                    Text("Last").font(.caption2).foregroundStyle(Color.muted)
                    Text(studio.data.unit.label(w)).font(.subheadline.bold()).foregroundStyle(Color.berry)
                }
            }
            Image(systemName: "chevron.right").font(.system(size: 12,weight: .semibold)).foregroundStyle(Color.muted.opacity(0.65))
        }.contentShape(Rectangle())
    }
}

struct SearchBox: View {
    @Binding var text: String
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.muted)
            TextField("Search exercises", text: $text).autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.muted) }
                    .accessibilityLabel("Clear search")
            }
        }.padding(.horizontal,15).frame(minHeight:48).panel(0, radius:16)
    }
}

struct Bow: View {
    var body: some View {
        let rose = Color.rose
        Canvas { c, size in
            c.scaleBy(x: size.width/48, y: size.height/42)
            for i in [-1,1] {
                var ctx = c
                ctx.translateBy(x: 24, y: 16)
                ctx.scaleBy(x: CGFloat(i), y: 1)
                var ribbon = Path()
                ribbon.move(to: .zero)
                ribbon.addCurve(to: .init(x:21,y:-6), control1: .init(x:13,y:-15), control2: .init(x:22,y:-16))
                ribbon.addCurve(to: .zero, control1: .init(x:21,y:5), control2: .init(x:13,y:3))
                ribbon.addCurve(to:.init(x:16,y:22),control1:.init(x:10,y:2),control2:.init(x:3,y:19))
                ctx.stroke(ribbon,with:.color(rose),style:.init(lineWidth:2.8,lineCap:.round))
                var extra = Path()
                extra.move(to:.zero)
                extra.addQuadCurve(to:.init(x:19,y:-1),control:.init(x:10,y:-6))
                ctx.stroke(extra,with:.color(rose),lineWidth:1.3)
            }
            c.fill(Path(roundedRect:CGRect(x:20,y:12,width:8,height:9),cornerRadius:3), with:.color(rose))
        }.frame(width: 37,height: 33).rotationEffect(.degrees(-9)).accessibilityHidden(true)
    }
}

