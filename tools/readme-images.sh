#!/bin/bash
# Erzeugt die Bilder in docs/ aus dem echten Sprite-Code (nach Änderungen an der Grafik neu ausführen)
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
bin/ClaudioDJ --snapshot "$tmp/worker.png" --style-worker --dark >/dev/null
bin/ClaudioDJ --snapshot "$tmp/classic.png" --dark >/dev/null
swift - "$tmp" <<'SWIFT'
import AppKit
let tmp = CommandLine.arguments[1]
func load(_ n: String) -> NSBitmapImageRep { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: "\(tmp)/\(n).png")))! }
let worker = load("worker"), classic = load("classic")
let fw = 384, fh = worker.pixelsHigh                       // ein Frame: 192 × 141 pt in @2x
func frame(_ r: NSBitmapImageRep, _ i: Int) -> CGImage { r.cgImage!.cropping(to: CGRect(x: i * fw, y: 0, width: fw, height: fh))! }
func compose(_ parts: [CGImage], to file: String) {
    let gap = 24, w = parts.count * fw + (parts.count + 1) * gap, h = fh + 2 * gap
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0x1E / 255, green: 0x1E / 255, blue: 0x24 / 255, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.interpolationQuality = .none
    for (i, p) in parts.enumerated() { ctx.draw(p, in: CGRect(x: gap + i * (fw + gap), y: gap, width: fw, height: fh)) }
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}
// Frames im Snapshot: 0–3 spielt, 6–7 Kopfhörer runter, 8–17 Platte auflegen, 18–24 Einlagen, 25 Spulen
compose([frame(worker, 0), frame(worker, 10), frame(worker, 18), frame(worker, 22), frame(worker, 6)], to: "docs/states.png")
compose([frame(worker, 1), frame(classic, 1)], to: "docs/styles.png")
compose([frame(worker, 0)], to: "docs/banner.png")
SWIFT
echo "docs/ aktualisiert"
