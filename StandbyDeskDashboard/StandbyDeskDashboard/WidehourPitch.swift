import SwiftUI
import UIKit

/// The Floodlights' loose mesh is deliberately isolated from the fixed goal,
/// crowd and pitch.  Lamp order follows the native illustration: left bank,
/// then right bank, six columns by five rows.
struct PitchLamps: View {
    let variant: String
    let size: CGSize
    let count: Int

    init(variant: String, size: CGSize, count: Int) {
        self.variant = variant
        self.size = size
        self.count = min(60, max(0, count))
    }

    static func count(hour: Int, minute: Int) -> Int {
        let hour = ((hour % 24) + 24) % 24
        let minute = min(59, max(0, minute))
        return hour.isMultiple(of: 2) ? minute : 60 - minute
    }

    var body: some View {
        let portrait = variant.first == "p"
        let dx = size.width * (portrait ? 0.014 : 0.0112)
        let dy = size.height * {
            switch variant {
            case "p": 0.0065
            case "ps": 0.0079
            case "l": 0.0242
            default: 0.0200 // ls
            }
        }()
        let cx = size.width * (portrait ? 0.059 : 0.055)
        let cy = size.height * (portrait ? 0.562 : 0.244)

        Canvas { context, _ in
            for index in 0..<count {
                let j = index % 30
                let column = CGFloat(j % 6) - 2.5
                let row = CGFloat(2 - j / 6)
                let x = cx + column * dx
                let lampX = index < 30 ? x : size.width - x
                let lampY = cy + (row + 0.09 * column) * dy
                let rect = CGRect(
                    x: lampX - 1.2 * dx,
                    y: lampY - 1.2 * dy,
                    width: 2.4 * dx,
                    height: 2.4 * dy
                )
                context.draw(Image(decorative: "wh-pitch-sprite"), in: rect)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// A source-resolution crop of the rear curtain.  The baked net is separated
/// once into a clean backing and thread residuals; each gust starts from that
/// backing, so the old thread positions are cleared instead of being painted
/// over with a second ghost net.
struct PitchNet: View {
    let variant: String
    let size: CGSize

    @Environment(\.ambientPhase) private var motion
    @State private var output: NetFrame?

    var body: some View {
        ZStack {
            #if DEBUG
            if case .sample(let t) = motion {
                layer(PitchNetRaster(variant: variant).frame(at: t))
            } else {
                live
            }
            #else
            live
            #endif
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var live: some View {
        ZStack {
            Color.clear
            if let output, output.variant == variant { layer(output) }
        }
        .task(id: variant) {
            guard motion == .live else { return }
            await AmbientDriver.run { elapsed in
                let next = await NetRenderer.shared.render(variant: variant, elapsed: elapsed)
                if !Task.isCancelled { output = next }
            }
        }
    }

    @ViewBuilder private func layer(_ frame: NetFrame) -> some View {
        if let image = frame.image {
            Image(uiImage: image).resizable()
                .frame(width: frame.crop.width * size.width, height: frame.crop.height * size.height)
                .position(x: frame.crop.midX * size.width, y: frame.crop.midY * size.height)
        }
    }
}

private struct NetFrame: Sendable {
    let variant: String
    let crop: CGRect
    let image: UIImage?
}

// The clock never waits for the mesh on the main thread. The driver awaits
// one crop before requesting the next, so a slow device cannot queue frames.
private actor NetRenderer {
    static let shared = NetRenderer()
    private var cache: [String: PitchNetRaster] = [:]

    func render(variant: String, elapsed: Double) -> NetFrame? {
        guard !Task.isCancelled else { return nil }
        let raster = cache[variant] ?? PitchNetRaster(variant: variant)
        cache[variant] = raster
        guard !Task.isCancelled else { return nil }
        return raster.frame(at: elapsed)
    }
}

private final class PitchNetRaster {
    private struct Pixel { var r: UInt8; var g: UInt8; var b: UInt8; var a: UInt8 }
    private let variant: String
    func frame(at elapsed: Double) -> NetFrame {
        NetFrame(variant: variant, crop: crop, image: image(at: elapsed))
    }

    private let width: Int
    private let height: Int
    let crop: CGRect
    private let clean: [SIMD4<Float>]
    private let strands: [SIMD4<Float>]
    private let sx, sy: Float
    private let bend: [Float]
    private let tilt: [Float]

    init(variant: String) {
        self.variant = variant
        let portrait = variant.first == "p"
        let sourceName = "wh-pitch-\(variant)-back"
        let source = UIImage(named: sourceName)?.cgImage
        let sourceWidth = source?.width ?? (portrait ? 1064 : 2304)
        let sourceHeight = source?.height ?? (portrait ? 2304 : 1064)
        let sx = CGFloat(sourceWidth) / CGFloat(portrait ? 1064 : 2304)
        let sy = CGFloat(sourceHeight) / CGFloat(portrait ? 2304 : 1064)
        let px = portrait ? 330 : 441
        let py = portrait ? 1814 : 840
        let right = portrait ? 691 : 783
        let bottom = portrait ? 2053 : 987
        self.sx = Float(sx)
        self.sy = Float(sy)
        let crop = CGRect(x: CGFloat(px) * sx, y: CGFloat(py) * sy,
                          width: CGFloat(right - px) * sx, height: CGFloat(bottom - py) * sy).integral
        self.crop = CGRect(x: crop.minX / CGFloat(sourceWidth), y: crop.minY / CGFloat(sourceHeight),
                           width: crop.width / CGFloat(sourceWidth), height: crop.height / CGFloat(sourceHeight))
        let cropWidth = max(1, Int(crop.width))
        let cropHeight = max(1, Int(crop.height))
        let pixels = Self.pixels(from: source?.cropping(to: crop), width: cropWidth, height: cropHeight)
        width = cropWidth; height = cropHeight

        var backing = pixels.map { SIMD4<Float>(Float($0.r), Float($0.g), Float($0.b), 255) }
        var residual = Array(repeating: SIMD4<Float>.zero, count: backing.count)
        let ray: [(Int, Int)] = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (-1, 1), (1, -1)]
        let span = Int(ceil(5 * max(sx, sy))) + 2
        for y in 0..<height { for x in 0..<width {
            let i = y * width + x; let p = pixels[i]
            let thread = min(Float(p.r) * 0.75, min(Float(p.g) * 0.82, Float(p.b) + 7))
            guard thread >= 38 else { continue }
            var sum = SIMD3<Float>(repeating: 0); var total: Float = 0
            for (dx, dy) in ray {
                for k in 1...span {
                    let xx = x + k * dx, yy = y + k * dy
                    guard xx >= 0, xx < width, yy >= 0, yy < height else { break }
                    let q = pixels[yy * width + xx]
                    let qThread = min(Float(q.r) * 0.75, min(Float(q.g) * 0.82, Float(q.b) + 7))
                    if qThread > 36 { continue }
                    let weight = 1 / Float(k * k); total += weight
                    sum += SIMD3(Float(q.r), Float(q.g), Float(q.b)) * weight
                    break
                }
            }
            guard total > 0 else { continue }
            let under = sum / total
            let shade = max(0, 1 - max(0, Float(p.r) - Float(p.b) - 67) / 65)
            // Dark crowd and saturated flags stay on the stationary layer.
            let neutral = min(1, max(0, (Float(p.b) - 23) / 30))
            let weight = min(1, max(0, (thread - 34) / 12)) * shade * neutral
            let green = (Float(p.g) - under.y) / max(70, 228 - under.y)
            let blue = (Float(p.b) - under.z) / max(70, 182 - under.z)
            let coverage = weight * max(0, min(1, green * 0.55 + blue * 0.45))
            let pigment = backing[i]
            backing[i] += (SIMD4<Float>(under, 255) - pigment) * weight
            residual[i] = pigment - backing[i] * (1 - coverage)
            residual[i].w = coverage
        }}
        clean = backing
        strands = residual
        var bends = Array(repeating: Float(0), count: backing.count)
        var tilts = bends
        let netLength = Float(right - px)
        for y in 1..<(height - 1) { for x in 1..<(width - 1) {
            let tx = Float(x) / Float(max(sx, 0.001))
            let ty = Float(y) / Float(max(sy, 0.001))
            let fu = tx / max(1, netLength - ty * (portrait ? 0.28 : 0.44))
            let fv = ty / max(1, Float(bottom - py) - tx * (portrait ? 0.09 : 0.051))
            guard fu > 0, fu < 1, fv > 0, fv < 1 else { continue }
            let bias = sin(.pi * fu) * sin(.pi * fv) * (0.44 + fv)
            bends[y * width + x] = bias * bias; tilts[y * width + x] = fv - 0.46
        }}
        bend = bends; tilt = tilts
    }

    func image(at elapsed: Double) -> UIImage? {
        let cycle = elapsed.truncatingRemainder(dividingBy: 29)
        var dx = Array(repeating: Float(0), count: width)
        var dy = dx
        var movement: Float = 0
        for x in 0..<width {
            let u = Float(x) / Float(width)
            var a: Float = 0; var lift: Float = 0
            for (delay, strength, rate) in [(0.0, 1.0, 1.03), (6.8, 0.63, 0.86), (11.5, 0.92, 1.15), (19.2, 0.60, 0.88), (23.3, 0.88, 1.0)] {
                let z = Float(((cycle + 29 - delay).truncatingRemainder(dividingBy: 29)) * rate) - u * 0.97
                guard z > 0, z < 5.25 else { continue }
                let pulse = exp(-pow(z - 1.26, 2) * 1.34) - 0.215 * exp(-pow(z - 3.02, 2) * 2.3)
                let breath = min(1, min(z * 2, 5.25 - z))
                a += Float(strength) * breath * pulse
                lift += Float(strength) * breath * (pulse * 0.58 + 0.24 * sin(z * 3.1 - u * 0.6) * exp(-pow(z - 1.46, 2)))
            }
            dx[x] = a * 13 * sx; dy[x] = lift * 11 * sy; movement += abs(dx[x]) + abs(dy[x])
        }
        guard movement > 0.01 else { return nil }
        var frame = Array(repeating: Pixel(r: 0, g: 0, b: 0, a: 0), count: clean.count)
        for i in 0..<frame.count where bend[i] > 0.00005 {
            let x = i % width, y = i / width
            let ax = Float(x) + bend[i] * dx[x]
            let ay = Float(y) + bend[i] * (dy[x] + tilt[i] * dx[x] * 0.36)
            let l = Int(ax), m = Int(ay)
            guard l >= 0, l < width - 1, m >= 0, m < height - 1 else { continue }
            let p = m * width + l, q = p + width
            let u = ax - Float(l), v = ay - Float(m)
            let first = strands[p] + (strands[p+1] - strands[p]) * u
            let second = strands[q] + (strands[q+1] - strands[q]) * u
            let boost = 1 + 0.4 * (u * (1 - u) + v * (1 - v))
            let thread = (first + (second - first) * v) * boost
            guard thread.w > 0.001 || strands[i].w > 0.001 else { continue }
            // Only replace moving texels. At rest the original art supplies every pixel.
            let opacity = min(1, (abs(ax - Float(x)) + abs(ay - Float(y))) * 3)
            let color = (clean[i] * (1 - thread.w) + thread) * opacity
            let alpha = Int(255 * opacity)
            frame[i] = Pixel(r: UInt8(clamping: min(alpha, Int(color.x.rounded()))),
                             g: UInt8(clamping: min(alpha, Int(color.y.rounded()))),
                             b: UInt8(clamping: min(alpha, Int(color.z.rounded()))), a: UInt8(alpha))
        }
        return Self.image(from: frame, width: width, height: height)
    }

    private static func pixels(from image: CGImage?, width: Int, height: Int) -> [Pixel] {
        var data = Array(repeating: Pixel(r: 0, g: 0, b: 0, a: 0), count: width * height)
        guard let image else { return data }
        data.withUnsafeMutableBytes { bytes in
            let ctx = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            ctx?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return data
    }

    private static func image(from pixels: [Pixel], width: Int, height: Int) -> UIImage? {
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image)
    }
}
