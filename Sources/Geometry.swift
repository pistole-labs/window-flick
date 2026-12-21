import Foundation

// Pure window-placement decisions. All rectangles use top-left screen coordinates.
enum Behavior: String, CaseIterable, Codable, Hashable {
    case top, bottom, right, left, cycle
    var title: String {
        switch self {
        case .top: return "Top monitor · maximize"
        case .bottom: return "Bottom monitor · maximize"
        case .right: return "Right half → right monitor"
        case .left: return "Left half → left monitor"
        case .cycle: return "Cycle all"
        }
    }
    var detail: String {
        switch self {
        case .top: return "Send to the topmost monitor, maximized."
        case .bottom: return "Send to the bottommost monitor, maximized."
        case .right: return "Right half here; repeat for the monitor to the right."
        case .left: return "Left half here; repeat for the monitor to the left."
        case .cycle: return "Top → bottom → right half → left half → repeat."
        }
    }
}
enum CycleStage: Int, CaseIterable { case top, bottom, right, left }
struct Placement {
    let screen: Int
    let frame: CGRect
    let stage: CycleStage?
    let action: Behavior
}

enum Layout {
    static func axRect(_ cocoa: CGRect, primaryTop: CGFloat) -> CGRect {
        CGRect(x: cocoa.minX, y: primaryTop - cocoa.maxY, width: cocoa.width, height: cocoa.height)
    }
    static func matches(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 3) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance &&
        abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }
    static func alignedOrigin(requested: CGRect, actual: CGSize, area: CGRect) -> CGPoint {
        let rightHalf = requested.minX > area.minX + 3 && abs(requested.maxX - area.maxX) <= 3
        let x = rightHalf ? max(area.minX, area.maxX - actual.width) : requested.minX
        return CGPoint(x: x, y: requested.minY)
    }
    static func isMinimumSizePlacement(_ actual: CGRect, requested: CGRect, area: CGRect) -> Bool {
        guard actual.width >= requested.width - 3, actual.height >= requested.height - 3,
              actual.width > requested.width + 3 || actual.height > requested.height + 3,
              area.insetBy(dx: -3, dy: -3).contains(actual) else { return false }
        let aligned = CGRect(origin: alignedOrigin(requested: requested, actual: actual.size, area: area), size: actual.size)
        return matches(actual, aligned)
    }
    static func half(_ area: CGRect, right: Bool) -> CGRect {
        let middle = area.minX + (area.width / 2).rounded()
        return right ? CGRect(x: middle, y: area.minY, width: area.maxX - middle, height: area.height) :
            CGRect(x: area.minX, y: area.minY, width: middle - area.minX, height: area.height)
    }
    static func currentScreen(_ window: CGRect, screens: [CGRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        var best = 0
        var bestArea: CGFloat = -1
        var bestDistance = CGFloat.greatestFiniteMagnitude
        for (i, area) in screens.enumerated() {
            let intersection = window.intersection(area)
            let overlap = intersection.isNull ? 0 : intersection.width * intersection.height
            let dx = window.midX - area.midX, dy = window.midY - area.midY
            let distance = dx * dx + dy * dy
            if overlap > bestArea || (overlap == bestArea && distance < bestDistance) {
                best = i; bestArea = overlap; bestDistance = distance
            }
        }
        return best
    }
    // Use full display bounds for physical arrangement, usable areas for placement.
    static func verticalDestination(current: Int, screens: [CGRect], bottom: Bool) -> Int {
        let edge: (CGRect) -> CGFloat = { bottom ? $0.maxY : $0.minY }
        let extreme = bottom ? screens.map(edge).max()! : screens.map(edge).min()!
        let candidates = screens.indices.filter { abs(edge(screens[$0]) - extreme) <= 3 }
        if candidates.contains(current) { return current }
        return candidates.min {
            let a = abs(screens[$0].midX - screens[current].midX)
            let b = abs(screens[$1].midX - screens[current].midX)
            return a == b ? $0 < $1 : a < b
        }!
    }
    static func horizontalNeighbor(current: Int, screens: [CGRect], right: Bool) -> Int? {
        let origin = screens[current]
        // A slightly offset monitor above/below is not a left/right neighbor.
        let candidates = screens.indices.filter {
            let dx = screens[$0].midX - origin.midX
            let dy = screens[$0].midY - origin.midY
            return (right ? dx > 3 : dx < -3) && abs(dx) >= abs(dy)
        }
        return candidates.min {
            let ax = screens[$0].midX - origin.midX, ay = screens[$0].midY - origin.midY
            let bx = screens[$1].midX - origin.midX, by = screens[$1].midY - origin.midY
            let a = ax * ax + ay * ay, b = bx * bx + by * by
            return a == b ? $0 < $1 : a < b
        }
    }
    static func plan(_ action: Behavior, window: CGRect, screens: [CGRect], previous: CycleStage? = nil,
                     displayFrames: [CGRect]? = nil) -> Placement? {
        guard let current = currentScreen(window, screens: screens) else { return nil }
        let bounds = displayFrames.flatMap { $0.count == screens.count ? $0 : nil } ?? screens
        let stage: CycleStage
        switch action {
        case .top: stage = .top
        case .bottom: stage = .bottom
        case .right: stage = .right
        case .left: stage = .left
        case .cycle: stage = CycleStage(rawValue: ((previous?.rawValue ?? -1) + 1) % 4)!
        }
        let destination: Int
        let frame: CGRect
        let resolved: Behavior
        switch stage {
        case .top, .bottom:
            destination = verticalDestination(current: current, screens: bounds, bottom: stage == .bottom)
            frame = screens[destination]
            resolved = stage == .bottom ? .bottom : .top
        case .right, .left:
            let right = stage == .right
            // Cycle visits each shortcut once; only repeating a dedicated side shortcut transfers.
            let repeated = action != .cycle && previous == stage
            destination = repeated ? (horizontalNeighbor(current: current, screens: bounds, right: right) ?? current) : current
            frame = half(screens[destination], right: right)
            resolved = right ? .right : .left
        }
        return Placement(screen: destination, frame: frame, stage: stage, action: resolved)
    }
}
