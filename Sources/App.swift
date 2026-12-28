import AppKit
import SwiftUI

@main
@MainActor
final class TilerApp: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
  private let controller = Controller()
  private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  private var settings: NSWindow?

  static func main() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = TilerApp()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    status.autosaveName = "Tiler"
    status.button?.image = Self.menuIcon()
    status.button?.toolTip = "Tiler"
    let menu = NSMenu()
    menu.delegate = self
    status.menu = menu
    NotificationCenter.default.addObserver(
      self, selector: #selector(refresh),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    for event in [
      NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
      NSWorkspace.didWakeNotification,
    ] {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(refresh), name: event, object: nil)
    }
    refresh()
    let preferences = UserDefaults.standard
    let firstLaunch = !preferences.bool(forKey: "completedSetup")
    if firstLaunch {
      controller.setLogin(true)
      preferences.set(true, forKey: "completedSetup")
    }
    if !controller.trusted && (firstLaunch || CommandLine.arguments.contains("--request-access")) {
      controller.requestAccess()
    }
  }

  // Match the three panes in the app icon and let macOS tint them for the menu bar.
  private static func menuIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 16), flipped: false) { _ in
      NSColor.black.setFill()
      for rect in [
        NSRect(x: 0, y: 1, width: 8, height: 14),
        NSRect(x: 10, y: 9, width: 8, height: 6),
        NSRect(x: 10, y: 1, width: 8, height: 6),
      ] {
        NSBezierPath(roundedRect: rect, xRadius: 1.5, yRadius: 1.5).fill()
      }
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Tiler"
    return image
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    controller.refreshLogin()
    controller.refresh()
  }

  @objc private func refresh() {
    controller.refresh(force: true)
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if let button = status.button {
      status.menu?.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
    }
    return false
  }

  @objc private func openSettings() {
    controller.refreshLogin()
    controller.refresh()
    controller.editing = controller.active
    if settings == nil {
      let view = NSHostingController(rootView: SettingsView(controller: controller))
      let window = NSWindow(contentViewController: view)
      window.title = "Tiler"
      window.styleMask = [.titled, .closable, .miniaturizable]
      window.isReleasedWhenClosed = false
      window.delegate = self
      window.center()
      settings = window
    }
    NSApp.activate(ignoringOtherApps: true)
    settings?.makeKeyAndOrderFront(nil)
  }

  func windowDidResignKey(_ notification: Notification) {
    controller.cancelRecording()
  }

  func windowWillClose(_ notification: Notification) {
    controller.cancelRecording()
    NSApp.hide(nil)
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    controller.refresh()
    controller.refreshLogin()
    menu.removeAllItems()
    menu.autoenablesItems = false
    func item(_ title: String, _ selector: Selector? = nil) -> NSMenuItem {
      let entry = menu.addItem(withTitle: title, action: selector, keyEquivalent: "")
      entry.target = self
      entry.isEnabled = selector != nil
      return entry
    }
    if controller.ready {
      for group in Action.groups {
        for action in group {
          let profile = controller.active
          let entry = item(action.title(profile), #selector(tile))
          entry.representedObject = action.rawValue
          if let shortcut = controller.bindings[profile][action] {
            let label = controller.conflicts.contains(action) ? "In use" : shortcut.label
            let style = NSMutableParagraphStyle()
            style.tabStops = [NSTextTab(textAlignment: .right, location: 210)]
            entry.attributedTitle = NSAttributedString(
              string: entry.title + "\t" + label,
              attributes: [.paragraphStyle: style, .font: NSFont.menuFont(ofSize: 0)])
          }
        }
        menu.addItem(.separator())
      }
    } else if !controller.trusted {
      _ = item("Allow Accessibility…", #selector(requestAccess))
      _ = item("Repair Accessibility…", #selector(repairAccess))
    } else if controller.magnetRunning {
      _ = item("Quit Magnet to enable Tiler", #selector(quitMagnet))
    }
    if !controller.conflicts.isEmpty {
      _ = item("Review shortcut conflicts…", #selector(openSettings))
    }
    if let message = controller.message { _ = item(message) }
    if controller.trusted && !controller.magnetRunning {
      _ = item(controller.paused ? "Resume shortcuts" : "Pause shortcuts", #selector(togglePause))
    }
    _ = item("Open at Login", #selector(toggleLogin)).state = controller.login ? .on : .off
    _ = item("Settings…", #selector(openSettings))
    _ = item("Quit Tiler", #selector(quit))
  }

  @objc private func tile(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? String, let action = Action(rawValue: id) else {
      return
    }
    controller.perform(action)
  }

  @objc private func togglePause() { controller.paused.toggle() }
  @objc private func toggleLogin() { controller.setLogin(!controller.login) }
  @objc private func requestAccess() { controller.requestAccess() }
  @objc private func repairAccess() { controller.repairAccess() }
  @objc private func quitMagnet() { controller.quitMagnet() }
  @objc private func quit() { NSApp.terminate(nil) }
}
