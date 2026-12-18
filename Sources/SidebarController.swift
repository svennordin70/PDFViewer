import AppKit
import PDFKit

final class SidebarController: NSViewController,
                              NSOutlineViewDataSource,
                              NSOutlineViewDelegate,
                              NSTableViewDataSource,
                              NSTableViewDelegate {
  var onOutlineSelected: ((PDFOutline) -> Void)?
  var onSearchSelected: ((SearchHit) -> Void)?

  private let modeControl = NSSegmentedControl(labels: ["Outline", "Search", "Spelling"],
                                               trackingMode: .selectOne,
                                               target: nil,
                                               action: nil)
  private let outlineView = NSOutlineView()
  private let outlineScrollView = NSScrollView()
  private let searchTableView = NSTableView()
  private let searchScrollView = NSScrollView()
  private let emptyLabel = NSTextField(labelWithString: "Open a PDF to see its outline.")

  private var outlineRoot: PDFOutline?
  private var searchHits: [SearchHit] = []
  private var spellingHits: [SearchHit] = []
  private var displayedHits: [SearchHit] {
    modeControl.selectedSegment == 2 ? spellingHits : searchHits
  }
  private var selectedMatch = -1
  private var updatingSelection = false
  private weak var document: PDFDocument?
  private var spellingRun = 0
  private var spellingStatus = ""
  private var checkedText = false
  private let outlineScrolling = NightScrolling()
  private let resultScrolling = NightScrolling()

  func SetNightScrolling(_ enabled: Bool) {
    outlineScrolling.update(outlineScrollView, enabled: enabled)
    resultScrolling.update(searchScrollView, enabled: enabled)
  }

  override func loadView() {
    view = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 700))
    BuildInterface()
  }

  func Load(document: PDFDocument?) {
    self.document = document
    spellingRun += 1
    spellingHits.removeAll()
    searchHits.removeAll()
    selectedMatch = -1
    ShowOutline()
    outlineRoot = document?.outlineRoot
    outlineView.reloadData()
    outlineView.expandItem(nil, expandChildren: false)
    UpdateEmptyLabel()
  }

  func ShowSearchResults(_ hits: [SearchHit]) {
    searchHits = hits
    selectedMatch = -1
    modeControl.selectedSegment = 1
    ShowSelectedMode()
    SelectNextMatch()
  }

  func SelectNextMatch() {
    if modeControl.selectedSegment != 1 {
      modeControl.selectedSegment = 1
      ShowSelectedMode()
    }
    guard let row = DocumentActions.nextMatch(after: selectedMatch, count: searchHits.count) else {
      return
    }
    selectedMatch = row
    HighlightMatch()
    onSearchSelected?(searchHits[row])
  }

  private func HighlightMatch() {
    guard searchHits.indices.contains(selectedMatch) else { return }
    updatingSelection = true
    searchTableView.selectRowIndexes(IndexSet(integer: selectedMatch), byExtendingSelection: false)
    searchTableView.scrollRowToVisible(selectedMatch)
    updatingSelection = false
  }

  func CheckSpelling() {
    modeControl.selectedSegment = 2
    ShowSelectedMode()
  }

  // Process one page per main queue turn. Switching modes cancels outstanding work.
  private func CheckPage(_ index: Int, run: Int) {
    guard run == spellingRun, let document else { return }
    guard index < document.pageCount else {
      spellingStatus = checkedText ? "No spelling issues found." : "No selectable text to check."
      UpdateEmptyLabel()
      return
    }
    spellingStatus = "Checking page \(index + 1) of \(document.pageCount)…"
    if let page = document.page(at: index), let text = page.string,
       !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      checkedText = true
      let hits = PDFSpelling.hits(on: page, index: index, text: text)
      if !hits.isEmpty {
        spellingHits.append(contentsOf: hits)
        searchTableView.noteNumberOfRowsChanged()
      }
    }
    UpdateEmptyLabel()
    DispatchQueue.main.async { [weak self] in self?.CheckPage(index + 1, run: run) }
  }

  func ShowOutline() {
    modeControl.selectedSegment = 0
    ShowSelectedMode()
  }

  private func BuildInterface() {
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

    modeControl.selectedSegment = 0
    modeControl.target = self
    modeControl.action = #selector(ModeChanged(_:))
    modeControl.translatesAutoresizingMaskIntoConstraints = false

    ConfigureOutlineView()
    ConfigureSearchTableView()
    ConfigureEmptyLabel()

    view.addSubview(modeControl)
    view.addSubview(outlineScrollView)
    view.addSubview(searchScrollView)
    view.addSubview(emptyLabel)

    NSLayoutConstraint.activate([
      modeControl.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
      modeControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
      modeControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

      outlineScrollView.topAnchor.constraint(equalTo: modeControl.bottomAnchor, constant: 8),
      outlineScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      outlineScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      outlineScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      searchScrollView.topAnchor.constraint(equalTo: modeControl.bottomAnchor, constant: 8),
      searchScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      searchScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      searchScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      emptyLabel.centerXAnchor.constraint(equalTo: outlineScrollView.centerXAnchor),
      emptyLabel.centerYAnchor.constraint(equalTo: outlineScrollView.centerYAnchor),
      emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
      emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
    ])

    ShowSelectedMode()
    UpdateEmptyLabel()
  }

  private func ConfigureOutlineView() {
    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("OutlineColumn"))
    column.title = "Outline"
    column.width = 280

    outlineView.addTableColumn(column)
    outlineView.outlineTableColumn = column
    outlineView.headerView = nil
    outlineView.rowHeight = 24
    outlineView.dataSource = self
    outlineView.delegate = self

    outlineScrollView.documentView = outlineView
    outlineScrollView.hasVerticalScroller = true
    outlineScrollView.hasHorizontalScroller = false
    outlineScrollView.translatesAutoresizingMaskIntoConstraints = false
  }

  private func ConfigureSearchTableView() {
    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("SearchColumn"))
    column.title = "Results"
    column.width = 280

    searchTableView.addTableColumn(column)
    searchTableView.headerView = nil
    searchTableView.rowHeight = 36
    searchTableView.dataSource = self
    searchTableView.delegate = self

    searchScrollView.documentView = searchTableView
    searchScrollView.hasVerticalScroller = true
    searchScrollView.hasHorizontalScroller = false
    searchScrollView.translatesAutoresizingMaskIntoConstraints = false
  }

  private func ConfigureEmptyLabel() {
    emptyLabel.alignment = .center
    emptyLabel.lineBreakMode = .byWordWrapping
    emptyLabel.maximumNumberOfLines = 3
    emptyLabel.textColor = .secondaryLabelColor
    emptyLabel.font = .systemFont(ofSize: 13)
    emptyLabel.translatesAutoresizingMaskIntoConstraints = false
  }

  @objc private func ModeChanged(_ sender: NSSegmentedControl) {
    ShowSelectedMode()
  }

  private func ShowSelectedMode() {
    spellingRun += 1
    let showOutline = modeControl.selectedSegment == 0
    if modeControl.selectedSegment == 2 {
      spellingHits.removeAll()
      checkedText = false
      spellingStatus = document == nil ? "Open a PDF to check spelling." : "Checking spelling…"
      let run = spellingRun
      DispatchQueue.main.async { [weak self] in self?.CheckPage(0, run: run) }
    }
    updatingSelection = true
    searchTableView.deselectAll(nil)
    searchTableView.reloadData()
    updatingSelection = false
    if modeControl.selectedSegment == 1 { HighlightMatch() }
    outlineScrollView.isHidden = !showOutline
    searchScrollView.isHidden = showOutline
    UpdateEmptyLabel()
  }

  private func UpdateEmptyLabel() {
    switch modeControl.selectedSegment {
    case 1:
      emptyLabel.stringValue = "No matches."
      emptyLabel.isHidden = !searchHits.isEmpty
    case 2:
      emptyLabel.stringValue = spellingStatus
      emptyLabel.isHidden = !spellingHits.isEmpty
    default:
      emptyLabel.stringValue = document == nil ? "Open a PDF to see its outline." : "No outline."
      emptyLabel.isHidden = (outlineRoot?.numberOfChildren ?? 0) > 0
    }
  }

  func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
    let node = item as? PDFOutline ?? outlineRoot
    return node?.numberOfChildren ?? 0
  }

  func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
    let node = item as? PDFOutline ?? outlineRoot
    return node?.child(at: index) as Any
  }

  func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
    guard let node = item as? PDFOutline else {
      return false
    }

    return node.numberOfChildren > 0
  }

  func outlineView(_ outlineView: NSOutlineView,
                   viewFor tableColumn: NSTableColumn?,
                   item: Any) -> NSView? {
    guard let node = item as? PDFOutline else {
      return nil
    }

    let identifier = NSUserInterfaceItemIdentifier("OutlineCell")
    let cell = outlineView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView ?? NSTableCellView()
    cell.identifier = identifier

    let textField: NSTextField
    if let existingTextField = cell.textField {
      textField = existingTextField
    } else {
      textField = NSTextField(labelWithString: "")
      textField.font = .systemFont(ofSize: 13)
      textField.lineBreakMode = .byTruncatingTail
      textField.translatesAutoresizingMaskIntoConstraints = false
      cell.addSubview(textField)
      cell.textField = textField

      NSLayoutConstraint.activate([
        textField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
        textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
        textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
      ])
    }

    textField.stringValue = node.label ?? "Untitled"
    return cell
  }

  func outlineViewSelectionDidChange(_ notification: Notification) {
    let row = outlineView.selectedRow
    guard row >= 0, let node = outlineView.item(atRow: row) as? PDFOutline else {
      return
    }

    onOutlineSelected?(node)
  }

  func numberOfRows(in tableView: NSTableView) -> Int {
    return displayedHits.count
  }

  func tableView(_ tableView: NSTableView,
                 viewFor tableColumn: NSTableColumn?,
                 row: Int) -> NSView? {
    guard row >= 0, row < displayedHits.count else {
      return nil
    }

    let identifier = NSUserInterfaceItemIdentifier("SearchCell")
    let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView ?? NSTableCellView()
    cell.identifier = identifier

    let textField: NSTextField
    if let existingTextField = cell.textField {
      textField = existingTextField
    } else {
      textField = NSTextField(labelWithString: "")
      textField.font = .systemFont(ofSize: 12)
      textField.lineBreakMode = .byTruncatingTail
      textField.maximumNumberOfLines = 2
      textField.translatesAutoresizingMaskIntoConstraints = false
      cell.addSubview(textField)
      cell.textField = textField

      NSLayoutConstraint.activate([
        textField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
        textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
        textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
      ])
    }

    textField.stringValue = displayedHits[row].displayText
    cell.toolTip = textField.stringValue
    return cell
  }

  func tableViewSelectionDidChange(_ notification: Notification) {
    guard !updatingSelection, notification.object as? NSTableView === searchTableView else {
      return
    }

    let row = searchTableView.selectedRow
    guard row >= 0, row < displayedHits.count else {
      return
    }

    if modeControl.selectedSegment == 1 { selectedMatch = row }
    onSearchSelected?(displayedHits[row])
  }
}
