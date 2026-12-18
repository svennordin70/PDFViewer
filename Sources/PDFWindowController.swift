import AppKit

final class PDFWindowController: NSWindowController, NSWindowDelegate {
  let viewerController = PDFViewerController()
  var onWindowClosed: ((PDFWindowController) -> Void)?
  var onOpenRequested: ((PDFWindowController) -> Void)?
  var onDroppedPdf: ((URL, PDFWindowController) -> Void)?

  convenience init() {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 760),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered,
                          defer: false)
    window.title = "PDFViewer"
    window.titleVisibility = .hidden
    window.contentMinSize = NSSize(width: 600, height: 340)
    window.tabbingMode = .preferred
    window.tabbingIdentifier = "PDFViewerDocument"
    window.collectionBehavior.insert(.fullScreenPrimary)
    window.isReleasedWhenClosed = false

    self.init(window: window)

    window.contentViewController = viewerController
    window.delegate = self
    ConfigureWindowFrame(window)
    ConnectViewerCallbacks()
  }

  func Open(url: URL) {
    viewerController.Open(url: url)
  }

  func windowWillClose(_ notification: Notification) {
    onWindowClosed?(self)
  }

  private func ConfigureWindowFrame(_ window: NSWindow) {
    let autosaveName = "PDFViewerMainWindow"

    if !window.setFrameUsingName(autosaveName) {
      ApplyDefaultWindowFrame(window)
    }

    window.setFrameAutosaveName(autosaveName)
  }

  private func ApplyDefaultWindowFrame(_ window: NSWindow) {
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let width = max(760, screen.width * 0.50)
    let height = max(620, screen.height * 0.80)
    let x = screen.midX - width / 2.0
    let y = screen.midY - height / 2.0
    window.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
  }

  private func ConnectViewerCallbacks() {
    viewerController.onOpenRequested = { [weak self] in
      guard let self else {
        return
      }
      self.onOpenRequested?(self)
    }

    viewerController.onDroppedPdf = { [weak self] url in
      guard let self else {
        return
      }
      self.onDroppedPdf?(url, self)
    }

    viewerController.onCloseRequested = { [weak self] in
      self?.window?.performClose(nil)
    }
  }
}
