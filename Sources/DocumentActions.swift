import Foundation

enum DocumentActions {
  static func nextMatch(after row: Int, count: Int) -> Int? {
    guard count > 0 else { return nil }
    return row >= 0 && row < count - 1 ? row + 1 : 0
  }

  static func rotatedClockwise(_ degrees: Int) -> Int {
    ((degrees % 360) + 450) % 360
  }

  enum RenameError: LocalizedError {
    case invalidName, destinationExists, sourceChanged

    var errorDescription: String? {
      switch self {
      case .invalidName: return "Enter a filename without slashes, colons or control characters."
      case .destinationExists: return "A file with that name already exists. Choose another name."
      case .sourceChanged: return "The original file has changed or moved. Reopen it before renaming."
      }
    }
  }

  struct FileIdentity: Equatable {
    let volume: UInt64
    let inode: UInt64

    init?(_ url: URL) {
      guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
            let device = attrs[.systemNumber] as? NSNumber,
            let number = attrs[.systemFileNumber] as? NSNumber else { return nil }
      volume = device.uint64Value
      inode = number.uint64Value
    }
  }

  static func rename(_ source: URL, identity: FileIdentity?, to input: String) throws -> URL {
    if input == source.lastPathComponent { return source }
    var name = input.trimmingCharacters(in: .whitespacesAndNewlines)
    // Pasting a complete filename over the selected stem can leave two extensions.
    while name.lowercased().hasSuffix(".pdf") {
      name.removeLast(4)
    }
    guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          name != ".", name != "..", !name.contains("/"), !name.contains(":"),
          name.rangeOfCharacter(from: .controlCharacters) == nil else {
      throw RenameError.invalidName
    }
    let filename = name + "." + source.pathExtension
    if filename == source.lastPathComponent { return source }
    guard let identity, FileIdentity(source) == identity else { throw RenameError.sourceChanged }
    let target = source.deletingLastPathComponent().appendingPathComponent(filename, isDirectory: false)
    guard !FileManager.default.fileExists(atPath: target.path) else { throw RenameError.destinationExists }
    // moveItem fails if the destination exists. Never remove or replace another file.
    try FileManager.default.moveItem(at: source, to: target)
    return target
  }
}
