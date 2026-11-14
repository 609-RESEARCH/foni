// Generates the app icon and the menu bar icon from Resources/logo-source.svg.
//
//   swift scripts/make-icons.swift
//
// Writes Resources/Assets.xcassets/AppIcon.appiconset and MenuBarIcon.imageset.
// The logo's polygons are drawn directly at every size, in sRGB with the logo's exact colors,
// so nothing is resampled and #FF4419 stays #FF4419.
import AppKit
import SwiftUI

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let sourceURL = root.appendingPathComponent("Resources/logo-source.svg")
let assets = root.appendingPathComponent("Resources/Assets.xcassets")
let svg = try String(contentsOf: sourceURL, encoding: .utf8)

// MARK: Reading the logo

struct Face {
    let points: [CGPoint]
    let fill: String
    let stroke: String
}

func firstMatch(_ pattern: String, in text: String) -> [String] {
    let regex = try! NSRegularExpression(pattern: pattern)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return [] }
    return (1..<match.numberOfRanges).map { String(text[Range(match.range(at: $0), in: text)!]) }
}

let viewBoxValues = firstMatch(#"viewBox="([^"]+)""#, in: svg)[0].split(separator: " ").map { CGFloat(Double($0)!) }
let viewBox = CGRect(x: viewBoxValues[0], y: viewBoxValues[1], width: viewBoxValues[2], height: viewBoxValues[3])
let background = firstMatch(#"<rect [^>]*fill="(#[0-9A-Fa-f]{6})""#, in: svg)[0]
let strokeWidth = CGFloat(Double(firstMatch(#"stroke-width="([0-9.]+)""#, in: svg)[0])!)

let polygonRegex = try NSRegularExpression(
    pattern: #"<polygon points="([^"]+)" fill="(#[0-9A-Fa-f]{6})" stroke="(#[0-9A-Fa-f]{6})""#)
let faces: [Face] = polygonRegex.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { match in
    func group(_ index: Int) -> String { String(svg[Range(match.range(at: index), in: svg)!]) }
    let points = group(1).split(separator: " ").map { pair -> CGPoint in
        let xy = pair.split(separator: ",").map { CGFloat(Double($0)!) }
        return CGPoint(x: xy[0], y: xy[1])
    }
    return Face(points: points, fill: group(2), stroke: group(3))
}
precondition(!faces.isEmpty, "No polygons found in the logo")

func color(_ hex: String, alpha: CGFloat = 1) -> CGColor {
    let value = Int(hex.dropFirst(), radix: 16)!
    return CGColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255, alpha: alpha)
}

/// Maps SVG coordinates (y down) into `rect` of a Core Graphics context (y up).
func transform(from source: CGRect, to rect: CGRect) -> CGAffineTransform {
    let scale = min(rect.width / source.width, rect.height / source.height)
    let offsetX = rect.midX - source.midX * scale
    let offsetY = rect.midY + source.midY * scale
    return CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: offsetX, ty: offsetY)
}

func path(of face: Face, _ transform: CGAffineTransform) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: face.points, transform: transform)
    path.closeSubpath()
    return path
}

// MARK: Drawing

func bitmap(_ width: Int, _ height: Int, draw: (CGContext) -> Void) -> Data {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setShouldAntialias(true)
    draw(context)
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

func writeJSON(_ object: Any, to url: URL) throws {
    let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: url)
}

// MARK: App icon

/// macOS icon grid: an 824 × 824 rounded square (continuous corners) centred on a 1024 canvas,
/// with a soft drop shadow. The logo is full-bleed artwork, so it fills the shape.
func appIcon(pixels: Int) -> Data {
    bitmap(pixels, pixels) { cg in
        let scale = CGFloat(pixels) / 1024
        let body = CGRect(x: 100, y: 100, width: 824, height: 824)
            .applying(CGAffineTransform(scaleX: scale, y: scale))
        let shape = RoundedRectangle(cornerRadius: 185.4 * scale, style: .continuous).path(in: body).cgPath

        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -10 * scale), blur: 20 * scale,
            color: CGColor(gray: 0, alpha: 0.3))
        cg.addPath(shape)
        cg.setFillColor(color(background))
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(shape)
        cg.clip()
        let toBody = transform(from: viewBox, to: body)
        cg.setLineJoin(.round)
        cg.setLineWidth(strokeWidth * toBody.a)
        for face in faces {
            let facePath = path(of: face, toBody)
            cg.addPath(facePath)
            cg.setFillColor(color(face.fill))
            cg.fillPath()
            cg.addPath(facePath)
            cg.setStrokeColor(color(face.stroke))
            cg.strokePath()
        }
        cg.restoreGState()
    }
}

let appIconSet = assets.appendingPathComponent("AppIcon.appiconset")
try? FileManager.default.removeItem(at: appIconSet)
try FileManager.default.createDirectory(at: appIconSet, withIntermediateDirectories: true)
var iconEntries: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try appIcon(pixels: points * scale).write(to: appIconSet.appendingPathComponent(name))
        iconEntries.append([
            "filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)",
        ])
    }
}
try writeJSON(
    ["images": iconEntries, "info": ["author": "xcode", "version": 1]],
    to: appIconSet.appendingPathComponent("Contents.json"))

// MARK: Menu bar icon

/// The logo's slabs as a template image: one color, with depth carried by opacity
/// (front faces solid, sides lighter, tops lightest), so macOS can tint it for the menu bar.
let faceAlpha: [String: CGFloat] = ["#1C1C1B": 1, "#0D0D0C": 0.75, "#F2F1ED": 0.35]

let allPoints = faces.flatMap(\.points)
let artBounds = CGRect(
    x: allPoints.map(\.x).min()!, y: allPoints.map(\.y).min()!,
    width: allPoints.map(\.x).max()! - allPoints.map(\.x).min()!,
    height: allPoints.map(\.y).max()! - allPoints.map(\.y).min()!)

/// Menu bar images are about 16 pt tall; this canvas is 18 × 16 pt with the art 15 pt tall.
let canvasPoints = CGSize(width: 18, height: 16)
let artHeightPoints: CGFloat = 15

func menuBarIcon(scale: Int) -> Data {
    let width = Int(canvasPoints.width) * scale
    let height = Int(canvasPoints.height) * scale
    let artHeight = artHeightPoints * CGFloat(scale)
    let artRect = CGRect(
        x: (CGFloat(width) - artBounds.width * artHeight / artBounds.height) / 2,
        y: (CGFloat(height) - artHeight) / 2,
        width: artBounds.width * artHeight / artBounds.height, height: artHeight)
    let toArt = transform(from: artBounds, to: artRect)

    // Pass 1: faces back to front in grey on white, so nearer slabs hide farther ones.
    // A face's grey level encodes its opacity (black = opaque).
    let greyContext = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    greyContext.setFillColor(gray: 1, alpha: 1)
    greyContext.fill(CGRect(x: 0, y: 0, width: width, height: height))
    for face in faces {
        greyContext.addPath(path(of: face, toArt))
        greyContext.setFillColor(gray: 1 - (faceAlpha[face.fill] ?? 1), alpha: 1)
        greyContext.fillPath()
    }
    let grey = greyContext.data!.assumingMemoryBound(to: UInt8.self)

    // Pass 2: grey becomes opacity on black.
    let output = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let pixels = output.data!.assumingMemoryBound(to: UInt8.self)
    for index in 0..<(width * height) {
        pixels[index * 4 + 3] = 255 - grey[index]  // black, so premultiplied RGB stays 0
    }
    return NSBitmapImageRep(cgImage: output.makeImage()!).representation(using: .png, properties: [:])!
}

let menuBarSet = assets.appendingPathComponent("MenuBarIcon.imageset")
try? FileManager.default.removeItem(at: menuBarSet)
try FileManager.default.createDirectory(at: menuBarSet, withIntermediateDirectories: true)
var menuEntries: [[String: String]] = []
for scale in [1, 2, 3] {
    let name = "menubar\(scale == 1 ? "" : "@\(scale)x").png"
    try menuBarIcon(scale: scale).write(to: menuBarSet.appendingPathComponent(name))
    menuEntries.append(["filename": name, "idiom": "universal", "scale": "\(scale)x"])
}
try writeJSON(
    [
        "images": menuEntries, "info": ["author": "xcode", "version": 1],
        "properties": ["template-rendering-intent": "template"],
    ],
    to: menuBarSet.appendingPathComponent("Contents.json"))

print("Wrote AppIcon.appiconset and MenuBarIcon.imageset")
