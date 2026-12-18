import AppKit

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/icon-1024.png"
let outputURL = URL(fileURLWithPath: outputPath)
let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)

image.lockFocus()
NSColor.black.setFill()
NSBezierPath(rect: NSRect(origin: .zero, size: size)).fill()

let green = NSColor(hex: "#92D050")
let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center

let attributes: [NSAttributedString.Key: Any] = [
  .font: NSFont.systemFont(ofSize: 760, weight: .bold),
  .foregroundColor: green,
  .paragraphStyle: paragraph
]

let text = "P" as NSString
let textSize = text.size(withAttributes: attributes)
let rect = NSRect(x: 0,
                  y: (size.height - textSize.height) / 2.0 - 28.0,
                  width: size.width,
                  height: textSize.height)
text.draw(in: rect, withAttributes: attributes)
image.unlockFocus()

guard let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:]) else {
  fputs("ERROR: could not create icon PNG\n", stderr)
  exit(1)
}

do {
  try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(),
                                          withIntermediateDirectories: true)
  try pngData.write(to: outputURL)
} catch {
  fputs("ERROR: could not write icon PNG: \(error)\n", stderr)
  exit(1)
}

extension NSColor {
  convenience init(hex: String) {
    let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var value: UInt64 = 0
    Scanner(string: cleaned).scanHexInt64(&value)

    let red   = CGFloat((value >> 16) & 0xFF) / 255.0
    let green = CGFloat((value >> 8) & 0xFF) / 255.0
    let blue  = CGFloat(value & 0xFF) / 255.0

    self.init(calibratedRed: red, green: green, blue: blue, alpha: 1.0)
  }
}
