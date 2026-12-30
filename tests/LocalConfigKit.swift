import CoreGraphics

@main
struct LocalConfigKitTests {
    static func main() {
        let main = CGRect(x: 0, y: 30, width: 1920, height: 1050)
        let left = CGRect(x: -1440, y: -120, width: 1440, height: 900)
        let right = CGRect(x: 1920, y: 30, width: 2560, height: 1440)
        let screens = [main, right, left]
        precondition(WindowAction.fill.target(for: main, on: []) == nil)
        precondition(WindowAction.center.target(for: .zero, on: screens) == nil)
        precondition(WindowAction.next.target(for: main, on: [main, .zero]) == nil)
        precondition(WindowAction.previous.target(for: main, on: [main]) == nil)

        for action in [WindowAction.left, .right] {
            var frame = main
            for width: CGFloat in [960, 1280, 640, 960] {
                frame = action.target(for: frame, on: screens)!
                let x = action == .left ? 0 : main.width - width
                precondition(frame == CGRect(x: x, y: 30, width: width, height: 1050))
            }
        }

        let half = CGRect(x: 960, y: 30, width: 960, height: 1050)
        let terminal = CGRect(x: 960, y: 30, width: 957, height: 1040)
        let centeredTerminal = WindowAction.center.target(for: terminal, on: screens)!
        precondition(centeredTerminal == CGRect(x: 482, y: 35, width: 957, height: 1040))
        precondition(WindowAction.center.target(for: centeredTerminal, on: screens) == centeredTerminal)
        let sideWindow = CGRect(x: -1400, y: -85, width: 800, height: 600)
        precondition(WindowAction.center.target(for: sideWindow, on: screens) ==
                     CGRect(x: -1120, y: 30, width: 800, height: 600))
        precondition(WindowAction.center.target(for: main, on: screens) == main)
        precondition(WindowAction.left.target(for: half, on: screens) ==
                     CGRect(x: 0, y: 30, width: 960, height: 1050))
        precondition(WindowAction.right.target(for: terminal, on: screens) ==
                     CGRect(x: 640, y: 30, width: 1280, height: 1050))
        precondition(WindowAction.almostMaximize.target(for: main, on: screens) ==
                     CGRect(x: 173, y: 30, width: 1574, height: 1050))
        let centered = WindowAction.almostMaximize.target(for: left, on: screens)!
        precondition(centered.width == 1181 && abs(centered.midX - left.midX) <= 0.5)
        precondition(centered.minY == left.minY && centered.height == left.height)
        precondition(WindowAction.next.target(for: half, on: [main]) == nil)
        precondition(WindowAction.next.target(for: half, on: screens) ==
                     CGRect(x: 3200, y: 30, width: 1280, height: 1440))
        precondition(WindowAction.previous.target(for: half, on: screens) ==
                     CGRect(x: -720, y: -120, width: 720, height: 900))
        precondition(WindowAction.next.target(for: right, on: screens) == left)
        precondition(WindowAction.previous.target(for: left, on: screens) == right)
        let spanning = CGRect(x: -100, y: 30, width: 1400, height: 1050)
        precondition(WindowAction.next.target(for: spanning, on: screens) ==
                     CGRect(x: 1920, y: 30, width: 1867, height: 1440))

        let portrait = CGRect(x: 1920, y: -500, width: 1080, height: 1800)
        let pair = [portrait, main]
        let custom = CGRect(x: 384, y: 135, width: 1152, height: 840)
        let moved = CGRect(x: 2136, y: -320, width: 648, height: 1440)
        precondition(WindowAction.next.target(for: custom, on: pair) == moved)
        precondition(WindowAction.previous.target(for: moved, on: pair) == custom)
        precondition(WindowAction.fill.target(for: moved, on: pair) == portrait)
        precondition(WindowAction.fill.target(for: custom, on: pair) == main)
        precondition(WindowAction.previous.target(for: portrait, on: pair) == main)

        // The built-in and external displays have different menu bar heights.
        let laptop = CGRect(x: -1512, y: 131, width: 1512, height: 949)
        let displays = [main, laptop]
        let narrow = WindowAction.almostMaximize.target(for: laptop, on: displays)!
        let expanded = WindowAction.next.target(for: narrow, on: displays)!
        precondition(expanded == CGRect(x: 173, y: 30, width: 1574, height: 1050))
        precondition(WindowAction.previous.target(for: expanded, on: displays) == narrow)

        // A round trip through odd screen dimensions must preserve the original preset.
        let odd = CGRect(x: -1367, y: 20, width: 1367, height: 911)
        let wide = CGRect(x: 0, y: 24, width: 3440, height: 1400)
        for action in [WindowAction.left, .right, .almostMaximize, .fill] {
            var source = odd
            var expected = wide
            for _ in 0..<3 {
                source = action.target(for: source, on: [odd])!
                expected = action.target(for: expected, on: [wide])!
                let transferred = WindowAction.next.target(for: source, on: [odd, wide])!
                precondition(transferred == expected)
                precondition(WindowAction.previous.target(for: transferred, on: [odd, wide]) == source)
            }
        }
        print("Window layout tests passed")
    }
}
