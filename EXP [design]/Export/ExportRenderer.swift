//
//  ExportRenderer.swift
//  EXP [design]
//
//  Renders an artboard to PNG, PDF, or SVG.
//
//  Strategy:
//   • PDF — draw the artboard into a flipped offscreen NSView and use AppKit's
//     `dataWithPDF(inside:)`. Vector, and text/flip are handled correctly.
//   • PNG — rasterize that vector PDF into a bitmap at the requested scale, so a
//     2× export is crisp (we're scaling vectors, not upscaling pixels).
//   • SVG — emit directly from the model. SVG is y-down with a top-left origin,
//     exactly like our coordinate system, so it's a near 1:1 mapping (the model
//     was built for this).
//
//  Everything renders in ARTBOARD-LOCAL coordinates: the artboard's origin maps
//  to (0,0) and the output size is the artboard's frame size.
//

import AppKit
import PDFKit
import UniformTypeIdentifiers

enum ExportFormat: String, CaseIterable {
    case png, pdf, svg, jpg

    var ext: String { rawValue }

    /// PNG and JPG rasterise at a scale; PDF and SVG are resolution-independent.
    /// FEAT-063 uses this to enable/disable the export panels' Size control and
    /// to decide whether an `@Nx` filename suffix is meaningful.
    var isRaster: Bool { self == .png || self == .jpg }

    var utType: UTType {
        switch self {
        case .png: return .png
        case .pdf: return .pdf
        case .svg: return UTType(filenameExtension: "svg") ?? .data
        case .jpg: return .jpeg
        }
    }

    init?(ext: String) {
        switch ext.lowercased() {
        case "png": self = .png
        case "pdf": self = .pdf
        case "svg": self = .svg
        case "jpg", "jpeg": self = .jpg
        default: return nil
        }
    }
}

struct ExportRenderer {
    let document: Document
    private var svgPatternOffset: CGPoint = .zero
    private var svgAppearanceModeID: UUID?
    init(document: Document) { self.document = document }

    func data(for artboard: Artboard, format: ExportFormat, scale: CGFloat,
              includeNotes: Bool = false, transparentPNGBackground: Bool = false) -> Data? {
        switch format {
        case .pdf:
            let pdf = pdfData(for: artboard, includeNotes: includeNotes)
            return pdf.isEmpty ? nil : pdf
        case .png: return pngData(for: artboard, scale: scale,
                                  transparentBackground: transparentPNGBackground)
        case .jpg: return jpgData(for: artboard, scale: scale)
        case .svg: return svgString(for: artboard).data(using: .utf8)
        }
    }

    // MARK: PDF (vector via a flipped offscreen view)

    func pdfData(for artboard: Artboard, drawBackground: Bool = true, rasterEffectScale: CGFloat = 1) -> Data {
        let view = ExportRenderView(document: document, artboard: artboard,
                                    drawBackground: drawBackground)
        view.rasterEffectScale = rasterEffectScale
        let data = view.dataWithPDF(inside: view.bounds)
        return view.matrixRenderFailed ? Data() : data
    }

    /// One artboard as PDF; when `includeNotes` and the board has notes, a second
    /// "speaker notes" page is appended (PowerPoint-style).
    func pdfData(for artboard: Artboard, includeNotes: Bool) -> Data {
        let boardPDF = pdfData(for: artboard)
        guard !boardPDF.isEmpty else { return Data() }
        guard includeNotes, !artboard.notes.isEmpty, let notesPDF = notesPDFData(for: artboard) else {
            return boardPDF
        }
        let combined = PDFDocument()
        appendFirstPage(of: boardPDF, to: combined)
        appendFirstPage(of: notesPDF, to: combined)
        return combined.dataRepresentation() ?? boardPDF
    }

    /// One multi-page PDF with a page per artboard (optionally a notes page after
    /// each board that has notes). Pages are rendered individually then merged
    /// with PDFKit — no flip/text headaches.
    func multiPagePDFData(for artboards: [Artboard], includeNotes: Bool = false) -> Data? {
        let combined = PDFDocument()
        for artboard in artboards {
            let data = pdfData(for: artboard)
            guard !data.isEmpty else { return nil }
            appendFirstPage(of: data, to: combined)
            if includeNotes, !artboard.notes.isEmpty, let notesPDF = notesPDFData(for: artboard) {
                appendFirstPage(of: notesPDF, to: combined)
            }
        }
        return combined.pageCount > 0 ? combined.dataRepresentation() : nil
    }

    private func appendFirstPage(of data: Data, to doc: PDFDocument) {
        if let src = PDFDocument(data: data), let page = src.page(at: 0) {
            doc.insert(page, at: doc.pageCount)
        }
    }

    /// A Letter-portrait "notes" page: board name as a heading + the notes body.
    func notesPDFData(for artboard: Artboard) -> Data? {
        guard !artboard.notes.isEmpty else { return nil }
        let view = NotesRenderView(title: artboard.name, notes: artboard.notes)
        return view.dataWithPDF(inside: view.bounds)
    }

    // MARK: PNG (rasterize the vector PDF at scale)

    func pngData(for artboard: Artboard, scale: CGFloat,
                 transparentBackground: Bool = false) -> Data? {
        let w = artboard.frame.width, h = artboard.frame.height
        guard w > 0, h > 0,
              let image = NSImage(data: pdfData(for: artboard,
                                                drawBackground: !transparentBackground, rasterEffectScale: scale)) else { return nil }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: w, height: h)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.cgContext.clear(CGRect(x: 0, y: 0, width: w, height: h))
        image.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.restoreGraphicsState()

        return rep.representation(using: .png, properties: [:])
    }

    // MARK: JPG (rasterize like PNG, but flattened onto white — JPEG has no alpha)

    func jpgData(for artboard: Artboard, scale: CGFloat, quality: CGFloat = 0.9) -> Data? {
        let w = artboard.frame.width, h = artboard.frame.height
        guard w > 0, h > 0,
              let image = NSImage(data: pdfData(for: artboard, drawBackground: true, rasterEffectScale: scale)) else { return nil }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: w, height: h)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        // JPEG can't be transparent — fill white first so any transparency in the
        // board (or its background) flattens to white rather than black.
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: w, height: h).fill()
        image.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.restoreGraphicsState()

        return rep.representation(using: .jpeg,
                                  properties: [.compressionFactor: quality])
    }

    // MARK: SVG (emit from the model)

    func svgString(for artboard: Artboard) -> String {
        let w = artboard.frame.width, h = artboard.frame.height
        let origin = CGPoint(x: -artboard.frame.minX, y: -artboard.frame.minY)
        var defs: [String] = []
        // SVG export is transparent by default: game assets and layered comps
        // almost always want no board fill behind the shapes. (The artboard's
        // own `background` is intentionally NOT emitted — add a shape layer if
        // you want a real background.) PNG/PDF still fill via `drawBackground`.
        var body = ""
        var renderer = self
        renderer.svgPatternOffset = origin
        renderer.svgAppearanceModeID = document.colorMode(for: artboard)?.id
        let page = document.page(containingArtboard: artboard.id)
        for node in page?.nodes ?? [] where node.isVisible
            && document.owningArtboard(of: node, on: page?.id)?.id == artboard.id {
            body += renderer.svgElement(node, offset: origin, defs: &defs)
        }
        let tokenStyle = svgTokenStyle()
        let defsBlock = defs.isEmpty ? "" : "<defs>\n\(defs.joined())</defs>\n"
        return """
        <svg xmlns="http://www.w3.org/2000/svg" width="\(num(w))" height="\(num(h))" viewBox="0 0 \(num(w)) \(num(h))">
        \(tokenStyle)\(defsBlock)\(body)</svg>
        """
    }

    private func svgElement(_ node: Node, offset: CGPoint, defs: inout [String]) -> String {
        let f = node.frame.offsetBy(dx: offset.x, dy: offset.y)
        let inner: String
        switch node.content {
        case .rectangle(let s):
            if s.hasPerCornerRadii {
                // v1.3 per-corner radii: <rect rx> can't express them — emit an
                // arc path. Inside/outside strokes reuse the generic clip/mask
                // helper (exact), same as polygon/path.
                let d = svgRoundedRectData(f, s.effectiveRadii)
                let shape = "<path d=\"\(d)\""
                if s.strokeWidth > 0, s.strokeAlignment != .center {
                    inner = "\(shape)\(paintFillAttr(s.fill, &defs, rect: f))/>\n"
                        + svgAlignedStrokeCopy(shape: shape, closer: "/>", bounds: f,
                                               stroke: s.stroke, width: s.strokeWidth,
                                               alignment: s.strokeAlignment,
                                               pattern: s.strokePattern,
                                               join: "miter", defs: &defs)
                } else {
                    inner = "\(shape)\(paintFillAttr(s.fill, &defs, rect: f))\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: f))/>\n"
                }
            } else
            // Stroke alignment: SVG only strokes centered, so inside/outside are
            // emitted EXACTLY by offsetting the stroked copy's geometry ±w/2
            // (fill stays at the true frame; corner radius shifts with the edge).
            if s.strokeWidth > 0, s.strokeAlignment != .center {
                let d = s.strokeWidth / 2 * (s.strokeAlignment == .inside ? 1 : -1)
                let sr = f.insetBy(dx: d, dy: d)
                let radius = s.effectiveRadii.clamped(to: f.size).topLeft.width
                let srx = min(max(0, radius - d),
                              max(0, min(sr.width, sr.height) / 2))
                let fillRx = radius > 0 ? " rx=\"\(num(radius))\"" : ""
                let strokeRx = srx > 0 ? " rx=\"\(num(srx))\"" : ""
                inner = "<rect x=\"\(num(f.minX))\" y=\"\(num(f.minY))\" width=\"\(num(f.width))\" height=\"\(num(f.height))\"\(fillRx)\(paintFillAttr(s.fill, &defs, rect: f))/>\n"
                    + "<rect x=\"\(num(sr.minX))\" y=\"\(num(sr.minY))\" width=\"\(num(sr.width))\" height=\"\(num(sr.height))\"\(strokeRx) fill=\"none\"\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: sr))/>\n"
            } else {
                let radius = s.effectiveRadii.clamped(to: f.size).topLeft.width
                let rx = radius > 0 ? " rx=\"\(num(radius))\"" : ""
                inner = "<rect x=\"\(num(f.minX))\" y=\"\(num(f.minY))\" width=\"\(num(f.width))\" height=\"\(num(f.height))\"\(rx)\(paintFillAttr(s.fill, &defs, rect: f))\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: f))/>\n"
            }
        case .ellipse(let s):
            if s.strokeWidth > 0, s.strokeAlignment != .center {
                let d = s.strokeWidth / 2 * (s.strokeAlignment == .inside ? 1 : -1)
                inner = "<ellipse cx=\"\(num(f.midX))\" cy=\"\(num(f.midY))\" rx=\"\(num(f.width / 2))\" ry=\"\(num(f.height / 2))\"\(paintFillAttr(s.fill, &defs, rect: f))/>\n"
                    + "<ellipse cx=\"\(num(f.midX))\" cy=\"\(num(f.midY))\" rx=\"\(num(max(0, f.width / 2 - d)))\" ry=\"\(num(max(0, f.height / 2 - d)))\" fill=\"none\"\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: f.insetBy(dx: d, dy: d)))/>\n"
            } else {
                inner = "<ellipse cx=\"\(num(f.midX))\" cy=\"\(num(f.midY))\" rx=\"\(num(f.width / 2))\" ry=\"\(num(f.height / 2))\"\(paintFillAttr(s.fill, &defs, rect: f))\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: f))/>\n"
            }
        case .polygon(let s):
            let pts = s.vertices(in: f).map { "\(num($0.x)),\(num($0.y))" }.joined(separator: " ")
            let polygon = s.cornerRadius > 0
                ? "<path d=\"\(svgPathData(s.outline(in: CGRect(origin: .zero,size: f.size)),origin: f.origin))\""
                : "<polygon points=\"\(pts)\""
            if s.strokeWidth > 0, s.strokeAlignment != .center {
                // Same trick as the canvas: 2× width clipped/masked to one side.
                let shape = polygon
                inner = "\(shape)\(paintFillAttr(s.fill, &defs, rect: f,userSpaceGradient: s.cornerRadius > 0 || s.fill.gradientValue?.kind == .radial))/>\n"
                    + svgAlignedStrokeCopy(shape: shape, closer: "/>", bounds: f,
                                           stroke: s.stroke, width: s.strokeWidth,
                                           alignment: s.strokeAlignment,
                                           pattern: s.strokePattern,
                                           join: "miter", defs: &defs,userSpaceGradient: s.cornerRadius > 0 || s.stroke.gradientValue?.kind == .radial)
            } else {
                inner = "\(polygon)\(paintFillAttr(s.fill, &defs, rect: f,userSpaceGradient: s.cornerRadius > 0 || s.fill.gradientValue?.kind == .radial))\(strokePaintAttr(s.stroke, s.strokeWidth, s.strokePattern, defs: &defs, rect: f,userSpaceGradient: s.cornerRadius > 0 || s.stroke.gradientValue?.kind == .radial)) stroke-linejoin=\"miter\"/>\n"
            }
        case .line(let ls):
            let a = CGPoint(x: f.minX + ls.start.x, y: f.minY + ls.start.y)
            let b = CGPoint(x: f.minX + ls.end.x, y: f.minY + ls.end.y)
            let markers = svgMarkerAttrs(start: ls.startMarker, end: ls.endMarker,
                                         color: ls.stroke.representativeColor, nodeID: node.id, defs: &defs)
            inner = "<line x1=\"\(num(a.x))\" y1=\"\(num(a.y))\" x2=\"\(num(b.x))\" y2=\"\(num(b.y))\"\(strokePaintAttr(ls.stroke, ls.strokeWidth, ls.strokePattern, cap: ls.strokeCap, defs: &defs, rect: f))\(markers)/>\n"
        case .path(let ps):
            let d = svgPathData(ps, origin: f.origin)
            let fills = ps.isMultiContour || ps.closed
            let ink = ExportRenderView.nsPath(ps,origin: f.origin).safeBounds
            let fillBounds = ps.fill.gradientValue?.kind == .radial ? ink : f
            let strokeBounds = ps.stroke.gradientValue?.kind == .radial ? ink : f
            let fill = fills ? paintFillAttr(ps.fill, &defs, rect: fillBounds) : " fill=\"none\""
            if ps.strokeWidth > 0, ps.effectiveStrokeAlignment != .center {
                let shape = "<path d=\"\(d)\""
                inner = "\(shape)\(fill)/>\n"
                    + svgAlignedStrokeCopy(shape: shape, closer: "/>", bounds: strokeBounds,
                                           stroke: ps.stroke, width: ps.strokeWidth,
                                           alignment: ps.effectiveStrokeAlignment,
                                           pattern: ps.strokePattern,
                                           join: ps.strokeJoin.rawValue,
                                           miterLimit: ps.strokeMiterLimit, defs: &defs)
            } else {
                // Nonzero is SVG's default fill-rule, matching font-glyph winding.
                let markers = ps.closed || ps.isMultiContour ? "" :
                    svgMarkerAttrs(start: ps.startMarker, end: ps.endMarker,
                                   color: ps.stroke.representativeColor, nodeID: node.id, defs: &defs)
                inner = "<path d=\"\(d)\"\(fill)\(strokePaintAttr(ps.stroke, ps.strokeWidth, ps.strokePattern, cap: ps.strokeCap, defs: &defs, rect: strokeBounds))\(markers)\(svgJoinAttrs(ps))/>\n"
            }
        case .text(let t):
            let baseline = f.minY + t.firstRun.fontSize * 0.8
            let cased = t.displayStrings()
            let spans = t.runs.enumerated().map { i, run -> String in
                let font = run.nsFont()
                let family = run.fontName.isEmpty ? "-apple-system, sans-serif" : (font.familyName ?? "sans-serif")
                let sym = font.fontDescriptor.symbolicTraits
                let weight = sym.contains(.bold) ? " font-weight=\"bold\"" : ""
                let style = sym.contains(.italic) ? " font-style=\"italic\"" : ""
                let underline = run.underline ? " text-decoration=\"underline\"" : ""
                return "<tspan font-family=\"\(escape(family))\" font-size=\"\(num(run.fontSize))\"\(weight)\(style)\(underline)\(fillAttr(run.color))>\(escape(cased[i]))</tspan>"
            }.joined()
            // FEAT-028 live-text stroke. SVG keeps the text LIVE, so this is the
            // faithful half: stroke the glyphs and put the stroke under the fill
            // with `paint-order`. Outside alignment doubles the width for exactly
            // the same reason the canvas and the CSS handoff do — the fill covers
            // the inner half — so all three agree by construction rather than by
            // being tuned to match.
            var textStroke = ""
            if let s = t.paintedStroke {
                let painted = s.alignment == .outside ? s.width * 2 : s.width
                textStroke = " stroke=\"\(hex(s.color))\" stroke-width=\"\(num(painted))\""
                    + " stroke-linejoin=\"round\" paint-order=\"stroke\""
                if s.color.a < 1 { textStroke += " stroke-opacity=\"\(num(s.color.a))\"" }
            }
            inner = "<text x=\"\(num(f.minX))\" y=\"\(num(baseline))\"\(textStroke)>\(spans)</text>\n"
        case .group(let children):
            var prefix = ""
            if let pad = node.autoPadding, pad.fill != nil || pad.strokeWidth > 0 {
                let fillStr: String
                if let p = pad.fill { fillStr = paintFillAttr(p, &defs) } else { fillStr = " fill=\"none\"" }
                // Background box = frame inset by the margin.
                let bx = f.minX + pad.marginLeft, by = f.minY + pad.marginTop
                let bw = max(0, f.width - pad.marginW), bh = max(0, f.height - pad.marginH)
                let baseRect = "<rect x=\"\(num(bx))\" y=\"\(num(by))\" width=\"\(num(bw))\" height=\"\(num(bh))\""
                let radii = pad.effectiveRadii.clamped(to: CGSize(width: bw, height: bh))
                func radiusAttributes(_ radius: CGSize) -> String {
                    guard ResolvedCornerRadii.curved(radius) else { return "" }
                    let x = " rx=\"\(num(radius.width))\""
                    return radius.width == radius.height ? x : x + " ry=\"\(num(radius.height))\""
                }
                prefix = "\(baseRect)\(radiusAttributes(radii.topLeft))\(fillStr)/>\n"
                if pad.strokeWidth > 0, let stroke = pad.stroke {
                    let delta = pad.strokeAlignment == .center ? 0
                        : pad.strokeWidth / 2 * (pad.strokeAlignment == .inside ? 1 : -1)
                    let sx = bx + delta, sy = by + delta
                    let sw = max(0, bw - 2 * delta), sh = max(0, bh - 2 * delta)
                    let srx = radiusAttributes(radii.offset(by: -delta).clamped(to: CGSize(width: sw, height: sh)).topLeft)
                    prefix += "<rect x=\"\(num(sx))\" y=\"\(num(sy))\" width=\"\(num(sw))\" height=\"\(num(sh))\"\(srx) fill=\"none\"\(strokePaintAttr(stroke, pad.strokeWidth, pad.strokePattern, defs: &defs, rect: CGRect(x: sx, y: sy, width: sw, height: sh)))/>\n"
                }
            }
            if node.isMask {
                // BUG-062. A mask group emits a <clipPath> built from the SAME
                // silhouette the raster export clips with, and the mask-shape
                // children are NOT drawn. Previously this branch did not exist:
                // every child was emitted as an ordinary <g>, so the mask shape
                // appeared as a real filled shape on top AND nothing was clipped.
                // The owner's workaround was setting the mask shape's alpha to 0,
                // which hid the artefact without ever producing the clip.
                let clip = CGMutablePath()
                for child in children where child.isMaskShape && child.isVisible {
                    ExportRenderView.appendExportSilhouette(of: child, offset: f.origin,
                                                           base: .identity, into: clip)
                }
                // An empty clip means no clipping, matching drawExportNode's
                // `if !clip.isEmpty` guard — a mask group whose only mask shape is
                // hidden must not blank its content.
                let body = children.filter { $0.isVisible && !$0.isMaskShape }
                    .map { svgElement($0, offset: f.origin, defs: &defs) }.joined()
                if clip.isEmpty {
                    inner = prefix + body
                } else {
                    let id = "maskclip\(defs.count)"
                    defs.append("  <clipPath id=\"\(id)\" clipPathUnits=\"userSpaceOnUse\">\n    <path d=\"\(ExportRenderView.exportPathData(clip))\"/>\n  </clipPath>\n")
                    // The clip goes on an INNER <g>, not on the wrapper that
                    // carries this node's filter. SVG applies filter first and
                    // clip second, so putting both on one element would clip the
                    // node's own drop shadow — while the raster exporter clips
                    // INSIDE its effects (drawExportNodeContent runs within
                    // drawExportNode's effect setup) and lets the shadow spread
                    // past the mask. Nesting keeps the two exporters in agreement.
                    // The inner <g> still inherits the wrapper's rotate/flip, so
                    // the clip and the content transform together.
                    inner = prefix + "<g clip-path=\"url(#\(id))\">\n\(body)</g>\n"
                }
            } else {
                inner = prefix + children.filter { $0.isVisible }
                    .map { svgElement($0, offset: f.origin, defs: &defs) }.joined()
            }
        case .instance(let inst):
            var out = ""
            for child in document.resolvedChildren(of: inst, appearanceModeID: svgAppearanceModeID) {
                out += svgElement(child, offset: f.origin, defs: &defs)
            }
            inner = out
        case .image(let img):
            // Embed as a base64 PNG data URI (re-encoded for a reliable MIME type).
            let b64: String
            if let ns = NSImage(data: img.data), let tiff = ns.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                b64 = png.base64EncodedString()
            } else {
                b64 = img.data.base64EncodedString()
            }
            inner = "<image x=\"\(num(f.minX))\" y=\"\(num(f.minY))\" width=\"\(num(f.width))\" height=\"\(num(f.height))\" preserveAspectRatio=\"none\" href=\"data:image/png;base64,\(b64)\"/>\n"
        }
        var tParts: [String] = []
        if node.rotation != 0 {
            tParts.append("rotate(\(num(CGFloat(node.rotation))) \(num(f.midX)) \(num(f.midY)))")
        }
        if node.flipH || node.flipV {
            let sx = node.flipH ? -1 : 1, sy = node.flipV ? -1 : 1
            tParts.append("translate(\(num(f.midX)) \(num(f.midY))) scale(\(sx) \(sy)) translate(\(num(-f.midX)) \(num(-f.midY)))")
        }
        let transform = tParts.isEmpty ? "" : " transform=\"\(tParts.joined(separator: " "))\""
        let opacity = node.opacity < 0.999 ? " opacity=\"\(num(CGFloat(node.opacity)))\"" : ""
        let blend = node.blendMode != .normal ? " style=\"mix-blend-mode:\(node.blendMode.cssName)\"" : ""
        let filter = svgEffectsFilter(node.effects, &defs)
        // Every EXP layer gets a CSS-safe class derived from its layer name.
        // Classes intentionally may repeat: unlike IDs, duplicate layer names are
        // valid and useful selectors in hand-edited SVG/CSS.
        let layerClass = svgLayerClass(node.name)
        let matrices = node.effects.filter { $0.isEnabled && $0.kind == .colorMatrix }
        if !matrices.isEmpty {
            var filtered = "<g\(filter)>\n\(inner)</g>\n"
            for effect in matrices {
                let id = "matrix\(defs.count)"
                let r = effect.effectiveMatrixRegion.rect(in: f)
                let m = effect.effectiveMatrix
                // WebKit otherwise narrows matrix evaluation to SourceGraphic's
                // painted extent, losing alpha bias in the transparent margin.
                // A transparent input with the full region changes no source
                // pixels, but gives the primitive its specified evaluation area.
                let extended = m.values[19] > 0
                let prelude = extended ? "<feFlood flood-opacity=\"0\" result=\"matrixClear\"/><feMerge result=\"matrixSource\"><feMergeNode in=\"matrixClear\"/><feMergeNode in=\"SourceGraphic\"/></feMerge>" : ""
                let input = extended ? "matrixSource" : "SourceGraphic"
                defs.append("<filter id=\"\(id)\" filterUnits=\"userSpaceOnUse\" x=\"\(r.minX)\" y=\"\(r.minY)\" width=\"\(r.width)\" height=\"\(r.height)\">\(prelude)<feColorMatrix x=\"\(r.minX)\" y=\"\(r.minY)\" width=\"\(r.width)\" height=\"\(r.height)\" type=\"matrix\" in=\"\(input)\" values=\"\(m.svgValues)\" color-interpolation-filters=\"\(m.workingSpace.rawValue)\"/></filter>\n")
                filtered = "<g filter=\"url(#\(id))\">\n\(filtered)</g>\n"
            }
            return "<g class=\"\(layerClass)\"\(transform)\(opacity)\(blend)>\n\(filtered)</g>\n"
        }
        return "<g class=\"\(layerClass)\"\(transform)\(opacity)\(blend)\(filter)>\n\(inner)</g>\n"
    }

    /// Build an SVG `<filter>` for a node's effects and return the
    /// ` filter="url(#id)"` attribute (empty when there are none).
    ///
    /// Primitive order mirrors the raster render exactly:
    ///   1. dissolve — feTurbulence thresholded (feComponentTransfer on alpha)
    ///      and composited `in` against the source, so every later primitive
    ///      (shadows included) sees the dissolved node;
    ///   2. drop shadows under / inner shadows over the (dissolved) source,
    ///      merged with feMerge;
    ///   3. noise — feTurbulence, alpha scaled to `amount`, clipped to the
    ///      source's silhouette, feBlend-ed over the merged result with the
    ///      effect's own blend mode.
    /// `color-interpolation-filters="sRGB"` keeps browsers compositing in the
    /// same space Core Graphics does (the SVG default is linearRGB).
    /// feTurbulence parameters come straight from the Effect fields — the same
    /// numbers `TurbulenceNoise` renders with (see that file for the phase
    /// caveat: SVG samples user space, the canvas samples node-local space).
    private func svgEffectsFilter(_ effects: [Effect], _ defs: inout [String]) -> String {
        let shadows = effects.filter { $0.isEnabled && ($0.kind == .dropShadow || $0.kind == .innerShadow) }
        let layerBlurs = effects.filter { $0.isEnabled && $0.kind == .layerBlur && $0.blur > 0 }
        let dissolves = effects.filter { $0.isEnabled && $0.kind == .dissolve && $0.amount > 0 }
        let noises = effects.filter { $0.isEnabled && $0.kind == .noise && $0.amount > 0 }
        guard !shadows.isEmpty || !layerBlurs.isEmpty || !dissolves.isEmpty || !noises.isEmpty else { return "" }
        let id = "fx\(defs.count)"
        var prims = ""

        func turbulence(_ e: Effect, result: String) -> String {
            "<feTurbulence type=\"\(e.turbulenceType.rawValue)\" baseFrequency=\"\(num(e.frequency))\" numOctaves=\"\(e.octaves)\" seed=\"\(e.seed)\" result=\"\(result)\"/>\n"
        }

        // 1) Layer blur: direct SVG round-trip for standalone feGaussianBlur.
        var src = "SourceGraphic"   // what "the node" means for everything below
        for (i, e) in layerBlurs.enumerated() {
            let r = "l\(i)"
            prims += "<feGaussianBlur in=\"\(src)\" stdDeviation=\"\(num(e.blur))\" result=\"\(r)\"/>\n"
            src = r
        }

        // 2) Dissolve: threshold turbulence into a hard alpha mask, knock the
        //    source through it. Chained, so stacked dissolves intersect.
        for (i, e) in dissolves.enumerated() {
            let r = "d\(i)"
            prims += turbulence(e, result: "\(r)t")
            // A' = R of the turbulence (grayscale channel 0 — matches TurbulenceNoise).
            prims += "<feColorMatrix in=\"\(r)t\" type=\"matrix\" values=\"0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  1 0 0 0 0\" result=\"\(r)a\"/>\n"
            // Steep linear ramp ≈ step(threshold): survives where noise ≥ amount.
            let intercept = -255.0 * Double(e.amount) + 0.5
            prims += "<feComponentTransfer in=\"\(r)a\" result=\"\(r)m\"><feFuncA type=\"linear\" slope=\"255\" intercept=\"\(num(CGFloat(intercept)))\"/></feComponentTransfer>\n"
            prims += "<feComposite in=\"\(src)\" in2=\"\(r)m\" operator=\"in\" result=\"\(r)\"/>\n"
            src = r
        }

        // 3) Shadows (cast from the filtered source's alpha).
        var under: [String] = []   // drop-shadow results (below source)
        var over: [String] = []    // inner-shadow results (above source)
        for (i, e) in shadows.enumerated() {
            let r = "s\(i)", std = num(e.blur / 2)
            let flood = "<feFlood flood-color=\"\(hex(e.color))\" flood-opacity=\"\(num(CGFloat(e.color.a)))\" result=\"\(r)c\"/>\n"
            let alphaSrc = src == "SourceGraphic" ? "SourceAlpha" : src
            if e.kind == .dropShadow {
                let castFrom: String
                if e.spread != 0 {
                    prims += "<feMorphology in=\"\(alphaSrc)\" operator=\"\(e.spread > 0 ? "dilate" : "erode")\" radius=\"\(num(abs(e.spread)))\" result=\"\(r)d\"/>\n"
                    castFrom = "\(r)d"
                } else { castFrom = alphaSrc }
                prims += "<feGaussianBlur in=\"\(castFrom)\" stdDeviation=\"\(std)\" result=\"\(r)b\"/>\n"
                prims += "<feOffset in=\"\(r)b\" dx=\"\(num(e.dx))\" dy=\"\(num(e.dy))\" result=\"\(r)o\"/>\n"
                prims += flood
                if e.preserveTransparency {
                    // Same semantics as the raster knockout: shadow minus the
                    // source's alpha (partial alpha knocks proportionally).
                    prims += "<feComposite in=\"\(r)c\" in2=\"\(r)o\" operator=\"in\" result=\"\(r)f\"/>\n"
                    prims += "<feComposite in=\"\(r)f\" in2=\"\(alphaSrc)\" operator=\"out\" result=\"\(r)\"/>\n"
                } else {
                    prims += "<feComposite in=\"\(r)c\" in2=\"\(r)o\" operator=\"in\" result=\"\(r)\"/>\n"
                }
                under.append(r)
            } else {
                prims += "<feGaussianBlur in=\"\(alphaSrc)\" stdDeviation=\"\(std)\" result=\"\(r)b\"/>\n"
                prims += "<feOffset in=\"\(r)b\" dx=\"\(num(e.dx))\" dy=\"\(num(e.dy))\" result=\"\(r)o\"/>\n"
                prims += "<feComposite in=\"\(alphaSrc)\" in2=\"\(r)o\" operator=\"out\" result=\"\(r)i\"/>\n"
                prims += flood
                prims += "<feComposite in=\"\(r)c\" in2=\"\(r)i\" operator=\"in\" result=\"\(r)\"/>\n"
                over.append(r)
            }
        }
        let order = under + [src] + over
        let merge = order.map { "<feMergeNode in=\"\($0)\"/>\n" }.joined()
        prims += "<feMerge result=\"base\">\n\(merge)</feMerge>\n"

        // 4) Noise: turbulence at the effect's amount, clipped to the node,
        //    blended over everything merged so far.
        var base = "base"
        for (i, e) in noises.enumerated() {
            let r = "n\(i)"
            prims += turbulence(e, result: "\(r)t")
            let a = num(CGFloat(min(1, max(0, e.amount))))
            // Monochrome: R drives all of RGB. Color: RGB pass through.
            // Either way alpha becomes a flat `amount` (matches ctx.setAlpha).
            let rows = e.monochrome
                ? "1 0 0 0 0  1 0 0 0 0  1 0 0 0 0  0 0 0 0 \(a)"
                : "1 0 0 0 0  0 1 0 0 0  0 0 1 0 0  0 0 0 0 \(a)"
            prims += "<feColorMatrix in=\"\(r)t\" type=\"matrix\" values=\"\(rows)\" result=\"\(r)c\"/>\n"
            let clipTo = src == "SourceGraphic" ? "SourceAlpha" : src
            prims += "<feComposite in=\"\(r)c\" in2=\"\(clipTo)\" operator=\"in\" result=\"\(r)x\"/>\n"
            prims += "<feBlend in=\"\(r)x\" in2=\"\(base)\" mode=\"\(e.blend.cssName)\" result=\"\(r)\"/>\n"
            base = r
        }

        defs.append("  <filter id=\"\(id)\" x=\"-50%\" y=\"-50%\" width=\"200%\" height=\"200%\" color-interpolation-filters=\"sRGB\">\n\(prims)  </filter>\n")
        return " filter=\"url(#\(id))\""
    }

    /// Fill attribute for a Paint, registering a gradient `<def>` when needed.
    /// Gradients use objectBoundingBox units so one def fits any element size.
    /// `rect` is the element's own frame. It is optional because a few call sites
    /// have no single frame to speak of; without it the gradient falls back to the
    /// unit square, which is exact for a square element and for 0/90° in any element.
    private func paintFillAttr(_ paint: Paint, _ defs: inout [String],
                               rect: CGRect? = nil,userSpaceGradient: Bool = false) -> String {
        switch paint {
        case .solid(let c):
            return fillAttr(c)
        case .mesh(let m):
            guard let pattern = try? m.svgPattern(name: "mesh\(defs.count)",bounds: rect) else { return " fill=\"none\"" }
            defs.append(pattern.definition)
            return " fill=\"url(#\(pattern.id))\""
        case .gradient(let g):
            let id = "grad\(defs.count)"
            defs.append(svgGradientDef(g, id: id, rect: rect,userSpace: userSpaceGradient))
            return " fill=\"url(#\(id))\""
        case .pattern(let ref):
            guard let source = document.pattern(for: ref.patternID) else {
                // A reference with no tile behind it — a document opened without
                // its library, or a pattern deleted while a fill still points at
                // it. The declared fallback is what the canvas and the raster
                // exporter paint for the same case, so every surface agrees.
                return fillAttr(ref.fallback)
            }
            return " fill=\"url(#\(patternDef(source, ref: ref, bounds: rect ?? .zero, &defs)))\""
        }
    }

    // MARK: Pattern defs (FEAT-062 Stage D)

    /// A stable `<pattern>` id for one source. Deterministic from the source's
    /// UUID, which is what lets many fills share ONE def without carrying a map
    /// alongside `defs` — the whole point of holding tiles at document level.
    private func patternDefID(_ id: UUID) -> String {
        "pat" + id.uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    /// Pattern fractions accumulate across repeats: 0.125 must not round to
    /// 0.13. Retain legacy formatting when exact, otherwise preserve the value.
    private func patternNumber(_ value: CGFloat) -> String {
        let compact = num(value)
        return Double(compact) == Double(value) ? compact : String(Double(value))
    }

    /// Emit `source` into `defs` if it is not already there, and return its id.
    private func patternDef(_ source: PatternSource, ref: PatternRef, bounds: CGRect, _ defs: inout [String]) -> String {
        let scale = ref.scale
        let explicit = ref.placement != nil
        let geometry = ref.tileGeometry(source: source,bounds: bounds.offsetBy(dx: -svgPatternOffset.x,dy: -svgPatternOffset.y))
        let units: PatternUnits = explicit ? .userSpaceOnUse : source.units
        let tileSize = explicit ? geometry.size : source.tileSize
        var transform = source.transform.cg
        if units == .userSpaceOnUse {
            let origin = explicit ? geometry.origin : .zero
            transform = CGAffineTransform(translationX: origin.x,y: origin.y)
                .concatenating(transform)
                .concatenating(CGAffineTransform(translationX: svgPatternOffset.x,y: svgPatternOffset.y))
        }
        var id = patternDefID(source.id) + (scale == 1 ? "" : "s" + String(Double(scale).bitPattern,radix: 16))
        if explicit || (units == .userSpaceOnUse && svgPatternOffset != .zero) {
            let values = [tileSize.width,tileSize.height,transform.a,transform.b,transform.c,transform.d,transform.tx,transform.ty]
            id += "p" + values.map { String(Double($0).bitPattern,radix: 16) }.joined(separator: "_")
        }
        let marker = "id=\"\(id)\""
        if defs.contains(where: { $0.contains(marker) }) { return id }

        // Reserve the slot BEFORE serialising the tile's own content. A tile may
        // contain a shape painted with this very pattern — hand-authored SVG can
        // express that, and so can the editor — and without the reservation that
        // recurses until the stack runs out. The placeholder carries the id, so
        // the nested lookup above sees it as already emitted and just references it.
        let slot = defs.count
        defs.append("  <!-- \(marker) -->\n")

        var tileRenderer = self
        tileRenderer.svgPatternOffset = .zero
        tileRenderer.svgAppearanceModeID = nil
        var body = source.children.filter { $0.isVisible }
            .map { tileRenderer.svgElement($0, offset: .zero, defs: &defs) }.joined()

        if scale != 1, source.viewBox == nil {
            body = "    <g transform=\"scale(\(patternNumber(scale)))\">\n\(body)    </g>\n"
        }
        var attrs = " width=\"\(patternNumber(tileSize.width * scale))\" height=\"\(patternNumber(tileSize.height * scale))\""
        attrs += " patternUnits=\"\(units.rawValue)\""
        // FEAT-064. `x`/`y` survive on the source only for objectBoundingBox
        // (user-space offsets are baked into the children at import), so they are
        // re-emitted only there — and always, so a declared offset round-trips
        // rather than silently re-anchoring the tile at the bounds corner.
        if units == .objectBoundingBox, let o = source.tileOrigin {
            attrs += " x=\"\(patternNumber(o.x))\" y=\"\(patternNumber(o.y))\""
        }
        let t = transform
        if t != .identity {
            attrs += " patternTransform=\"matrix(\(patternNumber(t.a)) \(patternNumber(t.b)) \(patternNumber(t.c))"
                + " \(patternNumber(t.d)) \(patternNumber(t.tx)) \(patternNumber(t.ty)))\""
        }
        if let box = source.viewBox {
            attrs += " preserveAspectRatio=\"none\" viewBox=\"\(patternNumber(box.minX)) \(patternNumber(box.minY))"
                + " \(patternNumber(box.width)) \(patternNumber(box.height))\""
        }
        // `patternContentUnits` is left at its default (userSpaceOnUse), which is
        // already what the tile's children are expressed in.
        defs[slot] = "  <pattern \(marker)\(attrs)>\n\(body)  </pattern>\n"
        return id
    }

    private func svgGradientDef(_ g: GradientFill, id: String, rect: CGRect? = nil,userSpace: Bool = false) -> String {
        let stops = g.sortedStops.map { stop -> String in
            "    <stop offset=\"\(num(CGFloat(stop.position)))\" stop-color=\"\(hex(stop.color))\"\(opacityAttr("stop-opacity", stop.color.a))/>\n"
        }.joined()
        if userSpace,let rect {
            if g.kind == .linear {
                let (start,end) = g.linearPoints(in: rect)
                return "<linearGradient id=\"\(id)\" gradientUnits=\"userSpaceOnUse\" x1=\"\(start.x)\" y1=\"\(start.y)\" x2=\"\(end.x)\" y2=\"\(end.y)\">\(stops)</linearGradient>"
            }
            let t = g.radialGeometry(in: rect).transform(in: rect)
            return "<radialGradient id=\"\(id)\" gradientUnits=\"userSpaceOnUse\" cx=\"0\" cy=\"0\" r=\"1\" gradientTransform=\"matrix(\(t.a) \(t.b) \(t.c) \(t.d) \(t.tx) \(t.ty))\">\(stops)</radialGradient>"
        }
        switch g.kind {
        case .linear:
            // FEAT-032. Two fixes in one line: it emits the EXPLICIT gradient line
            // when there is one, and it derives the angle case from the same
            // `unitLinearPoints` the canvas draws with.
            //
            // The old math (0.5 ± 0.5·cos/sin) built the line inside a unit SQUARE,
            // while the canvas builds it with CSS's aspect-aware construction — so on
            // any non-square shape at any angle other than 0/90 the exported SVG and
            // the canvas quietly disagreed. `unitLinearPoints` is exact for both,
            // because objectBoundingBox units ARE the rect-normalised coordinates.
            let (u0, u1) = g.unitLinearPoints(in: rect ?? CGRect(x: 0, y: 0, width: 1, height: 1))
            return "  <linearGradient id=\"\(id)\" x1=\"\(num(u0.x))\" y1=\"\(num(u0.y))\" x2=\"\(num(u1.x))\" y2=\"\(num(u1.y))\">\n\(stops)  </linearGradient>\n"
        case .radial:
            if let radial = g.radial,radial.isValid {
                return "  <radialGradient id=\"\(id)\" cx=\"0\" cy=\"0\" r=\"1\" gradientTransform=\"\(radial.svgMatrix(in: rect?.size ?? CGSize(width: 1,height: 1)))\">\n\(stops)  </radialGradient>\n"
            }
            return "  <radialGradient id=\"\(id)\" cx=\"0.5\" cy=\"0.5\" r=\"0.5\">\n\(stops)  </radialGradient>\n"
        }
    }

    /// Serialize a `CGPath` as SVG path data (BUG-062).
    ///
    /// Deliberately built on the CGPath the raster exporter already produces via
    /// `appendExportSilhouette`, rather than re-deriving a silhouette per shape
    /// kind for SVG. One silhouette definition means the SVG clip and the PNG
    /// clip cannot drift — per-corner radii, nested groups, rotation and flip all
    /// arrive already resolved. Winding matches too: CGContext.clip(), SVG's
    /// default clip-rule, and CSS clip-path's default fill rule are all nonzero.
    /// Serialization itself lives on `ExportRenderView.exportPathData` (BUG-062)
    /// beside the silhouette builder, so every exporter shares one definition.


    private func svgPathData(_ ps: PathShape, origin: CGPoint) -> String {
        func a(_ local: CGPoint) -> CGPoint { CGPoint(x: origin.x + local.x, y: origin.y + local.y) }
        func contourData(_ pts: [PathPoint], closed: Bool) -> String {
            guard !pts.isEmpty else { return "" }
            var d = "M \(num(a(pts[0].point).x)) \(num(a(pts[0].point).y))"
            func seg(_ prev: PathPoint, _ cur: PathPoint) {
                let c1 = a(prev.controlOut ?? prev.point), c2 = a(cur.controlIn ?? cur.point), p = a(cur.point)
                d += " C \(num(c1.x)) \(num(c1.y)) \(num(c2.x)) \(num(c2.y)) \(num(p.x)) \(num(p.y))"
            }
            for i in 1..<pts.count { seg(pts[i - 1], pts[i]) }
            if closed && pts.count >= 2 { seg(pts[pts.count - 1], pts[0]); d += " Z" }
            return d
        }
        if ps.isMultiContour {
            return ps.renderContours.map { contourData($0, closed: true) }.joined(separator: " ")
        }
        return contourData(ps.points, closed: ps.closed)
    }

    // MARK: SVG attribute helpers

    private func fillAttr(_ c: RGBAColor) -> String {
        if let binding = DesignLanguageIO.firstAssetBinding(
            matching: .solid(c), in: document.designLanguage) {
            let fallback = DesignLanguageIO.css(for: .solid(c))
            return " fill=\"var(--\(binding.variableName), \(fallback))\""
        }
        return " fill=\"\(hex(c))\"\(opacityAttr("fill-opacity", c.a))"
    }

    /// The dash/cap rhythm shared by the color and paint stroke writers.
    private func strokeRhythmAttr(_ pattern: StrokePattern, width: CGFloat,
                                  cap: StrokeLineCap?) -> String {
        switch pattern {
        case .solid:
            return cap.map { " stroke-linecap=\"\($0.rawValue)\"" } ?? ""
        case .dashed:
            return " stroke-dasharray=\"\(num(max(3, width * 3))) \(num(max(2, width * 2)))\" stroke-linecap=\"butt\""
        case .dotted:
            return " stroke-dasharray=\"0.001 \(num(max(2, width * 2.25)))\" stroke-linecap=\"round\""
        }
    }

    private func strokeAttr(_ c: RGBAColor, _ width: CGFloat,
                            _ pattern: StrokePattern = .solid,
                            cap: StrokeLineCap? = nil) -> String {
        guard width > 0 else { return "" }
        let rhythm = strokeRhythmAttr(pattern, width: width, cap: cap)
        if let binding = DesignLanguageIO.firstAssetBinding(
            matching: .solid(c), in: document.designLanguage) {
            let fallback = DesignLanguageIO.css(for: .solid(c))
            return " stroke=\"var(--\(binding.variableName), \(fallback))\" stroke-width=\"\(num(width))\"\(rhythm)"
        }
        return " stroke=\"\(hex(c))\"\(opacityAttr("stroke-opacity", c.a)) stroke-width=\"\(num(width))\"\(rhythm)"
    }

    /// BUG-065. A stroke as ANY paint. Solid goes through `strokeAttr`
    /// unchanged — byte-identical SVG for every existing document. A gradient
    /// registers ONE objectBoundingBox def (`rect` is the stroked element's own
    /// geometry frame, which is exactly the box SVG resolves stroke gradients
    /// against) and references it. A pattern references the same shared
    /// `<pattern>` def a fill does, falling back to the declared colour when
    /// the tile is gone — the same degradation every other surface paints.
    private func strokePaintAttr(_ paint: Paint, _ width: CGFloat,
                                 _ pattern: StrokePattern = .solid,
                                 cap: StrokeLineCap? = nil,
                                 defs: inout [String], rect: CGRect? = nil,userSpaceGradient: Bool = false) -> String {
        guard width > 0 else { return "" }
        switch paint {
        case .solid(let c):
            return strokeAttr(c, width, pattern, cap: cap)
        case .mesh(let m):
            guard let server = try? m.svgPattern(name: "mesh\(defs.count)",bounds: rect) else { return " stroke=\"none\"" }
            defs.append(server.definition)
            return " stroke=\"url(#\(server.id))\" stroke-width=\"\(num(width))\"" + strokeRhythmAttr(pattern,width: width,cap: cap)
        case .gradient(let g):
            let id = "grad\(defs.count)"
            defs.append(svgGradientDef(g, id: id, rect: rect,userSpace: userSpaceGradient))
            return " stroke=\"url(#\(id))\" stroke-width=\"\(num(width))\""
                + strokeRhythmAttr(pattern, width: width, cap: cap)
        case .pattern(let ref):
            guard let source = document.pattern(for: ref.patternID) else {
                return strokeAttr(ref.fallback, width, pattern, cap: cap)
            }
            return " stroke=\"url(#\(patternDef(source, ref: ref, bounds: rect ?? .zero, &defs)))\" stroke-width=\"\(num(width))\""
                + strokeRhythmAttr(pattern, width: width, cap: cap)
        }
    }

    /// Emit one reusable SVG 2 arrow marker for this node. `context-stroke`
    /// preserves token colors and opacity, `strokeWidth` keeps the arrow sized
    /// with the line, and `auto-start-reverse` makes the same definition face
    /// correctly at either endpoint.
    private func svgMarkerAttrs(start: StrokeMarker, end: StrokeMarker,
                                color: RGBAColor,
                                nodeID: UUID, defs: inout [String]) -> String {
        guard start != .none || end != .none else { return "" }
        let id = "exp-arrow-\(nodeID.uuidString.lowercased())"
        let alpha = color.a < 0.999 ? " fill-opacity=\"\(num(CGFloat(color.a)))\"" : ""
        defs.append("<marker id=\"\(id)\" viewBox=\"0 -2 4 4\" refX=\"0\" refY=\"0\" markerWidth=\"4\" markerHeight=\"4\" markerUnits=\"strokeWidth\" orient=\"auto-start-reverse\" overflow=\"visible\" data-exp-marker=\"arrow\"><path d=\"M 4 0 L 0 -2 L 0 2 Z\" fill=\"context-stroke\"\(alpha)/></marker>\n")
        var attrs = ""
        if start == .arrow { attrs += " marker-start=\"url(#\(id))\"" }
        if end == .arrow { attrs += " marker-end=\"url(#\(id))\"" }
        return attrs
    }

    /// Standalone SVGs carry the same color-token names as semantic HTML/CSS.
    /// Every usage still includes its literal fallback, so the artwork remains
    /// portable if a downstream tool drops or overrides this style block.
    private func svgTokenStyle() -> String {
        let lines = DesignLanguageIO.cssAssetBindings(document.designLanguage)
            .compactMap { binding -> String? in
                guard case .solid = binding.paint else { return nil }
                return "  --\(binding.variableName): \(DesignLanguageIO.css(for: binding.paint));"
            }
        guard !lines.isEmpty else { return "" }
        return "<style>\n:root {\n\(lines.joined(separator: "\n"))\n}\n</style>\n"
    }

    /// SVG path data for a per-corner rounded rect (A-command arcs, clockwise,
    /// zero-radius corners emitted as plain line joins).
    private func svgRoundedRectData(_ r: CGRect, _ radii: CornerRadii) -> String {
        let c = radii.clamped(to: r.size)
        func arc(_ radius: CGSize, _ x: CGFloat, _ y: CGFloat) -> String {
            ResolvedCornerRadii.curved(radius) ? "A\(num(radius.width)),\(num(radius.height)) 0 0 1 \(num(x)),\(num(y))" : ""
        }
        var d = "M\(num(r.minX + c.topLeft.width)),\(num(r.minY))"
        d += "H\(num(r.maxX - c.topRight.width))" + arc(c.topRight, r.maxX, r.minY + c.topRight.height)
        d += "V\(num(r.maxY - c.bottomRight.height))" + arc(c.bottomRight, r.maxX - c.bottomRight.width, r.maxY)
        d += "H\(num(r.minX + c.bottomLeft.width))" + arc(c.bottomLeft, r.minX, r.maxY - c.bottomLeft.height)
        d += "V\(num(r.minY + c.topLeft.height))" + arc(c.topLeft, r.minX + c.topLeft.width, r.minY)
        return d + "Z"
    }

    /// Inside/outside stroke for arbitrary closed outlines (polygon/path), the
    /// same construction the canvas uses, in SVG form:
    ///   inside  → the shape as a `clipPath`, stroke at 2× width (outer half
    ///             clipped away — exact);
    ///   outside → a `mask` of (padded white rect − shape), stroke at 2× width
    ///             (inner half masked away — exact).
    /// `shape` is the element WITHOUT its closing "/>" (e.g. `<path d="…"`).
    private func svgAlignedStrokeCopy(shape: String, closer: String, bounds: CGRect,
                                      stroke: Paint, width: CGFloat,
                                      alignment: StrokeAlignment, pattern: StrokePattern,
                                      join: String, miterLimit: CGFloat = 4,
                                      defs: inout [String],userSpaceGradient: Bool = false) -> String {
        var strokeAttrs = " fill=\"none\"\(strokePaintAttr(stroke, width * 2, pattern, defs: &defs, rect: bounds,userSpaceGradient: userSpaceGradient)) stroke-linejoin=\"\(join)\""
        if join == "miter", abs(miterLimit - 4) > 0.001 {
            strokeAttrs += " stroke-miterlimit=\"\(num(miterLimit))\""
        }
        switch alignment {
        case .center:
            return "\(shape)\(strokeAttrs)\(closer)\n"
        case .inside:
            let id = "strokeclip\(defs.count)"
            defs.append("<clipPath id=\"\(id)\">\(shape)\(closer)</clipPath>\n")
            return "\(shape)\(strokeAttrs) clip-path=\"url(#\(id))\"\(closer)\n"
        case .outside:
            let id = "strokemask\(defs.count)"
            let pad = width * 2 + 8
            let b = bounds.insetBy(dx: -pad, dy: -pad)
            defs.append("<mask id=\"\(id)\" maskUnits=\"userSpaceOnUse\" x=\"\(num(b.minX))\" y=\"\(num(b.minY))\" width=\"\(num(b.width))\" height=\"\(num(b.height))\">"
                + "<rect x=\"\(num(b.minX))\" y=\"\(num(b.minY))\" width=\"\(num(b.width))\" height=\"\(num(b.height))\" fill=\"white\"/>"
                + "\(shape) fill=\"black\"\(closer)</mask>\n")
            return "\(shape)\(strokeAttrs) mask=\"url(#\(id))\"\(closer)\n"
        }
    }
    private func opacityAttr(_ name: String, _ a: Double) -> String { a < 1 ? " \(name)=\"\(num(CGFloat(a)))\"" : "" }
    private func hex(_ c: RGBAColor) -> String {
        let r = Int((c.r * 255).rounded())
        let g = Int((c.g * 255).rounded())
        let b = Int((c.b * 255).rounded())
        return String(format: "#%02X%02X%02X", r as CVarArg, g as CVarArg, b as CVarArg)
    }
    private func num(_ v: CGFloat) -> String {
        let r = (v * 100).rounded() / 100
        return r == r.rounded() ? String(Int(r)) : String(Double(r))
    }
    private func escape(_ s: String) -> String {
        return s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// A stable, readable CSS class. The `layer-` prefix keeps filenames that
    /// begin with digits valid without CSS escaping; punctuation/whitespace fold
    /// into one hyphen while Unicode letters and numbers remain meaningful.
    /// BUG-064. `stroke-linejoin` / `stroke-miterlimit`, omitting the miter limit
    /// when it is SVG's own default so ordinary output stays uncluttered.
    private func svgJoinAttrs(_ ps: PathShape) -> String {
        var out = " stroke-linejoin=\"\(ps.strokeJoin.rawValue)\""
        if ps.strokeJoin == .miter, abs(ps.strokeMiterLimit - 4) > 0.001 {
            out += " stroke-miterlimit=\"\(num(ps.strokeMiterLimit))\""
        }
        return out
    }

    private func svgLayerClass(_ name: String) -> String {
        let parts = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let slug = parts.joined(separator: "-")
        return slug.isEmpty ? "layer" : "layer-\(slug)"
    }
}

// MARK: - Offscreen render view (flipped → matches our y-down model)

/// Rasterised pattern tiles for one renderer (FEAT-062 Stage B).
///
/// Deliberately an INSTANCE, not a global cache. A global would need a
/// document-wide invalidation signal that does not exist on both sides — the
/// canvas has `ExpDocument.resolveGeneration`, a one-shot export has nothing —
/// and a stale tile is a wrong picture. Scoping the cache to a renderer makes
/// staleness structurally impossible for exports (a fresh store per export) and
/// leaves the canvas one cheap generation check.
final class PatternTileStore {
    private struct Key: Hashable { let id: UUID; let pixelWidth: Int; let pixelHeight: Int }
    private var tiles: [Key: CGImage] = [:]
    private var order: [Key] = []
    /// Tiles are at most ~16 MB each and a document uses a handful; this is a
    /// safety net against a pathological file, not a tuned budget.
    private let maxTiles = 64
    /// Pattern ids currently being rasterised. A tile whose own content is
    /// painted with that same pattern would otherwise recurse until the stack
    /// runs out — a hand-written SVG can express exactly that, so it is guarded
    /// rather than assumed impossible.
    private var inFlight: Set<UUID> = []

    private let onMatrixFailure: (() -> Void)?

    init(onMatrixFailure: (() -> Void)? = nil) {
        self.onMatrixFailure = onMatrixFailure
    }

    func removeAll() {
        tiles.removeAll(keepingCapacity: true)
        order.removeAll(keepingCapacity: true)
    }

    /// A resolver bound to `document`, for handing to `PaintRender`.
    func resolver(document: Document) -> PatternResolver {
        PatternResolver { [weak self] ref, bounds, scale in
            self?.resolve(ref, bounds: bounds, scale: scale, document: document)
        }
    }

    private func resolve(_ ref: PatternRef, bounds: CGRect, scale: CGFloat,
                         document: Document) -> ResolvedPattern? {
        guard let source = document.patterns.first(where: { $0.id == ref.patternID })
        else { return nil }
        let geometry = ref.tileGeometry(source: source,bounds: bounds)
        guard geometry.size.width.isFinite,geometry.size.height.isFinite,
              geometry.size.width > 0.01,geometry.size.height > 0.01 else { return nil }
        var effective = source; effective.tileSize = geometry.size
        guard let image = tile(effective,scale: scale * ref.scale,document: document) else { return nil }
        return ResolvedPattern(image: image,
            tileSize: CGSize(width: geometry.size.width * ref.scale,height: geometry.size.height * ref.scale),
            transform: source.transform.cg,origin: geometry.origin)
    }

    /// `source.tileSize` is the size to rasterise AT — the caller passes an
    /// effective-size copy for `objectBoundingBox` patterns, so the cache key
    /// (id + pixel size) already encodes "this tile as this shape sees it".
    private func tile(_ source: PatternSource, scale: CGFloat,
                      document: Document) -> CGImage? {
        let pixels = ExportRenderView.patternTilePixelSize(source, scale: scale)
        guard pixels.width > 0, pixels.height > 0 else { return nil }
        let key = Key(id: source.id, pixelWidth: pixels.width, pixelHeight: pixels.height)
        if let hit = tiles[key] {
            if order.last != key { order.removeAll { $0 == key }; order.append(key) }
            return hit
        }
        guard !inFlight.contains(source.id) else { return nil }
        inFlight.insert(source.id)
        defer { inFlight.remove(source.id) }
        guard let image = ExportRenderView.patternTile(source, document: document,
                                                       scale: scale,
                                                       onMatrixFailure: onMatrixFailure) else { return nil }
        tiles[key] = image
        order.append(key)
        while order.count > maxTiles, order.count > 1 {
            tiles.removeValue(forKey: order.removeFirst())
        }
        return image
    }
}

final class ExportRenderView: NSView {
    private var matrixFailed = false
    private let meshFailureAtStart = PaintRender.meshFailureGeneration
    private(set) var matrixRenderFailed: Bool {
        get { matrixFailed || PaintRender.meshFailureGeneration != meshFailureAtStart }
        set { matrixFailed = newValue }
    }
    var rasterEffectScale: CGFloat = 1
    let document: Document
    /// nil for a view that rasterises loose nodes rather than an artboard — see
    /// the pattern-tile initialiser below. `draw(_:)` is an artboard render and
    /// does nothing without one.
    let artboard: Artboard?
    private let appearanceModeID: UUID?
    let drawBackground: Bool

    override var isFlipped: Bool { true }

    init(document: Document, artboard: Artboard, drawBackground: Bool = true) {
        self.document = document
        self.artboard = artboard
        self.appearanceModeID = document.colorMode(for: artboard)?.id
        self.drawBackground = drawBackground
        super.init(frame: CGRect(origin: .zero, size: artboard.frame.size))
    }

    /// Offscreen rasterisation of loose nodes in model points (FEAT-062 pattern
    /// tiles). Such a view is never added to a window and `draw(_:)` is never
    /// called on it — callers drive `drawExportNode` directly into their own
    /// context.
    fileprivate init(document: Document, tileSize: CGSize) {
        self.document = document
        self.artboard = nil
        self.appearanceModeID = nil
        self.drawBackground = false
        super.init(frame: CGRect(origin: .zero, size: tileSize))
    }
    required init?(coder: NSCoder) { fatalError() }

    /// FEAT-062. One store per render, so an export can never reuse a tile built
    /// from an older version of the document.
    private lazy var patternStore = PatternTileStore { [weak self] in
        self?.matrixRenderFailed = true
    }
    fileprivate var patterns: PatternResolver { patternStore.resolver(document: document) }

    /// Document points → export coordinates. An artboard render is the document
    /// shifted by the board's origin; a pattern-tile render is already tile-local,
    /// so it is the identity. Pattern lattices anchor through this, which is what
    /// keeps a tile registered to its shape rather than to the output's corner.
    fileprivate var patternSpace: CGAffineTransform {
        guard let artboard else { return .identity }
        return CGAffineTransform(translationX: -artboard.frame.minX,
                                 y: -artboard.frame.minY)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext, let artboard else { return }
        if drawBackground {
            PaintRender.fillRect(artboard.background, rect: bounds, in: ctx,
                                 pdfSafeAlpha: true, patterns: patterns,
                                 patternSpace: patternSpace)
        }
        ctx.clip(to: bounds)
        let off = CGPoint(x: -artboard.frame.minX, y: -artboard.frame.minY)
        let page = document.page(containingArtboard: artboard.id)
        for node in page?.nodes ?? [] where node.isVisible
            && document.owningArtboard(of: node, on: page?.id)?.id == artboard.id {
            drawExportNode(node, offset: off, in: ctx)
        }
    }

    /// Conservative export-space bounds of everything a node can paint — the
    /// clip for its opacity/blend transparency layer. Mirrors the canvas's
    /// `paintBoundsView` (leaf margin / recursive group union / instance frame).
    private func exportPaintBounds(_ node: Node, offset: CGPoint) -> CGRect {
        let rect = node.frame.offsetBy(dx: offset.x, dy: offset.y)
        if let e = node.effects.last(where: { $0.isEnabled && $0.kind == .colorMatrix }), e.effectiveMatrixRegion.isValid {
            let r = e.effectiveMatrixRegion.rect(in: rect)
            return node.rotation == 0 ? r : r.insetBy(dx: -hypot(r.width,r.height), dy: -hypot(r.width,r.height))
        }
        switch node.content {
        case .group(let children):
            let childOffset = CGPoint(x: rect.minX, y: rect.minY)
            var b = rect
            for child in children where child.isVisible {
                b = b.union(exportPaintBounds(child, offset: childOffset))
            }
            if node.rotation != 0 {
                let grow = hypot(b.width, b.height) / 2
                b = b.insetBy(dx: -grow, dy: -grow)
            }
            return b.insetBy(dx: -2, dy: -2)
        case .instance(let inst):
            // Export draws instance children UNCLIPPED (unlike the canvas, which
            // clips to the viewBox), so bound by the resolved children's union.
            var b = rect
            for child in document.resolvedChildren(of: inst, appearanceModeID: appearanceModeID) where child.isVisible {
                b = b.union(exportPaintBounds(child, offset: rect.origin))
            }
            return b.insetBy(dx: -2, dy: -2)
        default:
            var m: CGFloat = 2
            for e in node.effects where e.isEnabled && e.kind == .dropShadow {
                m = max(m, max(abs(e.dx), abs(e.dy)) + e.blur * 3 + e.spread + 2)
            }
            for e in node.effects where e.isEnabled && e.kind == .layerBlur {
                m = max(m, e.blur * 3 + 2)
            }
            m += strokeHalfWidth(node.content)
            if node.rotation != 0 { m += hypot(rect.width, rect.height) / 2 }
            return rect.insetBy(dx: -m, dy: -m)
        }
    }

    /// Mirrors CanvasView.isSinglePaintOp — one fill OR one stroke, no effects.
    private func exportIsSinglePaintOp(_ node: Node) -> Bool {
        guard !node.effects.contains(where: { $0.isEnabled }) else { return false }
        if node.layerPaintStyle?.fill?.isMesh == true || node.layerPaintStyle?.stroke.isMesh == true { return false }
        func strokeOp(_ w: CGFloat, _ p: Paint) -> Bool {
            guard w > 0 else { return false }
            if case .solid(let c) = p { return c.a > 0 }
            return true   // a gradient/pattern stroke always paints something
        }
        func fillOp(_ p: Paint) -> Bool {
            if case .solid(let c) = p { return c.a > 0 }
            return true
        }
        switch node.content {
        case .rectangle(let s): return !(fillOp(s.fill) && strokeOp(s.strokeWidth, s.stroke))
        case .ellipse(let s):   return !(fillOp(s.fill) && strokeOp(s.strokeWidth, s.stroke))
        case .polygon(let s):   return !(fillOp(s.fill) && strokeOp(s.strokeWidth, s.stroke))
        case .path(let s):      return !(fillOp(s.fill) && strokeOp(s.strokeWidth, s.stroke))
        case .line:             return true
        case .image:            return true
        default:                return false
        }
    }

    /// Half the stroke width for stroked leaf content, else 0 — mirrors the
    /// canvas's `strokeReach` (used to bound the opacity/blend layer clip).
    private func strokeHalfWidth(_ c: NodeContent) -> CGFloat {
        switch c {
        case .rectangle(let s): return s.strokeWidth / 2
        case .ellipse(let s):   return s.strokeWidth / 2
        case .polygon(let s):   return s.strokeWidth / 2
        case .line(let s):      return s.strokeWidth / 2
        case .path(let s):      return s.strokeWidth / 2
        default:                return 0
        }
    }

    private func drawExportNode(_ node: Node, offset: CGPoint, in ctx: CGContext) {
        let rect = node.frame.offsetBy(dx: offset.x, dy: offset.y)
        if let index = node.effects.lastIndex(where: { $0.isEnabled && $0.kind == .colorMatrix }) {
            guard node.effects.filter({ $0.isEnabled && $0.kind == .colorMatrix }).count <= 32 else {
                matrixRenderFailed = true; return
            }
            var source = node
            source.effects.remove(at: index)
            source.opacity = 1; source.blendMode = .normal
            source.rotation = 0; source.flipH = false; source.flipV = false
            ctx.saveGState()
            defer { ctx.restoreGState() }
            ctx.setAlpha(CGFloat(max(0, min(1, node.opacity)))); ctx.setBlendMode(node.blendMode.cg)
            ctx.translateBy(x: rect.midX, y: rect.midY)
            ctx.rotate(by: CGFloat(node.rotation * .pi / 180))
            ctx.scaleBy(x: node.flipH ? -1 : 1, y: node.flipV ? -1 : 1)
            ctx.translateBy(x: -rect.midX, y: -rect.midY)
            do {
                try EffectsRender.drawMatrixLayer(node.effects[index], frame: rect,
                    deviceScale: self.rasterEffectScale, preview: false,
                    contentBounds: self.exportPaintBounds(source, offset: offset), in: ctx) { target, _ in
                    self.drawExportNode(source, offset: offset, in: target)
                }
            } catch { matrixRenderFailed = true }
            return
        }
        // Quartz PDF transparency groups shift colors in a multi-point mesh.
        // Capture only this bounded node when opacity/blending needs atomic
        // compositing; unit-opacity mesh PDF keeps vector color + coverage masks.
        let hasMesh = node.layerPaintStyle?.fill?.isMesh == true || node.layerPaintStyle?.stroke.isMesh == true
        if hasMesh && (node.opacity < 0.999 || node.blendMode != .normal) {
            var source = node
            source.opacity = 1; source.blendMode = .normal
            source.rotation = 0; source.flipH = false; source.flipV = false
            let bounds = exportPaintBounds(source,offset: offset)
            var capture = Effect(kind: .colorMatrix); capture.colorMatrix = .identity
            capture.colorMatrixRegion = ColorMatrixRegion(x: 0,y: 0,width: 1,height: 1)
            ctx.saveGState(); defer { ctx.restoreGState() }
            ctx.setAlpha(CGFloat(max(0,min(1,node.opacity)))); ctx.setBlendMode(node.blendMode.cg)
            ctx.translateBy(x: rect.midX,y: rect.midY); ctx.rotate(by: CGFloat(node.rotation * .pi/180))
            ctx.scaleBy(x: node.flipH ? -1 : 1,y: node.flipV ? -1 : 1); ctx.translateBy(x: -rect.midX,y: -rect.midY)
            do {
                try EffectsRender.drawMatrixLayer(capture,frame: bounds,deviceScale: rasterEffectScale,preview: false,in: ctx) { target,_ in
                    self.drawExportNode(source,offset: offset,in: target)
                }
            } catch { matrixRenderFailed = true }
            return
        }
        let groupAlpha = max(0, min(1, CGFloat(node.opacity)))
        let needsGroup = groupAlpha < 0.999 || node.blendMode != .normal
        // Single-compositing-op nodes (one fill OR one stroke, no effects) get
        // plain context alpha/blend instead of a transparency layer — identical
        // pixels, no layer buffer. Mirrors CanvasView.isSinglePaintOp.
        // Blended-EFFECT-noise nodes join that route too: CG's PDF rasterizer
        // resamples image draws made INSIDE a transparency group (measured
        // 2026-08-28, raw-CG repro: fine grain smears to its local average —
        // the flat colorDodge speckle in the owner's fixture), while a direct
        // draw with the blend gs is exact. Such nodes composite their whole
        // tail offscreen (below) and the resulting single image takes the
        // direct path.
        let blendedNoise = node.effects.contains {
            $0.isEnabled && $0.kind == .noise && $0.amount > 0 && $0.blend != .normal
        }
        let blendedNoiseRoute = needsGroup && blendedNoise
        let usesLayer = needsGroup && !exportIsSinglePaintOp(node) && !blendedNoiseRoute
        if !usesLayer && needsGroup {
            ctx.saveGState()
            ctx.setAlpha(groupAlpha)
            ctx.setBlendMode(node.blendMode.cg)
        }
        defer { if !usesLayer && needsGroup { ctx.restoreGState() } }
        if usesLayer {
            ctx.saveGState()
            // Bound the layer's buffer to the node's paint reach. An unclipped
            // transparency layer allocates a surface the size of the current
            // clip — the whole export canvas — per semi-transparent node, which
            // makes big exports crawl for the same reason it made the canvas
            // snapshot take seconds. Conservative for every node kind (leaf
            // margin / recursive group union / instance frame); correctness first.
            ctx.clip(to: exportPaintBounds(node, offset: offset))
            ctx.setAlpha(groupAlpha)
            ctx.setBlendMode(node.blendMode.cg)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        defer { if usesLayer { ctx.endTransparencyLayer(); ctx.restoreGState() } }
        let rotating = node.rotation != 0
        let flipping = node.flipH || node.flipV
        if rotating || flipping {
            let c = CGPoint(x: rect.midX, y: rect.midY)
            ctx.saveGState()
            ctx.translateBy(x: c.x, y: c.y)
            if rotating { ctx.rotate(by: CGFloat(node.rotation * .pi / 180)) }
            if flipping { ctx.scaleBy(x: node.flipH ? -1 : 1, y: node.flipV ? -1 : 1) }
            ctx.translateBy(x: -c.x, y: -c.y)
        }
        defer { if rotating || flipping { ctx.restoreGState() } }

        // Effects (scale 1 — export is in model points). Same order the canvas
        // draws and `svgEffectsFilter` documents: dissolve masks everything the
        // node draws (shadow casters included, so a dissolved node casts a
        // dissolved shadow); drop shadows under the content; inner shadows over
        // it; noise last. BUG-053: the raster path used to omit noise/dissolve
        // entirely, so PNG/JPG/PDF silently disagreed with canvas and SVG.
        let enabled = node.effects.filter { $0.isEnabled }
        let sil = exportSilhouette(node, rect: rect)
        let dissolves = enabled.filter { $0.kind == .dissolve && $0.amount > 0 }
        let noises = enabled.filter { $0.kind == .noise && $0.amount > 0 }
        /// Clip `target` through each dissolve's thresholded-noise mask (the
        /// tile is node-local model space; export draws in model space, so
        /// mapping it over `rect` is the identity at scale 1), then draw.
        /// Target-parameterized because the knockout-shadow helper below draws
        /// into an offscreen bitmap in the SAME user space. Synchronous on
        /// purpose: a one-shot export cannot skip a frame while a tile builds.
        func withDissolveMasks(_ target: CGContext, _ draw: () -> Void) {
            if dissolves.isEmpty { draw(); return }
            target.saveGState()
            for e in dissolves {
                if let m = TurbulenceNoise.dissolveMaskSync(for: e, size: node.frame.size) {
                    target.clip(to: rect, mask: m)
                }
            }
            draw()
            target.restoreGState()
        }
        let imageCastsFromAlpha: Bool
        if enabled.contains(where: { $0.kind == .dropShadow }),
           case .image(let image) = node.content {
            imageCastsFromAlpha = NSImage(data: image.data)?
                .cgImage(forProposedRect: nil, context: nil, hints: nil)
                .map(EffectsRender.imageHasAlpha) ?? true
        } else {
            imageCastsFromAlpha = false
        }
        let dropShadowSilhouette = imageCastsFromAlpha ? nil : sil
        for e in enabled where e.kind == .dropShadow {
            if e.preserveTransparency {
                // The knockout's .destinationOut is honored only in bitmap
                // contexts — measured while fixing BUG-053, CG silently ignores
                // it in the PDF context this path renders into, leaving the
                // shadow under semi-transparent fills. Render offscreen, where
                // it works, and composite the raster back.
                drawExportKnockoutShadow(e, node: node, rect: rect, sil: dropShadowSilhouette,
                                         hideCaster: imageCastsFromAlpha,
                                         in: ctx, withDissolveMasks: withDissolveMasks)
            } else if let s = dropShadowSilhouette {
                let outset = s.path(spread: CGFloat(e.spread))
                EffectsRender.drawDropShadow(e, scale: 1, in: ctx,
                                             castBounds: outset.boundingBoxOfPath) {
                    withDissolveMasks(ctx) {
                        ctx.addPath(outset); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
                    }
                }
            } else {
                EffectsRender.drawDropShadow(e, scale: 1, in: ctx, castBounds: rect,
                                             hideCaster: imageCastsFromAlpha) {
                    withDissolveMasks(ctx) { self.drawExportNodeContent(node, rect: rect, in: ctx) }
                }
            }
        }

        // Everything the node itself draws — content, inner shadows, noise — in
        // the canvas's order, parameterized by target context so the offscreen
        // route below can replay it into a bitmap.
        let drawTail: (CGContext) -> Void = { target in
            let layerBlurs = enabled.filter { $0.kind == .layerBlur && $0.blur > 0 }
            if layerBlurs.isEmpty {
                self.drawExportNodeContent(node, rect: rect, in: target)
            } else {
                EffectsRender.drawLayerBlur(layerBlurs,
                                            bounds: self.exportPaintBounds(node, offset: offset),
                                            deviceScale: 1, in: target) { blurContext in
                    self.drawExportNodeContent(node, rect: rect, in: blurContext)
                }
            }

            if let s = sil {
                for e in enabled where e.kind == .innerShadow {
                    EffectsRender.drawInnerShadow(e, clip: s.clip, hole: s.path(spread: -CGFloat(e.spread)),
                                                  in: target, scale: 1)
                }
            }

            // Noise last. Silhouette nodes clip to the shape path. Silhouette-
            // less nodes (text/group/line/instance) clip through a content-alpha
            // mask: the canvas punches with .destinationIn directly, but that
            // mode (like every Porter-Duff mode) silently degrades in a PDF
            // context — it fell back to Normal and the grain leaked outside the
            // node's pixels. An alpha mask clip emits a PDF soft mask instead,
            // which round-trips (the dissolve masks above prove the mechanism).
            if !noises.isEmpty {
                if let s = sil {
                    for e in noises {
                        EffectsRender.drawNoise(e, clip: s.clip, rect: rect,
                                                modelSize: node.frame.size, in: target,
                                                synchronous: true)
                    }
                } else {
                    let mask = self.exportContentAlphaMask(node, rect: rect)
                    if let mask {
                        target.saveGState()
                        target.clip(to: rect, mask: mask)
                    }
                    for e in noises {
                        EffectsRender.drawNoise(e, clip: nil, rect: rect,
                                                modelSize: node.frame.size, in: target,
                                                synchronous: true)
                    }
                    if mask != nil { target.restoreGState() }
                }
            }
        }

        // The blended-noise route: composite the node's own pixels — content,
        // inner shadows, noise, in the canvas's order — offscreen, where blend
        // semantics match the canvas exactly, then draw the single image with
        // the node's alpha/blend applied directly (the caller's direct path).
        // Two measured reasons this must not draw inside a transparency group:
        // CG's PDF rasterizer resamples in-group image draws (grain smears to
        // its local average) and collapses in-group blend-mode image draws
        // (raw-CG repros, 2026-08-28). Direct gs-blend image draws are exact.
        if blendedNoiseRoute {
            let bounds = exportPaintBounds(node, offset: offset).insetBy(dx: -2, dy: -2)
            let w = Int(ceil(bounds.width)), h = Int(ceil(bounds.height))
            if w > 0, h > 0, w <= 12_000, h <= 12_000, w * h <= 32_000_000,
               let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
               let bitmap = CGContext(data: nil, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                bitmap.translateBy(x: 0, y: CGFloat(h))
                bitmap.scaleBy(x: 1, y: -1)
                bitmap.translateBy(x: -bounds.minX, y: -bounds.minY)
                let graphics = NSGraphicsContext(cgContext: bitmap, flipped: true)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = graphics
                withDissolveMasks(bitmap) { drawTail(bitmap) }
                NSGraphicsContext.restoreGraphicsState()
                if let image = bitmap.makeImage() {
                    ctx.saveGState()
                    // Grain must stay CRISP: without this the PDF rasterizer
                    // linearly resamples the composite when rasterizing at 2×/3×,
                    // halving the grain's amplitude (measured). .none maps to the
                    // image's /Interpolate false — nearest-neighbor at any scale,
                    // the same per-pixel blocks the retina canvas shows.
                    ctx.interpolationQuality = .none
                    ctx.translateBy(x: bounds.minX, y: bounds.maxY)
                    ctx.scaleBy(x: 1, y: -1)
                    ctx.draw(image, in: CGRect(origin: .zero, size: bounds.size))
                    ctx.restoreGState()
                    return
                }
                // Bitmap makeImage failed — fall through to the vector tail
                // rather than dropping the node. The blend collapses, but the
                // node renders.
            }
        }
        withDissolveMasks(ctx) { drawTail(ctx) }
    }

    /// Preserve-transparency drop shadow for the PDF-intermediate render path:
    /// the whole `EffectsRender.drawDropShadow` call (shadow + .destinationOut
    /// knockout) is drawn into a tightly bounded offscreen bitmap — where
    /// Porter-Duff modes are honored — and composited back once, the same
    /// bitmap/flip/composite dance `drawLayerBlur` already ships. The bitmap's
    /// user space matches the caller's, so `rect`, silhouettes, and dissolve
    /// masks all apply unchanged.
    private func drawExportKnockoutShadow(_ e: Effect, node: Node, rect: CGRect,
                                          sil: Silhouette?, hideCaster: Bool, in ctx: CGContext,
                                          withDissolveMasks: @escaping (CGContext, () -> Void) -> Void) {
        let castBounds: CGRect
        if let s = sil { castBounds = s.path(spread: CGFloat(e.spread)).boundingBoxOfPath }
        else { castBounds = rect }
        let blurPx = min(max(0, e.blur), EffectsRender.maxShadowBlurPx)
        let pad = blurPx + abs(e.dx) + abs(e.dy) + 8
        let box = castBounds.insetBy(dx: -pad, dy: -pad)
        let w = Int(ceil(box.width)), h = Int(ceil(box.height))
        guard w > 0, h > 0, w <= 12_000, h <= 12_000, w * h <= 32_000_000,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGContext(data: nil, width: w, height: h,
                                     bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            // Degenerate size — draw the vector path instead (its knockout will
            // no-op in PDF, but the shadow itself still renders). Never drop
            // the effect silently.
            if let s = sil {
                let outset = s.path(spread: CGFloat(e.spread))
                EffectsRender.drawDropShadow(e, scale: 1, in: ctx,
                                             castBounds: outset.boundingBoxOfPath,
                                             knockout: {
                    withDissolveMasks(ctx) {
                        ctx.addPath(s.path(spread: 0)); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
                    }
                }) {
                    withDissolveMasks(ctx) {
                        ctx.addPath(outset); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
                    }
                }
            } else {
                EffectsRender.drawDropShadow(e, scale: 1, in: ctx, castBounds: rect, hideCaster: hideCaster,
                                             knockout: {
                    withDissolveMasks(ctx) { self.drawExportNodeContent(node, rect: rect, in: ctx) }
                }) {
                    withDissolveMasks(ctx) { self.drawExportNodeContent(node, rect: rect, in: ctx) }
                }
            }
            return
        }
        bitmap.translateBy(x: 0, y: CGFloat(h))
        bitmap.scaleBy(x: 1, y: -1)
        bitmap.translateBy(x: -box.minX, y: -box.minY)
        let graphics = NSGraphicsContext(cgContext: bitmap, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        if let s = sil {
            let outset = s.path(spread: CGFloat(e.spread))
            EffectsRender.drawDropShadow(e, scale: 1, in: bitmap,
                                         castBounds: outset.boundingBoxOfPath,
                                         knockout: {
                withDissolveMasks(bitmap) {
                    bitmap.addPath(s.path(spread: 0)); bitmap.setFillColor(NSColor.black.cgColor); bitmap.fillPath()
                }
            }) {
                withDissolveMasks(bitmap) {
                    bitmap.addPath(outset); bitmap.setFillColor(NSColor.black.cgColor); bitmap.fillPath()
                }
            }
        } else {
            EffectsRender.drawDropShadow(e, scale: 1, in: bitmap, castBounds: rect, hideCaster: hideCaster,
                                         knockout: {
                withDissolveMasks(bitmap) { self.drawExportNodeContent(node, rect: rect, in: bitmap) }
            }) {
                withDissolveMasks(bitmap) { self.drawExportNodeContent(node, rect: rect, in: bitmap) }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let image = bitmap.makeImage() else { return }
        ctx.saveGState()
        ctx.translateBy(x: box.minX, y: box.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(origin: .zero, size: box.size))
        ctx.restoreGState()
    }

    /// The node's content alpha as an image, for clipping noise on
    /// silhouette-less nodes through the PDF-safe mask route (see drawExportNode).
    /// Returns nil only for degenerate sizes; callers then fall back to the
    /// node-frame clip — the effect still renders, never silently dropped.
    private func exportContentAlphaMask(_ node: Node, rect: CGRect) -> CGImage? {
        let padded = rect.insetBy(dx: -2, dy: -2)   // keep the antialias fringe
        let w = Int(ceil(padded.width)), h = Int(ceil(padded.height))
        guard w > 0, h > 0, w <= 12_000, h <= 12_000,
              w * h <= 32_000_000,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGContext(data: nil, width: w, height: h,
                                     bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        bitmap.translateBy(x: 0, y: CGFloat(h))
        bitmap.scaleBy(x: 1, y: -1)
        bitmap.translateBy(x: -padded.minX, y: -padded.minY)
        let graphics = NSGraphicsContext(cgContext: bitmap, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        drawExportNodeContent(node, rect: rect, in: bitmap)
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.makeImage()
    }

    private func exportSilhouette(_ node: Node, rect: CGRect) -> Silhouette? {
        switch node.content {
        case .rectangle(let s):
            return Silhouette(rect: rect, shape: .perCornerRect(s.effectiveRadii))
        case .ellipse:          return Silhouette(rect: rect, shape: .oval)
        case .polygon(let s):   return Silhouette(rect: rect, shape: .custom(Self.polygonPath(s,in: rect).cgPath))
        case .path(let ps) where ps.closed && ps.points.count >= 2:
            return Silhouette(rect: rect, shape: .custom(Self.nsPath(ps, origin: rect.origin).cgPath))
        case .image:            return Silhouette(rect: rect, shape: .roundRect(radius: 0))
        default: return nil
        }
    }

    /// BUG-065. Stroke dispatch shared by every raster site: solid keeps the
    /// exact path it always had; a gradient or pattern stroke builds the stroke
    /// region as a clip and paints it, so canvas and export agree by construction.
    private func exportStroke(_ path: NSBezierPath, width: CGFloat,
                              alignment: StrokeAlignment, paint: Paint,
                              bounds: CGRect, in ctx: CGContext,
                              join: CGLineJoin = .miter, cap: CGLineCap = .butt,
                              miterLimit: CGFloat = 4, pattern: StrokePattern) {
        guard width > 0 else { return }
        if case .solid(let c) = paint {
            PaintRender.strokeAligned(path, width: width, alignment: alignment,
                                      color: PaintRender.nsColor(c), join: join, cap: cap,
                                      miterLimit: miterLimit, pattern: pattern, in: ctx)
        } else {
            PaintRender.strokePaint(path, width: width, alignment: alignment,
                                    paint: paint, bounds: bounds, in: ctx,
                                    join: join, cap: cap, miterLimit: miterLimit,
                                    pattern: pattern, pdfSafeAlpha: true,
                                    patterns: patterns, patternSpace: patternSpace)
        }
    }

    private func drawExportNodeContent(_ node: Node, rect: CGRect, in ctx: CGContext) {
        switch node.content {
        case .rectangle(let s):
            let path = NSBezierPath(cgPath: s.effectiveRadii.path(in: rect))
            PaintRender.fill(s.fill, path: path, bounds: rect, in: ctx, pdfSafeAlpha: true,
                             patterns: patterns, patternSpace: patternSpace)
            exportStroke(path, width: s.strokeWidth, alignment: s.strokeAlignment,
                         paint: s.stroke, bounds: rect, in: ctx, pattern: s.strokePattern)
        case .ellipse(let s):
            let path = NSBezierPath(ovalIn: rect)
            PaintRender.fill(s.fill, path: path, bounds: rect, in: ctx, pdfSafeAlpha: true,
                             patterns: patterns, patternSpace: patternSpace)
            exportStroke(path, width: s.strokeWidth, alignment: s.strokeAlignment,
                         paint: s.stroke, bounds: rect, in: ctx, pattern: s.strokePattern)
        case .polygon(let s):
            let path = Self.polygonPath(s,in: rect)
            PaintRender.fill(s.fill, path: path, bounds: rect, in: ctx, pdfSafeAlpha: true,
                             patterns: patterns, patternSpace: patternSpace)
            exportStroke(path, width: s.strokeWidth, alignment: s.strokeAlignment,
                         paint: s.stroke, bounds: rect, in: ctx, join: .miter,
                         pattern: s.strokePattern)
        case .line(let ls):
            let a = CGPoint(x: rect.minX + ls.start.x, y: rect.minY + ls.start.y)
            let b = CGPoint(x: rect.minX + ls.end.x, y: rect.minY + ls.end.y)
            let path = NSBezierPath()
            path.move(to: a)
            path.line(to: b)
            if case .solid(let c) = ls.stroke {
                ctx.saveGState()
                ctx.setStrokeColor(PaintRender.nsColor(c).cgColor)
                ctx.setLineWidth(max(0.1, ls.strokeWidth))
                PaintRender.configureStrokePattern(ls.strokePattern,
                                                   width: max(0.1, ls.strokeWidth),
                                                   fallbackCap: ls.strokeCap.cgLineCap, in: ctx)
                ctx.addPath(path.cgPath); ctx.strokePath(); ctx.restoreGState()
            } else {
                exportStroke(path, width: max(0.1, ls.strokeWidth), alignment: .center,
                             paint: ls.stroke, bounds: path.safeBounds, in: ctx,
                             cap: ls.strokeCap.cgLineCap, pattern: ls.strokePattern)
            }
            let markerColor = PaintRender.nsColor(ls.stroke.representativeColor)
            PaintRender.drawMarker(ls.startMarker, endpoint: a, interior: b,
                                   strokeWidth: ls.strokeWidth, color: markerColor, in: ctx)
            PaintRender.drawMarker(ls.endMarker, endpoint: b, interior: a,
                                   strokeWidth: ls.strokeWidth, color: markerColor, in: ctx)
        case .path(let ps):
            let path = Self.nsPath(ps, origin: rect.origin)
            if ps.isMultiContour || (ps.closed && ps.points.count >= 2) {
                PaintRender.fill(ps.fill, path: path, bounds: ps.fill.isMesh ? rect : path.safeBounds, in: ctx,
                                 pdfSafeAlpha: true, patterns: patterns,
                                 patternSpace: patternSpace)
            }
            exportStroke(path, width: ps.strokeWidth,
                         alignment: ps.effectiveStrokeAlignment, paint: ps.stroke,
                         bounds: ps.stroke.gradientValue?.kind == .radial ? path.safeBounds : rect, in: ctx, join: ps.strokeJoin.cgLineJoin,
                         cap: ps.strokeCap.cgLineCap, miterLimit: ps.strokeMiterLimit,
                         pattern: ps.strokePattern)
            if ps.strokeWidth > 0, let tangents = ps.endpointTangents {
                let pointInExport: (CGPoint) -> CGPoint = { point in
                    CGPoint(x: rect.minX + point.x, y: rect.minY + point.y)
                }
                let markerColor = PaintRender.nsColor(ps.stroke.representativeColor)
                PaintRender.drawMarker(ps.startMarker,
                                       endpoint: pointInExport(tangents.start.tip),
                                       interior: pointInExport(tangents.start.interior),
                                       strokeWidth: ps.strokeWidth, color: markerColor, in: ctx)
                PaintRender.drawMarker(ps.endMarker,
                                       endpoint: pointInExport(tangents.end.tip),
                                       interior: pointInExport(tangents.end.interior),
                                       strokeWidth: ps.strokeWidth, color: markerColor, in: ctx)
            }
        case .text(let t):
            // Same two-pass rule as the canvas, from the same `attributedString`,
            // so raster export cannot drift from what was on screen.
            if t.needsOutsideStrokePass {
                t.attributedString(strokePass: .strokeOnly).draw(in: rect)
            }
            t.attributedString().draw(in: rect)
        case .group(let children):
            if let pad = node.autoPadding, pad.fill != nil || pad.strokeWidth > 0 {
                let box = CGRect(x: rect.minX + pad.marginLeft, y: rect.minY + pad.marginTop,
                                 width: max(0, rect.width - pad.marginW),
                                 height: max(0, rect.height - pad.marginH))
                let path = NSBezierPath(cgPath: pad.effectiveRadii.path(in: box))
                if let fill = pad.fill {
                    PaintRender.fill(fill, path: path, bounds: box, in: ctx,
                                     pdfSafeAlpha: true, patterns: patterns,
                                     patternSpace: patternSpace)
                }
                if pad.strokeWidth > 0, let stroke = pad.stroke {
                    exportStroke(path, width: pad.strokeWidth, alignment: pad.strokeAlignment,
                                 paint: stroke, bounds: box, in: ctx,
                                 pattern: pad.strokePattern)
                }
            }
            if node.isMask {
                // Clip content children to the mask shape(s)' union (raster export).
                let clip = CGMutablePath()
                for child in children where child.isMaskShape && child.isVisible {
                    Self.appendExportSilhouette(of: child, offset: rect.origin, base: .identity, into: clip)
                }
                ctx.saveGState()
                if !clip.isEmpty { ctx.addPath(clip); ctx.clip() }
                for child in children where !child.isMaskShape && child.isVisible {
                    drawExportNode(child, offset: rect.origin, in: ctx)
                }
                ctx.restoreGState()
            } else {
                for child in children where child.isVisible { drawExportNode(child, offset: rect.origin, in: ctx) }
            }
        case .instance(let inst):
            for child in document.resolvedChildren(of: inst, appearanceModeID: appearanceModeID) {
                drawExportNode(child, offset: rect.origin, in: ctx)
            }
        case .image(let img):
            if let ns = NSImage(data: img.data),
               let cg = ns.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                ctx.saveGState()
                ctx.translateBy(x: rect.minX, y: rect.maxY)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
                ctx.restoreGState()
            }
        }
    }

    /// Mask clip silhouette in export (1:1) space — mirrors the canvas's
    /// `appendSilhouette`, including per-node rotation/flip about each node's center
    /// composed with ancestor transforms via `base`.
    // MARK: Pattern tiles (FEAT-062 Stage B)

    /// Worst-case tile memory: 2048×2048 RGBA ≈ 16 MB, the same order as
    /// TurbulenceNoise's per-tile ceiling.
    private static let maxPatternTilePixels = 4_194_304

    /// The tile's rasterised size in pixels for a given destination scale, and
    /// the cache key that goes with it. Split out so the store can compute a key
    /// without building the image. BOTH dimensions are in the key (FEAT-064):
    /// an `objectBoundingBox` tile's aspect follows the filled shape, so one
    /// pattern at two different aspect ratios is two different tiles.
    static func patternTilePixelSize(_ source: PatternSource, scale: CGFloat) -> (width: Int, height: Int) {
        let w = source.tileSize.width, h = source.tileSize.height
        guard w > 0.01, h > 0.01 else { return (0, 0) }
        let s = patternTileScale(source, scale: scale)
        return (max(1, Int((w * s).rounded())), max(1, Int((h * s).rounded())))
    }

    static func patternTilePixelWidth(_ source: PatternSource, scale: CGFloat) -> Int {
        patternTilePixelSize(source, scale: scale).width
    }

    private static func patternTileScale(_ source: PatternSource, scale: CGFloat) -> CGFloat {
        let w = source.tileSize.width, h = source.tileSize.height
        let budget = (CGFloat(maxPatternTilePixels) / (w * h)).squareRoot()
        return max(0.05, min(scale, budget))
    }

    /// Rasterise ONE pattern tile in model points.
    ///
    /// Deliberately the only tile rasteriser — the canvas calls this too rather
    /// than growing a parallel one on `CanvasNSView.drawNode`. Two reasons, and
    /// the second is the real one: `drawNode` works in VIEW coordinates (it goes
    /// through `docToView`, baking in pan and zoom) so it could not produce a
    /// tile-local image anyway; and BUG-062 was made of exactly this — one
    /// concept implemented twice, drifting apart until the exports disagreed.
    static func patternTile(_ source: PatternSource, document: Document,
                            scale: CGFloat, onMatrixFailure: (() -> Void)? = nil) -> CGImage? {
        let w = source.tileSize.width, h = source.tileSize.height
        guard w > 0.01, h > 0.01 else { return nil }
        let s = patternTileScale(source, scale: scale)
        let pw = max(1, Int((w * s).rounded())), ph = max(1, Int((h * s).rounded()))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGContext(data: nil, width: pw, height: ph,
                                     bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // Model space is y-down; a bitmap context is y-up.
        bitmap.translateBy(x: 0, y: CGFloat(ph))
        // Map the logical tile to the ENTIRE rounded bitmap. Using the
        // requested density here leaves a partially transparent final row/column
        // whenever w*s or h*s is fractional, visible as a seam at every repeat.
        bitmap.scaleBy(x: CGFloat(pw) / w, y: -CGFloat(ph) / h)
        // SVG clips pattern content to the tile (`overflow` is hidden by default),
        // and this must happen in TILE space — before any viewBox mapping, which
        // changes what "the tile" means in the content's own coordinates.
        bitmap.clip(to: CGRect(x: 0, y: 0, width: w, height: h))
        if let box = source.viewBox, box.width > 0, box.height > 0 {
            bitmap.scaleBy(x: w / box.width, y: h / box.height)
            bitmap.translateBy(x: -box.minX, y: -box.minY)
        }
        // The node drawers are only PARTLY CGContext-based: `PaintRender`'s solid
        // fills go through `NSBezierPath.fill()`, which draws into
        // `NSGraphicsContext.current` and ignores the CGContext argument entirely.
        // Without pushing one here, a tile's solid fills do not merely go missing —
        // called mid-render they land on whatever context IS current, i.e. they
        // paint the tile's artwork straight onto the artboard at tile coordinates.
        // Measured on `quarter-orbs.svg` (all-solid tile): blank when built
        // standalone, smeared onto the board when built during a render.
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: false)
        defer { NSGraphicsContext.current = previous }
        let view = ExportRenderView(document: document, tileSize: source.tileSize)
        // Content points map through the tile's viewBox before reaching pixels.
        // A large-coordinate source in a small tile must capture filters at that
        // actual density rather than allocating a model-point-sized bitmap.
        let transform = bitmap.ctm
        view.rasterEffectScale = max(hypot(transform.a, transform.b), hypot(transform.c, transform.d))
        for node in source.children where node.isVisible {
            view.drawExportNode(node, offset: .zero, in: bitmap)
        }
        if view.matrixRenderFailed {
            onMatrixFailure?()
            return nil
        }
        return bitmap.makeImage()
    }

    /// Serializes the shared mask silhouette for the SVG and HTML exporters
    /// (BUG-062). The path data also works directly in CSS `path()` for CodePen.
    static func exportPathData(_ path: CGPath) -> String {
        // CGPath.applyWithBlock takes a @convention(block) closure; a reference
        // box keeps the accumulation unambiguous under strict concurrency rather
        // than relying on capture semantics for a local var.
        final class Accumulator { var parts: [String] = [] }
        let acc = Accumulator()
        path.applyWithBlock { elementPointer in
            let element = elementPointer.pointee
            let p = element.points
            switch element.type {
            case .moveToPoint:
                acc.parts.append("M \(Self.pathNum(p[0].x)) \(Self.pathNum(p[0].y))")
            case .addLineToPoint:
                acc.parts.append("L \(Self.pathNum(p[0].x)) \(Self.pathNum(p[0].y))")
            case .addQuadCurveToPoint:
                acc.parts.append("Q \(Self.pathNum(p[0].x)) \(Self.pathNum(p[0].y)) \(Self.pathNum(p[1].x)) \(Self.pathNum(p[1].y))")
            case .addCurveToPoint:
                acc.parts.append("C \(Self.pathNum(p[0].x)) \(Self.pathNum(p[0].y)) \(Self.pathNum(p[1].x)) \(Self.pathNum(p[1].y)) \(Self.pathNum(p[2].x)) \(Self.pathNum(p[2].y))")
            case .closeSubpath:
                acc.parts.append("Z")
            @unknown default:
                break
            }
        }
        return acc.parts.joined(separator: " ")
    }

    private static func pathNum(_ v: CGFloat) -> String {
        let r = (v * 100).rounded() / 100
        return r == r.rounded() ? String(Int(r)) : String(Double(r))
    }

    /// Pure geometry, deliberately `static`: BUG-062 made the SVG exporter share
    /// this exact silhouette, so it must be reachable without a live render view.
    static func appendExportSilhouette(of node: Node, offset: CGPoint,
                                       base: CGAffineTransform, into path: CGMutablePath) {
        let r = node.frame.offsetBy(dx: offset.x, dy: offset.y)
        let c = CGPoint(x: r.midX, y: r.midY)
        var t = CGAffineTransform.identity.translatedBy(x: c.x, y: c.y)
        if node.rotation != 0 { t = t.rotated(by: CGFloat(node.rotation * .pi / 180)) }
        if node.flipH || node.flipV { t = t.scaledBy(x: node.flipH ? -1 : 1, y: node.flipV ? -1 : 1) }
        t = t.translatedBy(x: -c.x, y: -c.y)
        let m = t.concatenating(base)
        switch node.content {
        case .group(let kids):
            for k in kids where k.isVisible { appendExportSilhouette(of: k, offset: r.origin, base: m, into: path) }
        case .rectangle(let s):
            path.addPath(s.effectiveRadii.path(in: r), transform: m)
        case .ellipse:
            path.addPath(CGPath(ellipseIn: r, transform: nil), transform: m)
        case .polygon(let s):
            path.addPath(Self.polygonPath(s,in: r).cgPath, transform: m)
        case .path(let ps) where ps.isMultiContour || (ps.closed && ps.points.count >= 2):
            path.addPath(nsPath(ps, origin: r.origin).cgPath, transform: m)
        default:
            path.addPath(CGPath(rect: r, transform: nil), transform: m)
        }
    }

    static func polygonPath(_ shape: PolygonShape,in rect: CGRect) -> NSBezierPath {
        shape.cornerRadius > 0 ? nsPath(shape.outline(in: rect),origin: .zero) : polygonPath(shape.vertices(in: rect))
    }

    static func polygonPath(_ verts: [CGPoint]) -> NSBezierPath {
        let path = NSBezierPath()
        guard let first = verts.first else { return path }
        path.move(to: first)
        for v in verts.dropFirst() { path.line(to: v) }
        path.close()
        return path
    }

    static func nsPath(_ ps: PathShape, origin: CGPoint) -> NSBezierPath {
        let path = NSBezierPath()
        func a(_ l: CGPoint) -> CGPoint { CGPoint(x: origin.x + l.x, y: origin.y + l.y) }
        func addContour(_ pts: [PathPoint], closed: Bool) {
            guard !pts.isEmpty else { return }
            path.move(to: a(pts[0].point))
            for i in 1..<pts.count {
                let prev = pts[i - 1], cur = pts[i]
                path.curve(to: a(cur.point), controlPoint1: a(prev.controlOut ?? prev.point), controlPoint2: a(cur.controlIn ?? cur.point))
            }
            if closed && pts.count >= 2 {
                let last = pts[pts.count - 1], first = pts[0]
                path.curve(to: a(first.point), controlPoint1: a(last.controlOut ?? last.point), controlPoint2: a(first.controlIn ?? first.point))
                path.close()
            }
        }
        if ps.isMultiContour {
            for c in ps.renderContours { addContour(c, closed: true) }
            path.windingRule = .nonZero          // font glyphs use nonzero winding
        } else {
            addContour(ps.points, closed: ps.closed)
        }
        return path
    }
}

private extension RGBAColor {
    var ns: NSColor { NSColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a)) }
}

// MARK: - Notes page (Letter portrait, flipped → correct text)

final class NotesRenderView: NSView {
    let title: String
    let notes: String

    override var isFlipped: Bool { true }

    init(title: String, notes: String) {
        self.title = title
        self.notes = notes
        super.init(frame: CGRect(x: 0, y: 0, width: 612, height: 792))   // US Letter @72dpi
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        bounds.fill()

        let margin: CGFloat = 54
        let textWidth = bounds.width - margin * 2

        let header = "Notes — \(title)"
        (header as NSString).draw(
            in: CGRect(x: margin, y: margin, width: textWidth, height: 26),
            withAttributes: [.font: NSFont.boldSystemFont(ofSize: 18), .foregroundColor: NSColor.black])

        // Hairline under the heading.
        let rule = NSBezierPath()
        rule.move(to: CGPoint(x: margin, y: margin + 34))
        rule.line(to: CGPoint(x: bounds.width - margin, y: margin + 34))
        NSColor.gray.withAlphaComponent(0.4).setStroke()
        rule.lineWidth = 0.5
        rule.stroke()

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 3
        (notes as NSString).draw(
            in: CGRect(x: margin, y: margin + 46, width: textWidth, height: bounds.height - margin * 2 - 46),
            withAttributes: [.font: NSFont.systemFont(ofSize: 12),
                             .foregroundColor: NSColor.black,
                             .paragraphStyle: para])
    }
}

extension NSBezierPath {
    /// `bounds` that cannot throw. AppKit raises NSGenericException ("no bounds for
    /// empty path") from `-bounds` on a path with no elements — a path layer whose
    /// points were all deleted, or one mid-construction. Raised inside a SwiftUI
    /// body (the Inspector's pattern/gradient bounds) that exception terminates
    /// the app (crash report 2026-10-29 04:37). An empty path has no ink: `.zero`.
    var safeBounds: CGRect { isEmpty ? .zero : bounds }
}
