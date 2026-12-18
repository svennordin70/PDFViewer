import AppKit
import PDFKit

final class SidebarController: NSViewController,
                              NSOutlineViewDataSource,
                              NSOutlineViewDelegate,
                              NSTableViewDataSource,
                              NSTableViewDelegate {
  var onOutlineSelected: ((PDFOutline) -> Void)?
  var onSearchSelected: ((SearchHit) -> Void)?

  private let modeControl = NSSegmentedControl(labels: ["Outline", "Search"],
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

  override func loadView() {
    view = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 700))
    BuildInterface()
  }

  func Load(document: PDFDocument?) {
    outlineRoot = document?.outlineRoot
    outlineView.reloadData()
    outlineView.expandItem(nil, expandChildren: false)
    UpdateEmptyLabel()
  }

  func ShowSearchResults(_ hits: [SearchHit]) {
    searchHits = hits
    searchTableView.reloadData()
    modeControl.selectedSegment = 1
    ShowSelectedMode()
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
    let showOutline = modeControl.selectedSegment == 0
    outlineScrollView.isHidden = !showOutline
    searchScrollView.isHidden = showOutline
    UpdateEmptyLabel()
  }

  private func UpdateEmptyLabel() {
    let showOutline = modeControl.selectedSegment == 0
    let hasOutline = outlineRoot?.numberOfChildren ?? 0 > 0
    emptyLabel.isHidden = !showOutline || hasOutline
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
    return searchHits.count
  }

  func tableView(_ tableView: NSTableView,
                 viewFor tableColumn: NSTableColumn?,
                 row: Int) -> NSView? {
    guard row >= 0, row < searchHits.count else {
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

    textField.stringValue = searchHits[row].displayText
    return cell
  }

  func tableViewSelectionDidChange(_ notification: Notification) {
    guard notification.object as? NSTableView === searchTableView else {
      return
    }

    let row = searchTableView.selectedRow
    guard row >= 0, row < searchHits.count else {
      return
    }

    onSearchSelected?(searchHits[row])
  }
}
