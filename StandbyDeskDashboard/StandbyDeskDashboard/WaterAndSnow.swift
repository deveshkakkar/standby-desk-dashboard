import SwiftUI

/// The ferry is painted into the minute image. Sample its actual reflected
/// numerals in a small region aft of the hull and cut the bank back out.
struct FerryWake: View {
    let still: UIImage
    let size: CGSize
    let line, scale: CGFloat
    let hour, minute, palette: Int
    let inks: [Color]

    private struct Ripple {
        let rate, width, depth, jitter, phase, rise, length, thickness: Double
        let near: Bool
        let ink: Int
    }

    private static let ripples: [Ripple] = {
        var seed = MotionSeed(value: 823)
        return (0..<105).map { i in
            let near = i < 60
            return Ripple(rate: (near ? 4.8 : 9.3) + seed.next() * (near ? 2.7 : 3.8),
                          width: 5 + pow(seed.next(), 1.7) * (near ? 22 : 48),
                          depth: seed.next(), jitter: seed.next(), phase: seed.next(),
                          rise: (near ? 4 : 10) + seed.next() * (near ? 22 : 111),
                          length: (near ? 55 : 110) + seed.next() * (near ? 124 : 183),
                          thickness: 0.83 + seed.next() * (near ? 1.2 : 2.3), near: near,
                          ink: i.isMultiple(of: 5) ? 2 : i.isMultiple(of: 7) ? 0 : i.isMultiple(of: 3) ? 5 : 4)
        }
    }()

    var body: some View {
        let tall = size.height > size.width * 1.18
        let k = scale * (tall ? 0.455 : 0.61)
        let d: CGFloat = hour.isMultiple(of: 2) ? 1 : -1
        let stern = size.width * WidehourScene.ferryFraction(hour: hour, minute: minute) - 44 * d * k
        let top = line + (size.height - line) * (tall ? 0.195 : 0.256)
        let x = max(0, stern - (d > 0 ? 375 : 60) * k)
        let y = top + 3.3 * k
        let width = min(size.width, stern + (d > 0 ? 60 : 375) * k) - x
        let height = min(size.height - y, 143 * k)
        let bank = ["Cobalt", "Ember", "Fog", "Night"][palette] + (tall ? "-Portrait-bank" : "-Landscape-bank")
        AmbientCanvas { context, seconds in
            let image = context.resolve(Image(uiImage: still))
            context.translateBy(x: -x, y: -y)
            for wave in Self.ripples {
                let age = (seconds / wave.rate + wave.phase).truncatingRemainder(dividingBy: 1)
                let fade = min(1, age * 8, (1 - age) * 2.1)
                let rise = 3 * (0.4 + 0.6 * wave.depth) + wave.rise * pow(age, 1.22) + 4 * wave.jitter
                let distance = (age - 0.035) * wave.length + 17 * (wave.jitter - 0.45) - 9
                let px = stern - d * k * (distance + 6 * sin(age * 8 + wave.depth * 12))
                let length = k * wave.width * (0.7 + 1.08 * age)
                let rect = CGRect(x: px - length / 2, y: top + k * rise, width: length, height: k * wave.thickness * 1.44)
                guard rect.maxX > x, rect.minX < x + width else { continue }
                let dx = d * k * (2.1 + 8 * age + 4 * sin(seconds * 0.94 + wave.depth * 6))
                let dy = (wave.jitter - 0.5) * 7 * k
                var band = context
                band.clip(to: Path(rect))
                band.opacity = fade * (wave.near ? 0.64 : 0.71)
                band.draw(image, in: CGRect(origin: CGPoint(x: -dx, y: -dy), size: size))
                band.opacity = fade * (wave.near ? 0.52 : 0.27) * (0.41 + wave.jitter * 0.9)
                band.fill(Path(CGRect(x: rect.minX, y: rect.minY, width: length, height: rect.height * 0.48)),
                          with: .color(inks[wave.ink]))
            }
            context.blendMode = .destinationOut
            context.draw(Image(decorative: bank), in: CGRect(origin: .zero, size: size))
        }
        .frame(width: width, height: height)
        .clipped()
        .position(x: x + width / 2, y: y + height / 2)
    }
}

struct AlpineSnow: View {
    let size: CGSize

    private struct Flake {
        let lane: Int
        let u, v, depth, offset, scale, speed, jitter, period: Double
    }

    private static let flakes: [Flake] = {
        var rng = MotionSeed(value: 58391)
        return (0..<140).map { i in
            let lane = i < 39 ? 0 : i < 69 ? 1 : i < 93 ? 2 : i < 122 ? 3 : 4
            let u = rng.next(), v = rng.next(), z = rng.next(), t = rng.next()
            let s = rng.next(), r = rng.next(), j = rng.next()
            let pack = Double((i - 122) / 6)
            return Flake(lane: lane, u: u, v: v, depth: z,
                         offset: lane == 4 ? 0.39 + pack * 0.315 + 0.16 * (t - 0.5) : t,
                         scale: s, speed: r, jitter: j,
                         period: lane == 4 ? 9.5 + pack * 1.8 : (lane == 3 ? 10 : 6.7) + 5.6 * r)
        }
    }()

    var body: some View {
        let height = size.height * 0.30
        let k = min(size.width, size.height) / 400
        let tall = size.height > 1.18 * size.width
        let ridges: [(Double, Double)] = tall ? [(0.045,0.36),(0.24,0.29),(0.59,0.43)] : [(0.055,0.22),(0.34,0.19),(0.66,0.31)]
        AmbientCanvas { context, time in
            for f in Self.flakes {
                let p = (time / f.period + f.offset).truncatingRemainder(dividingBy: 1)
                let phi = 2 * Double.pi * (p + f.jitter)
                let wind = 0.63 * time + 1.66 * Double(f.lane) + 1.18 * f.u + 0.55 * sin(time * 0.43)
                let gust = 0.605 + 0.395 * sin(wind)
                let drift = 0.016 * sin(phi * 1.25) + 0.009 * sin(phi * 2.38)
                let x, y, radius, opacity, angle: Double
                if f.lane == 4 {
                    let q = p * 1.26
                    x = (tall ? 0.025 : 0.095) + 0.11 * f.u + (tall ? 0.48 : 0.32) * q + 0.015 * sin(phi)
                    y = (tall ? 0.49 : 0.32) + 0.17 * (f.v - 0.5) + 0.63 * q + 0.06 * sin(phi * 0.67)
                    radius = 1.76 + f.scale * f.scale * 1.24
                    opacity = 0.96
                    angle = 0.47
                } else if f.lane == 3 {
                    x = -0.22 + f.u * 1.3 + p * (0.09 + 0.12 * f.v) + drift
                    y = 1.11 * p - 0.03 + 0.021 * sin(phi)
                    radius = 1.17 + f.scale * f.scale * 1.36
                    opacity = 0.72 + 0.28 * f.speed
                    angle = 0.9
                } else {
                    let (sx, sy) = ridges[f.lane]
                    let lift = sin(.pi * p)
                    let run = tall ? 0.37 + 0.28 * f.v : 0.19 + 0.17 * f.v
                    x = sx + 0.14 * f.u + run * p + drift * 0.72
                    let up = (0.105 + 0.135 * gust - 0.14 * (f.depth - 0.5)) * lift
                    y = sy + 0.22 * (f.v - 0.5) - up + (0.54 + 0.42 * f.scale) * p * p + 0.04 * sin(phi * 1.33)
                    radius = 0.73 + f.scale * f.scale * 0.95
                    opacity = 0.58 + 0.42 * gust
                    angle = 0.16
                }
                let fade = min(1, p * 9, (1 - p) * 7, y * 13, (1.05 - y) * 13)
                guard fade > 0, x > -0.01, x < 1.01, y <= 1.01 else { continue }
                var particle = context
                particle.opacity = fade * opacity * (0.65 + 0.35 * f.depth)
                particle.translateBy(x: x * size.width, y: y * height)
                particle.rotate(by: .radians(angle + 0.63 * (p - 0.37) + 0.33 * sin(phi * 1.43)))
                let r = radius * k
                let rx = r * (f.lane == 4 ? 1.19 : f.lane == 3 ? 1.02 : 1.44)
                let tint = f.depth < 0.35 ? Color(red: 1, green: 0.87, blue: 0.64) : Color(red: 1, green: 0.985, blue: 0.875)
                particle.fill(Path(ellipseIn: CGRect(x: -rx, y: -0.71 * r, width: 2 * rx, height: 1.42 * r)), with: .color(tint))
            }
        }
        .frame(width: size.width, height: height)
        .clipped()
        .position(x: size.width / 2, y: size.height - height / 2)
    }
}
