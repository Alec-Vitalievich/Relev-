import SwiftUI

/// Everything about your dancer: face, eyes, hair, extras and clothes.
struct DancerScreen: View {
    enum Part: String, CaseIterable { case face = "Face", eyes = "Eyes", hair = "Hair", extras = "Extras", clothes = "Clothes" }
    @Environment(\.dismiss) private var dismiss
    @State private var look = DancerStore.shared.dancer
    @State private var part = Part.hair
    /// In a sheet of its own it needs a button to close it.
    var closes = true

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                pose("Training", "curl")
                pose("Ballet", "arabesque")
            }.frame(height: 168).panel(10, fill: .blush)
            Picker("Part", selection: $part) {
                ForEach(Part.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).recoloured()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch part {
                    case .face: face
                    case .eyes: eyes
                    case .hair: hair
                    case .extras: extras
                    case .clothes: clothes
                    }
                    Button { look = Dancer() } label: { Text("Back to the first dancer").font(.subheadline.bold()).foregroundStyle(Color.berry) }
                        .disabled(look == Dancer()).opacity(look == Dancer() ? 0.4 : 1)
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
            // Each part starts at the top.
            .id(part)
        }
        .buttonStyle(.plain)
        .contentWidth(620).background(Color.paper.ignoresSafeArea())
        .navigationTitle("My dancer").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: closes ? .topBarLeading : .topBarTrailing) {
                Button("Surprise me", systemImage: "dice") { look = .surprise() }.accessibilityIdentifier("surpriseDancer")
            }
            if closes { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .onDisappear { DancerStore.shared.dancer = look }
    }
    private func pose(_ title: String, _ picture: String) -> some View {
        VStack(spacing: 4) {
            Figure(picture: picture, dancer: look).background(Color.tile, in: RoundedRectangle(cornerRadius: 15))
            Text(title).smallLabel()
        }.frame(maxWidth: .infinity)
    }

    // MARK: Parts

    @ViewBuilder private var face: some View {
        colours("Skin tone", Dancer.skins.enumerated().map { ("Skin tone \($0.offset + 1)", $0.element) }, $look.skin)
        choices("Face shape", Array(Dancer.faces.indices), { Dancer.faces[$0] }, \.face)
        choices("Mouth", Dancer.Mouth.allCases, \.name, \.mouth)
        choices("Eyebrows", Dancer.Brows.allCases, \.name, \.brows)
        switches { Toggle("Rosy cheeks", isOn: $look.blush); Toggle("Freckles", isOn: $look.freckles) }
    }
    @ViewBuilder private var eyes: some View {
        choices("Style", Dancer.Eyes.allCases, \.name, \.eyes)
        colours("Eye colour", Dancer.irises, $look.iris)
        choices("Looking", Dancer.Gaze.allCases, \.name, \.gaze)
    }
    @ViewBuilder private var hair: some View {
        choices("Style", Dancer.Hair.allCases, \.name, \.hair)
        if look.hair != .shaved { choices("Fringe", Dancer.Fringe.allCases, \.name, \.fringe) }
        colours("Hair colour", Dancer.hairs, $look.color)
    }
    @ViewBuilder private var extras: some View {
        choices("Ribbons", [nil] + Dancer.Tie.allCases.map { $0 }, { $0?.name ?? "None" }, \.tie)
        if look.tie != nil { colours("Ribbon colour", Dancer.ribbons, $look.tieColor) }
        choices("Something special", [nil] + Dancer.Extra.allCases.map { $0 }, { $0?.name ?? "None" }, \.extra)
        switches { Toggle("Glasses", isOn: $look.glasses) }
    }
    @ViewBuilder private var clothes: some View {
        outfit("For training", "curl", \.training, $look.training)
        Divider()
        outfit("For ballet", "first", \.ballet, $look.ballet)
    }
    @ViewBuilder private func outfit(_ title: String, _ picture: String, _ path: WritableKeyPath<Dancer, Dancer.Clothes>, _ value: Binding<Dancer.Clothes>) -> some View {
        Text(title).display(22)
        tiles("Outfit", Dancer.Clothes.Style.allCases, \.name, path.appending(path: \.style)) { Figure(picture: picture, dancer: $0).frame(height: 104) }
        colours("Top", Dancer.tops, value.top)
        colours("Legs", Dancer.bottoms, value.legs)
    }

    // MARK: Pieces

    private func switches(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: 12) { rows() }.tint(Color.berryFill).panel(14)
    }
    private func choices<T: Hashable>(_ title: String, _ values: [T], _ name: @escaping (T) -> String, _ path: WritableKeyPath<Dancer, T>) -> some View {
        tiles(title, values, name, path) { Portrait(dancer: $0, width: 84) }
    }
    /// Each choice is shown on your own dancer.
    private func tiles<T: Hashable>(_ title: String, _ values: [T], _ name: @escaping (T) -> String, _ path: WritableKeyPath<Dancer, T>,
                                    @ViewBuilder picture: @escaping (Dancer) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(values, id: \.self) { value in
                    let chosen = look[keyPath: path] == value
                    Button { look[keyPath: path] = value } label: {
                        VStack(spacing: 4) {
                            picture(changed(path, value))
                            Text(name(value)).font(.caption.weight(.semibold)).foregroundStyle(Color(hex: 0x412130)).lineLimit(1).minimumScaleFactor(0.65)
                        }
                        .padding(.vertical, 8).padding(.horizontal, 4).frame(maxWidth: .infinity)
                        .background(Color.tile, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(chosen ? Color.berry : .clear, lineWidth: 2.4))
                    }
                    .accessibilityLabel(name(value)).accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("\(title)-\(name(value))")
                }
            }
        }
    }
    private func changed<T>(_ path: WritableKeyPath<Dancer, T>, _ value: T) -> Dancer {
        var copy = look
        copy[keyPath: path] = value
        return copy
    }
    /// Colours to tap, then any colour at all.
    private func colours(_ title: String, _ list: [Dancer.Named], _ value: Binding<UInt32>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 4)], spacing: 4) {
                ForEach(list, id: \.name) { choice in
                    let chosen = value.wrappedValue == choice.color
                    Button { value.wrappedValue = choice.color } label: {
                        Circle().fill(Color(hex: Int(choice.color))).frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(Color.ink.opacity(0.15)))
                            .padding(4).overlay(Circle().strokeBorder(chosen ? Color.berry : .clear, lineWidth: 2.4))
                            .frame(width: 44, height: 44)
                    }.accessibilityLabel(choice.name).accessibilityAddTraits(chosen ? .isSelected : [])
                }
                ColorPicker("Any colour", selection: Binding(get: { Color(hex: Int(value.wrappedValue)) }, set: { value.wrappedValue = $0.plain }), supportsOpacity: false)
                    .labelsHidden().frame(width: 44, height: 44)
            }
        }
    }
}

private extension Color {
    /// Red, green and blue, without the opacity.
    var plain: UInt32 {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].reduce(0) { $0 << 8 | UInt32((min(1, max(0, $1)) * 255).rounded()) }
    }
}
