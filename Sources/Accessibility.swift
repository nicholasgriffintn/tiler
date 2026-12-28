import ApplicationServices
import Foundation

enum AccessibilityRepair: LocalizedError {
  case resetFailed

  var errorDescription: String? {
    "Couldn’t reset Tiler’s permission. Remove Tiler from Accessibility, then add this copy again."
  }

  static func resetProcess(for identifier: String?) throws -> Process {
    // An omitted identifier would reset Accessibility for every app.
    guard identifier == "local.nicholasgriffin.Tiler", let identifier else { throw resetFailed }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
    process.arguments = ["reset", "Accessibility", identifier]
    return process
  }
}

extension AXUIElement {
  func attribute(_ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, key as CFString, &value) == .success else {
      return nil
    }
    return value
  }

  func element(_ key: String) -> AXUIElement? {
    guard let value = attribute(key), CFGetTypeID(value) == AXUIElementGetTypeID() else {
      return nil
    }
    return (value as! AXUIElement)
  }

  func read<T>(_ key: String, _ type: AXValueType, into output: inout T) -> Bool {
    guard let value = attribute(key), CFGetTypeID(value) == AXValueGetTypeID() else { return false }
    return withUnsafeMutablePointer(to: &output) {
      AXValueGetValue(value as! AXValue, type, $0)
    }
  }

  func write<T>(_ key: String, _ type: AXValueType, _ input: T) -> Bool {
    withUnsafePointer(to: input) { pointer in
      guard let value = AXValueCreate(type, pointer) else { return false }
      return AXUIElementSetAttributeValue(self, key as CFString, value) == .success
    }
  }

  var windowFrame: CGRect? {
    var frame = CGRect.zero
    guard read(kAXPositionAttribute, .cgPoint, into: &frame.origin),
      read(kAXSizeAttribute, .cgSize, into: &frame.size), !frame.isEmpty
    else { return nil }
    return frame
  }
}
