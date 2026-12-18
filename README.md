# PDFViewer v0.3

Native Swift, AppKit and PDFKit viewer for macOS 14 and later. This is the source release based on v0.2. Keep it in its own folder so the build leaves your previous app alone.

## Build and run

With Xcode Command Line Tools installed, open Terminal in the extracted folder and run

```bash
./test.sh && ./build.sh && open PDFViewer.app
```

The tests type-check the application and icon generator on macOS, then check search navigation, rotation, filename handling and collision protection using temporary files. The build script recreates PDFViewer.app inside this folder. Quit the old version before opening the new build.

## Changes

- **⌘F** focuses Find and selects the query. Search updates as you type. **⌘G** and Return in Find advance from the selected match and wrap to the first. Clicking a sidebar result changes where Find Next continues.
- **View > Toggle Full Screen** has no keyboard shortcut. The toolbar button is still available.
- **Night View** uses a black vertical scrollbar thumb on a light gray track in the document and sidebar. Switching back restores the native scrollers. The night filter applies to the PDF content, including images.
- The header below the toolbar keeps the filename, **Page X of Y**, clockwise rotation and Find visible together. Long names truncate in the middle. Native tabs retain their names.
- Click the filename or pencil to edit. The name is selected up to the extension. **Return renames the file on disk** in its current folder. Escape or leaving the field cancels. The original PDF extension is preserved. Existing names are refused, including changes of case alone on case-insensitive volumes.
- Click the rotation arrow beside the counter or choose **View > Rotate Page 90° Clockwise**. Four clicks restore the initial orientation. Rotation affects the current page in the open tab only. Reopening the file restores the original orientation.
- **Edit > Check Spelling in PDF** or **Spelling** in the sidebar checks selectable text with the macOS spell checker. Select a result to jump to the word. Suggested spellings appear when available. Switching sidebar modes stops the scan. Image-only pages need OCR first. PDF text is read-only. The search and rename fields have spelling underlines with automatic correction disabled.
- Closing the final PDF quits the app even with Settings or an empty viewer open.

## Quick interface checks

1. Open two PDFs, one with a long name and several pages containing the same word. Use ⌘F and ⌘G, click a middle result, then advance through the end. Check the selected row, page counter and visible match.
2. Scroll, zoom and follow an outline link. Rotate one page four times, then rotate once and reopen the PDF to check its original orientation.
3. Toggle Night View with ⌘N. Drag the vertical thumb, then switch back. Try both the document and sidebar.
4. On a disposable file, try Escape, then an existing name, then a new name. Verify the name in Finder and in any duplicate tabs.
5. Check Spelling on a text PDF and an image-only PDF. Return to Search and continue with ⌘G.
6. Leave Settings open. Close one PDF and verify the other stays open. Close the final PDF and verify the app quits.
