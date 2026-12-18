import Foundation

func testRenaming() throws {
  let manager = FileManager.default
  let dir = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
  try manager.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? manager.removeItem(at: dir) }

  let original = dir.appendingPathComponent("Example.PDF")
  let existing = dir.appendingPathComponent("Taken.PDF")
  let bytes = Data("original".utf8)
  let other = Data("existing".utf8)
  try bytes.write(to: original)
  try other.write(to: existing)
  let id = DocumentActions.FileIdentity(original)
  precondition(id != nil)

  for name in ["", " ", ".pdf", "../Example", "bad:name", "a\nb", ".", "..", "Taken.pdf"] {
    do {
      _ = try DocumentActions.rename(original, identity: id, to: name)
      fatalError("Unsafe name accepted: \(name)")
    } catch is DocumentActions.RenameError { }
  }
  let untouched = try Data(contentsOf: existing)
  precondition(untouched == other)
  let same = try DocumentActions.rename(original, identity: id, to: "Example.PDF")
  precondition(same == original)
  let moved = try DocumentActions.rename(original, identity: id, to: "Åland 1.2.pdf")
  precondition(moved.lastPathComponent == "Åland 1.2.PDF")
  precondition(!manager.fileExists(atPath: original.path))
  let again = try DocumentActions.rename(moved, identity: id, to: "Final")
  let afterRename = try Data(contentsOf: again)
  precondition(again.lastPathComponent == "Final.PDF" && afterRename == bytes)

  // A different file has appeared at the original path.
  try other.write(to: original)
  do {
    _ = try DocumentActions.rename(original, identity: id, to: "Wrong file")
    fatalError("Renamed a replacement file")
  } catch DocumentActions.RenameError.sourceChanged { }
}

precondition(DocumentActions.nextMatch(after: -1, count: 0) == nil)
precondition(DocumentActions.nextMatch(after: -1, count: 3) == 0)
precondition(DocumentActions.nextMatch(after: 0, count: 1) == 0)
precondition(DocumentActions.nextMatch(after: 1, count: 3) == 2)
precondition(DocumentActions.nextMatch(after: 2, count: 3) == 0)
var rotation = 0
for expected in [90, 180, 270, 0] {
  rotation = DocumentActions.rotatedClockwise(rotation)
  precondition(rotation == expected)
}
precondition(DocumentActions.rotatedClockwise(-90) == 0)
precondition(DocumentActions.rotatedClockwise(450) == 180)
try testRenaming()
print("Passed search navigation, rotation and rename checks.")
