import Carbon
import AppKit

struct Shortcut: Codable, Hashable {
    let key: UInt32
    let modifiers: UInt32

    static let controlOption = UInt32(controlKey | optionKey)
    static let commandShift = UInt32(cmdKey | shiftKey)

    init(_ code: Int, _ modifiers: UInt32 = controlOption) {
        self.key = UInt32(code)
        self.modifiers = modifiers
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
        key = UInt32(event.keyCode)
        var mask: UInt32 = 0
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.option) { mask |= UInt32(optionKey) }
        if flags.contains(.shift) { mask |= UInt32(shiftKey) }
        modifiers = mask
    }

    @MainActor var label: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + KeyName.label(key)
    }

    static func defaults(for orientation: Orientation) -> [Action: Shortcut] {
        let landscape = orientation == .landscape
        let half = landscape ? commandShift : controlOption
        let displays = controlOption | UInt32(cmdKey)
        return [
            .left: Shortcut(kVK_LeftArrow, half), .right: Shortcut(kVK_RightArrow, half),
            .up: landscape ? Shortcut(kVK_ANSI_Equal, half) : Shortcut(kVK_UpArrow),
            .down: Shortcut(kVK_DownArrow, half),
            .topLeft: Shortcut(kVK_ANSI_U), .topRight: Shortcut(kVK_ANSI_I),
            .bottomLeft: Shortcut(kVK_ANSI_J), .bottomRight: Shortcut(kVK_ANSI_K),
            .firstThird: Shortcut(kVK_ANSI_D), .centerThird: Shortcut(kVK_ANSI_F),
            .lastThird: Shortcut(kVK_ANSI_G),
            .firstTwoThirds: Shortcut(kVK_ANSI_E), .centerTwoThirds: Shortcut(kVK_ANSI_R),
            .lastTwoThirds: Shortcut(kVK_ANSI_T),
            .previousDisplay: Shortcut(kVK_LeftArrow, displays),
            .nextDisplay: Shortcut(kVK_RightArrow, displays),
            .maximize: landscape ? Shortcut(kVK_UpArrow, commandShift) : Shortcut(kVK_Return),
            .center: Shortcut(kVK_ANSI_C), .restore: Shortcut(kVK_Delete),
        ]
    }
}
