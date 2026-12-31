// Draws the menu bar icon: make-icon <output.pdf>
import AppKit

var box = CGRect(x: 0, y: 0, width: 16, height: 16)
let url = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let context = CGContext(url, mediaBox: &box, nil)!
context.beginPDFPage(nil)
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
let text = NSAttributedString(
    string: "IB",
    attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.black])
let size = text.size()
text.draw(at: NSPoint(x: (16 - size.width) / 2, y: (16 - size.height) / 2))
context.endPDFPage()
context.closePDF()
