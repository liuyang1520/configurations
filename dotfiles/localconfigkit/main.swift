import AppKit
// The SDK imports the read-only kAXTrustedCheckOptionPrompt key as a mutable C global.
@preconcurrency import ApplicationServices.HIServices
import OSLog
import ServiceManagement

let log = Logger(subsystem: "com.liuyang1520.LocalConfigKit", category: "app")

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        var errors = registerHotKeys()
        let login = SMAppService.mainApp
        // A fresh app may have no Service Management record yet (.notFound).
        if CommandLine.arguments.contains("--install") && [.notFound, .notRegistered].contains(login.status) {
            do { try login.register() }
            catch {
                log.error("Login registration failed: \(error.localizedDescription, privacy: .public)")
                errors.append("Could not enable Open at Login. \(error.localizedDescription)")
            }
        }
        if login.status == .requiresApproval {
            errors.append("Allow LocalConfigKit in System Settings → General → Login Items & Extensions.")
        }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let trusted = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        log.notice("Login status: \(login.status.rawValue), Accessibility: \(trusted)")
        if !errors.isEmpty {
            let alert = NSAlert()
            alert.messageText = "LocalConfigKit setup"
            alert.informativeText = errors.joined(separator: "\n")
            alert.runModal()
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
