// Builds build/<Product.name>.app from the release binaries that sit next to this tool:
// the settings app plus one signed Calendar extension per catalog provider.
import AppKit
import VideoCallsCore

let products = Bundle.main.executableURL!.deletingLastPathComponent()
let app = URL(filePath: "build").appending(path: Product.name + ".app")
let work = URL(filePath: "build/work")
for output in [app, work] where FileManager.default.fileExists(atPath: output.path) {
    try FileManager.default.removeItem(at: output)
}
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

func run(_ arguments: String...) throws {
    let process = try Process.run(URL(filePath: "/usr/bin/env"), arguments: arguments)
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw CocoaError(.executableLoad, userInfo: [NSDebugDescriptionErrorKey: arguments.joined(separator: " ")])
    }
}

func color(_ hex: UInt32) -> NSColor {
    NSColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func tile(_ tint: UInt32, glyph: @escaping (NSRect) -> Void) -> (NSRect) -> Void {
    { canvas in
        let shape = canvas.insetBy(dx: canvas.width * 0.1, dy: canvas.width * 0.1)
        color(tint).setFill()
        NSBezierPath(roundedRect: shape, xRadius: shape.width * 0.225, yRadius: shape.width * 0.225).fill()
        glyph(shape)
    }
}

func letter(_ text: String) -> (NSRect) -> Void {
    { shape in
        let label = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: shape.height * 0.55, weight: .bold), .foregroundColor: NSColor.white,
        ])
        let size = label.size()
        label.draw(at: NSPoint(x: shape.midX - size.width / 2, y: shape.midY - size.height / 2))
    }
}

func symbol(_ name: String) -> (NSRect) -> Void {
    { shape in
        let configuration = NSImage.SymbolConfiguration(pointSize: shape.height * 0.4, weight: .semibold)
            .applying(.init(paletteColors: [.white]))
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(configuration)!
        image.draw(in: NSRect(x: shape.midX - image.size.width / 2, y: shape.midY - image.size.height / 2,
                              width: image.size.width, height: image.size.height))
    }
}

func writeIcon(_ draw: @escaping (NSRect) -> Void, into resources: URL) throws {
    let bitmaps = [16, 32, 48, 128, 256, 512, 1024].map { size in
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        draw(NSRect(x: 0, y: 0, width: size, height: size))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap
    }
    let tiff = work.appending(path: UUID().uuidString + ".tiff")
    try NSBitmapImageRep.representationOfImageReps(in: bitmaps, using: .tiff, properties: [:])!.write(to: tiff)
    try run("tiff2icns", tiff.path, resources.appending(path: "Icon.icns").path)
}

func writeBundle(_ bundle: URL, executable: String, info: [String: Any], icon: @escaping (NSRect) -> Void) throws {
    let contents = bundle.appending(path: "Contents")
    for folder in ["MacOS", "Resources"] {
        try FileManager.default.createDirectory(at: contents.appending(path: folder), withIntermediateDirectories: true)
    }
    try FileManager.default.copyItem(at: products.appending(path: executable),
                                     to: contents.appending(path: "MacOS").appending(path: executable))
    try writeIcon(icon, into: contents.appending(path: "Resources"))
    let common: [String: Any] = [
        "CFBundleExecutable": executable, "CFBundleIconFile": "Icon", "CFBundleDevelopmentRegion": "en",
        "CFBundleInfoDictionaryVersion": "6.0", "CFBundleShortVersionString": Product.version, "CFBundleVersion": "1",
        "LSMinimumSystemVersion": "14.0",
    ]
    try PropertyListSerialization.data(fromPropertyList: common.merging(info) { $1 }, format: .xml, options: 0)
        .write(to: contents.appending(path: "Info.plist"))
}

// Extensions are sandboxed; this exception lets them read the app's saved links.
let entitlements = work.appending(path: "extension.entitlements")
try PropertyListSerialization.data(fromPropertyList: [
    "com.apple.security.app-sandbox": true,
    "com.apple.security.temporary-exception.shared-preference.read-only": [Product.bundleID],
], format: .xml, options: 0).write(to: entitlements)

for provider in Provider.all {
    let vendorApp = provider.vendorAppID.flatMap(NSWorkspace.shared.urlForApplication(withBundleIdentifier:))
    print("\(provider.name): \(vendorApp.map { "icon from \($0.path)" } ?? "generated icon")")
    let icon = vendorApp.map { url in { NSWorkspace.shared.icon(forFile: url.path).draw(in: $0) } }
        ?? tile(provider.tint, glyph: letter(provider.badge))
    let appex = app.appending(path: "Contents/PlugIns/\(provider.id).appex")
    try writeBundle(appex, executable: "VideoCallsExtension", info: [
        "CFBundleIdentifier": "\(Product.bundleID).\(provider.id)", "CFBundleName": provider.name,
        "CFBundleDisplayName": provider.name, "CFBundlePackageType": "XPC!", "VideoCallsProvider": provider.id,
        "NSExtension": [
            "NSExtensionPointIdentifier": "com.apple.calendar.virtualconference",
            "NSExtensionPrincipalClass": "ConferenceProvider",
        ],
    ], icon: icon)
    try run("codesign", "--force", "--sign", "-", "--timestamp=none", "--entitlements", entitlements.path, appex.path)
}
try writeBundle(app, executable: "VideoCalls", info: [
    "CFBundleIdentifier": Product.bundleID, "CFBundleName": Product.name, "CFBundleDisplayName": Product.name,
    "CFBundlePackageType": "APPL", "NSPrincipalClass": "NSApplication",
], icon: tile(0x0A84FF, glyph: symbol("video.fill")))
try run("codesign", "--force", "--sign", "-", "--timestamp=none", app.path)
try run("codesign", "--verify", "--deep", "--strict", app.path)
print("Built \(app.path)")
