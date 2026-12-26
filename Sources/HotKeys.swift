import Carbon

@MainActor
final class HotKeys {
  private static let signature: OSType = 0x5449_4C45
  private static var dispatch: ((Action) -> Void)?
  private var registered: [EventHotKeyRef] = []
  private var handler: EventHandlerRef?

  init() {
    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var key = EventHotKeyID()
        let status = GetEventParameter(
          event, EventParamName(kEventParamDirectObject),
          EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
        guard status == noErr else { return status }
        return MainActor.assumeIsolated {
          guard key.signature == HotKeys.signature, Action.allCases.indices.contains(Int(key.id))
          else { return OSStatus(eventNotHandledErr) }
          HotKeys.dispatch?(Action.allCases[Int(key.id)])
          return noErr
        }
      }, 1, &eventType, nil, &handler)
  }

  func clear() {
    for ref in registered { UnregisterEventHotKey(ref) }
    registered.removeAll()
    Self.dispatch = nil
  }

  func register(_ shortcuts: [Action: Shortcut], perform: @escaping (Action) -> Void) -> Set<Action>
  {
    clear()
    guard handler != nil else { return Set(shortcuts.keys) }
    Self.dispatch = perform
    var conflicts = Set<Action>()
    for (index, action) in Action.allCases.enumerated() {
      guard let shortcut = shortcuts[action] else { continue }
      var ref: EventHotKeyRef?
      let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
      let status = RegisterEventHotKey(
        shortcut.key, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &ref)
      if status == noErr, let ref {
        registered.append(ref)
      } else {
        conflicts.insert(action)
      }
    }
    return conflicts
  }
}
