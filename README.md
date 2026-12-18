# PDFViewer v0.2

A small native macOS PDF viewer built with Swift, AppKit, and PDFKit.  It targets macOS 14+ and builds from the command line without an Xcode project.

## Build

```bash
cd PDFViewer
./build.sh
open PDFViewer.app
```

## Features included

- Native PDF display via PDFKit
- File > Open and File > Close
- Native macOS window tabbing for multiple PDFs
- Drag a PDF onto an open PDFViewer window to open it as a new tab
- Sidebar outline, visible by default
- Sidebar toggle toolbar button
- Search field in toolbar
- Search results displayed in sidebar, with sidebar shown automatically
- Search result navigation and selection
- Zoom in/out toolbar buttons
- Full screen toolbar button
- Text selection focus button; selected PDF text can be copied with Command-C
- Vertical scrolling and horizontal scrolling when PDFKit needs it
- Remembered window frame after first close/reopen
- Settings window for night view and colors
- Night view defaults:
  - text: `#92D050`
  - background: `#423F44`
- Generated app icon: black background with green `P`

## Night view implementation note

Night view uses Core Image filters on the PDFKit view:

1. `CIColorInvert`
2. `CIFalseColor`

That keeps PDF geometry/font rendering in PDFKit while presenting the page with darker/lighter colors.  The original `PDFDocument` remains unchanged and is still used for outline, search, and text copy.

## v0.2 build fix

- `build.sh` now compiles the AppKit-based icon generator with `swiftc -framework AppKit` instead of running it through the Swift interpreter/JIT.
- `build.sh` uses `xcrun --sdk macosx swiftc` when available, which is the normal path on macOS with Xcode Command Line Tools installed.

## Known v0.2 limitations

- The night-view color transform is display-only and applies visually to all rendered PDF content, including images.
- Search uses PDFKit's synchronous search API, which is fine for normal documents but may pause briefly on very large PDFs.
- Search centering uses PDFKit navigation plus a best-effort visible-rect adjustment.
- This project was prepared as source code here; the `.app` must be built on macOS because it depends on AppKit/PDFKit.
