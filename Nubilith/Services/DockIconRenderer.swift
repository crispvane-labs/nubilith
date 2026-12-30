import AppKit
import CoreGraphics
import Foundation

@MainActor
final class DockIconRenderer {
    static let shared = DockIconRenderer()

    private init() {}

    /// Renders a 100% original, non-animated, high-contrast monochrome static weather icon (1024x1024 px)
    /// and applies it directly to `NSApplication.shared.applicationIconImage`.
    @discardableResult
    func applyToDock(
        condition: WeatherConditionKind,
        temperatureText: String?,
        isDark: Bool
    ) -> NSImage {
        let image = renderIcon(
            condition: condition,
            temperatureText: temperatureText,
            isDark: isDark,
            pixelSize: 1024
        )
        NSApplication.shared.applicationIconImage = image
        NSApplication.shared.dockTile.badgeLabel = nil
        NSApplication.shared.dockTile.display()
        return image
    }

    func renderIcon(
        condition: WeatherConditionKind,
        temperatureText: String?,
        isDark: Bool,
        pixelSize: Int = 512
    ) -> NSImage {
        let size = CGFloat(pixelSize)
        let image = NSImage(size: NSSize(width: size, height: size))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return image
        }

        rep.size = NSSize(width: size, height: size)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        guard let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) else {
            return image
        }
        NSGraphicsContext.current = graphicsContext
        let ctx = graphicsContext.cgContext

        let bgColor: CGColor = isDark ? CGColor(gray: 0.0, alpha: 1.0) : CGColor(gray: 1.0, alpha: 1.0)
        let fgColor: CGColor = isDark ? CGColor(gray: 1.0, alpha: 1.0) : CGColor(gray: 0.0, alpha: 1.0)

        // Outer macOS Dock tile squircle margin (~8.5% inset for balanced Dock optical weight)
        let inset = size * 0.085
        let tileRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
        let cornerRadius = tileRect.width * 0.225
        let tilePath = CGPath(
            roundedRect: tileRect,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )

        // Fill tile background
        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.setFillColor(bgColor)
        ctx.fillPath()

        // Crisp high-contrast outer border
        ctx.addPath(tilePath)
        ctx.setStrokeColor(fgColor)
        ctx.setLineWidth(size * 0.032)
        ctx.strokePath()
        ctx.restoreGState()

        // Clip interior artwork to tile
        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()

        let hasTemp = (temperatureText?.isEmpty == false)
        // Shift artwork slightly upward when temperature pill is displayed
        let artRect = CGRect(
            x: tileRect.minX + tileRect.width * 0.14,
            y: tileRect.minY + tileRect.height * (hasTemp ? 0.30 : 0.16),
            width: tileRect.width * 0.72,
            height: tileRect.height * (hasTemp ? 0.56 : 0.68)
        )

        drawConditionArtwork(
            condition: condition,
            in: artRect,
            ctx: ctx,
            fg: fgColor,
            bg: bgColor
        )

        if let temperatureText, !temperatureText.isEmpty {
            drawTemperaturePill(
                text: temperatureText,
                tileRect: tileRect,
                ctx: ctx,
                fg: fgColor,
                bg: bgColor,
                isDark: isDark
            )
        }

        ctx.restoreGState()

        image.addRepresentation(rep)
        return image
    }

    // MARK: - Original Geometric Monochrome Weather Illustrations

    private func drawConditionArtwork(
        condition: WeatherConditionKind,
        in rect: CGRect,
        ctx: CGContext,
        fg: CGColor,
        bg: CGColor
    ) {
        ctx.saveGState()
        ctx.setFillColor(fg)
        ctx.setStrokeColor(fg)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch condition {
        case .clearDay:
            drawSun(in: rect, ctx: ctx, fg: fg)
        case .clearNight:
            drawCrescentMoonAndStars(in: rect, ctx: ctx, fg: fg, bg: bg)
        case .partlyCloudyDay:
            let sunRect = CGRect(
                x: rect.minX + rect.width * 0.36,
                y: rect.minY + rect.height * 0.36,
                width: rect.width * 0.58,
                height: rect.height * 0.58
            )
            drawSun(in: sunRect, ctx: ctx, fg: fg)
            let cloudRect = CGRect(
                x: rect.minX,
                y: rect.minY + rect.height * 0.04,
                width: rect.width * 0.78,
                height: rect.height * 0.54
            )
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: rect.width * 0.05)
        case .partlyCloudyNight:
            let moonRect = CGRect(
                x: rect.minX + rect.width * 0.38,
                y: rect.minY + rect.height * 0.38,
                width: rect.width * 0.54,
                height: rect.height * 0.54
            )
            drawCrescentMoonAndStars(in: moonRect, ctx: ctx, fg: fg, bg: bg)
            let cloudRect = CGRect(
                x: rect.minX,
                y: rect.minY + rect.height * 0.04,
                width: rect.width * 0.78,
                height: rect.height * 0.54
            )
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: rect.width * 0.05)
        case .overcast:
            let backCloud = CGRect(
                x: rect.minX + rect.width * 0.18,
                y: rect.minY + rect.height * 0.30,
                width: rect.width * 0.78,
                height: rect.height * 0.54
            )
            drawCloud(in: backCloud, ctx: ctx, fg: fg, bg: bg, filled: false, haloWidth: 0)
            let frontCloud = CGRect(
                x: rect.minX + rect.width * 0.02,
                y: rect.minY + rect.height * 0.10,
                width: rect.width * 0.80,
                height: rect.height * 0.56
            )
            drawCloud(in: frontCloud, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: rect.width * 0.045)
        case .fogMist:
            let cloudRect = CGRect(
                x: rect.minX + rect.width * 0.10,
                y: rect.minY + rect.height * 0.42,
                width: rect.width * 0.80,
                height: rect.height * 0.52
            )
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawMistBars(in: CGRect(x: rect.minX + rect.width * 0.08, y: rect.minY, width: rect.width * 0.84, height: rect.height * 0.34), ctx: ctx, fg: fg)
        case .drizzle:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.36, width: rect.width * 0.84, height: rect.height * 0.58)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawRainStrokes(in: CGRect(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.04, width: rect.width * 0.64, height: rect.height * 0.26), count: 3, heavy: false, ctx: ctx, fg: fg)
        case .rain:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.38, width: rect.width * 0.84, height: rect.height * 0.56)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawRainStrokes(in: CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.02, width: rect.width * 0.72, height: rect.height * 0.30), count: 4, heavy: false, ctx: ctx, fg: fg)
        case .heavyRain:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.06, y: rect.minY + rect.height * 0.40, width: rect.width * 0.88, height: rect.height * 0.54)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawRainStrokes(in: CGRect(x: rect.minX + rect.width * 0.10, y: rect.minY + rect.height * 0.02, width: rect.width * 0.80, height: rect.height * 0.32), count: 6, heavy: true, ctx: ctx, fg: fg)
        case .thunderstorm:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.06, y: rect.minY + rect.height * 0.40, width: rect.width * 0.88, height: rect.height * 0.54)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawLightningBolt(in: CGRect(x: rect.minX + rect.width * 0.32, y: rect.minY, width: rect.width * 0.36, height: rect.height * 0.44), ctx: ctx, fg: fg, bg: bg)
        case .snowSleet:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.38, width: rect.width * 0.84, height: rect.height * 0.56)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: true, haloWidth: 0)
            drawSnowflakes(in: CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.02, width: rect.width * 0.72, height: rect.height * 0.30), ctx: ctx, fg: fg)
        case .windy:
            drawWindLines(in: rect, ctx: ctx, fg: fg)
        case .planetaryReference:
            drawRingedPlanet(in: rect, ctx: ctx, fg: fg, bg: bg)
        case .offlineUnknown:
            let cloudRect = CGRect(x: rect.minX + rect.width * 0.10, y: rect.minY + rect.height * 0.34, width: rect.width * 0.80, height: rect.height * 0.54)
            drawCloud(in: cloudRect, ctx: ctx, fg: fg, bg: bg, filled: false, haloWidth: 0)
            // Dashed offline horizon bar
            ctx.setStrokeColor(fg)
            ctx.setLineWidth(rect.width * 0.065)
            ctx.setLineDash(phase: 0, lengths: [rect.width * 0.12, rect.width * 0.10])
            ctx.move(to: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.14))
            ctx.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.14, y: rect.minY + rect.height * 0.14))
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    private func drawSun(in rect: CGRect, ctx: CGContext, fg: CGColor) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.25

        ctx.setFillColor(fg)
        ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

        ctx.setStrokeColor(fg)
        ctx.setLineWidth(min(rect.width, rect.height) * 0.075)
        let innerR = radius * 1.38
        let outerR = radius * 1.88
        for idx in 0..<8 {
            let angle = CGFloat(idx) * (.pi / 4.0)
            ctx.move(to: CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR))
            ctx.addLine(to: CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR))
        }
        ctx.strokePath()
    }

    private func drawCrescentMoonAndStars(in rect: CGRect, ctx: CGContext, fg: CGColor, bg: CGColor) {
        let minDim = min(rect.width, rect.height)
        let moonCenter = CGPoint(x: rect.midX - minDim * 0.06, y: rect.midY)
        let r = minDim * 0.34

        ctx.setFillColor(fg)
        ctx.fillEllipse(in: CGRect(x: moonCenter.x - r, y: moonCenter.y - r, width: r * 2, height: r * 2))

        let cutCenter = CGPoint(x: moonCenter.x + r * 0.42, y: moonCenter.y + r * 0.28)
        let cutR = r * 0.86
        ctx.setFillColor(bg)
        ctx.fillEllipse(in: CGRect(x: cutCenter.x - cutR, y: cutCenter.y - cutR, width: cutR * 2, height: cutR * 2))

        // 2 crisp geometric 4-point stars
        drawFourPointStar(center: CGPoint(x: rect.maxX - minDim * 0.18, y: rect.maxY - minDim * 0.22), radius: minDim * 0.10, ctx: ctx, fg: fg)
        drawFourPointStar(center: CGPoint(x: rect.maxX - minDim * 0.30, y: rect.minY + minDim * 0.26), radius: minDim * 0.07, ctx: ctx, fg: fg)
    }

    private func drawFourPointStar(center: CGPoint, radius: CGFloat, ctx: CGContext, fg: CGColor) {
        let path = CGMutablePath()
        let inner = radius * 0.28
        for idx in 0..<8 {
            let angle = CGFloat(idx) * (.pi / 4.0)
            let dist = (idx % 2 == 0) ? radius : inner
            let pt = CGPoint(x: center.x + cos(angle) * dist, y: center.y + sin(angle) * dist)
            if idx == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        ctx.setFillColor(fg)
        ctx.addPath(path)
        ctx.fillPath()
    }

    private func drawCloud(in rect: CGRect, ctx: CGContext, fg: CGColor, bg: CGColor, filled: Bool, haloWidth: CGFloat) {
        let baseH = rect.height * 0.42
        let baseRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: baseH)
        let path = CGMutablePath()
        path.addRoundedRect(in: baseRect, cornerWidth: baseH * 0.5, cornerHeight: baseH * 0.5)

        let leftR = rect.width * 0.22
        path.addEllipse(in: CGRect(x: rect.minX + rect.width * 0.12, y: rect.minY + baseH * 0.35, width: leftR * 2, height: leftR * 2))

        let mainR = rect.width * 0.28
        path.addEllipse(in: CGRect(x: rect.minX + rect.width * 0.34, y: rect.minY + baseH * 0.45, width: mainR * 2, height: mainR * 2))

        if haloWidth > 0 {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.setStrokeColor(bg)
            ctx.setLineWidth(haloWidth)
            ctx.strokePath()
            ctx.restoreGState()
        }

        if filled {
            ctx.setFillColor(fg)
            ctx.addPath(path)
            ctx.fillPath()
        } else {
            ctx.setFillColor(bg)
            ctx.addPath(path)
            ctx.fillPath()
            ctx.setStrokeColor(fg)
            ctx.setLineWidth(rect.width * 0.065)
            ctx.addPath(path)
            ctx.strokePath()
        }
    }

    private func drawMistBars(in rect: CGRect, ctx: CGContext, fg: CGColor) {
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(rect.height * 0.20)
        let ys: [CGFloat] = [rect.maxY - rect.height * 0.16, rect.midY, rect.minY + rect.height * 0.16]
        let insets: [(CGFloat, CGFloat)] = [(0.0, 0.0), (0.10, 0.04), (0.04, 0.14)]
        for (idx, y) in ys.enumerated() {
            let (l, r) = insets[idx]
            ctx.move(to: CGPoint(x: rect.minX + rect.width * l, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX - rect.width * r, y: y))
        }
        ctx.strokePath()
    }

    private func drawRainStrokes(in rect: CGRect, count: Int, heavy: Bool, ctx: CGContext, fg: CGColor) {
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(rect.width * (heavy ? 0.075 : 0.085))
        let step = rect.width / CGFloat(max(count - 1, 1))
        for idx in 0..<count {
            let topX = rect.minX + CGFloat(idx) * step
            let slant = rect.width * 0.10
            let stagger: CGFloat = (idx % 2 == 0) ? 0 : rect.height * 0.18
            ctx.move(to: CGPoint(x: topX, y: rect.maxY - stagger))
            ctx.addLine(to: CGPoint(x: topX - slant, y: rect.minY + (heavy ? 0 : stagger * 0.5)))
        }
        ctx.strokePath()
    }

    private func drawLightningBolt(in rect: CGRect, ctx: CGContext, fg: CGColor, bg: CGColor) {
        let bolt = CGMutablePath()
        bolt.move(to: CGPoint(x: rect.minX + rect.width * 0.55, y: rect.maxY))
        bolt.addLine(to: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.48))
        bolt.addLine(to: CGPoint(x: rect.minX + rect.width * 0.48, y: rect.minY + rect.height * 0.48))
        bolt.addLine(to: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.minY))
        bolt.addLine(to: CGPoint(x: rect.minX + rect.width * 0.84, y: rect.minY + rect.height * 0.60))
        bolt.addLine(to: CGPoint(x: rect.minX + rect.width * 0.52, y: rect.minY + rect.height * 0.60))
        bolt.closeSubpath()

        ctx.saveGState()
        ctx.addPath(bolt)
        ctx.setStrokeColor(bg)
        ctx.setLineWidth(rect.width * 0.12)
        ctx.strokePath()
        ctx.addPath(bolt)
        ctx.setFillColor(fg)
        ctx.fillPath()
        ctx.restoreGState()
    }

    private func drawSnowflakes(in rect: CGRect, ctx: CGContext, fg: CGColor) {
        let centers = [
            CGPoint(x: rect.minX + rect.width * 0.18, y: rect.midY + rect.height * 0.10),
            CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.34),
            CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.midY + rect.height * 0.10)
        ]
        let arm = min(rect.width, rect.height) * 0.30
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(arm * 0.28)
        for center in centers {
            for idx in 0..<3 {
                let angle = CGFloat(idx) * (.pi / 3.0)
                ctx.move(to: CGPoint(x: center.x - cos(angle) * arm, y: center.y - sin(angle) * arm))
                ctx.addLine(to: CGPoint(x: center.x + cos(angle) * arm, y: center.y + sin(angle) * arm))
            }
        }
        ctx.strokePath()
    }

    private func drawWindLines(in rect: CGRect, ctx: CGContext, fg: CGColor) {
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(rect.height * 0.095)

        let ys = [rect.minY + rect.height * 0.74, rect.midY, rect.minY + rect.height * 0.26]
        let lengths: [CGFloat] = [0.76, 0.92, 0.68]

        for (idx, y) in ys.enumerated() {
            let startX = rect.minX + rect.width * 0.04
            let endX = rect.minX + rect.width * lengths[idx]
            ctx.move(to: CGPoint(x: startX, y: y))
            ctx.addLine(to: CGPoint(x: endX, y: y))

            let curlR = rect.height * 0.095
            let curlDir: CGFloat = (idx == 2) ? -1.0 : 1.0
            let curlCenter = CGPoint(x: endX, y: y + curlDir * curlR)
            ctx.addArc(
                center: curlCenter,
                radius: curlR,
                startAngle: curlDir > 0 ? -.pi / 2 : .pi / 2,
                endAngle: curlDir > 0 ? .pi : -.pi,
                clockwise: curlDir < 0
            )
        }
        ctx.strokePath()
    }

    private func drawRingedPlanet(in rect: CGRect, ctx: CGContext, fg: CGColor, bg: CGColor) {
        let minDim = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let sphereR = minDim * 0.27

        // Tilted orbital ring
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -0.35)
        let ringRect = CGRect(x: -minDim * 0.46, y: -minDim * 0.14, width: minDim * 0.92, height: minDim * 0.28)
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(minDim * 0.07)
        ctx.strokeEllipse(in: ringRect)
        ctx.restoreGState()

        // Planet sphere with crisp contrast halo
        ctx.setFillColor(bg)
        let haloR = sphereR + minDim * 0.045
        ctx.fillEllipse(in: CGRect(x: center.x - haloR, y: center.y - haloR, width: haloR * 2, height: haloR * 2))

        ctx.setFillColor(fg)
        ctx.fillEllipse(in: CGRect(x: center.x - sphereR, y: center.y - sphereR, width: sphereR * 2, height: sphereR * 2))

        // Foreground half of orbital ring crossing in front of sphere
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -0.35)
        ctx.beginPath()
        ctx.addRect(CGRect(x: -minDim * 0.50, y: -minDim * 0.22, width: minDim, height: minDim * 0.22))
        ctx.clip()
        let frontRing = CGRect(x: -minDim * 0.46, y: -minDim * 0.14, width: minDim * 0.92, height: minDim * 0.28)
        ctx.setStrokeColor(bg)
        ctx.setLineWidth(minDim * 0.13)
        ctx.strokeEllipse(in: frontRing)
        ctx.setStrokeColor(fg)
        ctx.setLineWidth(minDim * 0.07)
        ctx.strokeEllipse(in: frontRing)
        ctx.restoreGState()

        drawFourPointStar(center: CGPoint(x: rect.minX + minDim * 0.16, y: rect.maxY - minDim * 0.18), radius: minDim * 0.08, ctx: ctx, fg: fg)
        drawFourPointStar(center: CGPoint(x: rect.maxX - minDim * 0.14, y: rect.minY + minDim * 0.18), radius: minDim * 0.06, ctx: ctx, fg: fg)
    }

    // MARK: - Temperature Readout Pill

    private func drawTemperaturePill(
        text: String,
        tileRect: CGRect,
        ctx: CGContext,
        fg: CGColor,
        bg: CGColor,
        isDark: Bool
    ) {
        let pillHeight = tileRect.height * 0.24
        let pillWidth = tileRect.width * 0.72
        let pillRect = CGRect(
            x: tileRect.midX - pillWidth / 2.0,
            y: tileRect.minY + tileRect.height * 0.06,
            width: pillWidth,
            height: pillHeight
        )
        let pillPath = CGPath(
            roundedRect: pillRect,
            cornerWidth: pillHeight * 0.46,
            cornerHeight: pillHeight * 0.46,
            transform: nil
        )

        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.setFillColor(fg)
        ctx.fillPath()
        ctx.restoreGState()

        let textColor: NSColor = isDark ? .black : .white
        let fontSize = pillHeight * 0.72
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .heavy),
            .foregroundColor: textColor
        ]
        let attributed = NSAttributedString(string: text, attributes: attrs)
        let textSize = attributed.size()
        let drawPoint = NSPoint(
            x: pillRect.midX - textSize.width / 2.0,
            y: pillRect.midY - textSize.height / 2.0
        )
        attributed.draw(at: drawPoint)
    }
}
