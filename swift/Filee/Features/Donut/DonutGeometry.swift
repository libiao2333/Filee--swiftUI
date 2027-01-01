import SwiftUI

/// Pure geometry for the donut: slice paths, labels and hit testing.
/// Angles are measured in degrees clockwise from 12 o'clock.
struct DonutLayout {
    let sliceCount: Int
    let outerRadius: CGFloat
    let innerRadius: CGFloat
    let gapDegrees: CGFloat
    let center: CGPoint

    enum Hit: Equatable {
        case slice(Int)
        case center
        case outside
    }

    init(
        sliceCount: Int,
        outerRadius: CGFloat,
        holeRatio: CGFloat,
        center: CGPoint,
        gapDegrees: CGFloat = 2.2
    ) {
        self.sliceCount = max(sliceCount, 1)
        self.outerRadius = outerRadius
        self.innerRadius = outerRadius * min(max(holeRatio, 0.2), 0.7)
        self.gapDegrees = gapDegrees
        self.center = center
    }

    var step: CGFloat { 360 / CGFloat(sliceCount) }

    func startAngle(_ index: Int) -> CGFloat { CGFloat(index) * step + gapDegrees / 2 }
    func endAngle(_ index: Int) -> CGFloat { CGFloat(index + 1) * step - gapDegrees / 2 }
    func midAngle(_ index: Int) -> CGFloat { (CGFloat(index) + 0.5) * step }

    func point(angle: CGFloat, radius: CGFloat) -> CGPoint {
        let rad = angle * .pi / 180
        return CGPoint(x: center.x + sin(rad) * radius, y: center.y - cos(rad) * radius)
    }

    func path(index: Int) -> Path {
        let start = startAngle(index)
        let end = endAngle(index)
        let outerStart = point(angle: start, radius: outerRadius)
        let innerEnd = point(angle: end, radius: innerRadius)
        var path = Path()
        path.move(to: outerStart)
        path.addArc(
            center: center,
            radius: outerRadius,
            startAngle: .degrees(Double(start - 90)),
            endAngle: .degrees(Double(end - 90)),
            clockwise: false
        )
        path.addLine(to: innerEnd)
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: .degrees(Double(end - 90)),
            endAngle: .degrees(Double(start - 90)),
            clockwise: true
        )
        path.closeSubpath()
        return path
    }

    func labelPoint(index: Int) -> CGPoint {
        let radius = innerRadius + (outerRadius - innerRadius) * 0.54
        return point(angle: midAngle(index), radius: radius)
    }

    func outwardOffset(index: Int, distance: CGFloat) -> CGSize {
        let rad = midAngle(index) * .pi / 180
        return CGSize(width: sin(rad) * distance, height: -cos(rad) * distance)
    }

    func hitTest(_ location: CGPoint) -> Hit {
        let dx = location.x - center.x
        let dy = location.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        if distance <= innerRadius * 1.02 { return .center }
        if distance > outerRadius * 1.10 { return .outside }
        var angle = atan2(Double(dx), Double(-dy)) * 180 / .pi
        if angle < 0 { angle += 360 }
        let index = Int(angle / Double(step))
        guard index >= 0, index < sliceCount else { return .outside }
        let within = angle - Double(index) * Double(step)
        if within < Double(gapDegrees) / 2 || within > Double(step) - Double(gapDegrees) / 2 {
            return .outside
        }
        return .slice(index)
    }
}

struct SliceShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}

enum DonutPhase: Equatable {
    case browsing
    case converting(Double)
    case finished(Bool)
}
