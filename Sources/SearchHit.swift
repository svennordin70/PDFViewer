import PDFKit

struct SearchHit {
  let selection: PDFSelection
  let pageIndex: Int
  let snippet: String

  var displayText: String {
    let pageText: String
    if pageIndex >= 0 {
      pageText = "Page \(pageIndex + 1)"
    } else {
      pageText = "Page ?"
    }

    if snippet.isEmpty {
      return pageText
    }

    return "\(pageText)  —  \(snippet)"
  }
}
