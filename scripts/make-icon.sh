#!/bin/bash
# Regenerates Resources/AppIcon.icns from Resources/AppIcon.svg.
set -euo pipefail
cd "$(dirname "$0")/.."

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/AppIcon.iconset"
cat > "$TMP/render.swift" <<'SWIFT'
import AppKit
let svg = NSImage(contentsOfFile: CommandLine.arguments[1])!
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        svg.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!
            .write(to: URL(filePath: CommandLine.arguments[2]).appending(path: name))
    }
}
SWIFT
swift "$TMP/render.swift" Resources/AppIcon.svg "$TMP/AppIcon.iconset"
iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
echo "OK: Resources/AppIcon.icns"
