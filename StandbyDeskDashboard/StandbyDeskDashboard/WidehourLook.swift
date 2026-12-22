import SwiftUI

enum WidehourLook: String, Codable, CaseIterable, Sendable {
    case cobalt, ember, fog, afterDark
    case flare, porcelain, marine, flipNight
    case lichen, signal, blue, rollingNight

    static let faces = ["Crossing", "Flip", "Rolling"]
    var face: Int { Self.allCases.firstIndex(of: self)! / 4 }
    var palette: Int { Self.allCases.firstIndex(of: self)! % 4 }
    var title: String {
        switch self {
        case .afterDark: "After dark"
        case .flipNight, .rollingNight: "Night"
        default: rawValue.capitalized
        }
    }
}

extension DeskScreenConfiguration {
    var artwork: WidehourArtworkScene? {
        guard look?.face == 0, let sceneID else { return nil }
        return WidehourArtworkScene(rawValue: sceneID)
    }

    mutating func choose(_ scene: WidehourArtworkScene) {
        if look?.face != 0 { choose(WidehourLook.cobalt) }
        sceneID = scene.rawValue
    }

    mutating func choose(_ preset: WidehourLook) {
        sceneID = nil
        look = preset
        style = preset.face == 1 ? .flipClock : .minimal
        adjacentMinutes = preset.face == 2
    }

    var suggestedName: String {
        if let artwork { return artwork.title }
        if let look { return "\(WidehourLook.faces[look.face]) · \(look.title)" }
        return "\(ClockFace(style, rolling: adjacentMinutes).rawValue) · \(theme.title)"
    }

    static func restored(_ defaults: UserDefaults = .standard, hasScreens: Bool = false) -> Self {
        let style = defaults.string(forKey: "desk.quick.style").flatMap(DeskScreenStyle.init(rawValue:))
        let theme = defaults.string(forKey: "desk.quick.theme").flatMap(DeskScreenTheme.init(rawValue:))
        var clock = quick(style ?? .flipClock, theme ?? .monochrome, defaults.bool(forKey: "desk.quick.rolling"))
        if let key = defaults.string(forKey: "widehour.look") {
            if let preset = WidehourLook(rawValue: key) { clock.choose(preset) }
        } else if !hasScreens && style == nil && theme == nil && defaults.object(forKey: "desk.quick.rolling") == nil
                    && defaults.object(forKey: "desk.brightnessHintShown") == nil {
            clock.choose(.cobalt)
        }
        clock.sceneID = defaults.string(forKey: "widehour.scene")
        clock.showsDate = defaults.object(forKey: "widehour.date") as? Bool ?? true
        clock.showsSeconds = defaults.bool(forKey: "widehour.seconds")
        clock.timeFormat = defaults.string(forKey: "widehour.format").flatMap(DeskScreenTimeFormat.init(rawValue:)) ?? .system
        clock.detail = defaults.string(forKey: "widehour.detail").flatMap(WidehourDetail.init(rawValue:)) ?? .date
        return clock
    }

    func remember(_ defaults: UserDefaults = .standard) {
        defaults.set(sceneID, forKey: "widehour.scene")
        defaults.set(look?.rawValue ?? "classic", forKey: "widehour.look")
        defaults.set(style.rawValue, forKey: "desk.quick.style")
        defaults.set(theme.rawValue, forKey: "desk.quick.theme")
        defaults.set(adjacentMinutes, forKey: "desk.quick.rolling")
        defaults.set(showsDate, forKey: "widehour.date")
        defaults.set(showsSeconds, forKey: "widehour.seconds")
        defaults.set(timeFormat.rawValue, forKey: "widehour.format")
        defaults.set(detail.rawValue, forKey: "widehour.detail")
    }
}

struct WidehourPicker: View {
    @Binding var configuration: DeskScreenConfiguration
    @State private var lastCrossing = WidehourLook.cobalt
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    private var accent: Color { HorizonSurface(scheme: scheme).accent }

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            ForEach(0..<4) { index in
                let selected = (configuration.look?.face ?? 3) == index
                Button {
                    if let look = configuration.look, look.face == 0 { lastCrossing = look }
                    if index == 3 {
                        configuration.look = nil
                        configuration.sceneID = nil
                    } else if !selected {
                        configuration.choose(index == 0 ? lastCrossing : WidehourLook.allCases[index * 4])
                    }
                } label: {
                    Text(index == 3 ? "Classic" : index == 0 ? "Scenes" : WidehourLook.faces[index])
                        .font(.subheadline.weight(selected ? .bold : .regular))
                        .frame(minWidth: 44, minHeight: 44)
                        .overlay(alignment: .bottom) {
                            if selected { Capsule().fill(accent).frame(height: 2) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wide-face-\(index)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        if let look = configuration.look {
            let count = typeSize.isAccessibilitySize ? 1 : (typeSize > .large ? 2 : 4)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: count)
            if look.face == 0 { groupTitle("Crossing") }
            LazyVGrid(columns: columns) {
                ForEach(WidehourLook.allCases.filter { $0.face == look.face }, id: \.self) { choice in
                    let checked = look == choice && configuration.artwork == nil
                    tile(choice.title, checked: checked, identifier: "palette-\(choice.rawValue)") {
                        configuration.choose(choice)
                    } image: {
                        WidehourScene(configuration: miniature(choice), date: thumbnailDate, hideHeader: true)
                    }
                }
            }
            if look.face == 0 {
                groupTitle("More scenes")
                LazyVGrid(columns: columns) {
                    ForEach(WidehourArtworkScene.allCases, id: \.self) { scene in
                        tile(scene.title, checked: configuration.artwork == scene, identifier: "scene-\(scene.rawValue)") {
                            configuration.choose(scene)
                        } image: {
                            Image(decorative: "wh-\(scene.rawValue)-thumb").renderingMode(.original).resizable()
                        }
                    }
                }
                Divider()
                NavigationLink {
                    WidehourDetailPicker(selection: $configuration.detail)
                } label: {
                    HStack {
                        Text("Above the time").foregroundStyle(.primary)
                        Spacer()
                        Text(configuration.detail.title)
                        Image(systemName: "chevron.right")
                    }
                    .font(.subheadline)
                    .frame(minHeight: 44)
                }
                .accessibilityIdentifier("above-time")
            }
        }
    }

    private func groupTitle(_ title: String) -> some View {
        Text(title).font(.footnote.bold()).foregroundStyle(HorizonSurface(scheme: scheme).secondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func tile<Thumbnail: View>(_ title: String, checked: Bool, identifier: String,
                                      select: @escaping () -> Void, @ViewBuilder image: () -> Thumbnail) -> some View {
        Button(action: select) {
            VStack(spacing: 5) {
                Color.clear.aspectRatio(320.0 / 148.0, contentMode: .fit)
                    .overlay { image().allowsHitTesting(false) }
                    .clipShape(.rect(cornerRadius: 5))
                    .overlay {
                        RoundedRectangle(cornerRadius: 5).strokeBorder(checked ? accent : .clear, lineWidth: 2)
                    }
                    .overlay(alignment: .topTrailing) {
                        if checked {
                            Image(systemName: "checkmark.circle.fill").font(.caption.bold())
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(HorizonPalette.shell, HorizonPalette.amber).padding(2)
                        }
                    }
                Text(title).font(.caption).foregroundStyle(checked ? accent : .primary)
                    .minimumScaleFactor(0.85).multilineTextAlignment(.center)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(checked ? .isSelected : [])
    }

    // The supplied picker-only artwork uses 10:21. The working clock always uses its live timestamp.
    private var thumbnailDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = configuration.resolvedTimeZone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10, minute: 21)) ?? .now
    }

    private func miniature(_ choice: WidehourLook) -> DeskScreenConfiguration {
        var result = configuration
        result.choose(choice)
        result.timeFormat = .twelveHour
        result.showsSeconds = false
        result.showsCaption = false
        return result
    }
}

extension DeskScreenConfiguration {
    var uses24Hours: Bool {
        switch timeFormat {
        case .twentyFourHour: true
        case .twelveHour: false
        case .system: DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)?.contains("a") != true
        }
    }
}
