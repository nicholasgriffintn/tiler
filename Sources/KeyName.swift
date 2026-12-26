import Carbon

enum KeyName {
  private static let special: [UInt32: String] = [
    36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌤",
    115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
    123: "←", 124: "→", 125: "↓", 126: "↑",
  ]
  private static let functions: [UInt32] = [
    122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
  ]

  @MainActor static func label(_ code: UInt32) -> String {
    if let name = special[code] { return name }
    if let index = functions.firstIndex(of: code) { return "F\(index + 1)" }
    let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
    guard let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
    else { return "Key \(code)" }
    let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
    var state: UInt32 = 0
    var count = 0
    var chars = [UniChar](repeating: 0, count: 8)
    let result = withExtendedLifetime(source) {
      CFDataGetBytePtr(data).withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) {
        UCKeyTranslate(
          $0, UInt16(clamping: code), UInt16(kUCKeyActionDisplay), 0,
          UInt32(LMGetKbdType()), UInt32(kUCKeyTranslateNoDeadKeysMask), &state,
          chars.count, &count, &chars)
      }
    }
    guard result == noErr, count > 0 else { return "Key \(code)" }
    return String(decoding: chars.prefix(count), as: UTF16.self).uppercased()
  }
}
