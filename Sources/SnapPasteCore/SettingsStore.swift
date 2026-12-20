import Foundation

public final class SettingsStore {
  private let defaults: UserDefaults
  private let storageKey: String

  public init(defaults: UserDefaults = .standard, storageKey: String = "snapPaste.settings") {
    self.defaults = defaults
    self.storageKey = storageKey
  }

  public func load() -> SnapPasteSettings {
    guard let data = defaults.data(forKey: storageKey),
      let decoded = try? JSONDecoder().decode(SnapPasteSettings.self, from: data)
    else {
      return .standard
    }
    return decoded.sanitized()
  }

  public func save(_ settings: SnapPasteSettings) {
    guard let data = try? JSONEncoder().encode(settings.sanitized()) else { return }
    defaults.set(data, forKey: storageKey)
  }
}
