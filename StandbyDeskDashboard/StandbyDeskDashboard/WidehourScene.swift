import SwiftUI
import OSLog
import UIKit

private func ink(_ hex: Int) -> UIColor {
    UIColor(red: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

extension WidehourArtworkScene {
    var controlInk: Color { Color(uiColor: ink(inks.time)) }
}

private struct RippleSeed {
    var state: UInt32
    mutating func next() -> CGFloat {
        state = state &* 1664525 &+ 1013904223
        return CGFloat(state) / 4294967296
    }
}

/// Slot origins depend on the viewport and the number of hour digits only.
/// Optical offsets (notably the narrow 1) stay inside the assigned slot.
struct ClockSlots: Equatable {
    let width: CGFloat
    let height: CGFloat
    let gap: CGFloat
    let hourCenter: CGPoint
    let minuteCenter: CGPoint
    let separator: CGPoint?
    var top: CGFloat { hourCenter.y - height / 2 }

    init(size: CGSize, scale: CGFloat, hourLength: Int) {
        let w = size.width, h = size.height
        let tall = h > 1.18 * w
        let s = min(w / 940, h / 440)
        let line = (h * (tall ? 0.697 : 0.674) * scale).rounded() / scale
        width = tall ? min(w * 0.355, h * 0.196) : s * 157
        height = tall ? min(w * 0.505, h * 0.246) : s * 210
        gap = width * (tall ? 0.081 : 0.073)
        if tall {
            hourCenter = CGPoint(x: w / 2, y: line - 1.605 * height)
            minuteCenter = CGPoint(x: w / 2, y: line - 0.55 * height)
            separator = nil
        } else {
            let r = 2 * width + gap
            let l = hourLength == 1 ? width : r
            let x = w / 2 + (l - r) / 2
            let y = line - height * 0.541
            hourCenter = CGPoint(x: x - width * 0.275 - l / 2, y: y)
            minuteCenter = CGPoint(x: x + width * 0.275 + r / 2, y: y)
            separator = CGPoint(x: x, y: y)
        }
    }
}

// Match the underlying stripe or night sky directly under small type. Keep the
// transition outside the glyph bounds, including when the clock is scaled.
private struct IllustratedTextBacking: View {
    let pitch: Bool
    var body: some View {
        Color(uiColor: ink(pitch ? 0x03232F : 0x005438))
            .padding(.horizontal, -18)
            .padding(.vertical, -12)
            .blur(radius: 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct WidehourScene: View {
    let configuration: DeskScreenConfiguration
    let date: Date
    var focus: PomodoroWidgetState? = nil
    var detail: String? = nil
    var hideHeader = false
    let controlHeight: CGFloat
    init(configuration: DeskScreenConfiguration, date: Date, focus: PomodoroWidgetState? = nil,
         detail: String? = nil, hideHeader: Bool = false, controlHeight: CGFloat = 0) {
        self.configuration = configuration
        self.focus = focus
        self.detail = detail
        self.hideHeader = hideHeader
        self.controlHeight = controlHeight
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-UITestSession"),
           ProcessInfo.processInfo.environment["ControlStudy"] == "1" {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = configuration.resolvedTimeZone
            self.date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 20, minute: 34)) ?? date
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-UITestSession"),
           ProcessInfo.processInfo.environment["WidehourSceneProof"] == "1", let scene = configuration.artwork {
            let proof: (Int, Int) = switch scene {
            case .night: (17, 51)
            case .alpine: (10, 24)
            case .court: (15, 38)
            case .vinyl: (21, 22)
            case .pitch: (10, 34)
            }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = configuration.resolvedTimeZone
            self.date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: proof.0, minute: proof.1)) ?? date
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-UITestSession"),
           ProcessInfo.processInfo.environment["WidehourReference"] == "1" {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = configuration.resolvedTimeZone
            self.date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 10, minute: 21)) ?? date
            return
        }
        #endif
        self.date = date
    }

    @Environment(\.ambientPhase) private var motion
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var textSize
    private var look: WidehourLook { configuration.look ?? .cobalt }
    private var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = configuration.resolvedTimeZone
        return calendar
    }
    private var hour: Int { calendar.component(.hour, from: date) }
    private var minute: Int { calendar.component(.minute, from: date) }
    private var remaining: Int? { focus?.resolvedRemainingSeconds(at: date) }
    private var left: String {
        if let remaining { return String(format: "%02d", remaining / 60) }
        return configuration.uses24Hours ? String(format: "%02d", hour) : String((hour + 11) % 12 + 1)
    }
    private var right: String { String(format: "%02d", remaining.map { $0 % 60 } ?? minute) }

    static func ferryFraction(hour: Int, minute: Int) -> Double {
        0.115 + 0.77 * Double(hour.isMultiple(of: 2) ? minute : 60 - minute) / 60
    }

    private var period: String {
        guard !configuration.uses24Hours && focus == nil else { return "" }
        let formatter = DateFormatter()
        return hour < 12 ? formatter.amSymbol : formatter.pmSymbol
    }

    private var day: String {
        if let detail { return detail }
        guard configuration.showsDate else { return "" }
        let fmt = DateFormatter()
        fmt.timeZone = configuration.resolvedTimeZone
        fmt.setLocalizedDateFormatFromTemplate(textSize.isAccessibilitySize ? "MMMd" : "EEEMMMd")
        return fmt.string(from: date).replacingOccurrences(of: ",", with: "").uppercased()
    }

    private var auxiliary: String {
        var values = [period]
        if configuration.showsSeconds && focus == nil {
            values.insert(String(format: ":%02d", calendar.component(.second, from: date)), at: 0)
        }
        return values.filter { !$0.isEmpty }.joined(separator: "  ")
    }

    private var spoken: String {
        if let focus, let remaining {
            return "\(focus.phase.title), round \(round) of \(focus.focusSessionsBeforeLongBreak), \(focus.status.rawValue), \(remaining / 60) minutes \(remaining % 60) seconds"
        }
        let formatter = DateFormatter()
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.dateFormat = (configuration.uses24Hours ? "HH:mm" : "h:mm") + (configuration.showsSeconds ? ":ss" : "") + (configuration.uses24Hours ? "" : " a")
        return [formatter.string(from: date), day, configuration.showsCaption ? configuration.caption : ""]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var round: Int {
        guard let focus else { return 1 }
        return focus.phase == .work ? focus.focusRoundInCycle + 1 :
            max(1, (focus.completedFocusSessions - 1) % focus.focusSessionsBeforeLongBreak + 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let portrait = size.height > size.width * 1.18
            ZStack {
                if size.width > 0 && size.height > 0 {
                    switch look.face {
                    case 1: plates(size, portrait)
                    case 2: wheel(size, portrait)
                    default: crossing(size, portrait)
                    }
                    if configuration.showsCaption && !configuration.caption.isEmpty && focus == nil {
                        Text(configuration.caption).font(.footnote.weight(.medium)).lineLimit(1)
                            .padding(.horizontal).background(.black.opacity(0.65), in: Capsule())
                            .position(x: size.width / 2, y: size.height * 0.78)
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private static let seaColors = [
        [0xDAF2FF,0x9FC9FF,0x041134,0x3677EF,0x87CEFF,0xCCE9FF,0xFFE69A,0x02091E],
        [0xFFD5AC,0xFFA879,0x2D1018,0xFB502B,0xFF8B45,0xFFE3AE,0xFFEBBF,0x160910],
        [0x142C38,0x213640,0x94B4B9,0x6F959E,0xDDF8EE,0x10293A,0xF8FFE8,0x102735],
        [0xBA472E,0xAE472E,0x000000,0x581D12,0xAC3C19,0xAD4324,0xE86D36,0x070101]
    ]
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 40 * 1024 * 1024
        return cache
    }()

    @ViewBuilder
    private func crossing(_ size: CGSize, _ portrait: Bool) -> some View {
        let w = size.width, h = size.height
        let line = (h * (portrait ? 0.697 : 0.674) * scale).rounded() / scale
        let s = portrait ? w / 420 : min(w / 940, h / 440)
        let height = min(w * 0.505, h * 0.246)
        let y = portrait ? line - height * 2.105 - h * 0.054 : max(h * 0.077, (line - s * 227) * 0.473)
        let colors = Self.seaColors[look.palette]
        let artwork = configuration.artwork
        let header = artwork?.inks.header ?? colors[1]
        let primary = artwork?.inks.time ?? colors[0]
        let sub = artwork == .court ? Color.white : Color(uiColor: ink(contrast == .increased ? primary : header))
        let reinforced = artwork == .court || artwork == .pitch
        let headerScale = reinforced ? max(s, 1) : s
        // Keep the softened backing clear of the live ink, even at AX5.
        let headerHeight = reinforced ? max(0, slots(for: size, pixelScale: scale).top - 1) : h
        let still = paintedFace(size, portrait, line, s)
        let face = ZStack(alignment: .top) {
            // Landscape controls and date share the same strip. Put their backing
            // below both, outside the buttons' hit and accessibility hierarchies.
            if reinforced && controlHeight > 0 {
                IllustratedTextBacking(pitch: artwork == .pitch)
                    .frame(width: w, height: controlHeight)
                    .frame(height: headerHeight, alignment: .top)
                    .clipped()
            }
            Image(uiImage: still)
                .resizable().frame(width: w, height: h)
            if artwork == nil && motion != .off && focus == nil {
                FerryWake(still: still, size: size, line: line, scale: s, hour: hour, minute: minute,
                          palette: look.palette, inks: colors.map { Color(uiColor: ink($0)) })
            }
            if !hideHeader {
                HStack(spacing: 9) {
                    if let focus {
                        Text("\(focus.phase.title.uppercased())  \(round) OF \(focus.focusSessionsBeforeLongBreak)  /")
                        Text(focus.status.rawValue.uppercased()).foregroundStyle(artwork == nil ? HorizonPalette.amber : sub)
                    } else {
                        if !day.isEmpty { Text(day).lineLimit(1).truncationMode(.tail) }
                        if !auxiliary.isEmpty {
                            Text((day.isEmpty ? "" : " /  ") + auxiliary).layoutPriority(1)
                        }
                    }
                }
                .font(.system(portrait ? .subheadline : .body, design: .monospaced, weight: reinforced ? .bold : .medium))
                .tracking(textSize.isAccessibilitySize ? 0 : 1.4).foregroundStyle(sub)
                .lineLimit(1).minimumScaleFactor(0.45)
                .background { if reinforced { IllustratedTextBacking(pitch: artwork == .pitch) } }
                .frame(width: w * (portrait ? 0.9 : 0.56) / headerScale)
                .scaleEffect(headerScale)
                .position(x: w / 2, y: y)
                .frame(width: w, height: headerHeight)
                .clipped()
            }
        }
        if let artwork {
            WidehourArtwork(scene: artwork, hour24: hour, minute: minute) { face }
        } else {
            face
        }
    }

    func slots(for size: CGSize, pixelScale: CGFloat) -> ClockSlots {
        ClockSlots(size: size, scale: pixelScale, hourLength: left.count)
    }

    private func paintedFace(_ size: CGSize, _ portrait: Bool, _ line: CGFloat, _ s: CGFloat) -> UIImage {
        let w = size.width, h = size.height
        // Keep display protection independent of glyph position. Alternate the ink
        // intensity hourly on large faces instead of shifting the entire clock.
        let soften = configuration.burnInProtectionEnabled && w >= 290 && hour.isMultiple(of: 2)
        let artwork = configuration.artwork
        let sourceID = artwork?.rawValue ?? look.rawValue
        let key = "\(Locale.autoupdatingCurrent.identifier)-\(sourceID)-\(w)-\(h)-\(scale)-\(hour)-\(minute)-\(left):\(right)-\(focus != nil)-\(soften)" as NSString
        if let image = Self.cache.object(forKey: key) { return image }
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-WidehourProfile") {
            Logger(subsystem: "Widehour.Trial", category: "Renderer").notice("CLOCK_RASTER")
        }
        #endif
        let colors = Self.seaColors[look.palette].map(ink)
        let timeInk = artwork.map { ink($0.inks.time) } ?? colors[0]
        let focusInk = artwork.map { ink($0.inks.seconds) } ?? colors[6]
        let name = ["Cobalt","Ember","Fog","Night"][look.palette]
        let layer = name + (portrait ? "-Portrait-" : "-Landscape-")
        let rect = CGRect(origin: .zero, size: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = artwork == nil
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let source = renderer.image { context in
            if artwork == nil { UIImage(named: layer + "sky")?.draw(in: rect) }
            let cg = context.cgContext
            let slots = self.slots(for: size, pixelScale: scale)
            let width = slots.width, height = slots.height, gap = slots.gap
            cg.saveGState()
            if soften { cg.setAlpha(0.96) }
            func pair(_ digits: String, x: CGFloat, y: CGFloat, color: UIColor) {
                let n = CGFloat(digits.count)
                let slot = width * min(1, 2 / n)
                cg.setFillColor(color.cgColor)
                for (i, value) in digits.compactMap(\.wholeNumberValue).enumerated() {
                    let shift: CGFloat = value == 1 && n == 2 ? (i == 0 ? 0.06 : -0.08) : 0
                    let dx = (CGFloat(i) - (n - 1) / 2) * (slot + gap) + shift * slot
                    let bounds = CGRect(x: x + dx - slot / 2, y: y - height / 2, width: slot, height: height)
                    if Self.nativeDigits {
                        let glyph = String(format: "%d", locale: Locale.autoupdatingCurrent, value) as NSString
                        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 100, weight: .heavy), .foregroundColor: color]
                        let unit = glyph.size(withAttributes: attrs)
                        cg.saveGState()
                        cg.translateBy(x: bounds.minX, y: bounds.minY)
                        cg.scaleBy(x: slot / unit.width, y: height / unit.height)
                        glyph.draw(at: .zero, withAttributes: attrs)
                        cg.restoreGState()
                    } else {
                        cg.addPath(WidehourNumeral(value: value).path(in: bounds).cgPath)
                        cg.fillPath(using: .evenOdd)
                    }
                }
            }
            let minuteInk = focus == nil ? timeInk : focusInk
            pair(left, x: slots.hourCenter.x, y: slots.hourCenter.y, color: timeInk)
            pair(right, x: slots.minuteCenter.x, y: slots.minuteCenter.y, color: minuteInk)
            if let separator = slots.separator {
                let colon = separator.x, cy = separator.y
                cg.setFillColor(timeInk.cgColor)
                let radius = width * 0.081
                for sign: CGFloat in [-1, 1] {
                    cg.fillEllipse(in: CGRect(x: colon - radius, y: cy + sign * height * 0.193 - radius,
                                              width: radius * 2, height: radius * 2))
                }
            }
            cg.restoreGState()
            if artwork == nil { UIImage(named: layer + "ridge")?.draw(in: rect) }
        }
        // Artwork textures stay in SwiftUI. Only Crossing needs a water pass.
        if artwork != nil {
            Self.cache.setObject(source, forKey: key, cost: Int(w * h * scale * scale * 4))
            return source
        }
        let image = renderer.image { context in
            source.draw(in: rect)
            let cg = context.cgContext
            let water = h - line
            func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: UIColor, _ alpha: CGFloat) {
                cg.setFillColor(color.cgColor)
                cg.setAlpha(alpha)
                cg.fill(CGRect(x: x, y: y, width: width, height: height))
            }
            fill(0, line, w, water, colors[2], 1)
            var random = RippleSeed(state: 107)
            var y: CGFloat = 0
            while y < water {
                let f = y / water
                let thickness = (0.65 + pow(random.next(), 2) * (2 + 5 * f)) * s
                let from = line - y * (portrait ? 0.83 : 1.32) - thickness * 1.3
                let jitter = random.next() - 0.5 + sin(y * 0.27 / s) * 0.31 + cos(y * 0.098 / s) * 0.61
                let alpha = pow(1 - f, 1.45) * (0.54 + random.next() * 0.42)
                if from > 0 {
                    cg.saveGState()
                    cg.clip(to: CGRect(x: 0, y: line + y, width: w, height: thickness))
                    source.draw(in: CGRect(x: jitter * s * (2 + 30 * f), y: line + y - from / 1.27,
                                           width: w, height: h / 1.27), blendMode: .normal, alpha: alpha)
                    cg.restoreGState()
                }
                y += thickness + (0.06 + f * random.next() * 3.6) * s
            }
            for _ in 0..<min(3200, Int(1640 * w / 960 / s)) {
                let f = pow(random.next(), 1.5), x = random.next() * w, tone = random.next()
                let opacity = (0.26 + random.next() * 0.7) * (1 - 0.8 * f)
                let length = (1 + pow(random.next(), 3) * (25 + 80 * f)) * s
                let thick = (0.31 + random.next() * (0.55 + f * 2)) * s
                fill(x, line + f * water, length, thick, colors[tone < 0.6 ? 2 : tone < 0.91 ? 3 : tone < 0.985 ? 4 : 5], opacity)
            }
            let boat = s * (portrait ? 0.455 : 0.61)
            cg.saveGState()
            cg.translateBy(x: w * Self.ferryFraction(hour: hour, minute: minute), y: line + water * (portrait ? 0.195 : 0.256))
            cg.scaleBy(x: hour.isMultiple(of: 2) ? boat : -boat, y: boat)
            var wake = RippleSeed(state: 126)
            for _ in 0..<78 {
                let a = wake.next()
                fill(-64 - 96 * a, a * (wake.next() - 0.36) * 11, 1 + pow(wake.next(), 3) * 24, 0.78, colors[4], 0.21 + wake.next() * 0.58)
            }
            for i in 0..<140 {
                let u = wake.next()
                fill((wake.next() - 0.5) * 98, 1 + u * 27, 1 + wake.next() * 9, 0.4 + wake.next(), colors[i % 4 == 0 ? 6 : 7], 0.7 * (1 - u))
            }
            cg.setAlpha(1)
            UIImage(named: name + "-Ferry")?.draw(in: CGRect(x: -55, y: -33.75, width: 110, height: 37))
            cg.restoreGState()
            cg.setAlpha(1)
            UIImage(named: layer + "bank")?.draw(in: rect)
        }
        Self.cache.setObject(image, forKey: key, cost: Int(w * h * scale * scale * 4))
        return image
    }

    private nonisolated static var nativeDigits: Bool {
        String(format: "%d", locale: Locale.autoupdatingCurrent, 1) != "1"
    }

    @ViewBuilder
    private func pair(_ string: String, width: CGFloat, height: CGFloat, gap: CGFloat, color: Color) -> some View {
        if Self.nativeDigits {
            Text(String(format: "%0*d", locale: Locale.autoupdatingCurrent, string.count, Int(string) ?? 0))
                .font(.system(size: height, weight: .heavy)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.1).frame(width: width * 2 + gap, height: height)
        } else {
            HStack(spacing: gap) {
                ForEach(Array(string.enumerated()), id: \.offset) { index, ch in
                    WidehourNumeral(value: ch.wholeNumberValue ?? 0)
                        .fill(color, style: FillStyle(eoFill: true))
                        .frame(width: width, height: height)
                        .offset(x: ch == "1" && string.count == 2 ? width * (index == 0 ? 0.06 : -0.08) : 0)
                }
            }
        }
    }

    private func plates(_ size: CGSize, _ portrait: Bool) -> some View {
        let values = [
            [0x080A0F,0x1F2329,0x292D33,0xE9EAE3,0xFF602E,0xEAEAE3],
            [0x11110F,0xEBE4D5,0xF7F1E4,0x161713,0x161713,0xF6F2E7],
            [0x070C10,0x153147,0x19384E,0x79EDFF,0x79EDFF,0xBDF8FF],
            [0x010101,0x160D0D,0x20100F,0xC3533A,0xC3533A,0xC3533A]
        ][look.palette].map { Color(uiColor: ink($0)) }
        let k = portrait ? min(size.width / 430, size.height / 830) : min(size.width / 955, size.height / 440)
        let w = (portrait ? 384 : 400) * k, h = (portrait ? 239 : 277) * k
        let layout = portrait ? AnyLayout(VStackLayout(spacing: 12 * k)) : AnyLayout(HStackLayout(spacing: 12 * k))
        func plate(_ number: String, _ color: Color) -> some View {
            ZStack {
                WidehourHinge(number: number, motion: !reduceMotion, height: h) { digits in
                    ZStack {
                        VStack(spacing: 0) { values[1]; values[2] }
                        pair(digits, width: w * 0.395, height: h * 0.79, gap: w * 0.026, color: color)
                    }
                }
                values[0].frame(height: 4 * k)
                HStack {
                    ForEach(0..<2) { i in
                        if i == 1 { Spacer() }
                        RoundedRectangle(cornerRadius: k).fill(.gray.gradient).frame(width: 6 * k, height: 17 * k)
                    }
                }.padding(.horizontal, 9 * k)
            }
            .frame(width: w, height: h)
            .clipShape(.rect(cornerRadius: 15 * k))
            .overlay { RoundedRectangle(cornerRadius: 15 * k).strokeBorder(.white.opacity(0.12), lineWidth: k) }
        }
        return ZStack {
            values[0]
            layout { plate(left, values[3]); plate(right, values[4]) }
                .overlay(alignment: .top) {
                    if !hideHeader {
                        HStack { Text(day); Spacer(); Text(auxiliary) }
                            .font(.system(.body, design: .monospaced)).tracking(2)
                            .frame(width: (portrait ? 384 : 812))
                            .scaleEffect(k)
                            .foregroundStyle(values[5]).offset(y: -33 * k - 10)
                    }
                }
        }
    }

    private func wheel(_ size: CGSize, _ portrait: Bool) -> some View {
        let colors = [
            [0x080F16,0xF5F7F8,0xA2F474,0x3D5651,0x1A2A2E],
            [0x16090B,0xFFE8D7,0xFF6841,0x733425,0x41211E],
            [0x001644,0xF3F8FF,0x82EBFF,0x365899,0x102F67],
            [0x020202,0xC2543C,0xC2543C,0x542118,0x301310]
        ][look.palette].map { Color(uiColor: ink($0)) }
        let k = min(size.width / 920, size.height / 408)
        let w = k * (portrait ? 162 : 148), h = k * (portrait ? 264 : 214)
        let x = k * (portrait ? 207 : 196)
        let n = portrait ? 3 : 1
        let indices = (-n...n).map { (minute + 60 + $0) % 60 }
        return ZStack {
            colors[0]
            pair(left, width: w, height: h, gap: 15 * k, color: colors[1]).offset(x: -x)
            ForEach([-1, 1], id: \.self) { sign in
                Circle().fill(colors[1]).frame(width: 20 * k, height: 20 * k).offset(y: CGFloat(sign) * h * 0.19)
            }
            ZStack {
                ForEach(indices, id: \.self) { index in
                    let offset = ((index - minute + 90) % 60) - 30
                    let rank = abs(offset)
                    let y = [0.0, 0.985, 1.745, 2.261][rank] * CGFloat(offset.signum())
                    let factor = [1.0, 0.738, 0.482, 0.246][rank]
                    pair(String(format: "%02d", index), width: w, height: h * factor, gap: k * 15,
                         color: colors[rank == 0 ? 2 : rank == 1 ? 3 : 4])
                        .offset(x: x, y: y * h)
                }
            }
            .animation(reduceMotion || minute == 0 ? nil : .easeInOut(duration: 0.3), value: minute)
            if !hideHeader {
                Group {
                    Text(auxiliary).scaleEffect(k).offset(y: -h * 0.683)
                    Text(day).scaleEffect(k).offset(y: h * 0.678)
                }
                .font(.system(portrait ? .title : .body, design: .monospaced))
                .fixedSize()
                .tracking(1.7).foregroundStyle(colors[1]).offset(x: -x)
            }
            Canvas { ctx, bounds in
                let edge = bounds.width / 2 + x + w + k * 65
                for tick in (-n * 12)...(n * 12) {
                    let y = bounds.height / 2 + CGFloat(tick) * h / 11
                    if tick == 0 {
                        var triangle = Path()
                        triangle.move(to: CGPoint(x: edge - 29 * k, y: y))
                        triangle.addLine(to: CGPoint(x: edge, y: y + 13 * k))
                        triangle.addLine(to: CGPoint(x: edge, y: y - 13 * k))
                        ctx.fill(triangle, with: .color(colors[2]))
                    } else {
                        let length = k * (tick % 11 == 0 ? 27 : tick % 5 == 0 ? 15 : 8)
                        ctx.fill(Path(CGRect(x: edge - length, y: y, width: length, height: 1.8 * k)),
                                 with: .color(colors[abs(tick) < 11 ? 3 : 4]))
                    }
                }
            }
        }
    }
}

private struct WidehourHinge<Plate: View>: View {
    let number: String
    let motion: Bool
    let height: CGFloat
    @ViewBuilder let plate: (String) -> Plate
    @State private var previous: String?
    @State private var angle = 0.0

    var body: some View {
        ZStack {
            plate(number)
            if let previous, motion {
                half(previous, top: false).offset(y: height / 4)
                half(previous, top: true)
                    .rotation3DEffect(.degrees(-min(90, angle)), axis: (1, 0, 0), anchor: .bottom)
                    .offset(y: -height / 4)
                half(number, top: false)
                    .rotation3DEffect(.degrees(max(0, 180 - angle)), axis: (1, 0, 0), anchor: .top)
                    .offset(y: height / 4)
            }
        }
        .onChange(of: number) { old, _ in
            guard motion else { return }
            previous = old
            angle = 0
        }
        .task(id: number) {
            guard previous != nil else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.17)) { angle = 90 }
            do { try await Task.sleep(for: .milliseconds(170)) } catch { return }
            withAnimation(.easeOut(duration: 0.21)) { angle = 180 }
            do { try await Task.sleep(for: .milliseconds(210)) } catch { return }
            previous = nil
        }
    }

    private func half(_ digits: String, top: Bool) -> some View {
        plate(digits).frame(height: height)
            .frame(height: height / 2, alignment: top ? .top : .bottom)
            .clipped()

    }
}
