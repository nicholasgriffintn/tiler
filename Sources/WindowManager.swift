import AppKit

@MainActor
final class WindowManager {
  private var originals: [(window: AXUIElement, frame: CGRect)] = []

  private var displays: [Display] {
    let screens = NSScreen.screens
    guard let height = screens.first?.frame.height else { return [] }
    return screens.map {
      Display(
        frame: $0.frame.flipped(around: height), area: $0.visibleFrame.flipped(around: height))
    }.sorted { ($0.frame.midX, $0.frame.midY) < ($1.frame.midX, $1.frame.midY) }
  }

  private var focusedWindow: AXUIElement? {
    guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 0.25)
    return element.element(kAXFocusedWindowAttribute)
  }

  var orientation: Orientation {
    let screens = displays
    let fallback = screens.first?.orientation ?? .landscape
    guard screens.contains(where: { $0.orientation != fallback }),
      let frame = focusedWindow?.windowFrame,
      let index = Display.containing(frame, in: screens)
    else { return fallback }
    return screens[index].orientation
  }

  var mixedOrientations: Bool {
    Set(displays.map(\.orientation)).count > 1
  }

  func perform(_ action: Action, gap: CGFloat) -> String? {
    let screens = displays
    guard let window = focusedWindow, let current = window.windowFrame,
      let index = Display.containing(current, in: screens)
    else { return "Focus a window and try again." }
    guard window.attribute("AXFullScreen") as? Bool != true else {
      return "Exit full screen first."
    }
    let display = screens[index]
    let saved = originals.firstIndex { CFEqual($0.window, window) }
    let target: CGRect
    switch action {
    case .restore:
      guard let saved else { return "This window has no saved position." }
      let original = originals[saved].frame
      target =
        screens.contains { $0.area.intersection(original).area > 0 }
        ? original : original.fitted(in: display.area)
    case .previousDisplay, .nextDisplay:
      guard screens.count > 1 else { return "Connect another display first." }
      let offset = action == .nextDisplay ? 1 : -1
      let other = screens[(index + screens.count + offset) % screens.count]
      target = display.transfer(current, to: other)
    default:
      target = display.target(action, window: current, gap: gap)
    }

    if current != target {
      if current.size != target.size {
        _ = window.write(kAXSizeAttribute, .cgSize, target.size)
      }
      let moved = window.write(kAXPositionAttribute, .cgPoint, target.origin)
      let resized =
        current.size == target.size || window.write(kAXSizeAttribute, .cgSize, target.size)
      guard moved && resized else {
        _ = window.write(kAXPositionAttribute, .cgPoint, current.origin)
        _ = window.write(kAXSizeAttribute, .cgSize, current.size)
        return "This window won’t move or resize."
      }
      if saved == nil {
        if originals.count >= 64 { originals.removeFirst() }
        originals.append((window, current))
      }
    }
    if action == .restore, let saved { originals.remove(at: saved) }
    return nil
  }
}
