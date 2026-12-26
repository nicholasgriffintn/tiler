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
    let delegate = TilerApp()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    status.button?.image = NSImage(
      systemSymbolName: "rectangle.split.2x1", accessibilityDescription: "Tiler")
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
    if !controller.trusted || controller.magnetRunning || !controller.conflicts.isEmpty {
      openSettings()
    }
  }

  @objc private func refresh() {
    controller.refresh(force: true)
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    openSettings()
    return true
  }

  @objc private func openSettings() {
    controller.showSettings(true)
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
    controller.showSettings(false)
    NSApp.hide(nil)
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    controller.refresh()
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
      _ = item("Allow Accessibility…", #selector(openSettings))
    } else if controller.magnetRunning {
      _ = item("Waiting for Magnet to quit")
    }
    if let message = controller.message { _ = item(message) }
    _ = item(controller.paused ? "Resume shortcuts" : "Pause shortcuts", #selector(togglePause))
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
  @objc private func quit() { NSApp.terminate(nil) }
}
