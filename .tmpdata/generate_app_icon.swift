import AppKit
import Foundation

struct CompactCollection: Decodable {
    let features: [CompactFeature]
}

struct CompactFeature: Decodable {
    let id: String
    let polygons: [[[[CGFloat]]]]
}

struct CountryStyle: Decodable {
    let color: String
}

let outputDirectory = URL(fileURLWithPath: "/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
let countriesURL = URL(fileURLWithPath: "/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Resources/countries.min.json")
let stylesURL = URL(fileURLWithPath: "/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Resources/country-styles.json")

let fileManager = FileManager.default
try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let countriesData = try Data(contentsOf: countriesURL)
let stylesData = try Data(contentsOf: stylesURL)
let collection = try JSONDecoder().decode(CompactCollection.self, from: countriesData)
let styles = try JSONDecoder().decode([String: CountryStyle].self, from: stylesData)

let canvasSize = NSSize(width: 1024, height: 1024)
let globeRect = NSRect(x: 132, y: 134, width: 760, height: 760)
let globeCenter = NSPoint(x: globeRect.midX, y: globeRect.midY)
let globeRadius = globeRect.width / 2

let centerLongitude: CGFloat = 0.558333
let centerLatitudeDegrees: CGFloat = 28
let centerLatitude = centerLatitudeDegrees * .pi / 180

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
    NSPoint(x: x, y: y)
}

func wrappedLongitudeDelta(_ x: CGFloat, center: CGFloat) -> CGFloat {
    var delta = x - center
    if delta > 0.5 { delta -= 1 }
    if delta < -0.5 { delta += 1 }
    return delta
}

func normalizedToLonLat(_ x: CGFloat, _ y: CGFloat) -> (lon: CGFloat, lat: CGFloat) {
    let longitude = wrappedLongitudeDelta(x, center: centerLongitude) * 2 * .pi
    let latitude = (0.5 - y) * .pi
    return (longitude, latitude)
}

func project(_ x: CGFloat, _ y: CGFloat) -> (point: NSPoint, visible: Bool, z: CGFloat) {
    let (lon, lat) = normalizedToLonLat(x, y)
    let cosLat = cos(lat)
    let sinLat = sin(lat)
    let cosLat0 = cos(centerLatitude)
    let sinLat0 = sin(centerLatitude)

    let z = sinLat0 * sinLat + cosLat0 * cosLat * cos(lon)
    let projectedX = cosLat * sin(lon)
    let projectedY = cosLat0 * sinLat - sinLat0 * cosLat * cos(lon)

    let screenPoint = point(
        globeCenter.x + projectedX * globeRadius,
        globeCenter.y + projectedY * globeRadius
    )

    return (screenPoint, z > 0.02, z)
}

func path(for ring: [[CGFloat]]) -> NSBezierPath? {
    var visiblePoints: [NSPoint] = []
    var strongestZ: CGFloat = -1

    for raw in ring {
        let projected = project(raw[0], raw[1])
        strongestZ = max(strongestZ, projected.z)
        if projected.visible {
            visiblePoints.append(projected.point)
        }
    }

    guard strongestZ > 0.02, visiblePoints.count >= 3 else { return nil }

    let path = NSBezierPath()
    path.move(to: visiblePoints[0])
    for point in visiblePoints.dropFirst() {
        path.line(to: point)
    }
    path.close()
    return path
}

func colorFromHex(_ hex: String, alpha: CGFloat = 1) -> NSColor {
    let normalized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    guard normalized.count == 6, let value = Int(normalized, radix: 16) else {
        return color(255, 255, 255, alpha)
    }

    return color(
        CGFloat((value >> 16) & 0xFF),
        CGFloat((value >> 8) & 0xFF),
        CGFloat(value & 0xFF),
        alpha
    )
}

func blend(_ base: NSColor, with overlay: NSColor, amount: CGFloat) -> NSColor {
    base.blended(withFraction: amount, of: overlay) ?? base
}

let sortedFeatures = collection.features.sorted { lhs, rhs in
    let lhsMin = lhs.polygons.flatMap { $0 }.flatMap { $0 }.map { wrappedLongitudeDelta($0[0], center: centerLongitude) }.min() ?? 0
    let rhsMin = rhs.polygons.flatMap { $0 }.flatMap { $0 }.map { wrappedLongitudeDelta($0[0], center: centerLongitude) }.min() ?? 0
    return lhsMin < rhsMin
}

let image = NSImage(size: canvasSize, flipped: false) { rect in
    let background = NSGradient(colors: [
        color(7, 27, 72),
        color(18, 78, 156),
        color(71, 162, 225)
    ])!
    background.draw(in: rect, angle: -74)

    for star in [
        (92.0, 884.0, 2.5, 0.58), (134.0, 818.0, 1.5, 0.48), (886.0, 844.0, 2.0, 0.56),
        (930.0, 764.0, 1.7, 0.46), (830.0, 214.0, 2.0, 0.22), (168.0, 174.0, 1.6, 0.22),
        (256.0, 112.0, 1.4, 0.18), (686.0, 108.0, 1.7, 0.2), (110.0, 282.0, 1.3, 0.2)
    ] {
        let starRect = NSRect(x: star.0 - star.2, y: star.1 - star.2, width: star.2 * 2, height: star.2 * 2)
        let starPath = NSBezierPath(ovalIn: starRect)
        color(255, 255, 255, star.3).setFill()
        starPath.fill()
    }

    let shadow = NSShadow()
    shadow.shadowBlurRadius = 62
    shadow.shadowOffset = NSSize(width: 0, height: -26)
    shadow.shadowColor = color(4, 13, 35, 0.38)
    shadow.set()

    let atmosphere = NSBezierPath(ovalIn: globeRect.insetBy(dx: -18, dy: -18))
    color(207, 237, 255, 0.68).setFill()
    atmosphere.fill()

    NSGraphicsContext.current?.restoreGraphicsState()
    shadow.set()

    let globePath = NSBezierPath(ovalIn: globeRect)
    let ocean = NSGradient(colors: [
        color(116, 202, 255),
        color(42, 127, 210),
        color(14, 58, 132)
    ])!
    ocean.draw(in: globePath, angle: -52)

    NSGraphicsContext.current?.saveGraphicsState()
    globePath.addClip()

    let cloudGlow = NSGradient(colors: [
        color(255, 255, 255, 0.34),
        color(255, 255, 255, 0.0)
    ])!
    cloudGlow.draw(from: point(266, 820), to: point(594, 612), options: [])

    let specular = NSGradient(colors: [
        color(255, 255, 255, 0.32),
        color(255, 255, 255, 0.0)
    ])!
    specular.draw(from: point(238, 830), to: point(528, 526), options: [])

    for feature in sortedFeatures {
        let styleColor = colorFromHex(styles[feature.id]?.color ?? "#D9E8F5")
        let fill = blend(styleColor, with: color(255, 255, 255), amount: 0.10)
        let stroke = blend(styleColor, with: color(7, 28, 72), amount: 0.55)

        for polygon in feature.polygons {
            let polygonPath = NSBezierPath()
            var hasVisibleRing = false

            for ring in polygon {
                guard let ringPath = path(for: ring) else { continue }
                polygonPath.append(ringPath)
                hasVisibleRing = true
            }

            guard hasVisibleRing else { continue }
            fill.setFill()
            polygonPath.fill()
            stroke.setStroke()
            polygonPath.lineWidth = 1.6
            polygonPath.stroke()
        }
    }

    let nightShadow = NSGradient(colors: [
        color(6, 17, 54, 0.0),
        color(6, 17, 54, 0.18),
        color(6, 17, 54, 0.42)
    ])!
    nightShadow.draw(from: point(726, 722), to: point(366, 190), options: [])

    let cloud1 = NSBezierPath(roundedRect: NSRect(x: 214, y: 718, width: 186, height: 72), xRadius: 34, yRadius: 34)
    let cloud2 = NSBezierPath(roundedRect: NSRect(x: 618, y: 638, width: 128, height: 44), xRadius: 22, yRadius: 22)
    let cloud3 = NSBezierPath(roundedRect: NSRect(x: 288, y: 504, width: 154, height: 36), xRadius: 18, yRadius: 18)
    color(255, 255, 255, 0.12).setFill()
    cloud1.fill()
    color(255, 255, 255, 0.09).setFill()
    cloud2.fill()
    color(255, 255, 255, 0.07).setFill()
    cloud3.fill()

    NSGraphicsContext.current?.restoreGraphicsState()

    let rim = NSBezierPath(ovalIn: globeRect.insetBy(dx: 6, dy: 6))
    color(255, 255, 255, 0.42).setStroke()
    rim.lineWidth = 18
    rim.stroke()

    let outerRim = NSBezierPath(ovalIn: globeRect.insetBy(dx: -4, dy: -4))
    color(189, 226, 255, 0.36).setStroke()
    outerRim.lineWidth = 10
    outerRim.stroke()

    let gloss = NSBezierPath()
    gloss.move(to: point(208, 724))
    gloss.curve(to: point(430, 858), controlPoint1: point(224, 840), controlPoint2: point(342, 904))
    gloss.curve(to: point(610, 824), controlPoint1: point(490, 842), controlPoint2: point(560, 850))
    gloss.curve(to: point(490, 736), controlPoint1: point(572, 780), controlPoint2: point(536, 748))
    gloss.curve(to: point(208, 724), controlPoint1: point(398, 724), controlPoint2: point(274, 708))
    color(255, 255, 255, 0.09).setFill()
    gloss.fill()

    return true
}

guard let masterTIFF = image.tiffRepresentation,
      let masterRep = NSBitmapImageRep(data: masterTIFF),
      let masterPNG = masterRep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to rasterize master app icon")
}

let masterImage = NSImage(data: masterPNG) ?? image

let filenames = [
    "AppIcon-1024.png",
    "icon-40.png",
    "icon-58.png",
    "icon-60.png",
    "icon-80.png",
    "icon-87.png",
    "icon-120.png",
    "icon-180.png",
    "icon-1024.png"
]

for filename in filenames {
    let url = outputDirectory.appendingPathComponent(filename)
    if fileManager.fileExists(atPath: url.path) {
        try? fileManager.removeItem(at: url)
    }
}

let specs: [(String, String, String, Int)] = [
    ("iphone", "20x20", "2x", 40),
    ("iphone", "20x20", "3x", 60),
    ("iphone", "29x29", "2x", 58),
    ("iphone", "29x29", "3x", 87),
    ("iphone", "40x40", "2x", 80),
    ("iphone", "40x40", "3x", 120),
    ("iphone", "60x60", "2x", 120),
    ("iphone", "60x60", "3x", 180),
    ("ios-marketing", "1024x1024", "1x", 1024)
]

var images: [[String: String]] = []
for (idiom, size, scale, pixels) in specs {
    let filename = "icon-\(pixels).png"
    let target = NSImage(size: NSSize(width: pixels, height: pixels), flipped: false) { _ in
        masterImage.draw(
            in: NSRect(x: 0, y: 0, width: pixels, height: pixels),
            from: NSRect(x: 0, y: 0, width: 1024, height: 1024),
            operation: .copy,
            fraction: 1
        )
        return true
    }

    guard let tiff = target.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        continue
    }

    try png.write(to: outputDirectory.appendingPathComponent(filename))
    images.append([
        "idiom": idiom,
        "size": size,
        "scale": scale,
        "filename": filename
    ])
}

let contentsURL = outputDirectory.appendingPathComponent("Contents.json")
let jsonData = try JSONSerialization.data(
    withJSONObject: [
        "images": images,
        "info": [
            "author": "xcode",
            "version": 1
        ]
    ],
    options: [.prettyPrinted, .sortedKeys]
)
try jsonData.write(to: contentsURL)
