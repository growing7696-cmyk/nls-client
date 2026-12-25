import CoreGraphics
import Foundation
import ImageIO

/// Turns one photo into Roblox's six sky textures: the whole photo on every side and overhead, fading into
/// the colours at its edge so that the faces join without a seam.
enum SkyMaker {
    static let folder = "PlatformContent/pc/textures/sky"
    static let faces = ["ft", "bk", "lf", "rt", "up", "dn"]
    private static let size = 1024

    /// File name -> texture, or nil when the file isn't a picture.
    static func textures(from photo: URL) -> [String: Data]? {
        guard let source = CGImageSourceCreateWithURL(photo as CFURL, nil),
              // the thumbnail API also applies a camera's rotation and keeps huge photos out of memory
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: size * 2,
              ] as CFDictionary),
              let rows = rows(image), let side = face(image, over: rows),
              let overhead = face(image, over: Array(repeating: rows[0], count: size)) else { return nil }
        let sideTexture = texture(side)
        // seen from inside, the top face is stored a quarter turn counter-clockwise from the front one
        let up = texture(overhead.turned())
        let down = texture(Bitmap(rows: Array(repeating: rows[size - 1], count: size)))
        return Dictionary(uniqueKeysWithValues: faces.map { ("sky512_\($0).tex", $0 == "up" ? up : $0 == "dn" ? down : sideTexture) })
    }

    private static func rect(_ image: CGImage) -> CGRect {
        let scale = CGFloat(size) * 0.86 / CGFloat(max(image.width, image.height))
        let width = CGFloat(image.width) * scale, height = CGFloat(image.height) * scale
        return CGRect(x: (CGFloat(size) - width) / 2, y: (CGFloat(size) - height) / 2, width: width, height: height)
    }

    /// One background colour per row, taken from the photo's left and right edges and running on above and below it.
    /// Every side has the same rows, so the faces join.
    private static func rows(_ image: CGImage) -> [SIMD3<Float>]? {
        let count = 64
        guard let small = Bitmap(rows: Array(repeating: .zero, count: count), drawing: image, in: CGRect(x: 0, y: 0, width: count, height: count)) else { return nil }
        func average(_ colors: [SIMD3<Float>]) -> SIMD3<Float> { colors.reduce(.zero, +) / Float(colors.count) }
        var edges = (0..<count).map { (small[0, $0] + small[count - 1, $0]) / 2 }
        edges[0] = average((0..<count).map { small[$0, 0] })
        edges[count - 1] = average((0..<count).map { small[$0, count - 1] })
        let rect = rect(image)
        var rows = (0..<size).map { y in
            edges[Int(((Float(y) - Float(rect.minY)) / Float(rect.height) * Float(count - 1)).clamped(to: 0...Float(count - 1)))]
        }
        for _ in 0..<3 { // repeated box blurs, so the photo's edge leaves no visible band
            let reach = 80
            rows = (0..<size).map { y in average((y - reach...y + reach).map { rows[min(max($0, 0), size - 1)] }) }
        }
        return rows
    }

    private static func face(_ image: CGImage, over rows: [SIMD3<Float>]) -> Bitmap? {
        let rect = rect(image)
        guard var face = Bitmap(rows: rows, drawing: image, in: rect) else { return nil }
        let fade = Float(min(rect.width, rect.height)) * 0.12
        for y in 0..<size {
            for x in 0..<size {
                let dx = min(Float(x) - Float(rect.minX), Float(rect.maxX) - Float(x)), dy = min(Float(y) - Float(rect.minY), Float(rect.maxY) - Float(y))
                let t = ((min(dx, dy) - 1) / fade).clamped(to: 0...1)
                if t < 1 { face[x, y] = rows[y] + (face[x, y] - rows[y]) * (t * t * (3 - 2 * t)) }
            }
        }
        return face
    }

    /// DDS file with DXT1 blocks and every mipmap, the same layout as Roblox's own sky.
    private static func texture(_ image: Bitmap) -> Data {
        let words: [UInt32] = [0x2053_4444, 124, 0xA1007, 1024, 1024, 524_288, 0, 11] + [UInt32](repeating: 0, count: 11)
            + [32, 4, 0x3154_5844, 0, 0, 0, 0, 0, 0x401008, 0, 0, 0, 0]
        var data = words.withUnsafeBytes { Data($0) }
        var level = image
        while true {
            data.append(blocks(level))
            if level.size == 1 { return data }
            level = level.halved()
        }
    }

    private static func blocks(_ image: Bitmap) -> Data {
        func pack(_ color: SIMD3<Float>) -> UInt16 {
            let c = (color.clamped(lowerBound: .zero, upperBound: SIMD3(repeating: 255)) * SIMD3(31, 63, 31) / 255).rounded(.toNearestOrAwayFromZero)
            return UInt16(c.x) << 11 | UInt16(c.y) << 5 | UInt16(c.z)
        }
        func unpack(_ c: UInt16) -> SIMD3<Float> { SIMD3(Float(c >> 11), Float(c >> 5 & 63), Float(c & 31)) * 255 / SIMD3(31, 63, 31) }
        func dot(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { (a * b).sum() }

        var words: [UInt32] = []
        var pixels = [SIMD3<Float>](repeating: .zero, count: 16)
        for blockY in stride(from: 0, to: image.size, by: 4) {
            for blockX in stride(from: 0, to: image.size, by: 4) {
                var mean = SIMD3<Float>.zero
                for i in 0..<16 {
                    pixels[i] = image[min(blockX + i % 4, image.size - 1), min(blockY + i / 4, image.size - 1)]
                    mean += pixels[i] / 16
                }
                // the colours vary most along this axis, so its two ends become the block's colours
                var axis = SIMD3<Float>(repeating: 0.577)
                for _ in 0..<4 {
                    var next = SIMD3<Float>.zero
                    for pixel in pixels { next += (pixel - mean) * dot(pixel - mean, axis) }
                    let length = dot(next, next).squareRoot()
                    if length < 0.001 { break }
                    axis = next / length
                }
                var low: Float = 0, high: Float = 0
                for pixel in pixels { let t = dot(pixel - mean, axis); low = min(low, t); high = max(high, t) }
                let ends = [pack(mean + axis * low), pack(mean + axis * high)].sorted()
                var indices: UInt32 = 0
                if ends[0] != ends[1] {
                    let a = unpack(ends[1]), b = unpack(ends[0]), step = b - a, length = dot(step, step)
                    for i in 0..<16 {
                        let t = Int((dot(pixels[i] - a, step) / length * 3).rounded().clamped(to: 0...3))
                        indices |= [0, 2, 3, 1][t] << UInt32(i * 2)
                    }
                }
                words.append(UInt32(ends[1]) | UInt32(ends[0]) << 16)
                words.append(indices)
            }
        }
        return words.withUnsafeBytes { Data($0) }
    }
}

private extension Float {
    func clamped(to range: ClosedRange<Float>) -> Float { min(max(self, range.lowerBound), range.upperBound) }
}

/// A square picture, top row first.
private struct Bitmap {
    let size: Int
    private var pixels: [SIMD3<Float>]

    init(rows: [SIMD3<Float>]) {
        size = rows.count
        pixels = rows.flatMap { Array(repeating: $0, count: rows.count) }
    }

    init?(rows: [SIMD3<Float>], drawing image: CGImage, in rect: CGRect) {
        self.init(rows: rows)
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let bytes = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        for i in 0..<size * size { for c in 0..<3 { bytes[i * 4 + c] = UInt8(pixels[i][c]) } }
        context.interpolationQuality = .high
        context.draw(image, in: rect)
        for i in 0..<size * size { pixels[i] = SIMD3(Float(bytes[i * 4]), Float(bytes[i * 4 + 1]), Float(bytes[i * 4 + 2])) }
    }

    subscript(x: Int, y: Int) -> SIMD3<Float> {
        get { pixels[y * size + x] }
        set { pixels[y * size + x] = newValue }
    }

    /// A quarter turn counter-clockwise.
    func turned() -> Bitmap {
        var result = self
        for y in 0..<size { for x in 0..<size { result[y, size - 1 - x] = self[x, y] } }
        return result
    }

    func halved() -> Bitmap {
        var result = Bitmap(rows: Array(repeating: .zero, count: size / 2))
        for y in 0..<size / 2 {
            for x in 0..<size / 2 {
                let top = self[x * 2, y * 2] + self[x * 2 + 1, y * 2], bottom = self[x * 2, y * 2 + 1] + self[x * 2 + 1, y * 2 + 1]
                result[x, y] = (top + bottom) / 4
            }
        }
        return result
    }
}
