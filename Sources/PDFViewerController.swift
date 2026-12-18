import AppKit
import CoreImage
import PDFKit
import QuartzCore
import UniformTypeIdentifiers

final class PDFViewerController: NSViewController, NSToolbarDelegate, NSSearchFieldDelegate {
  var onOpenRequested: (() -> Void)?
  var onDroppedPdf: ((URL) -> Void)?
  var onCloseRequested: (() -> Void)?

  private let splitView = NSSplitView()
  private let sidebarController = SidebarController()
  private let pdfView = PDFView()
  private let header = DocumentHeader(frame: .zero)
  private var searchField: NSSearchField { header.search }
  private var lastQuery: String?
  private let nightScrolling = NightScrolling()
  private weak var filteredView: NSView?
  private var fileIdentity: DocumentActions.FileIdentity?
  var onRenamed: ((URL, URL) -> Void)?

  private var sidebarWidthConstraint: NSLayoutConstraint?
  private var sidebarVisible = Preferences.shared.sidebarVisible
  private var documentURL: URL?
  private var toolbar: NSToolbar?

  private enum ToolbarIdentifier {
    static let main          = NSToolbar.Identifier("PDFViewerToolbar")
    static let open          = NSToolbarItem.Identifier("Open")
    static let close         = NSToolbarItem.Identifier("Close")
    static let sidebar       = NSToolbarItem.Identifier("Sidebar")
    static let zoomIn        = NSToolbarItem.Identifier("ZoomIn")
    static let zoomOut       = NSToolbarItem.Identifier("ZoomOut")
    static let selectText    = NSToolbarItem.Identifier("SelectText")
    static let fullScreen    = NSToolbarItem.Identifier("FullScreen")
    static let nightView     = NSToolbarItem.Identifier("NightView")
  }

  override func loadView() {
    let dropView = PDFDropView(frame: NSRect(x: 0, y: 0, width: 900, height: 700))
    dropView.onPdfDropped = { [weak self] url in
      self?.onDroppedPdf?(url)
    }
    view = dropView
    BuildInterface()
    ConnectSidebarCallbacks()
    ObservePreferences()
  }

  override func viewWillAppear() {
    super.viewWillAppear()
    InstallToolbarIfNeeded()
    if let documentURL { UpdateTitle(documentURL) }
    UpdatePage()
    ApplyAppearance()
  }

  override func viewDidLayout() {
    super.viewDidLayout()
    if pdfView.documentView !== filteredView { ApplyAppearance() }
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  var hasDocument: Bool {
    return pdfView.document != nil
  }

  func Open(url: URL) {
    guard let document = PDFDocument(url: url) else {
      ShowError("Unable to open PDF", "PDFViewer could not read: \(url.path)")
      return
    }

    _ = view  // Install observers even when Finder opens a file at launch.
    documentURL = url
    fileIdentity = DocumentActions.FileIdentity(url)
    lastQuery = nil
    searchField.stringValue = ""
    pdfView.document = document
    pdfView.autoScales = true
    pdfView.scaleFactor = pdfView.scaleFactorForSizeToFit
    sidebarController.Load(document: document)
    UpdateTitle(url)
    UpdatePage()
    ApplyAppearance()
  }

  private func UpdateTitle(_ url: URL) {
    header.setDocument(url)
    view.window?.title = url.lastPathComponent
  }

  private func Rename(_ input: String) {
    guard let url = documentURL else { return }
    do {
      let target = try DocumentActions.rename(url, identity: fileIdentity, to: input)
      if target != url { onRenamed?(url, target) }
    } catch {
      ShowError("Could not rename PDF", error.localizedDescription)
    }
  }

  func DidRename(_ oldURL: URL, to newURL: URL) {
    guard documentURL?.standardizedFileURL == oldURL.standardizedFileURL else { return }
    documentURL = newURL
    UpdateTitle(newURL)
  }

  @objc private func PageChanged(_ notification: Notification) {
    UpdatePage()
  }

  private func UpdatePage() {
    let document = pdfView.document
    let index = pdfView.currentPage.flatMap { document?.index(for: $0) }
    header.setPage(index, count: document?.pageCount ?? 0)
  }

  @objc func RotatePage(_ sender: Any?) {
    guard let page = pdfView.currentPage else { return }
    page.rotation = DocumentActions.rotatedClockwise(page.rotation)
    pdfView.layoutDocumentView()
    pdfView.go(to: page)
    UpdatePage()
    ApplyAppearance()
  }

  func MakeToolbar() -> NSToolbar {
    let toolbar = NSToolbar(identifier: ToolbarIdentifier.main)
    toolbar.delegate = self
    toolbar.displayMode = .iconOnly
    toolbar.allowsUserCustomization = true
    toolbar.autosavesConfiguration = true
    self.toolbar = toolbar
    return toolbar
  }

  private func BuildInterface() {
    ConfigureSplitView()
    ConfigurePDFView()
    ConfigureSearchField()

    addChild(sidebarController)
    view.addSubview(header)
    header.translatesAutoresizingMaskIntoConstraints = false
    header.rotate.target = self
    header.rotate.action = #selector(RotatePage(_:))
    header.onRename = { [weak self] in self?.Rename($0) }
    header.setPage(nil, count: 0)
    view.addSubview(splitView)
    splitView.addArrangedSubview(sidebarController.view)
    splitView.addArrangedSubview(pdfView)

    splitView.translatesAutoresizingMaskIntoConstraints = false
    sidebarController.view.translatesAutoresizingMaskIntoConstraints = false
    pdfView.translatesAutoresizingMaskIntoConstraints = false

    sidebarWidthConstraint = sidebarController.view.widthAnchor.constraint(equalToConstant: 310)
    sidebarWidthConstraint?.isActive = true

    NSLayoutConstraint.activate([
      header.topAnchor.constraint(equalTo: view.topAnchor),
      header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      splitView.topAnchor.constraint(equalTo: header.bottomAnchor),
      splitView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      splitView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      splitView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
    ])

    SetSidebarVisible(sidebarVisible)
  }

  private func ConfigureSplitView() {
    splitView.isVertical = true
    splitView.dividerStyle = .thin
  }

  private func ConfigurePDFView() {
    pdfView.displayMode = .singlePageContinuous
    pdfView.displayDirection = .vertical
    pdfView.displaysPageBreaks = true
    pdfView.autoScales = true
    pdfView.minScaleFactor = 0.20
    pdfView.maxScaleFactor = 6.0
    pdfView.backgroundColor = Preferences.shared.nightBackgroundColor
    pdfView.wantsLayer = true
    NotificationCenter.default.addObserver(self, selector: #selector(PageChanged(_:)),
                                           name: .PDFViewPageChanged, object: pdfView)
  }

  private func ConfigureSearchField() {
    searchField.placeholderString = "Search PDF"
    searchField.delegate = self
    searchField.target = self
    searchField.action = #selector(PerformSearch(_:))
  }

  private func ConnectSidebarCallbacks() {
    sidebarController.onOutlineSelected = { [weak self] outline in
      self?.GoToOutline(outline)
    }

    sidebarController.onSearchSelected = { [weak self] hit in
      self?.GoToSearchHit(hit)
    }
  }

  private func ObservePreferences() {
    NotificationCenter.default.addObserver(self,
                                           selector: #selector(PreferencesChanged(_:)),
                                           name: .PDFViewerPreferencesChanged,
                                           object: nil)
  }

  @objc private func PreferencesChanged(_ notification: Notification) {
    ApplyAppearance()
  }

  private func InstallToolbarIfNeeded() {
    guard let window = view.window, window.toolbar == nil else {
      return
    }

    window.toolbar = MakeToolbar()
  }

  @objc func OpenDocument(_ sender: Any?) {
    onOpenRequested?()
  }

  @objc func CloseDocument(_ sender: Any?) {
    onCloseRequested?()
  }

  @objc func ToggleSidebar(_ sender: Any?) {
    SetSidebarVisible(!sidebarVisible)
  }

  @objc func ZoomIn(_ sender: Any?) {
    pdfView.zoomIn(sender)
  }

  @objc func ZoomOut(_ sender: Any?) {
    pdfView.zoomOut(sender)
  }

  @objc func ToggleFullScreen(_ sender: Any?) {
    view.window?.toggleFullScreen(sender)
  }

  @objc func EnableTextSelection(_ sender: Any?) {
    view.window?.makeFirstResponder(pdfView)
  }

  @objc func ToggleNightView(_ sender: Any?) {
    Preferences.shared.nightMode.toggle()
  }

  func Find() {
    guard hasDocument else { return }
    view.window?.makeFirstResponder(searchField)
    searchField.selectText(nil)
  }

  func controlTextDidBeginEditing(_ notification: Notification) {
    if let text = searchField.currentEditor() as? NSTextView {
      text.isContinuousSpellCheckingEnabled = true
      text.isAutomaticSpellingCorrectionEnabled = false
    }
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    guard control === searchField, selector == #selector(NSResponder.insertNewline(_:)) else {
      return false
    }
    FindNext()
    return true
  }

  func FindNext() {
    guard !searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      Find()
      return
    }
    PerformSearch(nil)
  }

  func CheckSpellingInPDF() {
    guard hasDocument else { return }
    if !sidebarVisible { SetSidebarVisible(true) }
    sidebarController.CheckSpelling()
  }

  @objc func PerformSearch(_ sender: Any?) {
    let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty, let document = pdfView.document else {
      lastQuery = nil
      pdfView.clearSelection()
      sidebarController.ShowSearchResults([])
      return
    }
    // A delayed search-field action may arrive after an explicit Find Next.
    if query == lastQuery && sender != nil { return }
    if !sidebarVisible { SetSidebarVisible(true) }
    if query == lastQuery {
      sidebarController.SelectNextMatch()
      return
    }
    lastQuery = query
    let selections = document.findString(query, withOptions: [.caseInsensitive])
    if selections.isEmpty { pdfView.clearSelection() }
    sidebarController.ShowSearchResults(BuildSearchHits(from: selections, document: document))
  }

  private func BuildSearchHits(from selections: [PDFSelection], document: PDFDocument) -> [SearchHit] {
    return selections.map { selection in
      let page = selection.pages.first
      let pageIndex = page.map { document.index(for: $0) } ?? -1
      let snippet = CleanSnippet(selection.string ?? "")
      return SearchHit(selection: selection, pageIndex: pageIndex, snippet: snippet)
    }
  }

  private func CleanSnippet(_ text: String) -> String {
    let oneLine = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    let trimmed = oneLine.trimmingCharacters(in: .whitespacesAndNewlines)

    if trimmed.count <= 120 {
      return trimmed
    }

    return String(trimmed.prefix(117)) + "…"
  }

  private func SetSidebarVisible(_ visible: Bool) {
    sidebarVisible = visible
    Preferences.shared.sidebarVisible = visible
    sidebarController.view.isHidden = !visible
    sidebarWidthConstraint?.constant = visible ? 310 : 0
    splitView.adjustSubviews()
  }

  private func GoToOutline(_ outline: PDFOutline) {
    if let destination = outline.destination {
      pdfView.go(to: destination)
      return
    }

    if let action = outline.action as? PDFActionGoTo {
      pdfView.go(to: action.destination)
    }
  }

  private func GoToSearchHit(_ hit: SearchHit) {
    pdfView.setCurrentSelection(hit.selection, animate: true)
    pdfView.go(to: hit.selection)
    CenterSelection(hit.selection)
  }

  private func CenterSelection(_ selection: PDFSelection) {
    guard let page = selection.pages.first else {
      return
    }

    let bounds = selection.bounds(for: page)
    guard !bounds.isEmpty else {
      return
    }

    DispatchQueue.main.async { [weak self] in
      guard let self else {
        return
      }

      let rectInView = self.pdfView.convert(bounds, from: page)
      let centeredRect = rectInView.insetBy(dx: -80, dy: -220)
      self.pdfView.scrollToVisible(centeredRect)
    }
  }

  private func ApplyAppearance() {
    let preferences = Preferences.shared

    CATransaction.begin()
    CATransaction.setDisableActions(true)

    // Filtering PDFView itself also recolors its scrollbars.
    let content = pdfView.documentView
    if filteredView !== content {
      filteredView?.contentFilters = []
      filteredView = content
    }
    nightScrolling.update(content?.enclosingScrollView, enabled: preferences.nightMode)
    sidebarController.SetNightScrolling(preferences.nightMode)
    if preferences.nightMode {
      ApplyNightAppearance(preferences)
    } else {
      ApplyNormalAppearance()
    }

    CATransaction.commit()
  }

  private func ApplyNightAppearance(_ preferences: Preferences) {
    let background = preferences.nightBackgroundColor
    let textColor = preferences.nightTextColor

    pdfView.backgroundColor = background
    pdfView.layer?.backgroundColor = background.cgColor
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    filteredView?.wantsLayer = true
    filteredView?.layerUsesCoreImageFilters = true
    filteredView?.contentFilters = BuildNightFilters(background: background, textColor: textColor)
  }

  private func ApplyNormalAppearance() {
    filteredView?.contentFilters = []
    filteredView?.layerUsesCoreImageFilters = false
    pdfView.backgroundColor = .controlBackgroundColor
    pdfView.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
  }

  private func BuildNightFilters(background: NSColor, textColor: NSColor) -> [CIFilter] {
    var filters: [CIFilter] = []

    if let invert = CIFilter(name: "CIColorInvert") {
      filters.append(invert)
    }

    if let falseColor = CIFilter(name: "CIFalseColor") {
      falseColor.setValue(CIColor(pdfViewerColor: background), forKey: "inputColor0")
      falseColor.setValue(CIColor(pdfViewerColor: textColor), forKey: "inputColor1")
      filters.append(falseColor)
    }

    return filters
  }

  private func ShowError(_ title: String, _ message: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .warning
    alert.runModal()
  }

  func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    return [
      ToolbarIdentifier.open,
      ToolbarIdentifier.close,
      ToolbarIdentifier.sidebar,
      ToolbarIdentifier.zoomIn,
      ToolbarIdentifier.zoomOut,
      ToolbarIdentifier.selectText,
      ToolbarIdentifier.fullScreen,
      ToolbarIdentifier.nightView,
      .flexibleSpace,
      .space
    ]
  }

  func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    return [
      ToolbarIdentifier.open,
      ToolbarIdentifier.close,
      .space,
      ToolbarIdentifier.sidebar,
      .space,
      ToolbarIdentifier.zoomOut,
      ToolbarIdentifier.zoomIn,
      ToolbarIdentifier.selectText,
      ToolbarIdentifier.nightView,
      .flexibleSpace,
      ToolbarIdentifier.fullScreen
    ]
  }

  func toolbar(_ toolbar: NSToolbar,
               itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
               willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
    return MakeToolbarItem(itemIdentifier)
  }

  private func MakeToolbarItem(_ identifier: NSToolbarItem.Identifier) -> NSToolbarItem? {
    let item = NSToolbarItem(itemIdentifier: identifier)

    switch identifier {
    case ToolbarIdentifier.open:
      ConfigureToolbarItem(item, label: "Open", symbol: "folder", action: #selector(OpenDocument(_:)))
    case ToolbarIdentifier.close:
      ConfigureToolbarItem(item, label: "Close", symbol: "xmark.circle", action: #selector(CloseDocument(_:)))
    case ToolbarIdentifier.sidebar:
      ConfigureToolbarItem(item, label: "Sidebar", symbol: "sidebar.left", action: #selector(ToggleSidebar(_:)))
    case ToolbarIdentifier.zoomIn:
      ConfigureToolbarItem(item, label: "Zoom In", symbol: "plus.magnifyingglass", action: #selector(ZoomIn(_:)))
    case ToolbarIdentifier.zoomOut:
      ConfigureToolbarItem(item, label: "Zoom Out", symbol: "minus.magnifyingglass", action: #selector(ZoomOut(_:)))
    case ToolbarIdentifier.selectText:
      ConfigureToolbarItem(item, label: "Select Text", symbol: "selection.pin.in.out", action: #selector(EnableTextSelection(_:)))
    case ToolbarIdentifier.fullScreen:
      ConfigureToolbarItem(item, label: "Full Screen", symbol: "arrow.up.left.and.arrow.down.right", action: #selector(ToggleFullScreen(_:)))
    case ToolbarIdentifier.nightView:
      ConfigureToolbarItem(item, label: "Night View", symbol: "moon", action: #selector(ToggleNightView(_:)))
    default:
      return nil // Ignore obsolete identifiers in saved toolbar layouts.
    }

    return item
  }

  private func ConfigureToolbarItem(_ item: NSToolbarItem,
                                    label: String,
                                    symbol: String,
                                    action: Selector) {
    item.label = label
    item.paletteLabel = label
    item.toolTip = label
    item.target = self
    item.action = action
    item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
  }
}
