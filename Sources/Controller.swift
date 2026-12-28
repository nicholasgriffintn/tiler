import AppKit
@preconcurrency import ApplicationServices
import Carbon
import Combine
import ServiceManagement

@MainActor
final class Controller: ObservableObject {
  private let windows = WindowManager()
  private let hotKeys = HotKeys()
  private var monitor: Any?
  private var timer: Timer?

  @Published private(set) var bindings = Bindings()
  @Published private(set) var active = Orientation.landscape
  @Published private(set) var conflicts = Set<Action>()
  @Published private(set) var trusted = false
  @Published private(set) var magnetRunning = false
  @Published private(set) var recording: Action?
  @Published var editing = Orientation.landscape
  @Published var message: String?
  @Published private(set) var login = SMAppService.mainApp.status == .enabled
  @Published var paused = UserDefaults.standard.bool(forKey: "paused") {
    didSet {
      UserDefaults.standard.set(paused, forKey: "paused")
      refresh(force: true)
    }
  }
  @Published var gap = min(32, max(0, UserDefaults.standard.integer(forKey: "gap"))) {
    didSet { UserDefaults.standard.set(gap, forKey: "gap") }
  }

  var ready: Bool { trusted && !magnetRunning && !paused && recording == nil }

  private var magnet: NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.crowdcafe.windowmagnet")
      .first
  }

  func refresh(force: Bool = false) {
    let access = AXIsProcessTrusted()
    let running = magnet != nil
    let profile =
      access && !running && !paused
      ? windows.orientation : Orientation(NSScreen.main?.frame ?? .zero)
    let changed = access != trusted || running != magnetRunning || profile != active
    guard changed || force else { return }
    trusted = access
    magnetRunning = running
    active = profile
    if ready {
      conflicts = hotKeys.register(bindings[active]) { [weak self] action in self?.perform(action) }
    } else {
      hotKeys.clear()
      conflicts = []
    }
    timer?.invalidate()
    // Grants can happen while both the menu and Settings are closed.
    if !trusted || (ready && windows.mixedOrientations) {
      timer = Timer.scheduledTimer(withTimeInterval: ready ? 0.5 : 1, repeats: true) {
        [weak self] _ in
        MainActor.assumeIsolated { self?.refresh() }
      }
      timer?.tolerance = 0.2
    }
  }

  func perform(_ action: Action) {
    refresh()
    guard ready else {
      NSSound.beep()
      return
    }
    message = windows.perform(action, gap: CGFloat(gap))
    if message != nil { NSSound.beep() }
    refresh()
  }

  func requestAccess() {
    let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    if AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary) {
      refresh()
      return
    }
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    {
      NSWorkspace.shared.open(url)
    }
  }

  func repairAccess() {
    refresh()
    guard !trusted else { return }
    let alert = NSAlert()
    alert.messageText = "Reset Tiler’s Accessibility permission?"
    alert.informativeText = """
      If Tiler is already enabled, macOS may have saved permission for an older build. +      This resets only Tiler’s permission and reopens this copy. Enable Tiler when macOS asks.

      \(Bundle.main.bundlePath)
      """
    alert.addButton(withTitle: "Reset and Reopen")
    alert.addButton(withTitle: "Cancel")
    NSApp.activate(ignoringOtherApps: true)
    guard alert.runModal() == .alertFirstButtonReturn else { return }

    Task {
      do {
        let reset = try AccessibilityRepair.resetProcess(for: Bundle.main.bundleIdentifier)
        try reset.run()
        reset.waitUntilExit()
        guard reset.terminationStatus == 0 else {
          throw AccessibilityRepair.resetFailed
        }
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.arguments = ["--request-access"]
        let next = try await NSWorkspace.shared.openApplication(
          at: Bundle.main.bundleURL, configuration: config)
        if next.processIdentifier != ProcessInfo.processInfo.processIdentifier {
          NSApp.terminate(nil)
        } else {
          requestAccess()
        }
      } catch {
        NSAlert(error: error).runModal()
      }
    }
  }

  func quitMagnet() {
    if magnet?.terminate() == false { message = "Quit Magnet from its menu bar icon." }
  }

  func refreshLogin() {
    let enabled = SMAppService.mainApp.status == .enabled
    if login != enabled { login = enabled }
  }

  func setLogin(_ enabled: Bool) {
    let service = SMAppService.mainApp
    defer { refreshLogin() }
    do {
      if enabled {
        if service.status == .enabled { return }
        if service.status != .requiresApproval { try service.register() }
      } else if service.status == .enabled {
        try service.unregister()
      }
    } catch {
      if service.status != .requiresApproval {
        message = "Open at login: \(error.localizedDescription)"
      }
    }
    if enabled && service.status == .requiresApproval {
      SMAppService.openSystemSettingsLoginItems()
    }
  }

  func record(_ action: Action) {
    let previous = recording
    cancelRecording()
    guard action != previous else { return }
    recording = action
    message = nil
    hotKeys.clear()
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      MainActor.assumeIsolated { self?.capture(event) }
      return nil
    }
  }

  private func capture(_ event: NSEvent) {
    guard let action = recording, !event.isARepeat else { return }
    let plain = event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
    switch Int(event.keyCode) {
    case kVK_Escape: cancelRecording()
    case kVK_Delete where plain, kVK_ForwardDelete where plain:
      assign(nil, to: action)
    default:
      guard let key = Shortcut(event: event) else {
        message = "Include Control, Option or Command."
        return
      }
      assign(key, to: action)
    }
  }

  private func assign(_ key: Shortcut?, to action: Action) {
    if let existing = bindings.assign(key, to: action, in: editing) {
      message = "Already used by \(existing.title(editing)). Choose another shortcut."
      return
    }
    bindings.save(editing)
    cancelRecording()
  }

  func cancelRecording() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
    recording = nil
    message = nil
    refresh(force: true)
  }

  func reset() {
    cancelRecording()
    bindings.reset(editing)
    bindings.save(editing)
    refresh(force: true)
  }
}
