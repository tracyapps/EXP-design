//
//  EffectsRender.swift
//  EXP [design]
//
//  Core-Graphics/Core-Image rendering for node effects. Shared by the on-canvas
//  drawing and the PNG/PDF export so effects look identical in both.
//
//  Both shadows use CG's built-in `setShadow` (a Gaussian blur). The geometry
//  mirrors CSS `box-shadow`: offset (dx,dy), blur, spread, color.
//
//   • Drop shadow — stamp a "caster" (the shape's silhouette, or the node's own
//     painted content for text) into a transparency layer that has a CG shadow
//     set. The caller then draws the real node on top, leaving only the soft
//     shadow behind it.
//   • Inner shadow — clip to the shape, then fill the region *outside* an
//     (optionally spread) hole with a shadowed opaque fill; the hole's edge casts
//     the shadow inward. The opaque fill itself sits outside the clip, so only its
//     inward shadow shows.
//
//  `scale` converts model points → the context's space (zoom on canvas, 1 on
//  export), and is applied to offset/blur so a shadow tracks zoom correctly.
//

import AppKit
import CoreImage
import CoreGraphics
import ImageIO

/// The outline a shape casts a shadow from, plus spread-grown/shrunk variants.
/// Space-agnostic (the caller builds it in view or local coordinates).
struct Silhouette {
    enum Shape {
        case roundRect(radius: CGFloat)
        /// v1.3 per-corner radii (already scaled to the silhouette's space).
        case perCornerRect(CornerRadii)
        case oval
        case custom(CGPath)
    }
    let rect: CGRect
    let shape: Shape

    /// The path grown (positive) or shrunk (negative) by `spread`. Arbitrary
    /// custom paths ignore spread (returned unchanged).
    func path(spread: CGFloat) -> CGPath {
        switch shape {
        case .roundRect(let r):
            let rr = rect.insetBy(dx: -spread, dy: -spread)
            let rad = min(max(0, r + spread),
                          max(0, min(rr.width, rr.height) / 2))
            return CGPath(roundedRect: rr, cornerWidth: rad, cornerHeight: rad, transform: nil)
        case .perCornerRect(let radii):
            // Each radius grows with the spread, mirroring the uniform case.
            let expanded = rect.insetBy(dx: -spread, dy: -spread)
            if radii.hasPercentages {
                return radii.clamped(to: rect.size).offset(by: spread).clamped(to: expanded.size).path(in: expanded)
            }
            return radii.offset(by: spread).path(in: expanded)
        case .oval:
            return CGPath(ellipseIn: rect.insetBy(dx: -spread, dy: -spread), transform: nil)
        case .custom(let p):
            return p
        }
    }
    var clip: CGPath { path(spread: 0) }
}

enum EffectsRender {

    // FEAT-073 image-filter foundation. This path does not capture a canvas
    // surface: callers provide immutable source/mip pixels, independent of zoom.
    // Explicit errors prevent an allocation/filter failure from looking like a
    // successful identity operation. The editor integration must surface them.
    enum MatrixRenderError: Error { case resourceLimit, unsupportedCoefficient, unavailableFilter, renderFailed }
    static let maxMatrixPixels = 4_194_304
    static let maxMatrixDimension = 4096

    private final class MatrixImage: NSObject {
        // Retain the input as well as the output. Object-identity keys can never
        // alias a different image after its address is reused.
        let input: CGImage
        let output: CGImage
        init(input: CGImage, output: CGImage) { self.input = input; self.output = output }
    }
    private static let matrixCache: NSCache<NSString, MatrixImage> = {
        let cache = NSCache<NSString, MatrixImage>()
        cache.totalCostLimit = 64 << 20
        cache.countLimit = 32
        return cache
    }()
    private static let matrixSRGB = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let matrixLinear = CGColorSpace(name: CGColorSpace.linearSRGB)!
    private static let matrixSRGBContext = CIContext(options: [
        .cacheIntermediates: false, .workingColorSpace: matrixSRGB,
        .outputColorSpace: matrixSRGB, .workingFormat: CIFormat.RGBAf.rawValue
    ])
    private static let matrixLinearContext = CIContext(options: [
        .cacheIntermediates: false, .workingColorSpace: matrixLinear,
        .outputColorSpace: matrixLinear, .workingFormat: CIFormat.RGBAf.rawValue
    ])

    /// Apply matrices in list order, clamping after EACH primitive as SVG does.
    /// Input/output CGImages retain explicit profiles. Intermediate full-float
    /// images preserve precision when adjacent primitives use different spaces.
    /// Identity is a zero-allocation path; alpha bias is allowed intentionally.
    static func colorMatrixImage(_ image: CGImage, matrices: [ColorMatrix],
                                 useCache: Bool = true) throws -> CGImage {
        guard matrices.count <= 32 else { throw MatrixRenderError.resourceLimit }
        let active = matrices.filter { $0.values != ColorMatrix.identityValues }
        guard !active.isEmpty else { return image }
        guard image.width <= maxMatrixDimension, image.height <= maxMatrixDimension,
              image.width > 0, image.height > 0,
              image.width * image.height <= maxMatrixPixels else { throw MatrixRenderError.resourceLimit }
        // Core Image evaluates float intermediates. Preserve all finite
        // model values, but explicitly refuse values outside this backend's safe
        // arithmetic range instead of overflowing or changing stored coefficients.
        guard active.allSatisfy({ $0.values.allSatisfy { abs($0) <= 4096 } }) else {
            throw MatrixRenderError.unsupportedCoefficient
        }
        let key = ("\(ObjectIdentifier(image)):" + active.map {
            $0.workingSpace.rawValue + ":" + $0.svgValues
        }.joined(separator: ";")) as NSString
        if useCache, let hit = matrixCache.object(forKey: key) { return hit.output }
        var current = image
        for matrix in active {
            let space = matrix.workingSpace == .sRGB ? matrixSRGB : matrixLinear
            let context = matrix.workingSpace == .sRGB ? matrixSRGBContext : matrixLinearContext
            let input = CIImage(cgImage: current)
            guard let filter = CIFilter(name: "CIColorMatrix") else { throw MatrixRenderError.unavailableFilter }
            filter.setValue(input, forKey: kCIInputImageKey)
            for (row, name) in ["inputRVector", "inputGVector", "inputBVector", "inputAVector"].enumerated() {
                let i = row * 5, v = matrix.values
                filter.setValue(CIVector(x: v[i], y: v[i+1], z: v[i+2], w: v[i+3]), forKey: name)
            }
            let v = matrix.values
            filter.setValue(CIVector(x: v[4], y: v[9], z: v[14], w: v[19]), forKey: "inputBiasVector")
            guard let output = filter.outputImage else { throw MatrixRenderError.renderFailed }
            let clamped = output.applyingFilter("CIColorClamp", parameters: [
                "inputMinComponents": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputMaxComponents": CIVector(x: 1, y: 1, z: 1, w: 1)
            ]).cropped(to: input.extent)
            guard let rendered = context.createCGImage(clamped, from: input.extent,
                                                       format: .RGBAf, colorSpace: space, deferred: false) else {
                throw MatrixRenderError.renderFailed
            }
            current = rendered
        }
        let final = CIImage(cgImage: current)
        guard let output = matrixSRGBContext.createCGImage(final, from: final.extent,
                                                           format: .RGBA8, colorSpace: matrixSRGB, deferred: false) else {
            throw MatrixRenderError.renderFailed
        }
        if useCache {
            matrixCache.setObject(MatrixImage(input: image, output: output), forKey: key,
                                  cost: image.bytesPerRow * image.height + output.bytesPerRow * output.height)
        }
        return output
    }

    // Bound simultaneously live captures too: nested groups/matrix effects
    // cannot each spend the full per-layer allowance at the same time.
    private static var activeMatrixCapturePixels = 0

    private static let matrixLayerCache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 64 << 20; cache.countLimit = 24
        return cache
    }()

    /// Capture one finished layer in y-down user space, then filter in 1024px
    /// tiles. Preview reduces resolution above 4MP; export NEVER reduces it and
    /// fails explicitly above 16MP. No floating-point surface exceeds one tile.
    static func drawMatrixLayer(_ effect: Effect, frame: CGRect, deviceScale: CGFloat,
                                preview: Bool, cacheKey: String? = nil, contentBounds: CGRect? = nil, in ctx: CGContext,
                                draw: (CGContext, CGFloat) -> Void) throws {
        guard effect.matrixValidationMessage == nil else { throw MatrixRenderError.unsupportedCoefficient }
        var bounds = effect.effectiveMatrixRegion.rect(in: frame)
        // Transparent input outside the painted source stays transparent when
        // alpha bias is nonpositive. Avoid spending 3/4 of an image's budget on
        // that empty default filter margin; alpha-generating matrices keep it.
        if effect.effectiveMatrix.values[19] <= 0, let contentBounds {
            bounds = bounds.intersection(contentBounds)
        }
        guard !bounds.isNull, [bounds.minX,bounds.minY,bounds.width,bounds.height,deviceScale].allSatisfy(\.isFinite),
              bounds.width > 0, bounds.height > 0, deviceScale > 0 else { throw MatrixRenderError.resourceLimit }
        let budget: CGFloat = preview ? 4_194_304 : 16_777_216
        var scale = deviceScale
        let requestedW = ceil(bounds.width * scale), requestedH = ceil(bounds.height * scale)
        guard requestedW.isFinite, requestedH.isFinite else { throw MatrixRenderError.resourceLimit }
        if preview {
            let fit = min(1, min(4096 / max(requestedW, requestedH),
                                 (budget / max(1, requestedW * requestedH)).squareRoot()))
            scale *= fit < 1 ? fit * 0.999 : 1
        }
        let w = ceil(bounds.width * scale), h = ceil(bounds.height * scale)
        guard w > 0, h > 0, w <= 8192, h <= 8192, w * h <= budget else { throw MatrixRenderError.resourceLimit }
        let width = Int(w), height = Int(h)
        let key = cacheKey.map { "\($0):\(width)x\(height):\(effect.id):\(effect.effectiveMatrix.svgValues):\(effect.effectiveMatrix.workingSpace.rawValue):\(effect.effectiveMatrixRegion)" as NSString }
        func composite(_ image: CGImage) {
            ctx.saveGState()
            ctx.translateBy(x: bounds.minX, y: bounds.maxY); ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(origin: .zero, size: bounds.size))
            ctx.restoreGState()
        }
        if let key, let hit = matrixLayerCache.object(forKey: key) { composite(hit); return }
        let liveBudget = preview ? 8_388_608 : 33_554_432
        let pixels = width * height
        guard activeMatrixCapturePixels + pixels <= liveBudget else { throw MatrixRenderError.resourceLimit }
        activeMatrixCapturePixels += pixels
        defer { activeMatrixCapturePixels -= pixels }
        func bitmap() -> CGContext? {
            CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                      bytesPerRow: 0, space: matrixSRGB,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        guard let source = bitmap() else { throw MatrixRenderError.renderFailed }
        // Ceil-rounded bitmap dimensions must map back to the SAME capture
        // bounds. Using the requested scale here leaves a fractional empty row/
        // column, then shrinks the artwork when compositing the whole bitmap.
        // Small viewBox-mapped pattern tiles made that error a visible seam.
        let scaleX = CGFloat(width) / bounds.width, scaleY = CGFloat(height) / bounds.height
        source.translateBy(x: 0, y: CGFloat(height)); source.scaleBy(x: scaleX, y: -scaleY)
        source.translateBy(x: -bounds.minX, y: -bounds.minY)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: source, flipped: true)
        draw(source, max(scaleX, scaleY))
        NSGraphicsContext.restoreGraphicsState()
        guard let image = source.makeImage(), let output = bitmap() else { throw MatrixRenderError.renderFailed }
        output.setBlendMode(.copy)
        for y in stride(from: 0, to: height, by: 1024) {
            for x in stride(from: 0, to: width, by: 1024) {
                let tileRect = CGRect(x: x, y: y, width: min(1024, width-x), height: min(1024, height-y))
                guard let tile = image.cropping(to: tileRect) else { throw MatrixRenderError.renderFailed }
                let filtered = try colorMatrixImage(tile, matrices: [effect.effectiveMatrix], useCache: false)
                output.draw(filtered, in: CGRect(x: tileRect.minX, y: CGFloat(height)-tileRect.maxY,
                                                 width: tileRect.width, height: tileRect.height))
            }
        }
        guard let result = output.makeImage() else { throw MatrixRenderError.renderFailed }
        if let key { matrixLayerCache.setObject(result, forKey: key, cost: result.bytesPerRow * result.height) }
        composite(result)
    }

    /// Visible failure, never an unchanged image falsely suggesting success.
    static func drawMatrixFailure(in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.setFillColor(NSColor.systemRed.withAlphaComponent(0.15).cgColor)
        context.fill(rect)
        context.setStrokeColor(NSColor.systemRed.cgColor); context.setLineWidth(2)
        context.stroke(rect)
        context.move(to: rect.origin); context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        context.move(to: CGPoint(x: rect.maxX, y: rect.minY)); context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        context.strokePath(); context.restoreGState()
    }

    /// Whether the CANVAS preview can honour a shadow's `spread` for this node.
    ///
    /// BUG-034. `Silhouette.path(spread:)` above can only grow or shrink a
    /// rect / rounded-rect / ellipse outline; a `.custom` path comes back
    /// unchanged, and text, groups, lines and instances have no silhouette at all
    /// (their shadow is blurred from rendered content). SVG export takes the other
    /// road entirely — `ExportRenderer` emits `<feMorphology>` for ANY node type
    /// whenever spread is non-zero — so canvas and export can legitimately
    /// disagree. Stage 1 of the fix is to SAY where they disagree (the Effects
    /// inspector reads this). The first Stage 2 alpha-mask attempt was rolled back
    /// 2026-08-26 after WindowServer watchdog failures and a kernel panic; see
    /// BACKLOG BUG-034 before attempting another live-canvas implementation.
    /// Deleting `Effect.spread` was considered and rejected:
    /// the CSS, Figma and SVG importers all read spread, so dropping the field
    /// would silently lose imported data.
    ///
    /// Keep in sync with `CanvasNSView.nodeSilhouette`.
    static func previewsSpread(_ node: Node, kind: Effect.Kind) -> Bool {
        switch node.content {
        case .rectangle, .ellipse: return true
        case .image(let image):
            guard kind == .dropShadow else { return true }
            guard let source = CGImageSourceCreateWithData(image.data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let hasAlpha = properties[kCGImagePropertyHasAlpha] as? Bool else { return true }
            return !hasAlpha
        default: return false
        }
    }

    static func imageHasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: return true
        }
    }

    private static let ciContext = CIContext(options: [.cacheIntermediates: false])
    /// A bounded bitmap protects the same interaction/export paths that already
    /// guard shadow buffers. Above this limit the caller draws the unblurred
    /// vector content rather than risking an allocation failure or UI hang.
    private static let maxLayerPixels = 32_000_000
    private static let maxLayerDimension = 12_000

    /// Blur a node's own pixels while leaving its geometry editable. `bounds` is
    /// in the caller's y-down user space; `deviceScale` is backing scale on the
    /// canvas and 1 for export. The drawing closure is replayed into a tightly
    /// bounded transparent bitmap, filtered, then composited back once.
    static func drawLayerBlur(_ effects: [Effect], bounds: CGRect,
                              deviceScale: CGFloat, in ctx: CGContext,
                              draw: (CGContext) -> Void) {
        let active = effects.filter { $0.isEnabled && $0.kind == .layerBlur && $0.blur > 0 }
        guard !active.isEmpty, !bounds.isNull, bounds.width > 0, bounds.height > 0 else {
            draw(ctx)
            return
        }
        let scale = max(1, deviceScale)
        let maxSigma = active.map(\.blur).max() ?? 0
        let pad = maxSigma * 3 + 2 / scale
        let expanded = bounds.insetBy(dx: -pad, dy: -pad)
        // A layer too large for a full-resolution bitmap degrades in
        // RESOLUTION, never in radius: render at a reduced scale and composite
        // back at full size (BUG-054 — the old guards failed open to
        // `draw(ctx)`, so an oversized heavily-blurred layer silently lost its
        // blur entirely, on canvas AND in export).
        var renderScale = scale
        let fullW = ceil(expanded.width * scale), fullH = ceil(expanded.height * scale)
        if fullW > CGFloat(maxLayerDimension) || fullH > CGFloat(maxLayerDimension)
            || fullW * fullH > CGFloat(maxLayerPixels) {
            let dimFit = min(CGFloat(maxLayerDimension) / fullW,
                             CGFloat(maxLayerDimension) / fullH)
            let pixFit = (CGFloat(maxLayerPixels) / (fullW * fullH)).squareRoot()
            renderScale = scale * min(1, max(dimFit, pixFit))
        }
        let width = max(1, Int(ceil(expanded.width * renderScale)))
        let height = max(1, Int(ceil(expanded.height * renderScale)))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGContext(data: nil, width: width, height: height,
                                     bitsPerComponent: 8, bytesPerRow: 0,
                                     space: colorSpace,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            draw(ctx)
            return
        }

        // Match EXP's top-left, y-down drawing space inside the offscreen bitmap.
        bitmap.translateBy(x: 0, y: CGFloat(height))
        bitmap.scaleBy(x: renderScale, y: -renderScale)
        bitmap.translateBy(x: -expanded.minX, y: -expanded.minY)
        let graphics = NSGraphicsContext(cgContext: bitmap, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        draw(bitmap)
        NSGraphicsContext.restoreGraphicsState()

        guard let image = bitmap.makeImage() else { draw(ctx); return }
        var filtered = CIImage(cgImage: image)
        for effect in active {
            let sigma = Double(min(maxShadowBlurPx, effect.blur * renderScale))
            filtered = filtered.clampedToExtent()
                .applyingGaussianBlur(sigma: sigma)
                .cropped(to: filtered.extent)
        }
        guard let output = ciContext.createCGImage(filtered, from: filtered.extent) else {
            draw(ctx)
            return
        }
        ctx.saveGState()
        ctx.translateBy(x: expanded.minX, y: expanded.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(output, in: CGRect(origin: .zero, size: expanded.size))
        ctx.restoreGState()
    }

    /// Hard ceiling on a shadow's blur radius in DEVICE space (points × scale).
    /// `setShadow`'s cost (and the offscreen surface Core Graphics allocates for it)
    /// grows with the blur radius, and `blur = e.blur * zoom` is otherwise unbounded:
    /// at high zoom a normal shadow demands a multi-thousand-pixel gaussian, which
    /// triggers "Surface too large" and hangs the render thread in the convolution
    /// kernel. Past ~200px a gaussian is visually indistinguishable anyway, so we cap
    /// it — shadows look identical at sane zooms and simply stop melting at extreme ones.
    static let maxShadowBlurPx: CGFloat = 200

    /// Drop shadow. `caster` draws the silhouette (or content) that throws the
    /// shadow; it is covered by the real node afterward.
    ///
    /// `castBounds` (the caster's bounding box, same space as the ctx) matters
    /// enormously: a transparency layer allocates its buffer at the CURRENT CLIP
    /// size. Without a clip that's the whole canvas — one full-canvas alloc +
    /// clear + composite PER SHADOWED NODE, which is what made rendering into an
    /// unclipped offscreen bitmap take seconds. Clipping to the caster + blur +
    /// offset bounds the buffer to the node's own footprint; the shadow cannot
    /// paint outside that region anyway, so the result is pixel-identical.
    /// `knockout`, when provided AND `e.preserveTransparency` is set, draws the
    /// node's TRUE silhouette/content (no spread outset); its pixels — and any
    /// shadow beneath them — are punched out of the shadow layer with
    /// `.destinationOut`, so the shadow exists only OUTSIDE the object. That is
    /// what keeps a semi-transparent fill from going black on its own shadow.
    /// Partial alpha knocks out proportionally — identical semantics to the SVG
    /// export's `feComposite operator="out"`. NOTE: `.destinationOut` is only
    /// honored in BITMAP contexts — CG silently ignores it in a PDF context
    /// (measured while fixing BUG-053), so PDF-intermediate callers must render
    /// this call offscreen and composite the raster back (see
    /// ExportRenderer.drawExportKnockoutShadow).
    static func drawDropShadow(_ e: Effect, scale: CGFloat, in ctx: CGContext,
                               castBounds: CGRect? = nil,
                               hideCaster: Bool = false,
                               knockout: (() -> Void)? = nil, caster: () -> Void) {
        guard e.isEnabled, e.kind == .dropShadow else { return }
        ctx.saveGState()
        // Flipped (y-down) context: negate the height so +Y reads as *down*,
        // matching CSS `box-shadow` offset-y. (+X = right is already correct.)
        let blurPx = min(max(0, e.blur * scale), maxShadowBlurPx)
        if let b = castBounds {
            // Everything the shadow can reach: caster bounds grown by the blur
            // radius and the offset, plus a small pad for antialiasing fringe.
            let pad = blurPx + (abs(e.dx) + abs(e.dy)) * scale + 8
            ctx.clip(to: b.insetBy(dx: -pad, dy: -pad))
        }
        let offset = CGSize(width: e.dx * scale, height: -e.dy * scale)
        func drawCasterWithShadow() {
            // For a translucent bitmap, stamping the source a second time
            // would increase its opacity. Move the caster just beyond the clip
            // and compensate in the shadow's base-space offset. This leaves a
            // shadow-only layer without an additional bitmap or GPU filter.
            var shift: CGFloat = 0
            var sourceRegion: CGRect?
            if hideCaster, let castBounds {
                let clip = ctx.boundingBoxOfClipPath
                guard !clip.isNull, !clip.isInfinite, !clip.isEmpty else { return }
                let transform = ctx.ctm
                let inverse = transform.inverted()
                let reach = CGSize(width: abs(offset.width) + blurPx + 8,
                                   height: abs(offset.height) + blurPx + 8)
                let padX = abs(inverse.a) * reach.width + abs(inverse.c) * reach.height
                let padY = abs(inverse.b) * reach.width + abs(inverse.d) * reach.height
                let source = castBounds.intersection(clip.insetBy(dx: -padX, dy: -padY))
                guard !source.isNull, !source.isEmpty else { return }
                sourceRegion = source
                let right = clip.maxX - source.minX + 1
                let left = clip.minX - source.maxX - 1
                shift = abs(left) < abs(right) ? left : right
            }
            let translation = shift == 0 ? .zero : CGSize(width: shift, height: 0).applying(ctx.ctm)
            ctx.setShadow(offset: CGSize(width: offset.width - translation.width,
                                         height: offset.height - translation.height),
                          blur: blurPx, color: PaintRender.nsColor(e.color).cgColor)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            if let sourceRegion {
                ctx.saveGState()
                ctx.translateBy(x: shift, y: 0)
                ctx.clip(to: sourceRegion)
                caster()
                ctx.restoreGState()
            } else {
                caster()
            }
            ctx.endTransparencyLayer()
        }
        if e.preserveTransparency, let knockout {
            // Outer layer: (shadowed caster) − (object's own pixels).
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            drawCasterWithShadow()
            // Punch: clear the shadow state, then erase the object's footprint
            // from the layer (grouped so overlapping punch drawing acts once).
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.setBlendMode(.destinationOut)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            knockout()
            ctx.endTransparencyLayer()
            ctx.endTransparencyLayer()
        } else {
            drawCasterWithShadow()
        }
        ctx.restoreGState()
    }

    /// Inner shadow inside `clip` (the shape). `hole` is `clip` shrunk by spread
    /// (pass `clip` again for no spread). Both paths are in the ctx's current space.
    static func drawInnerShadow(_ e: Effect, clip: CGPath, hole: CGPath, in ctx: CGContext, scale: CGFloat) {
        guard e.isEnabled, e.kind == .innerShadow else { return }
        let blurPx = min(max(0, e.blur * scale), maxShadowBlurPx)
        let pad = blurPx + (abs(e.dx) + abs(e.dy) + 4) * scale
        let box = clip.boundingBoxOfPath.insetBy(dx: -pad, dy: -pad)
        ctx.saveGState()
        ctx.addPath(clip)
        ctx.clip()
        // Flipped (y-down) context: negate the height so +Y reads as *down*,
        // matching CSS `box-shadow` offset-y. (+X = right is already correct.)
        ctx.setShadow(offset: CGSize(width: e.dx * scale, height: -e.dy * scale),
                      blur: blurPx,
                      color: PaintRender.nsColor(e.color).cgColor)
        // (box  XOR  hole) → everything around the hole; its inner edge casts the
        // shadow inward. Opaque fill is mostly clipped away by `clip`.
        let ring = CGMutablePath()
        ring.addRect(box)
        ring.addPath(hole)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.addPath(ring)
        ctx.setFillColor(NSColor.black.cgColor)   // opaque; only the cast shadow shows
        ctx.fillPath(using: .evenOdd)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// Noise / grain: composite a turbulence tile over the node with the
    /// effect's own blend mode + amount. `clip` is the node's silhouette in the
    /// ctx's space (pass nil for silhouette-less nodes — the CALLER is then
    /// responsible for restricting the noise to the node's pixels, e.g. via a
    /// transparency layer + destination-in punch; see CanvasNSView.drawNode).
    /// `rect` is the node's frame in the ctx's space; `modelSize` its size in
    /// model points (the tile is generated in model space so texture scale is
    /// zoom-independent and matches the SVG export's feTurbulence).
    /// `synchronous` is for one-shot renderers (export, thumbnails), which
    /// cannot skip a frame while a cold tile generates — the default false keeps
    /// the canvas non-blocking as always.
    static func drawNoise(_ e: Effect, clip: CGPath?, rect: CGRect, modelSize: CGSize, in ctx: CGContext,
                          synchronous: Bool = false) {
        guard e.isEnabled, e.kind == .noise, e.amount > 0 else { return }
        let tile = synchronous
            ? TurbulenceNoise.noiseImageSync(for: e, size: modelSize)
            : TurbulenceNoise.noiseImage(for: e, size: modelSize)
        guard let tile else { return }
        ctx.saveGState()
        if let clip {
            ctx.addPath(clip)
            ctx.clip()
        } else {
            ctx.clip(to: rect)
        }
        ctx.setAlpha(min(1, max(0, e.amount)))
        ctx.setBlendMode(e.blend.cg)
        ctx.interpolationQuality = .none   // crisp grain at any zoom
        ctx.draw(tile, in: rect)
        ctx.restoreGState()
    }
}
