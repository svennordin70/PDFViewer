import AppKit
import CoreImage

extension NSColor {
  convenience init(hex: String) {
    let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var value: UInt64 = 0
    Scanner(string: cleaned).scanHexInt64(&value)

    let red: CGFloat
    let green: CGFloat
    let blue: CGFloat
    let alpha: CGFloat

    switch cleaned.count {
    case 3:
      red   = CGFloat((value >> 8) & 0xF) / 15.0
      green = CGFloat((value >> 4) & 0xF) / 15.0
      blue  = CGFloat(value & 0xF) / 15.0
      alpha = 1.0
    case 6:
      red   = CGFloat((value >> 16) & 0xFF) / 255.0
      green = CGFloat((value >> 8) & 0xFF) / 255.0
      blue  = CGFloat(value & 0xFF) / 255.0
      alpha = 1.0
    case 8:
      red   = CGFloat((value >> 24) & 0xFF) / 255.0
      green = CGFloat((value >> 16) & 0xFF) / 255.0
      blue  = CGFloat((value >> 8) & 0xFF) / 255.0
      alpha = CGFloat(value & 0xFF) / 255.0
    default:
      red   = 0.0
      green = 0.0
      blue  = 0.0
      alpha = 1.0
    }

    self.init(calibratedRed: red, green: green, blue: blue, alpha: alpha)
  }

  func HexString() -> String {
    let color = usingColorSpace(.deviceRGB) ?? self
    let red   = Int(round(color.redComponent * 255.0))
    let green = Int(round(color.greenComponent * 255.0))
    let blue  = Int(round(color.blueComponent * 255.0))
    return String(format: "#%02X%02X%02X", red, green, blue)
  }

  func DeviceRGBColor() -> NSColor {
    return usingColorSpace(.deviceRGB) ?? self
  }
}

extension CIColor {
  convenience init(pdfViewerColor color: NSColor) {
    let rgb = color.DeviceRGBColor()
    self.init(red: rgb.redComponent,
              green: rgb.greenComponent,
              blue: rgb.blueComponent,
              alpha: rgb.alphaComponent)
  }
}
