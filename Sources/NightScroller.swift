import AppKit

// Legacy-style scrolling keeps the thumb visible even when the pointer leaves it.
final class NightScroller: NSScroller {
  override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {
    NSColor(calibratedWhite: 0.76, alpha: 1).setFill()
    NSBezierPath(rect: slotRect).fill()
  }

  override func drawKnob() {
    let knob = rect(for: .knob).insetBy(dx: 2, dy: 1)
    guard knob.width > 0, knob.height > 0 else { return }
    NSColor.black.setFill()
    NSBezierPath(roundedRect: knob, xRadius: knob.width / 2, yRadius: knob.width / 2).fill()
  }
}

@MainActor
final class NightScrolling {
  private weak var scrollView: NSScrollView?
  private var original: NSScroller?
  private var wasVisible = false
  private var originalStyle: NSScroller.Style = .legacy

  func update(_ scroll: NSScrollView?, enabled: Bool) {
    if !enabled || scrollView !== scroll {
      if let previous = scrollView, previous.verticalScroller is NightScroller {
        previous.verticalScroller = original
        previous.scrollerStyle = originalStyle
        previous.hasVerticalScroller = wasVisible
      }
      scrollView = nil
      original = nil
    }
    guard enabled, let scroll, !(scroll.verticalScroller is NightScroller) else { return }
    scrollView = scroll
    wasVisible = scroll.hasVerticalScroller
    original = scroll.verticalScroller
    originalStyle = scroll.scrollerStyle
    scroll.scrollerStyle = .legacy
    let scroller = NightScroller(frame: NSRect(x: 0, y: 0, width: 15, height: 120))
    scroller.controlSize = original?.controlSize ?? .regular
    scroll.verticalScroller = scroller
    scroll.hasVerticalScroller = true
    scroll.reflectScrolledClipView(scroll.contentView)
  }
}
