import AppKit
import OSLog

private extension AXUIElement {
    func attribute(_ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &result) == .success else {
            return nil
        }
        return result
    }

    var focusedWindow: AXUIElement? {
        guard let focused = attribute(kAXFocusedWindowAttribute),
              CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        return (focused as! AXUIElement)
    }

    var frame: CGRect? {
        var frame = CGRect.zero
        guard let position = attribute(kAXPositionAttribute),
              let size = attribute(kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(),
              CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &frame.size) else { return nil }
        return frame
    }

    func setAttribute(_ name: String, _ value: AXValue?) {
        guard let value else {
            log.error("Could not encode \(name, privacy: .public)")
            return
        }
        let status = AXUIElementSetAttributeValue(self, name as CFString, value)
        if status != .success {
            log.error("Could not set \(name, privacy: .public): \(status.rawValue)")
        }
    }

    func move(from current: CGRect, to target: CGRect) {
        guard current != target else { return }
        var origin = target.origin
        let position = AXValueCreate(.cgPoint, &origin)
        if current.size != target.size {
            // Shrink before crossing displays, and grow only after reaching the destination.
            var intermediate = CGSize(width: min(current.width, target.width),
                                      height: min(current.height, target.height))
            if intermediate != current.size {
                setAttribute(kAXSizeAttribute, AXValueCreate(.cgSize, &intermediate))
            }
            setAttribute(kAXPositionAttribute, position)
            var size = target.size
            setAttribute(kAXSizeAttribute, AXValueCreate(.cgSize, &size))
        }
        // Some apps adjust the origin on resize. Center-only actions just move the window.
        setAttribute(kAXPositionAttribute, position)
    }
}

func apply(_ action: WindowAction) {
    guard AXIsProcessTrusted() else {
        if let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(settings)
        }
        return
    }
    guard let app = NSWorkspace.shared.frontmostApplication else { return }
    let process = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(process, 0.5)
    guard let window = process.focusedWindow,
          window.attribute("AXFullScreen") as? Bool != true,
          let current = window.frame else { return }

    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY else { return }
    let frames = screens.map { screen -> CGRect in
        var frame = screen.visibleFrame
        frame.origin.y = top - frame.maxY
        return frame
    }
    guard let target = action.target(for: current, on: frames) else { return }
    window.move(from: current, to: target)
}
