import AppKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
  private var windowControllers: [PDFWindowController] = []
  private var preferencesController: PreferencesController?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSWindow.allowsAutomaticWindowTabbing = true
    BuildMainMenu()
    // Finder may already have delivered openFiles during launch.
    if windowControllers.isEmpty {
      OpenEmptyWindow()
    }
  }

  func application(_ sender: NSApplication, openFiles filenames: [String]) {
    let urls = filenames.map { URL(fileURLWithPath: $0) }.filter { $0.pathExtension.lowercased() == "pdf" }

    for url in urls {
      if let currentController = CurrentPDFWindowController(), !currentController.viewerController.hasDocument {
        currentController.Open(url: url)
      } else {
        OpenPdf(url: url, asNewTab: true, relativeTo: CurrentPDFWindowController())
      }
    }

    sender.reply(toOpenOrPrint: .success)
  }

  @objc func OpenDocument(_ sender: Any?) {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.pdf]
    panel.allowsMultipleSelection = true
    panel.canChooseDirectories = false
    panel.canChooseFiles = true

    let response = panel.runModal()
    guard response == .OK else {
      return
    }

    for url in panel.urls {
      if let currentController = CurrentPDFWindowController(), !currentController.viewerController.hasDocument {
        currentController.Open(url: url)
      } else {
        OpenPdf(url: url, asNewTab: true, relativeTo: CurrentPDFWindowController())
      }
    }
  }

  @objc func CloseWindow(_ sender: Any?) {
    NSApp.keyWindow?.performClose(sender)
  }

  @objc func ShowSettings(_ sender: Any?) {
    if preferencesController == nil {
      preferencesController = PreferencesController()
    }

    preferencesController?.showWindow(sender)
    preferencesController?.window?.makeKeyAndOrderFront(sender)
  }

  @objc func ToggleSidebar(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.ToggleSidebar(sender)
  }

  @objc func ZoomIn(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.ZoomIn(sender)
  }

  @objc func ZoomOut(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.ZoomOut(sender)
  }

  @objc func Find(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.Find()
  }

  @objc func FindNext(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.FindNext()
  }

  @objc func CheckSpellingInPDF(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.CheckSpellingInPDF()
  }

  @objc func RotatePage(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.RotatePage(sender)
  }

  @objc func ToggleFullScreen(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.ToggleFullScreen(sender)
  }

  @objc func ToggleNightView(_ sender: Any?) {
    CurrentPDFWindowController()?.viewerController.ToggleNightView(sender)
  }

  private func OpenEmptyWindow() {
    let controller = MakeWindowController()
    controller.showWindow(nil)
    controller.window?.makeKeyAndOrderFront(nil)
  }

  private func OpenPdf(url: URL,
                       asNewTab: Bool,
                       relativeTo relativeController: PDFWindowController?) {
    let existingWindow = relativeController?.window
    let controller = MakeWindowController()

    controller.showWindow(nil)
    controller.Open(url: url)

    if asNewTab, let existingWindow, let newWindow = controller.window, existingWindow !== newWindow {
      existingWindow.addTabbedWindow(newWindow, ordered: .above)
      newWindow.makeKeyAndOrderFront(nil)
    } else {
      controller.window?.makeKeyAndOrderFront(nil)
    }
  }

  private func MakeWindowController() -> PDFWindowController {
    let controller = PDFWindowController()

    controller.onWindowClosed = { [weak self] closedController in
      self?.RemoveWindowController(closedController)
    }

    controller.onOpenRequested = { [weak self] sourceController in
      self?.OpenDocumentFromController(sourceController)
    }

    controller.onDroppedPdf = { [weak self] url, sourceController in
      self?.OpenPdf(url: url, asNewTab: true, relativeTo: sourceController)
    }

    controller.viewerController.onRenamed = { [weak self] oldURL, newURL in
      for openWindow in self?.windowControllers ?? [] {
        openWindow.viewerController.DidRename(oldURL, to: newURL)
      }
    }

    windowControllers.append(controller)
    return controller
  }

  private func OpenDocumentFromController(_ sourceController: PDFWindowController) {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.pdf]
    panel.allowsMultipleSelection = true
    panel.canChooseDirectories = false
    panel.canChooseFiles = true

    guard panel.runModal() == .OK else {
      return
    }

    for url in panel.urls {
      if !sourceController.viewerController.hasDocument {
        sourceController.Open(url: url)
      } else {
        OpenPdf(url: url, asNewTab: true, relativeTo: sourceController)
      }
    }
  }

  private func RemoveWindowController(_ controller: PDFWindowController) {
    let hadPDF = controller.viewerController.hasDocument
    windowControllers.removeAll { $0 === controller }
    guard hadPDF || windowControllers.isEmpty else { return }

    // Count documents, including background tabs and minimized windows.
    // Give AppKit time to finish closing and delivering any new open events.
    DispatchQueue.main.async { [weak self] in
      guard let self, !self.windowControllers.contains(where: { $0.viewerController.hasDocument })
      else { return }
      NSApp.terminate(nil)
    }
  }

  private func CurrentPDFWindowController() -> PDFWindowController? {
    let keyWindow = NSApp.keyWindow ?? NSApp.mainWindow

    if let match = windowControllers.first(where: { $0.window === keyWindow }) {
      return match
    }

    return windowControllers.last
  }

  private func MakeMenuItem(title: String, action: Selector, keyEquivalent: String) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
    item.target = self
    return item
  }

  private func BuildMainMenu() {
    let mainMenu = NSMenu(title: "Main Menu")
    NSApp.mainMenu = mainMenu

    BuildApplicationMenu(mainMenu)
    BuildFileMenu(mainMenu)
    BuildEditMenu(mainMenu)
    BuildViewMenu(mainMenu)
  }

  private func BuildApplicationMenu(_ mainMenu: NSMenu) {
    let appMenuItem = NSMenuItem()
    mainMenu.addItem(appMenuItem)

    let appMenu = NSMenu(title: "PDFViewer")
    appMenuItem.submenu = appMenu

    appMenu.addItem(MakeMenuItem(title: "Settings…",
                                 action: #selector(ShowSettings(_:)),
                                 keyEquivalent: ","))
    appMenu.addItem(.separator())
    appMenu.addItem(NSMenuItem(title: "Quit PDFViewer",
                               action: #selector(NSApplication.terminate(_:)),
                               keyEquivalent: "q"))
  }

  private func BuildFileMenu(_ mainMenu: NSMenu) {
    let fileMenuItem = NSMenuItem()
    mainMenu.addItem(fileMenuItem)

    let fileMenu = NSMenu(title: "File")
    fileMenuItem.submenu = fileMenu

    fileMenu.addItem(MakeMenuItem(title: "Open…",
                                  action: #selector(OpenDocument(_:)),
                                  keyEquivalent: "o"))
    fileMenu.addItem(MakeMenuItem(title: "Close",
                                  action: #selector(CloseWindow(_:)),
                                  keyEquivalent: "w"))
  }

  private func BuildEditMenu(_ mainMenu: NSMenu) {
    let editMenuItem = NSMenuItem()
    mainMenu.addItem(editMenuItem)

    let editMenu = NSMenu(title: "Edit")
    editMenuItem.submenu = editMenu

    editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
    editMenu.addItem(NSMenuItem(title: "Copy",
                                action: #selector(NSText.copy(_:)),
                                keyEquivalent: "c"))
    editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
    editMenu.addItem(NSMenuItem(title: "Select All",
                                action: #selector(NSText.selectAll(_:)),
                                keyEquivalent: "a"))
    editMenu.addItem(.separator())
    editMenu.addItem(MakeMenuItem(title: "Find…", action: #selector(Find(_:)), keyEquivalent: "f"))
    editMenu.addItem(MakeMenuItem(title: "Find Next", action: #selector(FindNext(_:)), keyEquivalent: "g"))
    editMenu.addItem(.separator())
    editMenu.addItem(MakeMenuItem(title: "Check Spelling in PDF",
                                  action: #selector(CheckSpellingInPDF(_:)), keyEquivalent: ""))
  }

  private func BuildViewMenu(_ mainMenu: NSMenu) {
    let viewMenuItem = NSMenuItem()
    mainMenu.addItem(viewMenuItem)

    let viewMenu = NSMenu(title: "View")
    viewMenuItem.submenu = viewMenu

    viewMenu.addItem(MakeMenuItem(title: "Toggle Sidebar",
                                  action: #selector(ToggleSidebar(_:)),
                                  keyEquivalent: "s"))
    viewMenu.addItem(MakeMenuItem(title: "Zoom In",
                                  action: #selector(ZoomIn(_:)),
                                  keyEquivalent: "+"))
    viewMenu.addItem(MakeMenuItem(title: "Zoom Out",
                                  action: #selector(ZoomOut(_:)),
                                  keyEquivalent: "-"))
    viewMenu.addItem(MakeMenuItem(title: "Night View",
                                  action: #selector(ToggleNightView(_:)),
                                  keyEquivalent: "n"))
    viewMenu.addItem(MakeMenuItem(title: "Rotate Page 90° Clockwise",
                                  action: #selector(RotatePage(_:)), keyEquivalent: ""))
    viewMenu.addItem(MakeMenuItem(title: "Toggle Full Screen",
                                  action: #selector(ToggleFullScreen(_:)),
                                  keyEquivalent: ""))
  }
}
