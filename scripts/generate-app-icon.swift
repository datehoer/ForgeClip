#!/usr/bin/env swift
import AppKit
import Foundation

private let arguments = CommandLine.arguments.dropFirst()
guard let outputPath = arguments.first else {
    FileHandle.standardError.write(Data("usage: generate-app-icon.swift <output.icns>\n".utf8))
    exit(2)
}

let sourceURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "designs/ForgeClip-Design-System/assets/Logos/forgeclip-app-icon.png")
guard let sourceImage = NSImage(contentsOf: sourceURL) else {
    FileHandle.standardError.write(Data("Missing design-system App icon\n".utf8))
    exit(2)
}

let outputURL = URL(fileURLWithPath: outputPath)
let fileManager = FileManager.default
let workDirectory = fileManager.temporaryDirectory.appending(path: "ForgeClipIcon-\(UUID().uuidString)")
let iconsetURL = workDirectory.appending(path: "ForgeClip.iconset")
defer { try? fileManager.removeItem(at: workDirectory) }
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
try fileManager.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let entries: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png")
]

for (pixels, filename) in entries {
    let size = CGFloat(pixels)
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    sourceImage.draw(in: NSRect(x: 0, y: 0, width: size, height: size),
                     from: .zero, operation: .copy, fraction: 1)
    image.unlockFocus()
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try png.write(to: iconsetURL.appending(path: filename))
}

try? fileManager.removeItem(at: outputURL)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", "-o", outputURL.path, iconsetURL.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    exit(process.terminationStatus)
}
