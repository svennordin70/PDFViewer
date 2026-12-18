import AppKit

extension Notification.Name {
  static let PDFViewerPreferencesChanged = Notification.Name("PDFViewerPreferencesChanged")
}

final class Preferences {
  static let shared = Preferences()

  private enum Key {
    static let nightMode       = "nightMode"
    static let nightText       = "nightText"
    static let nightBackground = "nightBackground"
    static let sidebarVisible  = "sidebarVisible"
  }

  private let defaults = UserDefaults.standard

  private init() {
    RegisterDefaults()
  }

  var nightMode: Bool {
    get { defaults.bool(forKey: Key.nightMode) }
    set {
      defaults.set(newValue, forKey: Key.nightMode)
      NotifyChanged()
    }
  }

  var nightTextColor: NSColor {
    get { NSColor(hex: defaults.string(forKey: Key.nightText) ?? "#92D050") }
    set {
      defaults.set(newValue.HexString(), forKey: Key.nightText)
      NotifyChanged()
    }
  }

  var nightBackgroundColor: NSColor {
    get { NSColor(hex: defaults.string(forKey: Key.nightBackground) ?? "#423F44") }
    set {
      defaults.set(newValue.HexString(), forKey: Key.nightBackground)
      NotifyChanged()
    }
  }

  var sidebarVisible: Bool {
    get { defaults.bool(forKey: Key.sidebarVisible) }
    set { defaults.set(newValue, forKey: Key.sidebarVisible) }
  }

  private func RegisterDefaults() {
    defaults.register(defaults: [
      Key.nightMode: false,
      Key.nightText: "#92D050",
      Key.nightBackground: "#423F44",
      Key.sidebarVisible: true
    ])
  }

  private func NotifyChanged() {
    NotificationCenter.default.post(name: .PDFViewerPreferencesChanged, object: self)
  }
}
