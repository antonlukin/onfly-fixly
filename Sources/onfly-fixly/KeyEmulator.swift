import Foundation
import Carbon.HIToolbox
import CoreGraphics

/// Posts synthetic ⌘C / ⌘V to the frontmost app via Quartz Event Services.
/// Uses virtual key codes (not characters), so it is independent of the user's
/// keyboard layout. Requires Accessibility permission.
enum KeyEmulator {
    private static func source() -> CGEventSource? {
        CGEventSource(stateID: .combinedSessionState)
    }

    private static func postKeyCombo(keyCode: CGKeyCode) {
        guard let src = source() else { return }
        let cmdFlag: CGEventFlags = .maskCommand

        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true) {
            down.flags = cmdFlag
            down.post(tap: .cghidEventTap)
        }
        if let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
            up.flags = cmdFlag
            up.post(tap: .cghidEventTap)
        }
    }

    static func postCopy() {
        postKeyCombo(keyCode: CGKeyCode(kVK_ANSI_C))
    }

    static func postPaste() {
        postKeyCombo(keyCode: CGKeyCode(kVK_ANSI_V))
    }
}
