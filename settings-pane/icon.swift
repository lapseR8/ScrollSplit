import Cocoa
let image = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
    NSColor.systemBlue.setFill()
    NSBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), xRadius: 13, yRadius: 13).fill()
    let config = NSImage.SymbolConfiguration(pointSize: 30, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    if let symbol = NSImage(systemSymbolName: "arrow.up.arrow.down", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let s = symbol.size
        symbol.draw(in: NSRect(x: (64 - s.width) / 2, y: (64 - s.height) / 2, width: s.width, height: s.height))
    }
    return true
}
try! NSBitmapImageRep(data: image.tiffRepresentation!)!
    .representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
