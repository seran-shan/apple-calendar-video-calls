import AppKit

// tiff2icns expects a TIFF with a representation at each icon size.
guard let image = NSImage(contentsOfFile: CommandLine.arguments[1]) else {
    throw CocoaError(.fileReadCorruptFile)
}
let bitmaps = try [16, 32, 48, 128, 256, 512, 1024].map { size -> NSBitmapImageRep in
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let scaled = NSImage(size: rect.size, flipped: false) { _ in
        image.draw(in: rect)
        return true
    }
    guard let data = scaled.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    return bitmap
}
guard let tiff = NSBitmapImageRep.representationOfImageReps(in: bitmaps, using: .tiff, properties: [:]) else {
    throw CocoaError(.fileWriteUnknown)
}
try tiff.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
