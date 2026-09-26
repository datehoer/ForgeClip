#!/usr/bin/env swift
import AppKit
import Foundation

private let arguments = CommandLine.arguments.dropFirst()

guard let outputPath = arguments.first else {
    FileHandle.standardError.write(Data("usage: generate-app-icon.swift <output.icns>\n".utf8))
    exit(2)
}

let outputURL = URL(fileURLWithPath: outputPath)
let fileManager = FileManager.default
let workDirectory = fileManager.temporaryDirectory
    .appending(path: "ForgeClipIcon-\(UUID().uuidString)")
let iconsetURL = workDirectory.appending(path: "ForgeClip.iconset")

defer {
    try? fileManager.removeItem(at: workDirectory)
}

try fileManager.createDirectory(
    at: iconsetURL,
    withIntermediateDirectories: true
)
try fileManager.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

let entries: [(pixels: Int, filename: String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for entry in entries {
    let image = drawIcon(pixelSize: entry.pixels)
    try writePNG(
        image,
        to: iconsetURL.appending(path: entry.filename)
    )
}

try? fileManager.removeItem(at: outputURL)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", "-o", outputURL.path, iconsetURL.path]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    FileHandle.standardError.write(Data("iconutil failed with exit code \(process.terminationStatus)\n".utf8))
    exit(process.terminationStatus)
}

private func drawIcon(pixelSize: Int) -> NSImage {
    let size = CGFloat(pixelSize)
    let scale = size / 1024
    let image = NSImage(size: NSSize(width: size, height: size))

    image.lockFocus()
    NSColor.clear.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    drawBackground(scale: scale)
    drawClipboard(scale: scale)

    image.unlockFocus()
    return image
}

private func drawBackground(scale: CGFloat) {
    let path = roundedRect(96, 96, 832, 832, 190, scale)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
    shadow.shadowBlurRadius = 42 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -18 * scale)
    shadow.set()
    NSColor(calibratedRed: 0.08, green: 0.13, blue: 0.15, alpha: 1).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.16, green: 0.25, blue: 0.28, alpha: 1),
        NSColor(calibratedRed: 0.06, green: 0.10, blue: 0.12, alpha: 1)
    ])!
    gradient.draw(in: path, angle: 90)

    NSColor.white.withAlphaComponent(0.10).setStroke()
    path.lineWidth = 2 * scale
    path.stroke()
}

private func drawClipboard(scale: CGFloat) {
    let board = roundedRect(254, 214, 516, 602, 64, scale)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
    shadow.shadowBlurRadius = 34 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -16 * scale)
    shadow.set()
    NSColor(calibratedRed: 0.91, green: 0.96, blue: 0.95, alpha: 1).setFill()
    board.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSColor(calibratedRed: 0.93, green: 0.98, blue: 0.97, alpha: 1).setFill()
    board.fill()

    NSColor(calibratedRed: 0.34, green: 0.86, blue: 0.79, alpha: 1).setFill()
    roundedRect(358, 720, 308, 92, 42, scale).fill()

    NSColor(calibratedRed: 0.12, green: 0.21, blue: 0.24, alpha: 1).setFill()
    roundedRect(440, 752, 144, 36, 18, scale).fill()

    let paper = roundedRect(316, 302, 392, 408, 38, scale)
    NSColor(calibratedRed: 0.10, green: 0.17, blue: 0.20, alpha: 1).setFill()
    paper.fill()

    NSColor(calibratedRed: 0.26, green: 0.42, blue: 0.46, alpha: 1).setStroke()
    paper.lineWidth = 3 * scale
    paper.stroke()

    strokeLine(
        [(404, 618), (356, 568), (404, 518)],
        scale: scale,
        width: 32,
        color: NSColor(calibratedRed: 0.49, green: 0.95, blue: 0.88, alpha: 1)
    )
    strokeLine(
        [(620, 618), (668, 568), (620, 518)],
        scale: scale,
        width: 32,
        color: NSColor(calibratedRed: 0.49, green: 0.95, blue: 0.88, alpha: 1)
    )
    strokeLine(
        [(542, 636), (482, 500)],
        scale: scale,
        width: 24,
        color: NSColor(calibratedRed: 0.80, green: 0.91, blue: 0.90, alpha: 1)
    )

    drawTextRows(scale: scale)
}

private func drawTextRows(scale: CGFloat) {
    let colors = [
        NSColor(calibratedRed: 0.47, green: 0.66, blue: 0.68, alpha: 1),
        NSColor(calibratedRed: 0.33, green: 0.52, blue: 0.55, alpha: 1),
        NSColor(calibratedRed: 0.33, green: 0.52, blue: 0.55, alpha: 1)
    ]
    let rows: [(CGFloat, CGFloat, NSColor)] = [
        (380, 438, colors[0]),
        (380, 392, colors[1]),
        (380, 346, colors[2])
    ]

    for row in rows {
        strokeLine(
            [(row.0, row.1), (624, row.1)],
            scale: scale,
            width: 18,
            color: row.2
        )
    }
}

private func roundedRect(
    _ x: CGFloat,
    _ y: CGFloat,
    _ width: CGFloat,
    _ height: CGFloat,
    _ radius: CGFloat,
    _ scale: CGFloat
) -> NSBezierPath {
    NSBezierPath(
        roundedRect: NSRect(
            x: x * scale,
            y: y * scale,
            width: width * scale,
            height: height * scale
        ),
        xRadius: radius * scale,
        yRadius: radius * scale
    )
}

private func strokeLine(
    _ points: [(CGFloat, CGFloat)],
    scale: CGFloat,
    width: CGFloat,
    color: NSColor
) {
    let path = NSBezierPath()
    guard let first = points.first else { return }
    path.move(to: NSPoint(x: first.0 * scale, y: first.1 * scale))
    for point in points.dropFirst() {
        path.line(to: NSPoint(x: point.0 * scale, y: point.1 * scale))
    }
    path.lineWidth = width * scale
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    color.setStroke()
    path.stroke()
}

private func writePNG(_ image: NSImage, to url: URL) throws {
    guard
        let tiff = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        throw IconGenerationError.failedToCreatePNG(url.path)
    }
    try png.write(to: url)
}

private enum IconGenerationError: Error {
    case failedToCreatePNG(String)
}
