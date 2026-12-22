import SwiftUI

struct QuietMotion: View {
    let scene: WidehourArtworkScene
    let size: CGSize
    let layout: ArtworkLayout
    let drop: CGFloat

    private var tall: Bool { size.height > 1.18 * size.width }
    private var line: Double { size.height * (tall ? 0.697 : 0.674) }

    var body: some View {
        let w = size.width, h = size.height
        switch scene {
        case .night:
            let deck = line + 0.377 * (h - line) + 12 * w / (tall ? 580 : 940)
            let y = deck + (h - deck) * 0.42 + 1.7 * w / (tall ? 420 : 940)
            StreetShadows(width: w, height: h - y, tall: tall)
                .frame(width: w, height: h - y).position(x: w / 2, y: (h + y) / 2)
        case .court:
            let k = min(w, h) / 440
            let y = line + (tall ? 65 : 63) * k
            Turf(width: w, height: h - y, variant: layout.variant, fullHeight: h)
                .frame(width: w, height: h - y).position(x: w / 2, y: (h + y) / 2)
        case .vinyl:
            let y = h * (tall ? 0.674 : 0.669) + drop
            Groove(size: size, tall: tall)
                .frame(width: w * 0.468, height: h - y)
                .position(x: w * 0.234, y: (h + y) / 2)
        case .alpine, .pitch: EmptyView()
        }
    }
}

private struct StreetShadows: View {
    let width, height: Double
    let tall: Bool

    private static let landscape = [(0.0,1,4.85),(4.9,-2,4.6),(8.4,1,4.5),(12.9,3,5.1),(17.7,1,5.3),(21.6,-2,4.6)]
    private static let portrait = [(0.0,1,4.7),(7.9,1,5.2),(17.7,1,4.9)]
    private static let penumbra = Gradient(colors: [0.0,0.64,0.88,0.97,0.82,0.0].map { Color.black.opacity($0) })

    var body: some View {
        let span = width / (tall ? 3.3 : 6.87)
        AmbientCanvas { context, seconds in
            for (start, bay, duration) in tall ? Self.portrait : Self.landscape {
                let age = (seconds + 28.42 - start).truncatingRemainder(dividingBy: 27) / duration
                guard age < 1 else { continue }
                let d = start == 0 || start > 14 ? 1.0 : -1.0
                let x = width / 2 + Double(bay) * span
                let mid = span * d * (age - 0.5) * 1.21
                let r = span * (0.14 + 0.032 * cos(start * 3.57))
                var layer = context
                layer.translateBy(x: x, y: 0)
                var pool = Path()
                pool.move(to: CGPoint(x: -0.405 * span, y: 0))
                pool.addLine(to: CGPoint(x: 0.405 * span, y: 0))
                pool.addLine(to: CGPoint(x: 0.26 * span, y: height))
                pool.addLine(to: CGPoint(x: -0.26 * span, y: height))
                pool.closeSubpath()
                layer.opacity = min(1, 6 * age, 6 * (1 - age))
                layer.fill(pool, with: .linearGradient(Self.penumbra,
                    startPoint: CGPoint(x: mid - r, y: 0), endPoint: CGPoint(x: mid + r, y: -d * 0.28 * r)))
            }
        }.clipped()
    }
}

private struct Groove: View {
    let size: CGSize
    let tall: Bool

    struct Cut {
        let axis, cone, radius, seed, length, gain, width: Double
        let dark: Bool
    }

    static let cuts: [Cut] = {
        var rng = MotionSeed(value: 78463)
        var result = [Cut]()
        for (axis, cone, gain) in [(1.549,0.155,1.0),(1.749,0.09,0.5),(2.427,0.184,0.83)] {
            for _ in 0..<35 {
                var ring = Int(rng.next() * 136)
                if ring % 29 < 2 { ring += 2 }
                let radius = (485 - 1.85 * Double(ring)) / 500
                let seed = rng.next(), length = 0.012 + 0.08 * pow(rng.next(), 2)
                let dark = rng.next() < 0.28
                let brightness = (0.13 + 0.48 * rng.next()) * gain * (dark ? 1.28 : 1)
                result.append(Cut(axis: axis, cone: cone, radius: radius, seed: seed, length: length,
                                  gain: brightness, width: 0.55 + 1.05 * pow(rng.next(), 2), dark: dark))
            }
        }
        return result
    }()

    var body: some View {
        let cx = size.width * (tall ? 0.345 : 0.377)
        let rx = size.width * (tall ? 0.724 : 0.512)
        let ry = size.height * (tall ? 0.32 : 0.37)
        let k = min(size.width, size.height) / 440
        AmbientCanvas { context, seconds in
            for f in Self.cuts {
                let turn = f.seed + seconds * 0.092 / (2 * f.cone)
                let q = (turn - floor(turn)) * 2 - 1
                let a = -f.axis + q * f.cone
                let r = rx * f.radius
                guard cx + r * cos(f.axis - f.cone - f.length / 2) < size.width * 0.468 - 1 else { continue }
                let grain = sin(floor(turn) * (1.42 + f.seed * 2.91) + r * 0.78)
                let half = f.length * (0.48 + 0.134 * grain)
                let strength = f.gain * pow(1 - q*q, 2) * (0.93 + 0.29 * grain)
                var arc = Path()
                let transform = CGAffineTransform(translationX: cx, y: ry).scaledBy(x: 1, y: ry / rx)
                arc.addArc(center: .zero, radius: r, startAngle: .radians(a - half), endAngle: .radians(a + half),
                           clockwise: false, transform: transform)
                let ink = f.dark ? Color.black : Color(red: 0.72, green: 0.79, blue: 0.85)
                context.opacity = min(1, strength)
                context.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: max(0.64, f.width * k), lineCap: .round))
            }
        }.clipped()
    }
}

private struct Turf: View {
    let width, height: Double
    let variant: String
    let fullHeight: Double

    static let gusts = [(0.0,5.7,0.39,0.24,-0.12,0.92),(0.83,4.3,0.54,0.14,-0.14,0.57),
                        (7.4,6.55,0.61,0.22,0.14,0.88),(15.45,4.8,0.45,0.18,-0.037,0.89),
                        (16.15,5.5,0.32,0.17,-0.09,0.71),(21.85,4.8,0.56,0.235,0.12,0.68)]
    static let pattern: [(Double, Double)] = {
        var rng = MotionSeed(value: 90321)
        return (0..<90).map { _ in ((rng.next() - 0.5) * 0.025, 0.8 + rng.next() * 0.2) }
    }()
    static let sheen = Gradient(colors: [0.0,0.11,0.16,0.025,0.105,0.27,0.45,0.5,0.42,0.045,0].map { Color.white.opacity($0) })

    var body: some View {
        let rows = min(Self.pattern.count, max(1, Int(height / 2)))
        let rowHeight = height / Double(rows)
        let mask = Self.grass(variant, fraction: height / fullHeight)
        AmbientCanvas { context, seconds in
            let time = (seconds + 1.16).truncatingRemainder(dividingBy: 27)
            for (start, duration, focus, taper, tilt, strength) in Self.gusts {
                let age = (time - start) / duration
                guard age > 0 && age < 1 else { continue }
                let fade = min(1, age * 5, (1 - age) * 4) * strength
                for i in 0..<rows {
                    let (rough, gloss) = Self.pattern[i]
                    let depth = (Double(i) + 0.5) / Double(rows)
                    let dy = (depth - (1.23 - 1.35 * age + rough)) / 0.43
                    guard abs(dy) < 1 else { continue }
                    let shape = 1 - dy * dy
                    let run = focus + tilt * (0.48 - depth) + 0.024 * sin(depth * 7 + 0.8 + start) + rough
                    let x = 0.5 + (run - 0.5) * (1 + (depth - 0.6) * 0.4)
                    let span = taper * width * (0.74 + 0.39 * shape)
                    let a = width * x - span * (0.62 + 0.13 * dy)
                    context.opacity = fade * shape * gloss
                    let row = CGRect(x: a, y: Double(i) * rowHeight, width: span, height: rowHeight)
                    context.fill(Path(row), with: .linearGradient(Self.sheen, startPoint: CGPoint(x: a, y: 0),
                                                                 endPoint: CGPoint(x: a + span, y: 0)))
                }
            }
            if let mask {
                context.opacity = 1
                context.blendMode = .sourceIn
                context.draw(Image(uiImage: mask), in: CGRect(x: 0, y: 0, width: width, height: height))
            }
        }.clipped()
    }

    // Isolate grass in the supplied art once per layout. Neither the court lines
    // nor the shadows are part of the animated texture.
    static let cache = NSCache<NSString, UIImage>()
    static func grass(_ variant: String, fraction: Double) -> UIImage? {
        let key = "\(variant)-\(Int(fraction * 10000))" as NSString
        if let result = cache.object(forKey: key) { return result }
        guard let back = UIImage(named: "wh-court-\(variant)-back")?.cgImage,
              let front = UIImage(named: "wh-court-\(variant)-front")?.cgImage else { return nil }
        let w = back.width, h = max(1, Int(Double(back.height) * fraction))
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                 space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes = cg.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: w, height: back.height)
        cg.draw(back, in: rect)
        cg.draw(front, in: rect)
        var rng = MotionSeed(value: 90321)
        for i in 0..<(w*h) {
            let p = bytes.advanced(by: i * 4)
            if (96...120).contains(p[0]), (168...192).contains(p[1]), (85...98).contains(p[2]) {
                let a = (Double(p[1]) > 180 ? 195.0 : 112.0) * (0.55 + 0.45 * rng.next())
                p[0] = UInt8(a * 0.82)
                p[1] = UInt8(a * 0.93)
                p[2] = UInt8(a * 0.48)
                p[3] = UInt8(a)
            } else { p[0] = 0; p[1] = 0; p[2] = 0; p[3] = 0 }
        }
        guard let bitmap = cg.makeImage() else { return nil }
        let result = UIImage(cgImage: bitmap)
        cache.countLimit = 6
        cache.setObject(result, forKey: key)
        return result
    }
}
