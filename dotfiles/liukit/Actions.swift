import AppKit
import OSLog

private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success else {
        return nil
    }
    return result
}

func apply(_ action: WindowAction) {
    guard AXIsProcessTrusted() else {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        return
    }
    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY,
          let app = NSWorkspace.shared.frontmostApplication else { return }
    let frames = screens.map { screen -> CGRect in
        let frame = screen.visibleFrame
        return CGRect(x: frame.minX, y: top - frame.maxY, width: frame.width, height: frame.height)
    }

    let process = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(process, 0.5)
    guard let focused = attribute(process, kAXFocusedWindowAttribute),
          CFGetTypeID(focused) == AXUIElementGetTypeID() else { return }
    let window = focused as! AXUIElement
    guard attribute(window, "AXFullScreen") as? Bool != true,
          let position = attribute(window, kAXPositionAttribute),
          let size = attribute(window, kAXSizeAttribute),
          CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
    else { return }

    var origin = CGPoint.zero
    var dimensions = CGSize.zero
    guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
          AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
          let target = action.target(for: CGRect(origin: origin, size: dimensions), on: frames)
    else { return }

    // Shrink before moving to a smaller display. Some apps constrain position during resize.
    func setSize(_ size: CGSize) {
        var value = size
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &value)!)
    }
    var point = target.origin
    let destination = AXValueCreate(.cgPoint, &point)!
    if dimensions.width > target.width || dimensions.height > target.height {
        setSize(CGSize(width: min(dimensions.width, target.width), height: min(dimensions.height, target.height)))
    }
    if dimensions != target.size {
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, destination)
        setSize(target.size)
    }
    let status = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, destination)
    if status != .success { log.error("Window move failed: \(status.rawValue)") }
}
