import Carbon.HIToolbox
import OSLog

private let signature: OSType = 0x4C434B54 // LCKT
private let bindings: [(key: Int, modifiers: Int, label: String, run: () -> Void)] = [
    (kVK_LeftArrow, optionKey | cmdKey, "⌥⌘←", { apply(.left) }),
    (kVK_RightArrow, optionKey | cmdKey, "⌥⌘→", { apply(.right) }),
    (kVK_LeftArrow, controlKey | optionKey | cmdKey, "⌃⌥⌘←", { apply(.previous) }),
    (kVK_RightArrow, controlKey | optionKey | cmdKey, "⌃⌥⌘→", { apply(.next) }),
    (kVK_ANSI_C, optionKey | cmdKey, "⌥⌘C", { apply(.center) }),
    (kVK_ANSI_F, optionKey | cmdKey, "⌥⌘F", { apply(.fill) }),
    (kVK_ANSI_F, shiftKey | optionKey | cmdKey, "⇧⌥⌘F", { apply(.almostMaximize) }),
]

func registerHotKeys() -> [String] {
    var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
        var id = EventHotKeyID()
        guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
              id.signature == signature, bindings.indices.contains(Int(id.id))
        else { return OSStatus(eventNotHandledErr) }
        bindings[Int(id.id)].run()
        return noErr
    }, 1, &type, nil, nil)
    guard status == noErr else { return ["Could not install the keyboard handler (\(status))."] }

    var errors: [String] = []
    for (index, binding) in bindings.enumerated() {
        let id = EventHotKeyID(signature: signature, id: UInt32(index))
        var ref: EventHotKeyRef?
        let result = RegisterEventHotKey(UInt32(binding.key), UInt32(binding.modifiers), id, GetApplicationEventTarget(),
                                         OptionBits(kEventHotKeyExclusive), &ref)
        if result != noErr { errors.append("Could not register \(binding.label) (\(result)).") }
    }
    log.notice("Registered \(bindings.count - errors.count) of \(bindings.count) hotkeys")
    return errors
}
