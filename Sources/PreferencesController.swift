import AppKit

final class PreferencesController: NSWindowController {
  private let nightCheckbox = NSButton(checkboxWithTitle: "Enable Night View", target: nil, action: nil)
  private let textColorWell = NSColorWell()
  private let backgroundColorWell = NSColorWell()

  convenience init() {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 190),
                          styleMask: [.titled, .closable],
                          backing: .buffered,
                          defer: false)
    window.title = "PDFViewer Settings"
    window.isReleasedWhenClosed = false
    window.center()
    self.init(window: window)
    BuildInterface()
    LoadPreferences()
  }

  private func BuildInterface() {
    guard let contentView = window?.contentView else {
      return
    }

    let titleLabel = NSTextField(labelWithString: "Night View")
    titleLabel.font = .boldSystemFont(ofSize: 17)
    titleLabel.translatesAutoresizingMaskIntoConstraints = false

    let textLabel = NSTextField(labelWithString: "Text color")
    textLabel.translatesAutoresizingMaskIntoConstraints = false

    let backgroundLabel = NSTextField(labelWithString: "Background color")
    backgroundLabel.translatesAutoresizingMaskIntoConstraints = false

    nightCheckbox.target = self
    nightCheckbox.action = #selector(PreferenceChanged(_:))
    nightCheckbox.translatesAutoresizingMaskIntoConstraints = false

    textColorWell.target = self
    textColorWell.action = #selector(PreferenceChanged(_:))
    textColorWell.translatesAutoresizingMaskIntoConstraints = false

    backgroundColorWell.target = self
    backgroundColorWell.action = #selector(PreferenceChanged(_:))
    backgroundColorWell.translatesAutoresizingMaskIntoConstraints = false

    contentView.addSubview(titleLabel)
    contentView.addSubview(nightCheckbox)
    contentView.addSubview(textLabel)
    contentView.addSubview(textColorWell)
    contentView.addSubview(backgroundLabel)
    contentView.addSubview(backgroundColorWell)

    NSLayoutConstraint.activate([
      titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
      titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 22),

      nightCheckbox.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
      nightCheckbox.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),

      textLabel.topAnchor.constraint(equalTo: nightCheckbox.bottomAnchor, constant: 18),
      textLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),

      textColorWell.centerYAnchor.constraint(equalTo: textLabel.centerYAnchor),
      textColorWell.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 190),
      textColorWell.widthAnchor.constraint(equalToConstant: 64),
      textColorWell.heightAnchor.constraint(equalToConstant: 28),

      backgroundLabel.topAnchor.constraint(equalTo: textLabel.bottomAnchor, constant: 18),
      backgroundLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),

      backgroundColorWell.centerYAnchor.constraint(equalTo: backgroundLabel.centerYAnchor),
      backgroundColorWell.leadingAnchor.constraint(equalTo: textColorWell.leadingAnchor),
      backgroundColorWell.widthAnchor.constraint(equalTo: textColorWell.widthAnchor),
      backgroundColorWell.heightAnchor.constraint(equalTo: textColorWell.heightAnchor)
    ])
  }

  private func LoadPreferences() {
    let preferences = Preferences.shared
    nightCheckbox.state = preferences.nightMode ? .on : .off
    textColorWell.color = preferences.nightTextColor
    backgroundColorWell.color = preferences.nightBackgroundColor
  }

  @objc private func PreferenceChanged(_ sender: Any?) {
    let preferences = Preferences.shared
    preferences.nightMode = nightCheckbox.state == .on
    preferences.nightTextColor = textColorWell.color
    preferences.nightBackgroundColor = backgroundColorWell.color
  }
}
