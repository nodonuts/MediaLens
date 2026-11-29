import AppKit
import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let pixels = 1024

let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: pixels,
    pixelsHigh: pixels,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

func color(
    _ r: CGFloat, _ g: CGFloat, _ b: CGFloat,
    _ alpha: CGFloat = 1
) -> NSColor {
    NSColor(
        calibratedRed: r,
        green: g,
        blue: b,
        alpha: alpha
    )
}

func rounded(_ rect: NSRect, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(
        roundedRect: rect,
        xRadius: radius,
        yRadius: radius
    )
}

let base = rounded(
    NSRect(x: 55, y: 55, width: 914, height: 914), 195
)
base.addClip()

NSGradient(
    starting: color(0.015, 0.13, 0.29),
    ending: color(0.035, 0.04, 0.18)
)!.draw(in: base, angle: 45)

let lower = NSBezierPath()
lower.move(to: NSPoint(x: 55, y: 270))
lower.curve(
    to: NSPoint(x: 969, y: 250),
    controlPoint1: NSPoint(x: 440, y: 460),
    controlPoint2: NSPoint(x: 720, y: 120)
)
lower.line(to: NSPoint(x: 969, y: 55))
lower.line(to: NSPoint(x: 55, y: 55))
lower.close()

color(0.00, 0.58, 0.73, 0.25).setFill()
lower.fill()

let film = rounded(
    NSRect(x: 155, y: 330, width: 715, height: 358), 68
)

NSGradient(
    starting: color(0.05, 0.93, 0.96),
    ending: color(0.03, 0.31, 0.65)
)!.draw(in: film, angle: -35)

for x in [CGFloat(181), CGFloat(798)] {
    for y in [CGFloat(372), CGFloat(485), CGFloat(598)] {
        color(0.01, 0.13, 0.26).setFill()
        rounded(
            NSRect(x: x, y: y, width: 48, height: 68), 13
        ).fill()
    }
}

for y in [CGFloat(379), CGFloat(477), CGFloat(575)] {
    NSGradient(
        starting: color(0.06, 0.78, 0.88),
        ending: color(0.96, 0.52, 0.24)
    )!.draw(
        in: rounded(
            NSRect(x: 366, y: y, width: 323, height: 73), 22
        ),
        angle: -22
    )
}

let shadow = NSBezierPath()
shadow.move(to: NSPoint(x: 711, y: 349))
shadow.line(to: NSPoint(x: 822, y: 230))
shadow.lineWidth = 99
shadow.lineCapStyle = .round
color(0, 0.06, 0.14, 0.64).setStroke()
shadow.stroke()

let handle = NSBezierPath()
handle.move(to: NSPoint(x: 704, y: 355))
handle.line(to: NSPoint(x: 811, y: 245))
handle.lineWidth = 75
handle.lineCapStyle = .round
color(0.22, 0.78, 0.95).setStroke()
handle.stroke()

handle.lineWidth = 42
color(0.18, 0.42, 0.67).setStroke()
handle.stroke()

let lens = NSBezierPath(
    ovalIn: NSRect(x: 239, y: 306, width: 567, height: 567)
)

color(0.02, 0.13, 0.27, 0.18).setFill()
lens.fill()

lens.lineWidth = 55
color(0.05, 0.24, 0.44).setStroke()
lens.stroke()

lens.lineWidth = 36
color(0.73, 0.93, 1).setStroke()
lens.stroke()

let gleam = NSBezierPath()
gleam.appendArc(
    withCenter: NSPoint(x: 523, y: 589),
    radius: 273,
    startAngle: 70,
    endAngle: 154
)

gleam.lineWidth = 19
gleam.lineCapStyle = .round
color(1, 0.87, 0.69).setStroke()
gleam.stroke()

NSGraphicsContext.restoreGraphicsState()

try bitmap.representation(
    using: .png, properties: [:]
)!.write(to: output)

print("Icon generated: \(output.path)")
