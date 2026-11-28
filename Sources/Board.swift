import AppKit
import ImageIO

// MARK: - palette of the board itself

struct Tone {
    let name: String
    let paper: NSColor
    let ink: NSColor
    let frame: NSColor
    let tape: NSColor
}

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
            green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

let tones: [Tone] = [
    Tone(name: "oat",   paper: hex(0xF3ECE2), ink: hex(0x5B4B3E), frame: hex(0xFFFCF7), tape: hex(0xE3CDB5, 0.8)),
    Tone(name: "blush", paper: hex(0xF3E3DF), ink: hex(0x6E4A4A), frame: hex(0xFFFAF8), tape: hex(0xE4B4AC, 0.75)),
    Tone(name: "sage",  paper: hex(0xE5E9DE), ink: hex(0x47533F), frame: hex(0xFBFCF8), tape: hex(0xC2CEB2, 0.8)),
    Tone(name: "mocha", paper: hex(0x3B312B), ink: hex(0xEDE2D3), frame: hex(0xF4ECE2), tape: hex(0x9C8370, 0.75)),
]

enum Layout: CaseIterable { case masonry, hero, scrapbook }

// seeded randomness, so re-rendering (new title / tone) keeps the same arrangement
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
nonisolated(unsafe) var rng = SplitMix(state: 0)

// MARK: - loading

func loadPhoto(_ url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    let opts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,   // respects iPhone rotation
        kCGImageSourceThumbnailMaxPixelSize: 1800,
    ]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
}

func aspect(_ i: CGImage) -> CGFloat { CGFloat(i.width) / CGFloat(i.height) }

// MARK: - board

struct Board {
    static let W: CGFloat = 2400
    static let H: CGFloat = 3000

    var photos: [CGImage]
    var layout: Layout
    var tone: Tone
    var swatches: [NSColor]
    var title = "mood board"
    var seed: UInt64 = 1

    func render() -> CGImage {
        let W = Board.W, H = Board.H
        rng = SplitMix(state: seed)
        let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .high
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        // paper + a little grain
        ctx.setFillColor(tone.paper.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setFillColor(tone.ink.withAlphaComponent(0.035).cgColor)
        for _ in 0..<45_000 {
            ctx.fill(CGRect(x: .random(in: 0..<W, using: &rng), y: .random(in: 0..<H, using: &rng), width: 2, height: 2))
        }

        let margin: CGFloat = 150
        let content = CGRect(x: margin, y: 330, width: W - margin * 2, height: H - 330 - 360) // top-left coords

        switch layout {
        case .masonry:   drawMasonry(photos, in: content, ctx)
        case .hero:      drawHero(in: content, ctx)
        case .scrapbook: drawScrapbook(in: content, ctx)
        }

        drawHeader(ctx, margin: margin)
        drawSwatches(ctx)

        NSGraphicsContext.current = nil
        return ctx.makeImage()!
    }

    // top-left rect -> CoreGraphics rect
    private func flip(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX, y: Board.H - r.maxY, width: r.width, height: r.height)
    }

    // MARK: layouts

    private func masonryRects(_ ims: [CGImage], in R: CGRect, gap: CGFloat) -> [CGRect] {
        let n = ims.count
        let cols = min(n, n <= 1 ? 1 : n <= 4 ? 2 : n <= 9 ? 3 : 4)
        let colW = (R.width - gap * CGFloat(cols - 1)) / CGFloat(cols)
        var columns = Array(repeating: [Int](), count: cols)
        var heights = Array(repeating: CGFloat(0), count: cols)
        for (i, im) in ims.enumerated() {
            let k = heights.indices.min { heights[$0] < heights[$1] }!
            columns[k].append(i)
            heights[k] += colW / aspect(im)
        }
        var rects = Array(repeating: CGRect.zero, count: n)
        for (k, col) in columns.enumerated() where !col.isEmpty {
            // stretch every column to the same height (photos get gently cropped)
            let s = (R.height - gap * CGFloat(col.count - 1)) / heights[k]
            var y = R.minY
            for i in col {
                let h = colW / aspect(ims[i]) * s
                rects[i] = CGRect(x: R.minX + CGFloat(k) * (colW + gap), y: y, width: colW, height: h)
                y += h + gap
            }
        }
        return rects
    }

    private func drawMasonry(_ ims: [CGImage], in R: CGRect, _ ctx: CGContext) {
        for (im, r) in zip(ims, masonryRects(ims, in: R, gap: 36)) {
            drawPhoto(im, in: r, radius: 22, ctx)
        }
    }

    private func drawHero(in R: CGRect, _ ctx: CGContext) {
        guard photos.count >= 3 else { return drawMasonry(photos, in: R, ctx) }
        let gap: CGFloat = 36
        let heroH = R.height * 0.44
        drawPhoto(photos[0], in: CGRect(x: R.minX, y: R.minY, width: R.width, height: heroH), radius: 22, ctx)
        let rest = CGRect(x: R.minX, y: R.minY + heroH + gap, width: R.width, height: R.height - heroH - gap)
        drawMasonry(Array(photos.dropFirst()), in: rest, ctx)
    }

    private func drawScrapbook(in R: CGRect, _ ctx: CGContext) {
        let n = photos.count
        let cols = max(1, Int((Double(n) * Double(R.width / R.height)).squareRoot().rounded()))
        let rows = Int(ceil(Double(n) / Double(cols)))
        let cw = R.width / CGFloat(cols), ch = R.height / CGFloat(rows)
        for (i, im) in photos.enumerated() {
            let row = i / cols, col = i % cols
            let inRow = row == rows - 1 ? n - row * cols : cols          // center the last row
            let x0 = R.minX + (R.width - CGFloat(inRow) * cw) / 2
            let center = CGPoint(x: x0 + (CGFloat(col) + 0.5) * cw + .random(in: -cw * 0.06...cw * 0.06, using: &rng),
                                 y: R.minY + (CGFloat(row) + 0.5) * ch + .random(in: -ch * 0.06...ch * 0.06, using: &rng))
            let a = min(max(aspect(im), 0.78), 1.3)
            let pad = min(cw, ch) * 0.045
            var pw = cw * 1.02, ph = pw / a + pad * 3.5
            if ph > ch * 1.02 { ph = ch * 1.02; pw = (ph - pad * 3.5) * a }
            drawPolaroid(im, center: center, size: CGSize(width: pw, height: ph), pad: pad,
                         angle: .random(in: -6...6, using: &rng) * .pi / 180, ctx)
        }
    }

    // MARK: pieces

    private func drawPhoto(_ im: CGImage, in r: CGRect, radius: CGFloat, _ ctx: CGContext) {
        let fr = flip(r)
        let path = CGPath(roundedRect: fr, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 34, color: NSColor.black.withAlphaComponent(0.14).cgColor)
        ctx.setFillColor(tone.paper.cgColor)
        ctx.addPath(path); ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.draw(im, in: aspectFill(im, fr))
        ctx.restoreGState()
    }

    private func drawPolaroid(_ im: CGImage, center: CGPoint, size: CGSize, pad: CGFloat, angle: CGFloat, _ ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: Board.H - center.y)
        ctx.rotate(by: angle)
        let frame = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 40, color: NSColor.black.withAlphaComponent(0.2).cgColor)
        ctx.setFillColor(tone.frame.cgColor)
        ctx.fill(frame)
        ctx.restoreGState()

        let photo = CGRect(x: frame.minX + pad, y: frame.minY + pad * 2.5,
                           width: frame.width - pad * 2, height: frame.height - pad * 3.5)
        ctx.saveGState()
        ctx.clip(to: photo)
        ctx.draw(im, in: aspectFill(im, photo))
        ctx.restoreGState()

        // washi tape
        let tw = size.width * 0.32, th = size.width * 0.085
        ctx.translateBy(x: .random(in: -size.width * 0.08...size.width * 0.08, using: &rng), y: frame.maxY - th * 0.15)
        ctx.rotate(by: .random(in: -0.12...0.12, using: &rng))
        ctx.setFillColor(tone.tape.cgColor)
        ctx.fill(CGRect(x: -tw / 2, y: -th / 2, width: tw, height: th))
        ctx.restoreGState()
    }

    private func aspectFill(_ im: CGImage, _ r: CGRect) -> CGRect {
        var d = r
        if aspect(im) > r.width / r.height {
            d.size.width = r.height * aspect(im); d.origin.x = r.midX - d.width / 2
        } else {
            d.size.height = r.width / aspect(im); d.origin.y = r.midY - d.height / 2
        }
        return d
    }

    private func drawHeader(_ ctx: CGContext, margin: CGFloat) {
        let f = DateFormatter(); f.dateFormat = "MMMM yyyy"
        let meta = NSAttributedString(string: "no. \(photos.count)  ·  \(f.string(from: Date()))".uppercased(), attributes: [
            .font: NSFont(name: "AvenirNext-Medium", size: 30) ?? NSFont.systemFont(ofSize: 30),
            .foregroundColor: tone.ink.withAlphaComponent(0.7),
            .kern: 7,
        ])
        meta.draw(at: CGPoint(x: Board.W - margin - meta.size().width, y: Board.H - 215))

        // shrink long titles so they never bump into the date
        let text = title.trimmingCharacters(in: .whitespaces).isEmpty ? "mood board" : title
        let room = Board.W - margin * 2 - meta.size().width - 60
        var size: CGFloat = 120
        var t: NSAttributedString
        repeat {
            t = NSAttributedString(string: text, attributes: [
                .font: NSFont(name: "Didot-Italic", size: size) ?? NSFont(name: "Georgia-Italic", size: size)!,
                .foregroundColor: tone.ink,
            ])
            size -= 4
        } while t.size().width > room && size > 40
        t.draw(at: CGPoint(x: margin - 4, y: Board.H - 250 + (120 - size - 4) * 0.35))
    }

    private func drawSwatches(_ ctx: CGContext) {
        let r: CGFloat = 58, spacing: CGFloat = 210
        let n = CGFloat(swatches.count)
        let x0 = (Board.W - (n - 1) * spacing) / 2
        let cy: CGFloat = 210
        for (i, c) in swatches.enumerated() {
            let cx = x0 + CGFloat(i) * spacing
            ctx.setFillColor(c.cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            ctx.setStrokeColor(tone.ink.withAlphaComponent(0.12).cgColor)
            ctx.setLineWidth(2)
            ctx.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            let label = NSAttributedString(string: hexString(c), attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 24, weight: .regular),
                .foregroundColor: tone.ink.withAlphaComponent(0.65),
                .kern: 2,
            ])
            label.draw(at: CGPoint(x: cx - label.size().width / 2, y: cy - r - 60))
        }
    }
}

func hexString(_ c: NSColor) -> String {
    let c = c.usingColorSpace(.sRGB)!
    return String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
}

// MARK: - colour palette from the photos (tiny k-means)

func extractPalette(_ ims: [CGImage], k: Int = 5) -> [NSColor] {
    let side = 24
    var px: [SIMD3<Float>] = []
    for im in ims {
        var buf = [UInt8](repeating: 0, count: side * side * 4)
        let c = CGContext(data: &buf, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(im, in: CGRect(x: 0, y: 0, width: side, height: side))
        // Transparent pixels come back as premultiplied black, so a cut-out PNG used to
        // add a #000000 swatch. Skip the mostly-clear ones and un-premultiply the rest.
        for i in stride(from: 0, to: buf.count, by: 4) where buf[i + 3] >= 128 {
            px.append(SIMD3(Float(buf[i]), Float(buf[i + 1]), Float(buf[i + 2])) / Float(buf[i + 3]))
        }
    }
    guard px.count >= k else { return [] }
    var centers = (0..<k).map { px[$0 * px.count / k] }
    for _ in 0..<12 {
        var sums = Array(repeating: SIMD3<Float>(0, 0, 0), count: k)
        var counts = Array(repeating: 0, count: k)
        for p in px {
            let j = centers.indices.min { simd_len2(p - centers[$0]) < simd_len2(p - centers[$1]) }!
            sums[j] += p; counts[j] += 1
        }
        for j in 0..<k where counts[j] > 0 { centers[j] = sums[j] / Float(counts[j]) }
    }
    // soften slightly so swatches feel dusty rather than neon
    return centers
        .sorted { ($0.x * 0.3 + $0.y * 0.59 + $0.z * 0.11) > ($1.x * 0.3 + $1.y * 0.59 + $1.z * 0.11) }
        .map { NSColor(srgbRed: CGFloat($0.x), green: CGFloat($0.y), blue: CGFloat($0.z), alpha: 1) }
}

private func simd_len2(_ v: SIMD3<Float>) -> Float { (v * v).sum() }
