import AppKit

// Keep document controls out of the title bar and toolbar overflow menu.
final class DocumentHeader: NSView, NSTextFieldDelegate {
  let search = NSSearchField()
  let rotate = NSButton(title: "", target: nil, action: nil)
  private let filename = NSButton(title: "PDFViewer", target: nil, action: nil)
  private let editor = NSTextField()
  private let pages = NSTextField(labelWithString: "")
  private var url: URL?
  var onRename: ((String) -> Void)?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    filename.isBordered = false
    filename.alignment = .left
    filename.font = .systemFont(ofSize: 13, weight: .medium)
    filename.cell?.lineBreakMode = .byTruncatingMiddle
    filename.imagePosition = .imageLeading
    filename.target = self
    filename.action = #selector(beginRename(_:))
    filename.setContentHuggingPriority(.defaultLow, for: .horizontal)
    filename.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

    editor.delegate = self
    editor.isHidden = true
    editor.cell?.usesSingleLineMode = true
    editor.focusRingType = .exterior
    editor.toolTip = "Return to rename, Escape to cancel"
    editor.setAccessibilityLabel("Rename PDF")
    editor.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    editor.setContentHuggingPriority(.defaultLow, for: .horizontal)

    pages.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
    pages.textColor = .secondaryLabelColor
    pages.setContentCompressionResistancePriority(.required, for: .horizontal)
    pages.setContentHuggingPriority(.required, for: .horizontal)
    rotate.image = NSImage(systemSymbolName: "rotate.right", accessibilityDescription: "Rotate page clockwise")
    rotate.imagePosition = .imageOnly
    rotate.bezelStyle = .rounded
    rotate.toolTip = "Rotate current page 90° clockwise"
    let rule = NSBox()
    rule.boxType = .separator
    for control in [filename, editor, pages, rotate, search, rule] as [NSView] {
      addSubview(control)
      control.translatesAutoresizingMaskIntoConstraints = false
      if control !== rule {
        control.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
      }
    }
    let preferredSearchWidth = search.widthAnchor.constraint(equalToConstant: 230)
    preferredSearchWidth.priority = .defaultHigh
    NSLayoutConstraint.activate([
      heightAnchor.constraint(equalToConstant: 40),
      filename.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      filename.trailingAnchor.constraint(equalTo: pages.leadingAnchor, constant: -12),
      filename.widthAnchor.constraint(greaterThanOrEqualToConstant: 110),
      editor.leadingAnchor.constraint(equalTo: filename.leadingAnchor),
      editor.trailingAnchor.constraint(equalTo: filename.trailingAnchor),
      pages.trailingAnchor.constraint(equalTo: rotate.leadingAnchor, constant: -8),
      rotate.widthAnchor.constraint(equalToConstant: 36),
      rotate.trailingAnchor.constraint(equalTo: search.leadingAnchor, constant: -12),
      search.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      search.widthAnchor.constraint(greaterThanOrEqualToConstant: 140),
      preferredSearchWidth,
      rule.heightAnchor.constraint(equalToConstant: 1),
      rule.leadingAnchor.constraint(equalTo: leadingAnchor),
      rule.trailingAnchor.constraint(equalTo: trailingAnchor),
      rule.bottomAnchor.constraint(equalTo: bottomAnchor)
    ])
    setDocument(nil)
  }

  required init?(coder: NSCoder) { fatalError("Programmatic view") }

  func setDocument(_ url: URL?) {
    finishEditing()
    self.url = url
    filename.title = url?.lastPathComponent ?? "PDFViewer"
    filename.isEnabled = url != nil
    filename.image = url == nil ? nil : NSImage(systemSymbolName: "pencil", accessibilityDescription: "Rename")
    filename.toolTip = url.map { "Click to rename \($0.lastPathComponent)" }
    search.isEnabled = url != nil
  }

  func setPage(_ index: Int?, count: Int) {
    guard let index, (0..<count).contains(index) else {
      pages.stringValue = ""
      rotate.isEnabled = false
      return
    }
    pages.stringValue = "Page \(index + 1) of \(count)"
    rotate.isEnabled = true
  }

  @objc private func beginRename(_ sender: Any?) {
    guard let url, let window else { return }
    filename.isHidden = true
    editor.stringValue = url.lastPathComponent
    editor.isHidden = false
    guard window.makeFirstResponder(editor), let text = editor.currentEditor() as? NSTextView else {
      finishEditing()
      return
    }
    let stem = url.deletingPathExtension().lastPathComponent
    text.setSelectedRange(NSRange(location: 0, length: stem.utf16.count))
    text.isContinuousSpellCheckingEnabled = true
    text.isAutomaticSpellingCorrectionEnabled = false
  }

  private func finishEditing() {
    guard !editor.isHidden else { return }
    editor.abortEditing()
    editor.isHidden = true
    filename.isHidden = false
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    if selector == #selector(NSResponder.insertNewline(_:)) {
      let value = textView.string
      finishEditing()
      onRename?(value)
      return true
    }
    if selector == #selector(NSResponder.cancelOperation(_:)) {
      finishEditing()
      return true
    }
    return false
  }

  func controlTextDidEndEditing(_ notification: Notification) {
    // A focus change alone must never rename a file.
    editor.isHidden = true
    filename.isHidden = false
  }
}
