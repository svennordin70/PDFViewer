import AppKit
import PDFKit

@MainActor
enum PDFSpelling {
  // Use UTF-16 ranges throughout, as required by both NSSpellChecker and PDFKit.
  static func hits(on page: PDFPage, index: Int, text: String) -> [SearchHit] {
    let checker = NSSpellChecker.shared
    let length = text.utf16.count
    var offset = 0
    var results: [SearchHit] = []
    while offset < length {
      let range = checker.checkSpelling(of: text, startingAt: offset, language: nil,
                                        wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
      guard range.location != NSNotFound, range.location >= offset,
            range.length > 0, NSMaxRange(range) <= length else { break }
      offset = NSMaxRange(range)
      guard offset <= page.numberOfCharacters,
            let selection = page.selection(for: range) else { continue }
      let word = (text as NSString).substring(with: range)
      let suggestions = checker.guesses(forWordRange: range, in: text, language: nil,
                                        inSpellDocumentWithTag: 0) ?? []
      let detail = suggestions.isEmpty ? word : word + " → " + suggestions.prefix(3).joined(separator: ", ")
      results.append(SearchHit(selection: selection, pageIndex: index, snippet: detail))
    }
    return results
  }
}
