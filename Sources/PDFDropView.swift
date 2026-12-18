import AppKit
import UniformTypeIdentifiers

final class PDFDropView: NSView {
  var onPdfDropped: ((URL) -> Void)?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    RegisterForDrops()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    RegisterForDrops()
  }

  private func RegisterForDrops() {
    registerForDraggedTypes([.fileURL])
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    return HasPdfURL(sender.draggingPasteboard) ? .copy : []
  }

  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    return HasPdfURL(sender.draggingPasteboard) ? .copy : []
  }

  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let url = FirstPdfURL(sender.draggingPasteboard) else {
      return false
    }

    onPdfDropped?(url)
    return true
  }

  private func HasPdfURL(_ pasteboard: NSPasteboard) -> Bool {
    return FirstPdfURL(pasteboard) != nil
  }

  private func FirstPdfURL(_ pasteboard: NSPasteboard) -> URL? {
    guard let items = pasteboard.pasteboardItems else {
      return nil
    }

    for item in items {
      guard let text = item.string(forType: .fileURL), let url = URL(string: text) else {
        continue
      }

      if url.pathExtension.lowercased() == "pdf" {
        return url
      }
    }

    return nil
  }
}
