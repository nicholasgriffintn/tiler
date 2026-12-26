import Foundation

struct Bindings {
  private var shortcuts: [Orientation: [Action: Shortcut]] = [:]

  init(defaults: UserDefaults = .standard) {
    for profile in Orientation.allCases {
      guard let data = defaults.data(forKey: profile.rawValue),
        let saved = try? JSONDecoder().decode([String: Shortcut].self, from: data)
      else {
        shortcuts[profile] = Shortcut.defaults(for: profile)
        continue
      }
      shortcuts[profile] = Dictionary(
        uniqueKeysWithValues: Action.allCases.compactMap { action in
          saved[action.rawValue].map { (action, $0) }
        })
    }
  }

  subscript(profile: Orientation) -> [Action: Shortcut] {
    shortcuts[profile, default: [:]]
  }

  mutating func assign(_ key: Shortcut?, to action: Action, in profile: Orientation) -> Action? {
    if let key, let existing = self[profile].first(where: { $0.value == key && $0.key != action }) {
      return existing.key
    }
    shortcuts[profile]?[action] = key
    return nil
  }

  mutating func reset(_ profile: Orientation) {
    shortcuts[profile] = Shortcut.defaults(for: profile)
  }

  func save(_ profile: Orientation, defaults: UserDefaults = .standard) {
    let values = Dictionary(uniqueKeysWithValues: self[profile].map { ($0.key.rawValue, $0.value) })
    if let data = try? JSONEncoder().encode(values) {
      defaults.set(data, forKey: profile.rawValue)
    }
  }
}
