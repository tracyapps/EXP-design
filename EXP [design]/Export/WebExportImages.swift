import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Export-only image derivatives. The document retains each imported image.
nonisolated enum WebExportImages {
    struct Request: Hashable, Sendable {
        let data: Data
        private let width: Int
        private let height: Int

        init(data: Data, placedSize: CGSize) {
            self.data = data
            // Normalize keys to half placed points, with room for the ¼×
            // CodePen tier before the encoder's 4096 px ceiling.
            func pixels(_ points: CGFloat) -> Int {
                guard points.isFinite, points > 0 else { return 1 }
                return Int(min(32_768, ceil(points * 2)))
            }
            width = pixels(placedSize.width)
            height = pixels(placedSize.height)
        }

        fileprivate func targetLongEdge(sourceWidth: Int, sourceHeight: Int, outputScale: Double) -> Int {
            let scale = min(1, outputScale / 2 * max(Double(width) / Double(sourceWidth),
                                                     Double(height) / Double(sourceHeight)))
            return Int(min(4096, ceil(Double(max(sourceWidth, sourceHeight)) * scale)))
        }
    }

    struct Image: Sendable {
        let data: Data
        let mediaType: String
        let resized: Bool
    }

    struct Plan: Sendable {
        fileprivate var replacements: [Request: Image] = [:]
        fileprivate(set) var imageCount = 0
        fileprivate(set) var resizedCount = 0
        fileprivate(set) var originalBytes = 0
        fileprivate(set) var optimizedBytes = 0
        fileprivate(set) var optimizedInlineBytes = 0
        fileprivate(set) var outputScale: Double = 2

        func replacement(for request: Request) -> Image? { replacements[request] }
    }

    enum Mode: Sendable {
        case optimize
        case original
        case prepared(Plan)
    }

    static func mediaType(_ data: Data) -> String {
        let bytes = [UInt8](data.prefix(32))
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        if bytes.starts(with: [0x47, 0x49, 0x46, 0x38]) { return "image/gif" }
        if bytes.count >= 12,
           bytes[0..<4].elementsEqual([0x52, 0x49, 0x46, 0x46]),
           bytes[8..<12].elementsEqual([0x57, 0x45, 0x42, 0x50]) { return "image/webp" }
        if bytes.count >= 12, bytes[4..<8].elementsEqual([0x66, 0x74, 0x79, 0x70]),
           let source = CGImageSourceCreateWithData(data as CFData, nil),
           CGImageSourceGetType(source) as String? == "public.avif" { return "image/avif" }
        return "application/octet-stream"
    }

    static func fileExtension(for mediaType: String) -> String {
        switch mediaType {
        case "image/png": "png"
        case "image/jpeg": "jpg"
        case "image/gif": "gif"
        case "image/webp": "webp"
        case "image/avif": "avif"
        default: "bin"
        }
    }

    static func prepare(_ requests: [Request], codePenLimit: Int? = nil) -> Plan {
        let supported = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        var tryAVIF = supported.contains("public.avif")
        var plan = prepare(requests, outputScale: 2, countUniqueFiles: codePenLimit == nil, tryAVIF: &tryAVIF)
        if let codePenLimit {
            // Leave room for CSS, HTML and JSON framing. The completed JSON
            // is still checked against the hard limit by the exporter.
            let imageBudget = codePenLimit - codePenLimit / 8
            for scale in [1.0, 0.5, 0.25] where plan.optimizedInlineBytes > imageBudget {
                guard !Task.isCancelled else { break }
                let smaller = prepare(requests, outputScale: scale, countUniqueFiles: false, tryAVIF: &tryAVIF)
                if smaller.optimizedInlineBytes < plan.optimizedInlineBytes { plan = smaller }
            }
        }
        return plan
    }

    private static func prepare(_ requests: [Request], outputScale: Double,
                                countUniqueFiles: Bool, tryAVIF: inout Bool) -> Plan {
        var plan = Plan(outputScale: outputScale)
        var unchanged = Set<Request>()
        var originalFiles = Set<Data>()
        var optimizedFiles = Set<Data>()
        for request in requests {
            if Task.isCancelled { break }
            autoreleasepool {
                plan.imageCount += 1
                if !countUniqueFiles || originalFiles.insert(request.data).inserted {
                    plan.originalBytes += request.data.count
                }
                if plan.replacements[request] == nil, !unchanged.contains(request) {
                    if let result = optimize(request, outputScale: outputScale, tryAVIF: &tryAVIF) {
                        plan.replacements[request] = result
                    } else {
                        unchanged.insert(request)
                    }
                }
                let result = plan.replacements[request]
                let data = result?.data ?? request.data
                if !countUniqueFiles || optimizedFiles.insert(data).inserted {
                    plan.optimizedBytes += data.count
                }
                if !countUniqueFiles {
                    plan.optimizedInlineBytes += ((data.count + 2) / 3) * 4
                }
                if result?.resized == true { plan.resizedCount += 1 }
            }
        }
        return plan
    }

    private static func optimize(_ request: Request, outputScale: Double, tryAVIF: inout Bool) -> Image? {
        guard let source = CGImageSourceCreateWithData(request.data as CFData, nil),
              CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0 else { return nil }

        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        let swapsAxes = (5...8).contains(orientation)
        let target = request.targetLongEdge(sourceWidth: swapsAxes ? height : width,
                                            sourceHeight: swapsAxes ? width : height,
                                            outputScale: outputScale)
        let resized = target < max(width, height)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: target,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        let alpha = hasAlpha(decoded)
        let sourceType = CGImageSourceGetType(source) as String?
        let jpeg = !alpha && sourceType == UTType.jpeg.identifier
        let fallbackType = jpeg ? UTType.jpeg.identifier : UTType.png.identifier
        var candidates: [Image] = []

        if tryAVIF {
            if let avif = encode(decoded, type: "public.avif", quality: 0.82),
               let roundTrip = CGImageSourceCreateWithData(avif as CFData, nil),
               let preview = CGImageSourceCreateImageAtIndex(roundTrip, 0, nil),
               !alpha || hasAlpha(preview) {
                candidates.append(Image(data: avif, mediaType: "image/avif", resized: resized))
            } else {
                // A writer can be advertised even when its codec is unavailable.
                tryAVIF = false
            }
        }
        if let fallback = encode(decoded, type: fallbackType, quality: jpeg ? 0.85 : nil) {
            candidates.append(Image(data: fallback, mediaType: jpeg ? "image/jpeg" : "image/png",
                                    resized: resized))
        }
        guard let best = candidates.min(by: { $0.data.count < $1.data.count }),
              best.data.count < request.data.count else { return nil }
        return best
    }

    private static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .premultipliedFirst, .premultipliedLast, .first, .last, .alphaOnly: true
        default: false
        }
    }

    private static func encode(_ image: CGImage, type: String, quality: Double?) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type as CFString, 1, nil)
        else { return nil }
        let options = quality.map { [kCGImageDestinationLossyCompressionQuality: $0] as CFDictionary }
        CGImageDestinationAddImage(destination, image, options)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
