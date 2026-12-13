//
//  Paint.swift
//  EXP [design]
//
//  A fill can be a flat color OR a gradient. `Paint` is the model type used for
//  shape fills and artboard backgrounds. It stays UI-free (sRGB numbers only);
//  AppKit/CoreGraphics bridging for rendering lives in PaintRender.swift.
//
//  Backward compatibility: a flat `Paint` encodes as a *bare* `RGBAColor` object
//  ({r,g,b,a}) — exactly what older files stored for `fill` — so old documents
//  decode straight into `.solid`, and new flat fills look unchanged on disk. Only
//  gradients add a tagged object.
//

import Foundation
import CoreGraphics

/// One color stop of a gradient. `position` is 0…1 along the gradient.
struct GradientStop: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    /// Always the resolved color, so renderers and older builds never need the link.
    var color: RGBAColor
    var position: Double
    /// A saved solid color this stop follows (per color mode). nil = literal.
    var colorLink: UUID? = nil

    nonisolated init(id: UUID = UUID(), color: RGBAColor, position: Double) {
        self.id = id
        self.color = color
        self.position = position
    }
}

/// Optional radial geometry in fractions of the fill's bounds.
struct RadialGradientGeometry: Codable,Equatable,Sendable {
    var center: CGPoint
    var radius: CGSize
    /// Clockwise degrees in local physical points, before node/ancestor transforms.
    var angle: Double = 0
    init(center: CGPoint,radius: CGSize,angle: Double = 0) {
        self.center = center; self.radius = radius; self.angle = angle
    }
    private enum CodingKeys: String,CodingKey { case center,radius,angle }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        center = try c.decode(CGPoint.self,forKey: .center)
        radius = try c.decode(CGSize.self,forKey: .radius)
        angle = try c.decodeIfPresent(Double.self,forKey: .angle) ?? 0
        guard isValid else { throw DecodingError.dataCorruptedError(forKey: .radius,in: c,debugDescription: "Invalid radial ellipse") }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(center,forKey: .center); try c.encode(radius,forKey: .radius)
        if angle != 0 { try c.encode(angle,forKey: .angle) }
    }
    var isValid: Bool {
        [center.x,center.y,radius.width,radius.height,angle].allSatisfy(\.isFinite)
            && (-2...3).contains(center.x) && (-2...3).contains(center.y)
            && radius.width > 0 && radius.height > 0 && radius.width <= 1_000_000 && radius.height <= 1_000_000
            && abs(angle) <= 360
    }
    static func wrappedAngle(_ angle: Double) -> Double {
        let a = angle.truncatingRemainder(dividingBy: 360)
        return a < 0 ? a+360 : a
    }
    /// Unit circle -> physical fill rect. Rotating AFTER the two scales keeps
    /// the axes perpendicular even on a non-square carrier.
    func transform(in rect: CGRect) -> CGAffineTransform {
        CGAffineTransform(scaleX: radius.width*rect.width,y: radius.height*rect.height)
            .concatenating(CGAffineTransform(rotationAngle: angle * .pi/180))
            .concatenating(CGAffineTransform(translationX: rect.minX+center.x*rect.width,y: rect.minY+center.y*rect.height))
    }
    func unitTransform(in size: CGSize) -> CGAffineTransform {
        transform(in: CGRect(origin: .zero,size: size))
            .concatenating(CGAffineTransform(scaleX: 1/max(0.001,size.width),y: 1/max(0.001,size.height)))
    }
    func unitPoint(_ circle: CGPoint,in size: CGSize) -> CGPoint { circle.applying(unitTransform(in: size)) }
    /// Local physical vector from center (not normalized box distance).
    private func delta(_ unit: CGPoint,in size: CGSize) -> CGPoint {
        CGPoint(x: (unit.x-center.x)*size.width,y: (unit.y-center.y)*size.height)
    }
    mutating func movePrimary(to unit: CGPoint,in size: CGSize,limit: Double) {
        let d = delta(unit,in: size), length = hypot(d.x,d.y)
        guard length > 0.001 else { return }
        radius.width = min(limit,max(0.005,length/max(0.001,size.width)))
        angle = Self.wrappedAngle(atan2(d.y,d.x)*180 / .pi)
    }
    mutating func moveSecondary(to unit: CGPoint,in size: CGSize,limit: Double) {
        let d = delta(unit,in: size),a = angle * .pi/180
        radius.height = min(limit,max(0.005,abs(-sin(a)*d.x+cos(a)*d.y)/max(0.001,size.height)))
    }
    func stopPosition(at unit: CGPoint,in size: CGSize) -> Double {
        let d = delta(unit,in: size),a = angle * .pi/180
        return min(1,max(0,(cos(a)*d.x+sin(a)*d.y)/max(0.001,radius.width*size.width)))
    }
    /// SVG objectBoundingBox matrix, with the same physical-point angle.
    func svgMatrix(in size: CGSize) -> String {
        let t = unitTransform(in: size)
        return "matrix(\(t.a) \(t.b) \(t.c) \(t.d) \(t.tx) \(t.ty))"
    }
}

/// Linear uses an angle or explicit line; radial keeps its legacy centered
/// circle until editable center/elliptical radii are authored.
struct GradientFill: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable { case linear, radial }

    var kind: Kind = .linear
    var stops: [GradientStop] = [
        GradientStop(color: .white, position: 0),
        GradientStop(color: .black, position: 1)
    ]
    var angle: Double = 90
    /// nil retains the original centered circular gradient, including old files.
    var radial: RadialGradientGeometry? = nil

    /// FEAT-032 — the gradient LINE, in UNIT space (0…1 of the fill rect, the same
    /// objectBoundingBox convention CSS and SVG use). `nil` means "derive from
    /// `angle`", which is exactly what every document written before this field
    /// contained, so old files load and draw identically.
    ///
    /// An angle alone cannot express where the ramp STARTS or how LONG it is — drag
    /// a gradient's handles in any other tool and both change. Storing the line is
    /// what makes on-canvas handles representable at all, and it is also how the
    /// value reaches SVG and CSS without being flattened back to a full-width sweep.
    /// `angle` is kept in sync with the line (see `settingLine`) so the inspector's
    /// numeric field and anything reading the angle stay correct.
    var start: CGPoint? = nil
    var end: CGPoint? = nil

    enum CodingKeys: String, CodingKey { case kind, stops, angle, start, end, radial }

    /// Every parameter keeps a default so this matches the memberwise initializer
    /// the compiler used to synthesize — existing call sites are unaffected.
    init(kind: Kind = .linear,
         stops: [GradientStop] = [GradientStop(color: .white, position: 0),
                                  GradientStop(color: .black, position: 1)],
         angle: Double = 90,
         start: CGPoint? = nil, end: CGPoint? = nil) {
        self.kind = kind; self.stops = stops; self.angle = angle
        self.start = start; self.end = end
    }

    /// Tolerant decode: a file without `start`/`end` is an angle-only gradient.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decodeIfPresent(Kind.self, forKey: .kind) ?? .linear
        stops = try c.decodeIfPresent([GradientStop].self, forKey: .stops) ?? [
            GradientStop(color: .white, position: 0),
            GradientStop(color: .black, position: 1)
        ]
        angle = try c.decodeIfPresent(Double.self, forKey: .angle) ?? 90
        radial = try c.decodeIfPresent(RadialGradientGeometry.self,forKey: .radial)
        if let radial,!radial.isValid { throw DecodingError.dataCorruptedError(forKey: .radial,in: c,debugDescription: "Invalid radial geometry") }
        start = try c.decodeIfPresent(CGPoint.self, forKey: .start)
        end = try c.decodeIfPresent(CGPoint.self, forKey: .end)
        // A half-written line is meaningless; fall back to the angle rather than
        // guessing the missing endpoint.
        if start == nil || end == nil { start = nil; end = nil }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try c.encode(stops, forKey: .stops)
        try c.encode(angle, forKey: .angle)
        try c.encodeIfPresent(start, forKey: .start)
        try c.encodeIfPresent(end, forKey: .end)
        try c.encodeIfPresent(radial,forKey: .radial)
    }

    /// Center/radii in unit box coordinates. The implicit default reproduces
    /// the previous circle-to-corner paint exactly on every aspect ratio.
    func radialGeometry(in rect: CGRect) -> RadialGradientGeometry {
        if let radial,radial.isValid { return radial }
        let radius = max(1,hypot(rect.width,rect.height)/2)
        return RadialGradientGeometry(center: CGPoint(x: 0.5,y: 0.5),
            radius: CGSize(width: radius/max(0.001,rect.width),height: radius/max(0.001,rect.height)))
    }
    func radialCSS(stops: String,size: CGSize = CGSize(width: 1,height: 1)) -> String {
        if let radial,radial.angle != 0 { return (try? EllipseCSSBackground(paint: .gradient(self),size: size).css()) ?? "none" }
        guard let radial,radial.isValid else { return "radial-gradient(circle, \(stops))" }
        return "radial-gradient(ellipse \(radial.radius.width*100)% \(radial.radius.height*100)% at \(radial.center.x*100)% \(radial.center.y*100)%, \(stops))"
    }

    /// Stops in draw order (ascending position), clamped to 0…1.
    var sortedStops: [GradientStop] {
        // Copy, then clamp: rebuilding a stop field by field would drop newer
        // fields (its color link).
        stops.map { var stop = $0; stop.position = min(1, max(0, stop.position)); return stop }
            .sorted { $0.position < $1.position }
    }

    /// Linear start/end points within a rect: the explicit line when there is one,
    /// otherwise derived from the angle exactly as before.
    func linearPoints(in rect: CGRect) -> (CGPoint, CGPoint) {
        if let s = start, let e = end {
            return (CGPoint(x: rect.minX + s.x * rect.width, y: rect.minY + s.y * rect.height),
                    CGPoint(x: rect.minX + e.x * rect.width, y: rect.minY + e.y * rect.height))
        }
        return angleLinearPoints(in: rect)
    }

    /// The angle-derived line — CSS's own gradient-line construction: through the
    /// centre, long enough that the first and last stop cover the box corners.
    /// Kept separate because CSS export needs it as the REFERENCE line even when an
    /// explicit line is in play.
    func angleLinearPoints(in rect: CGRect) -> (CGPoint, CGPoint) {
        let a = angle * .pi / 180
        let dx = cos(a), dy = sin(a)
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let half = (abs(rect.width * dx) + abs(rect.height * dy)) / 2
        return (CGPoint(x: c.x - dx * half, y: c.y - dy * half),
                CGPoint(x: c.x + dx * half, y: c.y + dy * half))
    }

    /// The drawn line as UNIT-space endpoints (0…1 of `rect`). Exact for both the
    /// explicit and the angle-derived case, which is what lets SVG state the line in
    /// objectBoundingBox units and still match the canvas.
    func unitLinearPoints(in rect: CGRect) -> (CGPoint, CGPoint) {
        if let s = start, let e = end { return (s, e) }
        let (p0, p1) = angleLinearPoints(in: rect)
        func unit(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.width  > 0 ? (p.x - rect.minX) / rect.width  : 0,
                    y: rect.height > 0 ? (p.y - rect.minY) / rect.height : 0)
        }
        return (unit(p0), unit(p1))
    }

    /// A copy whose line is `s`→`e` in unit space, with `angle` updated to match so
    /// the inspector field and every angle reader stay truthful. `rect` supplies the
    /// aspect the angle is measured in.
    func settingLine(start s: CGPoint, end e: CGPoint, in rect: CGRect) -> GradientFill {
        var g = self
        g.start = s
        g.end = e
        let dx = (e.x - s.x) * rect.width, dy = (e.y - s.y) * rect.height
        if abs(dx) > 1e-9 || abs(dy) > 1e-9 {
            var deg = atan2(dy, dx) * 180 / .pi
            if deg < 0 { deg += 360 }
            g.angle = deg
        }
        return g
    }

    /// A copy rotated to `newAngle`. When the gradient has an explicitly placed
    /// line, keep that line's midpoint and physical length and rotate it in place;
    /// otherwise the explicit endpoints would continue to win over `angle` and an
    /// Inspector edit would not change the canvas at all.
    func settingAngle(_ newAngle: Double, in rect: CGRect) -> GradientFill {
        var g = self
        let remainder = newAngle.truncatingRemainder(dividingBy: 360)
        let normalized = remainder < 0 ? remainder + 360 : remainder
        g.angle = normalized

        guard let s = start, let e = end,
              rect.width > 1e-9, rect.height > 1e-9 else { return g }

        let p0 = CGPoint(x: rect.minX + s.x * rect.width,
                         y: rect.minY + s.y * rect.height)
        let p1 = CGPoint(x: rect.minX + e.x * rect.width,
                         y: rect.minY + e.y * rect.height)
        let midpoint = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2)
        let halfLength = hypot(p1.x - p0.x, p1.y - p0.y) / 2
        let radians = normalized * .pi / 180
        let offset = CGPoint(x: cos(radians) * halfLength,
                             y: sin(radians) * halfLength)
        let newStart = CGPoint(x: midpoint.x - offset.x, y: midpoint.y - offset.y)
        let newEnd = CGPoint(x: midpoint.x + offset.x, y: midpoint.y + offset.y)
        g.start = CGPoint(x: (newStart.x - rect.minX) / rect.width,
                          y: (newStart.y - rect.minY) / rect.height)
        g.end = CGPoint(x: (newEnd.x - rect.minX) / rect.width,
                        y: (newEnd.y - rect.minY) / rect.height)
        return g
    }

    /// The colour the gradient shows at `t` along its line (0…1), interpolated in
    /// sRGB between the surrounding stops.
    ///
    /// FEAT-045 uses this when a click on the line adds a stop: the new stop starts
    /// as the colour that was already at that spot, so ADDING a stop never changes
    /// how the gradient looks. You then move or recolour it deliberately, which is
    /// the behaviour that makes clicking the line safe to do by accident.
    func color(at t: Double) -> RGBAColor {
        let s = sortedStops
        guard let first = s.first, let last = s.last else { return .black }
        if t <= Double(first.position) { return first.color }
        if t >= Double(last.position) { return last.color }
        for i in 1..<s.count {
            let lo = s[i - 1], hi = s[i]
            let p0 = Double(lo.position), p1 = Double(hi.position)
            guard t >= p0, t <= p1 else { continue }
            let f = (p1 - p0) > 1e-9 ? (t - p0) / (p1 - p0) : 0
            return RGBAColor(r: lo.color.r + (hi.color.r - lo.color.r) * f,
                             g: lo.color.g + (hi.color.g - lo.color.g) * f,
                             b: lo.color.b + (hi.color.b - lo.color.b) * f,
                             a: lo.color.a + (hi.color.a - lo.color.a) * f)
        }
        return last.color
    }

    /// Stop positions remapped onto the CSS gradient line.
    ///
    /// CSS `linear-gradient(<deg>, …)` always sweeps the FULL angle-derived line, so
    /// an explicit start offset or a shortened line has no direct syntax. It does
    /// have an exact equivalent though: both lines are parallel, so projecting the
    /// explicit line onto the CSS one turns offset and length into stop percentages
    /// (which CSS permits outside 0–100%). Without an explicit line this returns the
    /// stops unchanged, so ordinary gradients export byte-for-byte as before.
    func cssStopPositions(in rect: CGRect) -> [(color: RGBAColor, position: Double, link: UUID?)] {
        let ordered = sortedStops
        guard kind == .linear, start != nil, end != nil else {
            return ordered.map { (color: $0.color, position: Double($0.position), link: $0.colorLink) }
        }
        let (p0, p1) = angleLinearPoints(in: rect)
        let lx = p1.x - p0.x, ly = p1.y - p0.y
        let length2 = lx * lx + ly * ly
        guard length2 > 1e-9 else {
            return ordered.map { (color: $0.color, position: Double($0.position), link: $0.colorLink) }
        }
        let (s, e) = linearPoints(in: rect)
        // Projection of a point onto the CSS line, as a fraction of its length.
        func t(_ p: CGPoint) -> Double {
            Double(((p.x - p0.x) * lx + (p.y - p0.y) * ly) / length2)
        }
        let a = t(s), b = t(e) - t(s)
        return ordered.map { (color: $0.color, position: a + Double($0.position) * b, link: $0.colorLink) }
    }
}

enum PatternAnchor: String, Codable, Sendable { case document, shape }

/// A per-fill anchor and the frozen conversion basis for imported SVG fractions.
/// Tile artwork/size still live on the shared source; resizing a layer does not
/// change this basis. Older references omit placement and retain SVG semantics.
struct PatternPlacement: Codable, Equatable, Sendable {
    let anchor: PatternAnchor
    let referenceSize: CGSize
    var offset: CGPoint = .zero
    init(anchor: PatternAnchor, referenceSize: CGSize, offset: CGPoint = .zero) {
        self.anchor = anchor; self.referenceSize = referenceSize; self.offset = offset
    }
    private enum CodingKeys: String, CodingKey { case anchor, referenceSize, offset }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        anchor = try c.decode(PatternAnchor.self,forKey: .anchor)
        referenceSize = try c.decode(CGSize.self,forKey: .referenceSize)
        offset = try c.decodeIfPresent(CGPoint.self,forKey: .offset) ?? .zero
        guard referenceSize.width.isFinite,referenceSize.height.isFinite,
              referenceSize.width > 0,referenceSize.height > 0,offset.x.isFinite,offset.y.isFinite else {
            throw DecodingError.dataCorruptedError(forKey: .referenceSize,in: c,debugDescription: "Pattern reference size must be positive and finite.")
        }
    }
}

/// A fill that paints a repeating tile from the document's pattern library
/// (FEAT-062).
///
/// Deliberately a REFERENCE, not the artwork itself. The tile lives once in
/// `Document.patterns` as a `PatternSource`, exactly as a component's artwork
/// lives once in `Document.sources` — so one pattern can back many layers,
/// editing the tile updates every use, matching placement/scale fills share an
/// SVG `<pattern>`, and `Paint` stays a small Equatable
/// value type instead of becoming recursive (Paint → Node → Paint).
struct PatternRef: Codable, Equatable, Sendable {
    var patternID: UUID
    var placement: PatternPlacement? = nil
    /// Painted when the pattern cannot be resolved — a missing id, a document
    /// opened by an older build, a library that failed to load. Never optional:
    /// a fill must always be able to paint SOMETHING, and inventing a silent
    /// black for an unresolvable reference is precisely the failure this feature
    /// exists to remove. Importers should set this to a representative color
    /// sampled from the tile, so a degraded render is at least plausible.
    var fallback: RGBAColor

    /// Per-paint repeat size; the shared source and lattice anchor stay unchanged.
    var scale: CGFloat {
        didSet { scale = Self.boundedScale(scale) }
    }
    static func boundedScale(_ value: CGFloat) -> CGFloat {
        value.isFinite ? min(100,max(0.01,value)) : 1
    }
    init(patternID: UUID, fallback: RGBAColor = .clear, scale: CGFloat = 1) {
        self.patternID = patternID
        self.fallback = fallback
        self.scale = Self.boundedScale(scale)
    }
    private enum CodingKeys: String, CodingKey { case patternID, fallback, scale, placement }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        patternID = try c.decode(UUID.self,forKey: .patternID)
        placement = try c.decodeIfPresent(PatternPlacement.self,forKey: .placement)
        fallback = try c.decode(RGBAColor.self,forKey: .fallback)
        scale = try c.decodeIfPresent(CGFloat.self,forKey: .scale) ?? 1
        guard scale.isFinite, (0.01...100).contains(scale) else {
            throw DecodingError.dataCorruptedError(forKey: .scale,in: c,debugDescription: "Pattern scale must be 0.01 through 100.")
        }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(patternID,forKey: .patternID)
        try c.encodeIfPresent(placement,forKey: .placement)
        try c.encode(fallback,forKey: .fallback)
        if scale != 1 { try c.encode(scale,forKey: .scale) }
    }

}

enum Paint: Codable, Equatable, Sendable {
    case solid(RGBAColor)
    case gradient(GradientFill)
    case pattern(PatternRef)
    case mesh(MeshFill)

    /// A single representative color (the solid value, or the first stop) — used
    /// where one color is needed (swatches, solid overrides, fallbacks).
    var representativeColor: RGBAColor {
        switch self {
        case .solid(let c): return c
        case .gradient(let g): return g.sortedStops.first?.color ?? .white
        case .mesh(let m): return m.base
        case .pattern(let p): return p.fallback
        }
    }
    var isGradient: Bool { if case .gradient = self { return true }; return false }
    var gradientValue: GradientFill? { if case .gradient(let g) = self { return g }; return nil }
    var meshValue: MeshFill? { if case .mesh(let m) = self { return m }; return nil }
    var isMesh: Bool { meshValue != nil }
    var isPattern: Bool { if case .pattern = self { return true }; return false }
    var patternValue: PatternRef? { if case .pattern(let p) = self { return p }; return nil }

    /// Which mode overrides a swatch of this paint accepts. Linear, radial and
    /// mesh gradients can stand in for one another; patterns have no modes.
    var modeOverrideKind: ModeOverrideKind? {
        switch self {
        case .solid: return .solid
        case .gradient, .mesh: return .gradient
        case .pattern: return nil
        }
    }
    enum ModeOverrideKind: Sendable { case solid, gradient }

    // MARK: Color links — stops, mesh points and the mesh base can follow a saved solid.

    var hasColorLinks: Bool {
        switch self {
        case .gradient(let g): return g.stops.contains { $0.colorLink != nil }
        case .mesh(let m): return m.baseLink != nil || m.points.contains { $0.colorLink != nil }
        case .solid, .pattern: return false
        }
    }

    /// The saved colors this paint links to.
    var colorLinkIDs: Set<UUID> {
        switch self {
        case .gradient(let g): return Set(g.stops.compactMap(\.colorLink))
        case .mesh(let m): return Set(m.points.compactMap(\.colorLink) + (m.baseLink.map { [$0] } ?? []))
        case .solid, .pattern: return []
        }
    }

    /// Linked colors replaced by `color(id)`. A link it can't resolve keeps its last color.
    func resolvingColorLinks(_ color: (UUID) -> RGBAColor?) -> Paint {
        switch self {
        case .gradient(var g):
            for i in g.stops.indices { if let id = g.stops[i].colorLink, let c = color(id) { g.stops[i].color = c } }
            return .gradient(g)
        case .mesh(var m):
            if let id = m.baseLink, let c = color(id) { m.base = c }
            for i in m.points.indices { if let id = m.points[i].colorLink, let c = color(id) { m.points[i].color = c } }
            return .mesh(m)
        case .solid, .pattern: return self
        }
    }

    /// The same paint with links to `ids` removed; colors are kept.
    func removingColorLinks(to ids: Set<UUID>) -> Paint {
        switch self {
        case .gradient(var g):
            for i in g.stops.indices where g.stops[i].colorLink.map(ids.contains) == true { g.stops[i].colorLink = nil }
            return .gradient(g)
        case .mesh(var m):
            if m.baseLink.map(ids.contains) == true { m.baseLink = nil }
            for i in m.points.indices where m.points[i].colorLink.map(ids.contains) == true { m.points[i].colorLink = nil }
            return .mesh(m)
        case .solid, .pattern: return self
        }
    }

    static let white = Paint.solid(.white)
    static let black = Paint.solid(.black)
    static let clear = Paint.solid(.clear)

    // MARK: Codable (flat = bare RGBAColor; gradient = tagged)

    private enum CodingKeys: String, CodingKey { case kind, gradient, pattern, mesh }

    init(from decoder: Decoder) throws {
        // Legacy / flat: a bare {r,g,b,a} object decodes as RGBAColor.
        if let c = try? RGBAColor(from: decoder) { self = .solid(c); return }
        let ct = try decoder.container(keyedBy: CodingKeys.self)
        let kind = (try? ct.decodeIfPresent(String.self, forKey: .kind)) ?? nil
        if kind == "mesh" { self = .mesh(try ct.decode(MeshFill.self, forKey: .mesh)); return }
        if kind == "gradient", let g = try? ct.decode(GradientFill.self, forKey: .gradient) {
            self = .gradient(g)
        } else if kind == "pattern", let p = try? ct.decode(PatternRef.self, forKey: .pattern) {
            self = .pattern(p)
        } else {
            self = .solid(.white)
        }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .solid(let c):
            try c.encode(to: encoder)        // bare RGBAColor → unchanged on disk
        case .gradient(let g):
            var ct = encoder.container(keyedBy: CodingKeys.self)
            try ct.encode("gradient", forKey: .kind)
            try ct.encode(g, forKey: .gradient)
        case .mesh(let m):
            var ct = encoder.container(keyedBy: CodingKeys.self)
            try ct.encode("mesh",forKey: .kind); try ct.encode(m,forKey: .mesh)
        case .pattern(let p):
            // An older build reading this falls through the decoder's unknown-kind
            // branch to `.solid(.white)` rather than throwing, so a v2.5 document
            // still OPENS in v2.4 — degraded, never bricked.
            var ct = encoder.container(keyedBy: CodingKeys.self)
            try ct.encode("pattern", forKey: .kind)
            try ct.encode(p, forKey: .pattern)
        }
    }
}

/// FEAT-033: an ordered stack of elliptical radial colors over a base. Unit-space
/// radius scales independently with carrier width/height (CSS ellipse / SVG bbox).
/// This is a layered-radial fill, not a Bézier patch mesh.
struct MeshPoint: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var position: CGPoint
    var radius: Double
    /// nil preserves the original equal unit-box radii until edited independently.
    var radiusY: Double? = nil
    var angle: Double = 0
    var color: RGBAColor
    var opacity: Double = 1
    /// A saved solid color this point follows; `color` stays the resolved value.
    var colorLink: UUID? = nil
    init(id: UUID = UUID(),position: CGPoint,radius: Double,color: RGBAColor,opacity: Double = 1,
         radiusY: Double? = nil,angle: Double = 0) {
        self.id = id; self.position = position; self.radius = radius; self.color = color
        self.opacity = opacity; self.radiusY = radiusY; self.angle = angle
    }
    private enum CodingKeys: String,CodingKey { case id,position,radius,radiusY,angle,color,opacity,colorLink }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self,forKey: .id); position = try c.decode(CGPoint.self,forKey: .position)
        radius = try c.decode(Double.self,forKey: .radius); radiusY = try c.decodeIfPresent(Double.self,forKey: .radiusY)
        angle = try c.decodeIfPresent(Double.self,forKey: .angle) ?? 0
        color = try c.decode(RGBAColor.self,forKey: .color); opacity = try c.decode(Double.self,forKey: .opacity)
        colorLink = try c.decodeIfPresent(UUID.self,forKey: .colorLink)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id,forKey: .id); try c.encode(position,forKey: .position); try c.encode(radius,forKey: .radius)
        try c.encodeIfPresent(radiusY,forKey: .radiusY)
        if angle != 0 { try c.encode(angle,forKey: .angle) }
        try c.encode(color,forKey: .color); try c.encode(opacity,forKey: .opacity)
        try c.encodeIfPresent(colorLink,forKey: .colorLink)
    }
    var geometry: RadialGradientGeometry {
        get { RadialGradientGeometry(center: position,radius: CGSize(width: radius,height: radiusY ?? radius),angle: angle) }
        set { position = newValue.center; radius = newValue.radius.width; radiusY = newValue.radius.height; angle = newValue.angle }
    }
}

struct MeshFill: Codable, Equatable, Sendable {
    static let maximumPoints = 8
    var base: RGBAColor
    /// Back to front; CSS reverses this order because its first image is on top.
    var points: [MeshPoint]
    var version = 1
    /// A saved solid color the base follows; `base` stays the resolved value.
    var baseLink: UUID? = nil

    static func seeded(base: RGBAColor) -> Self {
        MeshFill(base: base,points: [
            MeshPoint(position: CGPoint(x: 0.25,y: 0.25),radius: 0.8,color: RGBAColor(r: 1,g: 0.05,b: 0.4,a: 1)),
            MeshPoint(position: CGPoint(x: 0.8,y: 0.7),radius: 0.85,color: RGBAColor(r: 0,g: 0.8,b: 1,a: 1))])
    }
    enum ValidationError: Error { case invalidData }
    private enum CodingKeys: String, CodingKey { case version, base, points, baseLink }
    init(base: RGBAColor, points: [MeshPoint] = []) { self.base = base; self.points = points }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        base = try c.decode(RGBAColor.self, forKey: .base)
        points = try c.decode([MeshPoint].self, forKey: .points)
        baseLink = try c.decodeIfPresent(UUID.self, forKey: .baseLink)
        try validate()
    }
    func encode(to encoder: Encoder) throws {
        try validate()
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version,forKey: .version)
        try c.encode(base,forKey: .base)
        try c.encode(points,forKey: .points)
        try c.encodeIfPresent(baseLink,forKey: .baseLink)
    }
    func validate() throws {
        func validColor(_ c: RGBAColor) -> Bool {
            [c.r,c.g,c.b,c.a].allSatisfy { $0.isFinite && (0...1).contains($0) }
        }
        guard version == 1, validColor(base), points.count <= Self.maximumPoints,
              Set(points.map(\.id)).count == points.count,
              points.allSatisfy({ p in
                  p.position.x.isFinite && p.position.y.isFinite &&
                  (-2...3).contains(p.position.x) && (-2...3).contains(p.position.y) &&
                  p.radius.isFinite && (0.005...4).contains(p.radius) &&
                  (p.radiusY ?? p.radius).isFinite && (0.005...4).contains(p.radiusY ?? p.radius) &&
                  p.angle.isFinite && abs(p.angle) <= 360 && validColor(p.color) &&
                  p.opacity.isFinite && (0...1).contains(p.opacity)
              }) else { throw ValidationError.invalidData }
    }
    /// Strict, bounded, data-only metadata. No paths, markup, CSS or URLs execute.
    func metadata() throws -> String {
        try validate()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self).base64EncodedString()
    }
    static func fromMetadata(_ value: String) throws -> Self {
        guard value.utf8.count <= 24_000, let data = Data(base64Encoded: value), data.count <= 16_000 else {
            throw ValidationError.invalidData
        }
        return try JSONDecoder().decode(Self.self, from: data)
    }
    /// Standards-readable CSS background shorthand, with exact sRGB channel
    /// values. Each point fades to its SAME RGB at zero alpha (no dark fringe).
    /// - Parameter reference: the CSS for a linked saved color (`var(--brand)`),
    ///   given its id and resolved color, or nil for the literal. Linked point
    ///   colors use `color-mix` so opacity and the transparent edge still apply.
    func cssBackground(size: CGSize = CGSize(width: 1,height: 1),
                       reference: (UUID, RGBAColor) -> String? = { _, _ in nil }) throws -> String {
        try validate()
        if points.contains(where: { $0.angle != 0 }) { return try EllipseCSSBackground(paint: .mesh(self),size: size).css() }
        func color(_ c: RGBAColor, _ opacity: Double = 1) -> String {
            "rgba(\(c.r * 255), \(c.g * 255), \(c.b * 255), \(c.a * opacity))"
        }
        func pointColor(_ p: MeshPoint, _ opacity: Double) -> String {
            guard let link = p.colorLink, let variable = reference(link, p.color) else { return color(p.color, opacity) }
            return opacity >= 1 ? variable : "color-mix(in srgb, \(variable) \(opacity * 100)%, transparent)"
        }
        let layers = points.reversed().map { p in
            "radial-gradient(ellipse \(p.radius * 100)% \((p.radiusY ?? p.radius) * 100)% at \(p.position.x * 100)% \(p.position.y * 100)%, \(pointColor(p,p.opacity)) 0%, \(pointColor(p,0)) 100%)"
        }
        let baseColor = baseLink.flatMap { reference($0, base) } ?? color(base)
        return (layers + [baseColor]).joined(separator: ", ")
    }
    func cssDeclarations(size: CGSize = CGSize(width: 1,height: 1)) throws -> String {
        "background: \(try cssBackground(size: size)); --exp-mesh-v1: \"\(try metadata())\";"
    }
    /// A unit-space pattern is a paint server, so the same mesh works for fills,
    /// backgrounds and stroke outlines without duplicating carrier geometry.
    /// App exports place the unit tile in the logical editing frame explicitly,
    /// so curved ink bounds cannot move its points. Metadata is data-only.
    func svgPattern(id: UUID) throws -> (id: String, definition: String) {
        try validate()
        return try svgPattern(name: "mesh" + id.uuidString.replacingOccurrences(of: "-", with: "").lowercased())
    }
    func svgPattern(name: String, bounds: CGRect? = nil) throws -> (id: String, definition: String) {
        try validate()
        guard name.count <= 100, name.first?.isLetter == true,
              name.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95 }) else { throw ValidationError.invalidData }
        func rgb(_ c: RGBAColor) -> String { "rgb(\(c.r * 255),\(c.g * 255),\(c.b * 255))" }
        var defs = "", layers = "<rect width=\"1\" height=\"1\" fill=\"\(rgb(base))\" fill-opacity=\"\(base.a)\"/>"
        for (i,p) in points.enumerated() {
            let gradient = name + "p\(i)"
            let geometry: String
            if p.radiusY == nil && p.angle == 0 {
                geometry = "cx=\"\(p.position.x)\" cy=\"\(p.position.y)\" r=\"\(p.radius)\""
            } else {
                geometry = "cx=\"0\" cy=\"0\" r=\"1\" gradientTransform=\"\(p.geometry.svgMatrix(in: bounds?.size ?? CGSize(width: 1,height: 1)))\""
            }
            defs += "<radialGradient id=\"\(gradient)\" \(geometry) color-interpolation=\"sRGB\"><stop offset=\"0\" stop-color=\"\(rgb(p.color))\" stop-opacity=\"\(p.color.a * p.opacity)\"/><stop offset=\"1\" stop-color=\"\(rgb(p.color))\" stop-opacity=\"0\"/></radialGradient>"
            layers += "<rect width=\"1\" height=\"1\" fill=\"url(#\(gradient))\"/>"
        }
        let placement: String
        if let bounds {
            guard [bounds.minX,bounds.minY,bounds.width,bounds.height].allSatisfy({ $0.isFinite }),
                  bounds.width > 0,bounds.height > 0 else { throw ValidationError.invalidData }
            placement = "patternUnits=\"userSpaceOnUse\" x=\"\(bounds.minX)\" y=\"\(bounds.minY)\" width=\"\(bounds.width)\" height=\"\(bounds.height)\""
        } else { placement = "patternUnits=\"objectBoundingBox\" width=\"1\" height=\"1\"" }
        let metadata = try metadata()
        return (name, defs + "<pattern id=\"\(name)\" \(placement) viewBox=\"0 0 1 1\" preserveAspectRatio=\"none\" data-exp-mesh-v1=\"\(metadata)\">\(layers)</pattern>")
    }
}

/// CSS has axis-aligned radial gradients only. A bounded, self-contained vector
/// image carries rotated ellipses. Own-import accepts only byte-canonical output,
/// never arbitrary markup/URLs claimed by metadata. No external resources execute.
struct EllipseCSSBackground: Codable,Equatable {
    var paint: Paint
    var size: CGSize
    private func validate() throws {
        guard [size.width,size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 1_000_000 }) else { throw MeshFill.ValidationError.invalidData }
        switch paint {
        case .mesh(let mesh): try mesh.validate()
        case .gradient(let g):
            guard g.kind == .radial,let r = g.radial,r.isValid,g.stops.count >= 2,
                  g.stops.allSatisfy({ s in s.position.isFinite && (0...1).contains(s.position) &&
                      [s.color.r,s.color.g,s.color.b,s.color.a].allSatisfy({ $0.isFinite && (0...1).contains($0) }) }) else { throw MeshFill.ValidationError.invalidData }
        default: throw MeshFill.ValidationError.invalidData
        }
    }
    func svg() throws -> String {
        try validate()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let metadata = try encoder.encode(self).base64EncodedString()
        let rect = CGRect(origin: .zero,size: size)
        let definitions: String,fill: String
        switch paint {
        case .mesh(let mesh):
            let server = try mesh.svgPattern(name: "ellipse",bounds: rect)
            definitions = server.definition; fill = "url(#ellipse)"
        case .gradient(let g):
            let stops = g.sortedStops.map { s in
                "<stop offset=\"\(s.position)\" stop-color=\"rgb(\(s.color.r*255),\(s.color.g*255),\(s.color.b*255))\" stop-opacity=\"\(s.color.a)\"/>"
            }.joined()
            definitions = "<radialGradient id=\"ellipse\" cx=\"0\" cy=\"0\" r=\"1\" gradientTransform=\"\(g.radial!.svgMatrix(in: size))\" color-interpolation=\"sRGB\">\(stops)</radialGradient>"
            fill = "url(#ellipse)"
        default: throw MeshFill.ValidationError.invalidData
        }
        // Outer SVG has no intrinsic aspect ratio: CSS's default image size is
        // the background area. The inner viewBox scales both axes explicitly.
        return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100%\" height=\"100%\" data-exp-ellipse-v1=\"\(metadata)\"><svg width=\"100%\" height=\"100%\" viewBox=\"0 0 \(size.width) \(size.height)\" preserveAspectRatio=\"none\"><defs>\(definitions)</defs><rect width=\"\(size.width)\" height=\"\(size.height)\" fill=\"\(fill)\"/></svg></svg>"
    }
    func css() throws -> String { "url(\"data:image/svg+xml;base64,\(Data(try svg().utf8).base64EncodedString())\")" }
    static func verified(_ css: String) -> Self? {
        guard css.utf8.count <= 131_072,css.hasPrefix("url("),css.hasSuffix(")") else { return nil }
        let url = css.dropFirst(4).dropLast().trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        let prefix = "data:image/svg+xml;base64,"
        guard url.hasPrefix(prefix),let data = Data(base64Encoded: String(url.dropFirst(prefix.count))),data.count <= 96_000,
              let source = String(data: data,encoding: .utf8),
              let start = source.range(of: "data-exp-ellipse-v1=\""),
              let end = source[start.upperBound...].firstIndex(of: "\""),
              let payload = Data(base64Encoded: String(source[start.upperBound..<end])),payload.count <= 24_000,
              let record = try? JSONDecoder().decode(Self.self,from: payload),
              (try? record.svg()) == source else { return nil }
        return record
    }
}

// MARK: Hand edits of linked colors
//
// A color chosen by hand replaces a link. Color controls also write on a plain
// click (a tap on the opacity slider at 100% writes back the identical color),
// and that is not an edit, so writing the color a stop already has keeps its link.

extension GradientFill {
    mutating func setColor(_ color: RGBAColor, ofStopAt index: Int) {
        guard stops.indices.contains(index), stops[index].color != color else { return }
        stops[index].color = color
        stops[index].colorLink = nil
    }
}

extension MeshFill {
    mutating func setBase(_ color: RGBAColor) {
        guard base != color else { return }
        base = color
        baseLink = nil
    }

    mutating func setColor(_ color: RGBAColor, ofPoint id: UUID) {
        guard let i = points.firstIndex(where: { $0.id == id }), points[i].color != color else { return }
        points[i].color = color
        points[i].colorLink = nil
    }
}
