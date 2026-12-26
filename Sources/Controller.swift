import AppKit
import Carbon
import Combine
import ServiceManagement

@MainActor
final class Controller: ObservableObject {
  private let windows = WindowManager()
  private let hotKeys = HotKeys()
  private var monitor: Any?
  private var timer: Timer?
  private var watchingSettings = false

  @Published private(set) var bindings = Bindings()
  @Published private(set) var active = Orientation.landscape
  @Published private(set) var conflicts = Set<Action>()
  @Published private(set) var trusted = false
  @Published private(set) var magnetRunning = false
  @Published private(set) var recording: Action?
  @Published var editing = Orientation.landscape
  @Published var message: String?
  @Published var login = SMAppService.mainApp.status == .enabled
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
    if (watchingSettings && !trusted) || (ready && windows.mixedOrientations) {
      timer = Timer.scheduledTimer(withTimeInterval: ready ? 0.5 : 1, repeats: true) {
        [weak self] _ in
        MainActor.assumeIsolated { self?.refresh() }
      }
    }
  }

  func showSettings(_ visible: Bool) {
    watchingSettings = visible
    if !visible { cancelRecording() }
    refresh(force: true)
    editing = active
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
    let prompt = "AXTrustedCheckOptionPrompt"
    _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    {
      NSWorkspace.shared.open(url)
    }
  }

  func quitMagnet() {
    if magnet?.terminate() == false { message = "Quit Magnet from its menu bar icon." }
  }

  func setLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      if SMAppService.mainApp.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      }
    } catch {
      message = error.localizedDescription
    }
    login = SMAppService.mainApp.status == .enabled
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
