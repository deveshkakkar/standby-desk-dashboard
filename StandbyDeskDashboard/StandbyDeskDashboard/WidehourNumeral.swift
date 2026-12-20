// Reference for the hand-drawn Latin digits. No font files needed for the numbers.
// Use .fill(style, style: FillStyle(eoFill: true)) and an accessibility label
// on the complete clock. Match the JS digit() frame, centered on the target slot.
import SwiftUI

struct WidehourNumeral: Shape {
    let value: Int

    func path(in rect: CGRect) -> Path {
        guard (0...9).contains(value) else { return Path() }
        var p = Path()
        let width: CGFloat
        let left: CGFloat
        switch value {
        case 0:
            width = 64
            left = 0
            p.move(to: CGPoint(x: 32, y: 0))
            p.addCurve(to: CGPoint(x: 64, y: 33), control1: CGPoint(x: 54, y: 0), control2: CGPoint(x: 64, y: 12))
            p.addLine(to: CGPoint(x: 64, y: 67))
            p.addCurve(to: CGPoint(x: 32, y: 100), control1: CGPoint(x: 64, y: 88), control2: CGPoint(x: 54, y: 100))
            p.addCurve(to: CGPoint(x: 0, y: 67), control1: CGPoint(x: 10, y: 100), control2: CGPoint(x: 0, y: 88))
            p.addLine(to: CGPoint(x: 0, y: 33))
            p.addCurve(to: CGPoint(x: 32, y: 0), control1: CGPoint(x: 0, y: 12), control2: CGPoint(x: 10, y: 0))
            p.closeSubpath()
            p.move(to: CGPoint(x: 32, y: 16))
            p.addCurve(to: CGPoint(x: 20, y: 33), control1: CGPoint(x: 23.5, y: 16), control2: CGPoint(x: 20, y: 21.6))
            p.addLine(to: CGPoint(x: 20, y: 67))
            p.addCurve(to: CGPoint(x: 32, y: 84), control1: CGPoint(x: 20, y: 78.4), control2: CGPoint(x: 23.5, y: 84))
            p.addCurve(to: CGPoint(x: 44, y: 67), control1: CGPoint(x: 40.5, y: 84), control2: CGPoint(x: 44, y: 78.4))
            p.addLine(to: CGPoint(x: 44, y: 33))
            p.addCurve(to: CGPoint(x: 32, y: 16), control1: CGPoint(x: 44, y: 21.6), control2: CGPoint(x: 40.5, y: 16))
            p.closeSubpath()
        case 1:
            width = 42
            left = 3
            p.move(to: CGPoint(x: 3, y: 17))
            p.addLine(to: CGPoint(x: 28, y: 1))
            p.addLine(to: CGPoint(x: 45, y: 1))
            p.addLine(to: CGPoint(x: 45, y: 99))
            p.addLine(to: CGPoint(x: 24, y: 99))
            p.addLine(to: CGPoint(x: 24, y: 24))
            p.addLine(to: CGPoint(x: 3, y: 37))
            p.closeSubpath()
        case 2:
            width = 63
            left = 1
            p.move(to: CGPoint(x: 1, y: 33))
            p.addCurve(to: CGPoint(x: 32, y: 0), control1: CGPoint(x: 1, y: 12), control2: CGPoint(x: 12, y: 0))
            p.addCurve(to: CGPoint(x: 63, y: 28), control1: CGPoint(x: 52, y: 0), control2: CGPoint(x: 63, y: 11))
            p.addCurve(to: CGPoint(x: 41, y: 66), control1: CGPoint(x: 63, y: 44), control2: CGPoint(x: 54, y: 54))
            p.addLine(to: CGPoint(x: 24, y: 82))
            p.addLine(to: CGPoint(x: 64, y: 82))
            p.addLine(to: CGPoint(x: 64, y: 99))
            p.addLine(to: CGPoint(x: 1, y: 99))
            p.addLine(to: CGPoint(x: 1, y: 84))
            p.addCurve(to: CGPoint(x: 27, y: 55), control1: CGPoint(x: 7, y: 75), control2: CGPoint(x: 17, y: 65))
            p.addCurve(to: CGPoint(x: 43, y: 29), control1: CGPoint(x: 39, y: 44), control2: CGPoint(x: 43, y: 37))
            p.addCurve(to: CGPoint(x: 31.5, y: 16), control1: CGPoint(x: 43, y: 21), control2: CGPoint(x: 39, y: 16))
            p.addCurve(to: CGPoint(x: 20, y: 33), control1: CGPoint(x: 24, y: 16), control2: CGPoint(x: 20, y: 22))
            p.closeSubpath()
        case 3:
            width = 65
            left = 0
            p.move(to: CGPoint(x: 1, y: 30))
            p.addCurve(to: CGPoint(x: 32, y: 0), control1: CGPoint(x: 1, y: 11), control2: CGPoint(x: 13, y: 0))
            p.addCurve(to: CGPoint(x: 63, y: 27), control1: CGPoint(x: 52, y: 0), control2: CGPoint(x: 63, y: 11))
            p.addCurve(to: CGPoint(x: 49, y: 48), control1: CGPoint(x: 63, y: 38), control2: CGPoint(x: 58, y: 45))
            p.addCurve(to: CGPoint(x: 65, y: 71), control1: CGPoint(x: 59, y: 51), control2: CGPoint(x: 65, y: 58))
            p.addCurve(to: CGPoint(x: 32, y: 100), control1: CGPoint(x: 65, y: 89), control2: CGPoint(x: 53, y: 100))
            p.addCurve(to: CGPoint(x: 0, y: 69), control1: CGPoint(x: 12, y: 100), control2: CGPoint(x: 0, y: 89))
            p.addLine(to: CGPoint(x: 20, y: 69))
            p.addCurve(to: CGPoint(x: 32, y: 84), control1: CGPoint(x: 20, y: 79), control2: CGPoint(x: 24, y: 84))
            p.addCurve(to: CGPoint(x: 45, y: 70), control1: CGPoint(x: 41, y: 84), control2: CGPoint(x: 45, y: 78))
            p.addCurve(to: CGPoint(x: 30, y: 57), control1: CGPoint(x: 45, y: 62), control2: CGPoint(x: 40, y: 57))
            p.addLine(to: CGPoint(x: 24, y: 57))
            p.addLine(to: CGPoint(x: 24, y: 41))
            p.addLine(to: CGPoint(x: 30, y: 41))
            p.addCurve(to: CGPoint(x: 43, y: 29), control1: CGPoint(x: 38, y: 41), control2: CGPoint(x: 43, y: 36))
            p.addCurve(to: CGPoint(x: 32, y: 16), control1: CGPoint(x: 43, y: 21), control2: CGPoint(x: 39, y: 16))
            p.addCurve(to: CGPoint(x: 20, y: 30), control1: CGPoint(x: 24, y: 16), control2: CGPoint(x: 20, y: 21))
            p.closeSubpath()
        case 4:
            width = 67
            left = 0
            p.move(to: CGPoint(x: 36, y: 1))
            p.addLine(to: CGPoint(x: 58, y: 1))
            p.addLine(to: CGPoint(x: 58, y: 62))
            p.addLine(to: CGPoint(x: 67, y: 62))
            p.addLine(to: CGPoint(x: 67, y: 78))
            p.addLine(to: CGPoint(x: 58, y: 78))
            p.addLine(to: CGPoint(x: 58, y: 99))
            p.addLine(to: CGPoint(x: 39, y: 99))
            p.addLine(to: CGPoint(x: 39, y: 78))
            p.addLine(to: CGPoint(x: 0, y: 78))
            p.addLine(to: CGPoint(x: 0, y: 63))
            p.closeSubpath()
            p.move(to: CGPoint(x: 39, y: 27))
            p.addLine(to: CGPoint(x: 20, y: 62))
            p.addLine(to: CGPoint(x: 39, y: 62))
            p.closeSubpath()
        case 5:
            width = 64
            left = 0
            p.move(to: CGPoint(x: 6, y: 1))
            p.addLine(to: CGPoint(x: 60, y: 1))
            p.addLine(to: CGPoint(x: 60, y: 18))
            p.addLine(to: CGPoint(x: 22, y: 18))
            p.addLine(to: CGPoint(x: 20, y: 39))
            p.addCurve(to: CGPoint(x: 37, y: 33), control1: CGPoint(x: 24, y: 35), control2: CGPoint(x: 30, y: 33))
            p.addCurve(to: CGPoint(x: 64, y: 65), control1: CGPoint(x: 54, y: 33), control2: CGPoint(x: 64, y: 45))
            p.addCurve(to: CGPoint(x: 32, y: 100), control1: CGPoint(x: 64, y: 86), control2: CGPoint(x: 52, y: 100))
            p.addCurve(to: CGPoint(x: 0, y: 71), control1: CGPoint(x: 12, y: 100), control2: CGPoint(x: 0, y: 88))
            p.addLine(to: CGPoint(x: 20, y: 71))
            p.addCurve(to: CGPoint(x: 32, y: 84), control1: CGPoint(x: 21, y: 79), control2: CGPoint(x: 24, y: 84))
            p.addCurve(to: CGPoint(x: 44, y: 66), control1: CGPoint(x: 40, y: 84), control2: CGPoint(x: 44, y: 76))
            p.addCurve(to: CGPoint(x: 32, y: 49), control1: CGPoint(x: 44, y: 55), control2: CGPoint(x: 40, y: 49))
            p.addCurve(to: CGPoint(x: 20, y: 57), control1: CGPoint(x: 26, y: 49), control2: CGPoint(x: 22, y: 52))
            p.addLine(to: CGPoint(x: 2, y: 55))
            p.closeSubpath()
        case 6:
            width = 65
            left = 0
            p.move(to: CGPoint(x: 63, y: 27))
            p.addLine(to: CGPoint(x: 44, y: 27))
            p.addCurve(to: CGPoint(x: 33, y: 16), control1: CGPoint(x: 43, y: 20), control2: CGPoint(x: 39, y: 16))
            p.addCurve(to: CGPoint(x: 19, y: 44), control1: CGPoint(x: 23, y: 16), control2: CGPoint(x: 19, y: 24))
            p.addCurve(to: CGPoint(x: 38, y: 36), control1: CGPoint(x: 23, y: 39), control2: CGPoint(x: 29, y: 36))
            p.addCurve(to: CGPoint(x: 65, y: 67), control1: CGPoint(x: 55, y: 36), control2: CGPoint(x: 65, y: 47))
            p.addCurve(to: CGPoint(x: 33, y: 100), control1: CGPoint(x: 65, y: 87), control2: CGPoint(x: 52, y: 100))
            p.addCurve(to: CGPoint(x: 0, y: 56), control1: CGPoint(x: 12, y: 100), control2: CGPoint(x: 0, y: 86))
            p.addLine(to: CGPoint(x: 0, y: 45))
            p.addCurve(to: CGPoint(x: 33, y: 0), control1: CGPoint(x: 0, y: 16), control2: CGPoint(x: 11, y: 0))
            p.addCurve(to: CGPoint(x: 63, y: 27), control1: CGPoint(x: 51, y: 0), control2: CGPoint(x: 61, y: 10))
            p.closeSubpath()
            p.move(to: CGPoint(x: 33, y: 51))
            p.addCurve(to: CGPoint(x: 20, y: 67), control1: CGPoint(x: 24, y: 51), control2: CGPoint(x: 20, y: 57))
            p.addCurve(to: CGPoint(x: 33, y: 84), control1: CGPoint(x: 20, y: 77), control2: CGPoint(x: 24, y: 84))
            p.addCurve(to: CGPoint(x: 45, y: 67), control1: CGPoint(x: 41, y: 84), control2: CGPoint(x: 45, y: 77))
            p.addCurve(to: CGPoint(x: 33, y: 51), control1: CGPoint(x: 45, y: 57), control2: CGPoint(x: 41, y: 51))
            p.closeSubpath()
        case 7:
            width = 64
            left = 0
            p.move(to: CGPoint(x: 0, y: 1))
            p.addLine(to: CGPoint(x: 64, y: 1))
            p.addLine(to: CGPoint(x: 64, y: 17))
            p.addCurve(to: CGPoint(x: 36, y: 99), control1: CGPoint(x: 45, y: 47), control2: CGPoint(x: 37, y: 71))
            p.addLine(to: CGPoint(x: 14, y: 99))
            p.addCurve(to: CGPoint(x: 43, y: 19), control1: CGPoint(x: 16, y: 69), control2: CGPoint(x: 26, y: 42))
            p.addLine(to: CGPoint(x: 0, y: 19))
            p.closeSubpath()
        case 8:
            width = 65
            left = 0
            p.move(to: CGPoint(x: 32, y: 0))
            p.addCurve(to: CGPoint(x: 63, y: 27), control1: CGPoint(x: 52, y: 0), control2: CGPoint(x: 63, y: 11))
            p.addCurve(to: CGPoint(x: 51, y: 48), control1: CGPoint(x: 63, y: 37), control2: CGPoint(x: 58, y: 44))
            p.addCurve(to: CGPoint(x: 65, y: 72), control1: CGPoint(x: 60, y: 52), control2: CGPoint(x: 65, y: 60))
            p.addCurve(to: CGPoint(x: 32, y: 100), control1: CGPoint(x: 65, y: 90), control2: CGPoint(x: 52, y: 100))
            p.addCurve(to: CGPoint(x: 0, y: 72), control1: CGPoint(x: 12, y: 100), control2: CGPoint(x: 0, y: 90))
            p.addCurve(to: CGPoint(x: 14, y: 48), control1: CGPoint(x: 0, y: 60), control2: CGPoint(x: 5, y: 52))
            p.addCurve(to: CGPoint(x: 2, y: 27), control1: CGPoint(x: 7, y: 44), control2: CGPoint(x: 2, y: 37))
            p.addCurve(to: CGPoint(x: 32, y: 0), control1: CGPoint(x: 2, y: 11), control2: CGPoint(x: 13, y: 0))
            p.closeSubpath()
            p.move(to: CGPoint(x: 32, y: 15))
            p.addCurve(to: CGPoint(x: 21, y: 28), control1: CGPoint(x: 25, y: 15), control2: CGPoint(x: 21, y: 21))
            p.addCurve(to: CGPoint(x: 32, y: 41), control1: CGPoint(x: 21, y: 36), control2: CGPoint(x: 25, y: 41))
            p.addCurve(to: CGPoint(x: 44, y: 28), control1: CGPoint(x: 40, y: 41), control2: CGPoint(x: 44, y: 36))
            p.addCurve(to: CGPoint(x: 32, y: 15), control1: CGPoint(x: 44, y: 21), control2: CGPoint(x: 40, y: 15))
            p.closeSubpath()
            p.move(to: CGPoint(x: 32, y: 56))
            p.addCurve(to: CGPoint(x: 20, y: 70), control1: CGPoint(x: 25, y: 56), control2: CGPoint(x: 20, y: 61))
            p.addCurve(to: CGPoint(x: 32, y: 85), control1: CGPoint(x: 20, y: 79), control2: CGPoint(x: 25, y: 85))
            p.addCurve(to: CGPoint(x: 45, y: 70), control1: CGPoint(x: 40, y: 85), control2: CGPoint(x: 45, y: 79))
            p.addCurve(to: CGPoint(x: 32, y: 56), control1: CGPoint(x: 45, y: 61), control2: CGPoint(x: 40, y: 56))
            p.closeSubpath()
        case 9:
            width = 65
            left = 0
            p.move(to: CGPoint(x: 2, y: 73))
            p.addLine(to: CGPoint(x: 21, y: 73))
            p.addCurve(to: CGPoint(x: 32, y: 84), control1: CGPoint(x: 22, y: 80), control2: CGPoint(x: 26, y: 84))
            p.addCurve(to: CGPoint(x: 46, y: 56), control1: CGPoint(x: 42, y: 84), control2: CGPoint(x: 46, y: 76))
            p.addCurve(to: CGPoint(x: 27, y: 64), control1: CGPoint(x: 42, y: 61), control2: CGPoint(x: 36, y: 64))
            p.addCurve(to: CGPoint(x: 0, y: 33), control1: CGPoint(x: 10, y: 64), control2: CGPoint(x: 0, y: 53))
            p.addCurve(to: CGPoint(x: 32, y: 0), control1: CGPoint(x: 0, y: 13), control2: CGPoint(x: 13, y: 0))
            p.addCurve(to: CGPoint(x: 65, y: 44), control1: CGPoint(x: 53, y: 0), control2: CGPoint(x: 65, y: 14))
            p.addLine(to: CGPoint(x: 65, y: 55))
            p.addCurve(to: CGPoint(x: 32, y: 100), control1: CGPoint(x: 65, y: 84), control2: CGPoint(x: 54, y: 100))
            p.addCurve(to: CGPoint(x: 2, y: 73), control1: CGPoint(x: 14, y: 100), control2: CGPoint(x: 4, y: 90))
            p.closeSubpath()
            p.move(to: CGPoint(x: 32, y: 49))
            p.addCurve(to: CGPoint(x: 45, y: 33), control1: CGPoint(x: 41, y: 49), control2: CGPoint(x: 45, y: 43))
            p.addCurve(to: CGPoint(x: 32, y: 16), control1: CGPoint(x: 45, y: 23), control2: CGPoint(x: 41, y: 16))
            p.addCurve(to: CGPoint(x: 20, y: 33), control1: CGPoint(x: 24, y: 16), control2: CGPoint(x: 20, y: 23))
            p.addCurve(to: CGPoint(x: 32, y: 49), control1: CGPoint(x: 20, y: 43), control2: CGPoint(x: 24, y: 49))
            p.closeSubpath()
        default:
            return Path()
        }
        let sx = rect.width / 64
        let sy = rect.height / 100
        return p.applying(CGAffineTransform(a: sx, b: 0, c: 0, d: sy,
            tx: rect.midX - (left + width / 2) * sx, ty: rect.minY))
    }
}
