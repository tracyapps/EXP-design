import CoreGraphics
import Foundation

/// A small, top-row-first copy of a decoded preview's alpha for hit testing.
/// The canvas builds it off-main from pixels it already has.
nonisolated struct CanvasImageAlpha: Sendable {
    private let width: Int
    private let height: Int
    private let stride: Int
    private let pixels: Data

    init?(image: CGImage) {
        let scale = min(1, 512 / CGFloat(max(image.width, image.height)))
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue),
              let bytes = context.data else { return nil }
        context.interpolationQuality = .medium
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.width = width
        self.height = height
        stride = context.bytesPerRow
        pixels = Data(bytes: bytes, count: stride * height)
    }

    var byteCount: Int { pixels.count }

    /// Local coordinates use the same top-left origin as the canvas. The
    /// caller removes rotation before sampling, then passes the node's flips.
    func contains(_ point: CGPoint, in frame: CGRect, flipH: Bool, flipV: Bool) -> Bool {
        guard frame.contains(point), frame.width > 0, frame.height > 0 else { return false }
        let u = (point.x - frame.minX) / frame.width
        let v = (point.y - frame.minY) / frame.height
        let column = min(width - 1, Int((flipH ? 1 - u : u) * CGFloat(width)))
        let row = min(height - 1, Int((flipV ? 1 - v : v) * CGFloat(height)))
        return pixels[row * stride + column] > 0
    }
}
