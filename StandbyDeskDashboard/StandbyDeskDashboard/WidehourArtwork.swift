import SwiftUI

/// Use the raw value of an optional scene ID. Unknown or absent IDs belong to
/// the app's existing display path, including its default and saved designs.
enum WidehourArtworkScene: String, CaseIterable, Sendable {
    case night, alpine, court, vinyl, pitch

    var title: String {
        switch self {
        case .night: "Night Line"
        case .alpine: "Alpenglow"
        case .court: "Centre Court"
        case .vinyl: "Side A"
        case .pitch: "Floodlights"
        }
    }

    var inks: (time: Int, header: Int, seconds: Int) {
        switch self {
        case .night: (0xFFF1D5, 0xDEC3FA, 0xFFC062)
        case .alpine: (0x2B182B, 0x512133, 0x551638)
        case .court: (0xFFF5D7, 0xDDF5C3, 0xD9FB45)
        case .vinyl: (0xF1EFE7, 0xBCBCC1, 0xFF714B)
        case .pitch: (0xFFF1CE, 0xFFE6B9, 0xFFAC56)
        }
    }
}

/// Only the sun sits behind the live face. Equal layer values keep the scenery
/// stable across countdown ticks while wall-clock minutes move the marker.
struct WidehourArtwork<Face: View>: View {
    @Environment(\.ambientPhase) private var motion
    let scene: WidehourArtworkScene
    let hour24: Int
    let minute: Int
    private let face: Face

    init(
        scene: WidehourArtworkScene,
        hour24: Int,
        minute: Int,
        @ViewBuilder face: () -> Face
    ) {
        self.scene = scene
        self.hour24 = hour24
        self.minute = minute
        self.face = face()
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let layout = ArtworkLayout(size: size, hour24: hour24, minute: minute)
            let prefix = "wh-\(scene.rawValue)-\(layout.variant)"
            let animated = motion != .off

            let drop = WidehourTrial.enabled && scene == .vinyl && size.height <= size.width * 1.18
                ? size.height * 0.027 : 0
            ZStack {
                ArtworkLayer(name: prefix + "-back", size: size).equatable()
                if scene == .alpine { layout.sprite(for: scene)?.equatable() }
                if animated && scene == .pitch {
                    PitchNet(variant: layout.variant, size: size)
                }
                face.frame(width: size.width, height: size.height)
                ArtworkLayer(name: prefix + "-front", size: size).equatable().offset(y: drop)
                if animated {
                    switch scene {
                    case .alpine: AlpineSnow(size: size)
                    case .night, .court, .vinyl: QuietMotion(scene: scene, size: size, layout: layout, drop: drop)
                    case .pitch: EmptyView()
                    }
                }
                if scene == .pitch {
                    PitchLamps(variant: layout.variant, size: size, count: PitchLamps.count(hour: hour24, minute: minute))
                } else if scene != .alpine {
                    layout.sprite(for: scene)?.equatable().offset(y: drop)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
    }
}

/// SwiftUI can reuse all three images when only the supplied face changes.
struct ArtworkLayer: View, Equatable {
    let name: String
    let size: CGSize
    let center: CGPoint
    let mirrored: Bool

    init(name: String, size: CGSize, center: CGPoint? = nil, mirrored: Bool = false) {
        self.name = name
        self.size = size
        self.center = center ?? CGPoint(x: size.width / 2, y: size.height / 2)
        self.mirrored = mirrored
    }

    var body: some View {
        Image(decorative: name)
            .renderingMode(.original)
            .resizable()
            .frame(width: size.width, height: size.height)
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .position(center)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .transaction { $0.animation = nil }
    }
}

@MainActor
struct ArtworkLayout {
    let size: CGSize
    let hour24: Int
    let minute: Int

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }
    private var portrait: Bool { h > 1.18 * w }
    private var returning: Bool { !hour24.isMultiple(of: 2) }
    private var fraction: CGFloat { CGFloat(min(59, max(0, minute))) / 60 }
    private var p: CGFloat { returning ? 1 - fraction : fraction }
    private var arc: CGFloat { 4 * p * (1 - p) }

    var variant: String {
        let compact = max(w, h) < 1.97 * min(w, h)
        return (portrait ? "p" : "l") + (compact ? "s" : "")
    }

    func sprite(for scene: WidehourArtworkScene) -> ArtworkLayer? {
        let name = "wh-\(scene.rawValue)-sprite"
        switch scene {
        case .alpine: return sun(name)
        case .night: return train(name)
        case .court: return ball(name)
        case .vinyl: return stylus(name)
        case .pitch: return nil
        }
    }

    private func sun(_ name: String) -> ArtworkLayer {
        let diameter = min(w, h) * (portrait ? 0.54 : 0.56)
        let x = w * (0.15 + 0.70 * p)
        let y = h * (0.68 - (portrait ? 0.078 : 0.111) * arc)
        return ArtworkLayer(
            name: name,
            size: CGSize(width: diameter, height: diameter),
            center: CGPoint(x: x, y: y)
        )
    }

    private func train(_ name: String) -> ArtworkLayer {
        let k = w / (portrait ? 580 : 940)
        let line = h * (portrait ? 0.697 : 0.674)
        let x = w * (portrait ? 0.24 + 0.52 * p : 0.15 + 0.70 * p)
        let rail = line + 0.377 * (h - line)
        // The rail runs at 32/36 of the sprite's height.
        return ArtworkLayer(
            name: name,
            size: CGSize(width: 272 * k, height: 36 * k),
            center: CGPoint(x: x, y: rail - 14 * k),
            mirrored: returning
        )
    }

    private func ball(_ name: String) -> ArtworkLayer {
        let r = min(w, h) * 0.035
        // The left part of the sprite includes the ball's cast shadow.
        let x = w * (0.16 + 0.68 * p) - 1.25 * r
        let y = h * (0.817 - 0.038 * arc)
        return ArtworkLayer(
            name: name,
            size: CGSize(width: 5.5 * r, height: 5 * r),
            center: CGPoint(x: x, y: y)
        )
    }

    private func stylus(_ name: String) -> ArtworkLayer {
        // Each hour starts at the outside groove. The arm is cropped by the
        // right edge of the full clock, including in stacked portrait mode.
        let k = w / (portrait ? 510 : 940)
        let x = w * ((portrait ? 0.69 : 0.71) - 0.18 * fraction) + 250 * k
        let y = h * (0.768 + 0.070 * fraction) - 5 * k
        return ArtworkLayer(
            name: name,
            size: CGSize(width: 580 * k, height: 84 * k),
            center: CGPoint(x: x, y: y)
        )
    }
}
