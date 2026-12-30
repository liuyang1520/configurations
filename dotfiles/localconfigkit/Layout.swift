import CoreGraphics

enum WindowAction {
    case left, right, previous, next, center, fill, almostMaximize

    private static let cycleWidths: [CGFloat] = [0.5, 2.0 / 3, 1.0 / 3]
    private static let wideFraction: CGFloat = 0.82
    // Some terminals round their frame to character cells.
    private static let cycleTolerance: CGFloat = 16

    // All frames use Accessibility coordinates, measured down from the primary display's top.
    func target(for window: CGRect, on displays: [CGRect]) -> CGRect? {
        let screens = displays.filter { !$0.isEmpty }
        func overlap(_ screen: CGRect) -> CGFloat {
            let intersection = screen.intersection(window)
            return intersection.width * intersection.height
        }
        guard !window.isEmpty, let from = screens.max(by: { overlap($0) < overlap($1) }) else {
            return nil
        }

        switch self {
        case .left, .right:
            let frames = Self.cycleWidths.map { fraction in
                let width = (from.width * fraction).rounded()
                let x = self == .left ? from.minX : from.maxX - width
                return CGRect(x: x, y: from.minY, width: width, height: from.height)
            }
            let current = frames.firstIndex { frame in
                abs(frame.minX - window.minX) <= Self.cycleTolerance &&
                abs(frame.minY - window.minY) <= Self.cycleTolerance &&
                abs(frame.width - window.width) <= Self.cycleTolerance &&
                abs(frame.height - window.height) <= Self.cycleTolerance
            }
            guard let current else { return frames.first }
            return frames[(current + 1) % frames.count]

        case .center, .almostMaximize:
            let size = self == .center
                ? window.size
                : CGSize(width: (from.width * Self.wideFraction).rounded(), height: from.height)
            let origin = CGPoint(x: from.minX + ((from.width - size.width) / 2).rounded(),
                                 y: from.minY + ((from.height - size.height) / 2).rounded())
            return CGRect(origin: origin, size: size)

        case .fill:
            return from

        case .previous, .next:
            guard screens.count > 1 else { return nil }
            let ordered = screens.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
            guard let i = ordered.firstIndex(of: from) else { return nil }
            let step = self == .next ? 1 : -1
            let to = ordered[(i + step + ordered.count) % ordered.count]
            return Self.transfer(window, from: from, to: to)
        }
    }

    private static func transfer(_ window: CGRect, from: CGRect, to: CGRect) -> CGRect {
        // Recover the original fraction of a rounded preset before scaling a second time.
        var widthRatio = min(window.width / from.width, 1)
        let heightRatio = min(window.height / from.height, 1)
        if window.height == from.height,
           let preset = (cycleWidths + [wideFraction]).first(where: {
               (from.width * $0).rounded() == window.width
           }) {
            widthRatio = preset
        }
        let width = max(1, (to.width * widthRatio).rounded())
        let height = max(1, (to.height * heightRatio).rounded())

        // Keep centered and edge-aligned windows anchored despite whole-point rounding.
        func offset(_ distance: CGFloat, available: CGFloat, destination: CGFloat) -> CGFloat {
            guard available > 0 else { return 0 }
            if abs(2 * distance - available) <= 1 { return (destination / 2).rounded() }
            return (max(0, min(distance / available, 1)) * destination).rounded()
        }
        let dx = offset(window.minX - from.minX, available: from.width - window.width,
                        destination: to.width - width)
        let dy = offset(window.minY - from.minY, available: from.height - window.height,
                        destination: to.height - height)
        return CGRect(x: to.minX + dx, y: to.minY + dy, width: width, height: height)
    }
}
