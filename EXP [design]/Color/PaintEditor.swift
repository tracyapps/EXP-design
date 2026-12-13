//
//  PaintEditor.swift
//  EXP [design]
//
//  The fill editor: a swatch (`PaintWell`) that opens a popover for editing a
//  `Paint` — Solid / Linear / Radial. Solid reuses `ColorPopover`; gradients get
//  a stop bar (click to add, drag to move, select to recolor, delete) plus an
//  angle control for linear.
//

import SwiftUI
import AppKit

// MARK: - Swatch button

struct PaintWell: View {
    let label: String
    @Binding var paint: Paint
    var supportsOpacity: Bool = true
    var supportsMesh: Bool = true
    /// The owning object's size lets an angle edit preserve the physical length
    /// of an explicitly placed gradient line on non-square objects.
    var gradientSize: CGSize? = nil
    var patternBounds: CGRect? = nil
    /// Shared with the canvas when this PaintWell edits the selected object.
    var selectedGradientStopID: Binding<UUID?>? = nil

    @State private var showing = false

    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.callout)
            Spacer(minLength: 8)
            Button {
                showing.toggle()
                if PanelHub.shared.activeApp?.testingMode == true {
                    DiagnosticLog.shared.log("[EXP input] paint well activated time=\(NSApp.currentEvent?.timestamp ?? 0) showing=\(showing)")
                }
            } label: {
                PaintSwatch(paint: paint).frame(width: 40, height: 18)
            }
            .buttonStyle(.plain)
            .help("Edit \(label.lowercased())")
            .accessibilityLabel(label.isEmpty ? "Edit paint" : "Edit \(label.lowercased())")
            .background(PersistentPaintPopover(isPresented: $showing) {
                VStack(alignment: .trailing,spacing: 8) {
                    PaintEditor(paint: $paint, supportsOpacity: supportsOpacity,supportsMesh: supportsMesh,
                                gradientSize: gradientSize,patternBounds: patternBounds,selectedGradientStopID: selectedGradientStopID)
                    Button("Done") { showing = false }.keyboardShortcut(.cancelAction)
                }
                .padding(16)
                .expPaintWindowLevel()
            })
        }
    }
}

/// Renders pattern tiles small, for chrome that shows a `Paint` without owning a
/// document — swatches above all (FEAT-065a).
///
/// Injected through the SwiftUI environment rather than threaded as a parameter:
/// `PaintSwatch(paint:)` has eight call sites across the design-language panel,
/// its settings, its transfer sheet and the paint editor, and most sit inside
/// views that have no business knowing about a document. A default that resolves
/// nothing means a swatch with no provider still paints the fallback colour
/// instead of breaking.
@MainActor
final class PatternPreviewStore {
    /// Shared. Safe because pattern ids are freshly minted UUIDs, so two open
    /// documents cannot collide on one, and every entry re-checks the generation
    /// it was built at.
    static let shared = PatternPreviewStore()

    private var images: [UUID: (generation: Int, image: CGImage)] = [:]
    /// Longest edge of a preview tile, in pixels. Small on purpose: this is a
    /// swatch, and rasterising is cheap enough at this size that a cache miss
    /// during a drag (when `resolveGeneration` bumps every tick) does not matter.
    private let previewPixels: CGFloat = 96

    func image(for ref: PatternRef, document: ExpDocument) -> CGImage? {
        let generation = document.resolveGeneration
        if let hit = images[ref.patternID], hit.generation == generation { return hit.image }
        guard let source = document.model.pattern(for: ref.patternID) else { return nil }
        // FEAT-064. An objectBoundingBox tile has no single size — it is a
        // fraction of whatever shape fills with it. A swatch has no shape, so it
        // renders against a NOMINAL one (square, preview-sized): the motif shows
        // at a plausible scale instead of rasterising at the raw fraction (a
        // 0.25-unit "tile" that would come out a single pixel). The store's key
        // stays the pattern id because the nominal shape is constant.
        var rasterSource = source
        if source.units == .objectBoundingBox {
            let nominal = CGSize(width: 96, height: 96)
            rasterSource.tileSize = CGSize(width: max(1, source.tileSize.width * nominal.width),
                                           height: max(1, source.tileSize.height * nominal.height))
        }
        let longest = max(rasterSource.tileSize.width, rasterSource.tileSize.height)
        guard longest > 0 else { return nil }
        // The SAME rasteriser the canvas and every export path uses, so a swatch
        // can never show something the artwork does not.
        guard let image = ExportRenderView.patternTile(rasterSource, document: document.model,
                                                       scale: max(0.02, previewPixels / longest))
        else { return nil }
        images[ref.patternID] = (generation, image)
        return image
    }
}

/// The document's pattern tiles, for chrome that shows or CHOOSES a pattern
/// without owning a document.
///
/// Carries the list as well as the preview image because FEAT-065b needs both:
/// the paint editor has to offer every available pattern, not just render the one
/// already applied.
struct PatternLibrary {
    var sources: () -> [PatternSource]
    var image: (PatternRef) -> CGImage?
    var create: (@MainActor () -> UUID?)? = nil
    var edit: (@MainActor (UUID) -> Void)? = nil

    static let empty = PatternLibrary(sources: { [] }, image: { _ in nil })
}

private struct PatternLibraryKey: EnvironmentKey {
    static let defaultValue = PatternLibrary.empty
}

extension EnvironmentValues {
    var patternLibrary: PatternLibrary {
        get { self[PatternLibraryKey.self] }
        set { self[PatternLibraryKey.self] = newValue }
    }
}

extension View {
    /// Provide the pattern library — previews and the list — below this point.
    func expPatternPreviews(_ document: ExpDocument) -> some View {
        modifier(EXPPatternLibraryProvider(document: document))
    }
}

private struct EXPPatternLibraryProvider: ViewModifier {
    @ObservedObject var document: ExpDocument
    @Environment(\.undoManager) private var undoManager
    @State private var paintBaseline: Document?
    @State private var paintChanged = false
    func body(content: Content) -> some View {
        content.environment(\.paintEditSession,PaintEditSession(gesture: { active in
            if active {
                if paintBaseline == nil { paintBaseline = document.model; paintChanged = false }
            } else if let baseline = paintBaseline {
                paintBaseline = nil
                if paintChanged { document.registerUndo(restoring: baseline,undoManager: undoManager,actionName: "Edit Paint") }
                paintChanged = false
            }
        },update: { work in
            let grouped = paintBaseline != nil
            if grouped { undoManager?.disableUndoRegistration() }
            work()
            if grouped { undoManager?.enableUndoRegistration(); paintChanged = true }
        }))
        .environment(\.patternLibrary, PatternLibrary(
            sources: { document.model.patterns },
            image: { PatternPreviewStore.shared.image(for: $0, document: document) },
            create: { PatternAuthoring.create(document: document, undoManager: undoManager) },
            edit: { SourceEditorWindowManager.shared.open(patternID: $0, document: document, undoManager: undoManager) }))
    }
}

struct PaintSwatch: View {
    let paint: Paint
    @Environment(\.patternLibrary) private var patternLibrary

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: EXPMetric.radiusRow, style: .continuous)
        ZStack {
            Checkerboard().clipShape(shape)
            switch paint {
            case .solid(let c):
                shape.fill(c.swiftUI)
            case .mesh(let m):
                Canvas { context,size in
                    if let image = PaintRender.meshPreview(m,size: CGSize(width: size.width * 2,height: size.height * 2)) {
                        context.draw(Image(decorative: image,scale: 1),in: CGRect(origin: .zero,size: size))
                    }
                }.clipShape(shape)
            case .gradient(let g):
                gradientView(g, shape: shape)
            case .pattern(let ref):
                // FEAT-065a. Tile the real artwork so a pattern fill is
                // recognisable at swatch size — this used to paint the flat
                // fallback, which made a pattern indistinguishable from a solid
                // until you opened the paint editor.
                if let tile = patternLibrary.image(ref) {
                    GeometryReader { proxy in
                        // Draw the tile at the swatch's HEIGHT and let it repeat
                        // across the width, so a wide swatch shows the motif
                        // repeating rather than one stretched, unreadable copy.
                        let side = max(1, proxy.size.height * ref.scale)
                        Image(decorative: tile, scale: max(0.01, CGFloat(tile.height) / side))
                            .resizable(resizingMode: .tile)
                    }
                    .clipShape(shape)
                    .accessibilityLabel("Pattern fill")
                } else {
                    // No resolver, or a reference with no tile behind it: the
                    // declared fallback, which is what every renderer paints for
                    // that case too.
                    shape.fill(ref.fallback.swiftUI)
                }
            }
        }
        .overlay(shape.strokeBorder(EXPColor.borderSoft))
        .contentShape(shape)
    }

    @ViewBuilder private func gradientView(_ g: GradientFill,
                                           shape: RoundedRectangle) -> some View {
        let stops = g.sortedStops.map { Gradient.Stop(color: $0.color.swiftUI, location: $0.position) }
        switch g.kind {
        case .linear:
            let a = g.angle * .pi / 180
            shape.fill(LinearGradient(
                stops: stops,
                startPoint: UnitPoint(x: 0.5 - cos(a) / 2, y: 0.5 - sin(a) / 2),
                endPoint: UnitPoint(x: 0.5 + cos(a) / 2, y: 0.5 + sin(a) / 2)))
        case .radial:
            Canvas { context,size in
                let width = max(1,Int(min(256,size.width*2))),height = max(1,Int(min(256,size.height*2)))
                if let space = CGColorSpace(name: CGColorSpace.sRGB),
                   let bitmap = CGContext(data: nil,width: width,height: height,bitsPerComponent: 8,bytesPerRow: 0,space: space,bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                    bitmap.translateBy(x: 0,y: CGFloat(height)); bitmap.scaleBy(x: CGFloat(width)/max(1,size.width),y: -CGFloat(height)/max(1,size.height))
                    PaintRender.fillRect(.gradient(g),rect: CGRect(origin: .zero,size: size),in: bitmap)
                    if let image = bitmap.makeImage() { context.draw(Image(decorative: image,scale: 1),in: CGRect(origin: .zero,size: size)) }
                }
            }.clipShape(shape)
        }
    }
}

// MARK: - Editor

private struct PaintEditSession {
    var gesture: (Bool) -> Void = { _ in }
    var update: (() -> Void) -> Void = { $0() }
}
private struct PaintEditSessionKey: EnvironmentKey { static let defaultValue = PaintEditSession() }
private extension EnvironmentValues {
    var paintEditSession: PaintEditSession {
        get { self[PaintEditSessionKey.self] }
        set { self[PaintEditSessionKey.self] = newValue }
    }
}

struct PaintEditor: View {
    @Binding var paint: Paint
    var supportsOpacity: Bool
    var supportsMesh: Bool = true
    var gradientSize: CGSize? = nil
    var patternBounds: CGRect? = nil
    var selectedGradientStopID: Binding<UUID?>? = nil
    var showsDesignLanguageLink = true
    var editsDraft = false
    /// Offer only Linear, Radial and Mesh — for a gradient swatch's mode values,
    /// which must stay gradients so every mode can switch.
    var gradientsOnly = false
    /// Stretch to the container instead of sizing to the type control (dialogs).
    var fillsWidth = false
    /// Show the type as "Linear · Change type…" until asked (saved-swatch editor,
    /// where changing a swatch's whole kind is rare). The Inspector shows it inline.
    var collapsesKind = false

    @State private var showingKinds = false
    @State private var localSelectedStopID: UUID?
    @Environment(\.paintEditSession) private var inheritedPaintSession
    private var paintSession: PaintEditSession {
        editsDraft ? PaintEditSession() : inheritedPaintSession
    }
    @Environment(\.patternLibrary) private var patternLibrary

    /// FEAT-065b. True once Pattern is chosen but no tile has been picked yet.
    ///
    /// Choosing the mode must NOT change the paint on its own: a `PatternRef`
    /// needs a real tile to point at, and minting a dangling one would show the
    /// user a broken fill they never asked for. So the segment selects, the picker
    /// appears, and the fill changes when a tile is actually chosen.
    @State private var choosingPattern = false

    private enum Mode: Int,CaseIterable {
        case solid, linear, radial, mesh, pattern
        var title: String { switch self { case .solid: "Solid"; case .linear: "Linear"; case .radial: "Radial"; case .mesh: "Mesh"; case .pattern: "Pattern" } }
        var icon: String { switch self { case .solid: "square.fill"; case .linear: "rectangle.lefthalf.inset.filled"; case .radial: "circle.dotted.circle.fill"; case .mesh: "circle.hexagongrid.fill"; case .pattern: "square.grid.3x3.fill" } }
    }
    private var modes: [Mode] {
        Mode.allCases.filter {
            ($0 != .mesh || supportsMesh || paint.isMesh) && (!gradientsOnly || ($0 != .solid && $0 != .pattern))
        }
    }
    private var showModeText: Bool { EXPInterfaceAccessibility.shared.showToolbarLabels }
    private var editorWidth: CGFloat {
        let font = NSFont.systemFont(ofSize: EXPType.small)
        let widest = modes.map { mode in
            CGFloat(11 + 32) + (showModeText ? 6 + (mode.title as NSString).size(withAttributes: [.font: font]).width : 0)
        }.max() ?? 0
        let navigation = widest * CGFloat(modes.count) + CGFloat(4 + (modes.count-1)*2) + 24
        return max(300 * EXPInterfaceAccessibility.shared.textScale,navigation)
    }
    private var mode: Mode {
        if choosingPattern, !paint.isPattern { return .pattern }
        switch paint {
        case .solid: return .solid
        case .gradient(let g): return g.kind == .linear ? .linear : .radial
        case .mesh: return .mesh
        case .pattern: return .pattern
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            if collapsesKind && !showingKinds && !choosingPattern {
                HStack(spacing: 6) {
                    Label(mode.title, systemImage: mode.icon)
                        .font(.callout)
                        .foregroundStyle(EXPColor.textSecondary)
                        .accessibilityLabel("\(mode.title) fill")
                    Button("Change type…") { showingKinds = true }
                        .buttonStyle(.borderless)
                        .font(.callout)
                        .accessibilityLabel("Change fill type")
                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 8) {
                    EXPSegmented(selection: modeBinding,segments: modes.map {
                        .init(value: $0,label: showModeText ? $0.title : nil,icon: $0.icon,
                              accessibilityLabel: "\($0.title) fill",help: "\($0.title) fill")
                    },equalWidth: true)
                    if collapsesKind {
                        Button("Done") { showingKinds = false }
                            .buttonStyle(.borderless)
                            .font(.callout)
                            .accessibilityLabel("Done changing fill type")
                    }
                }
                .padding(.horizontal, 4)
            }

            switch mode {
            case .solid:
                ColorPopover(color: solidBinding, supportsOpacity: supportsOpacity, showsDesignLanguageLink: showsDesignLanguageLink)
            case .linear, .radial:
                gradientEditor
            case .mesh:
                MeshPaintControls(mesh: Binding(get: { paint.meshValue ?? MeshFill(base: .white) },set: { next in guard next != paint.meshValue,(try? next.validate()) != nil else { return }; paintSession.update { paint = .mesh(next) } }),selection: activeSelectedStopID,supportsOpacity: supportsOpacity,gesture: paintSession.gesture,showsDesignLanguageLink: showsDesignLanguageLink)
            case .pattern:
                patternEditor
            }
        }
        .frame(width: fillsWidth ? nil : editorWidth)
        .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        .onDisappear { paintSession.gesture(false) }
        .onAppear { validateSelectedStop() }
        .onChange(of: paint) { _, _ in validateSelectedStop() }
    }

    // MARK: Solid

    private var solidBinding: Binding<RGBAColor> {
        Binding(get: { paint.representativeColor },
                set: { paint = .solid($0) })
    }

    // MARK: Gradient

    @ViewBuilder
    private var gradientEditor: some View {
        GradientBar(gradient: gradientBinding, selectedID: stopSelection)
            .frame(height: 26)
        HStack {
            Picker("Gradient stop", selection: stopSelection) {
                ForEach(Array(gradientBinding.wrappedValue.sortedStops.enumerated()), id: \.element.id) { index, stop in
                    Text("Stop \(index + 1) · \(stop.position.formatted(.percent.precision(.fractionLength(0))))")
                        .tag(Optional(stop.id))
                }
            }
            Button("Add Gradient Stop", systemImage: "plus", action: addGradientStop)
                .labelStyle(.iconOnly)
                .help("Add a stop in the widest gap")
        }

        // Selected-stop controls
        if let id = stopSelection.wrappedValue,
           let idx = gradientBinding.wrappedValue.stops.firstIndex(where: { $0.id == id }) {
            HStack(spacing: 8) {
                ColorWell(label: "Color", color: stopColorBinding(idx), supportsOpacity: supportsOpacity, showsDesignLanguageLink: showsDesignLanguageLink)
                ColorLinkMenu(label: stopLabel(id), linkedID: gradientBinding.wrappedValue.stops[safe: idx]?.colorLink,
                              link: { linkID, color in
                                  var g = gradientBinding.wrappedValue
                                  guard g.stops.indices.contains(idx) else { return }
                                  g.stops[idx].colorLink = linkID
                                  g.stops[idx].color = color
                                  gradientBinding.wrappedValue = g
                              },
                              unlink: {
                                  var g = gradientBinding.wrappedValue
                                  guard g.stops.indices.contains(idx) else { return }
                                  g.stops[idx].colorLink = nil
                                  gradientBinding.wrappedValue = g
                              })
                Button {
                    deleteStop(id)
                } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .disabled(gradientBinding.wrappedValue.stops.count <= 2)
                    .help("Delete stop")
                    .accessibilityLabel("Delete gradient stop")
            }
            HStack(spacing: 6) {
                Text("Pos").foregroundStyle(EXPColor.textSecondary).font(.callout)
                TextField("Gradient stop position, percent", value: stopPositionBinding(idx), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.exp).frame(width: 52).multilineTextAlignment(.trailing)
                    .numericStepping(stopPositionBinding(idx), min: 0, max: 100)
                Text("%").foregroundStyle(EXPColor.textSecondary)
                Spacer()
            }
        }

        if mode == .radial { radialControls }

        if mode == .linear {
            HStack(spacing: 6) {
                Text("Angle").foregroundStyle(EXPColor.textSecondary).font(.callout)
                Slider(value: angleBinding, in: 0...360)
                    .accessibilityLabel("Gradient angle")
                TextField("Gradient angle, degrees", value: angleBinding, format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.exp).frame(width: 48).multilineTextAlignment(.trailing)
                    // No min/max on purpose: clamping would stop the arrows dead at
                    // 0 and 360. Unclamped, stepping past either end falls through
                    // to the wrapping setter below and comes out the other side.
                    .numericStepping(angleBinding)
                Text("°").foregroundStyle(EXPColor.textSecondary)
            }
        }
    }

    private var radialControls: some View {
        VStack(spacing: 6) {
            radialField("Center X",key: \.center.x)
            radialField("Center Y",key: \.center.y)
            radialField("Radius X",key: \.radius.width)
            radialField("Radius Y",key: \.radius.height)
            radialAngleField
        }
    }
    private var radialAngleField: some View {
        let binding = Binding<Double>(get: {
            gradientBinding.wrappedValue.radial?.angle ?? 0
        },set: { value in
            guard value.isFinite else { return }
            var gradient = gradientBinding.wrappedValue
            var radial = gradient.radialGeometry(in: CGRect(origin: .zero,size: gradientSize ?? CGSize(width: 100,height: 100)))
            radial.angle = RadialGradientGeometry.wrappedAngle(value)
            if gradient.radial != radial { gradient.radial = radial; gradientBinding.wrappedValue = gradient }
        })
        return HStack {
            Text("Angle").font(.callout).foregroundStyle(EXPColor.textSecondary)
            Spacer()
            TextField("Radial ellipse angle, degrees",value: binding,format: .number.precision(.fractionLength(0...2)))
                .textFieldStyle(.exp).frame(width: 80).numericStepping(binding,step: 1)
                .accessibilityLabel("Radial ellipse angle, degrees")
            Text("°")
        }
    }
    private func radialField(_ title: String,key: WritableKeyPath<RadialGradientGeometry,CGFloat>) -> some View {
        let binding = Binding<Double>(get: {
            Double(gradientBinding.wrappedValue.radialGeometry(in: CGRect(origin: .zero,size: gradientSize ?? CGSize(width: 100,height: 100)))[keyPath: key])*100
        },set: { value in
            guard value.isFinite else { return }
            var gradient = gradientBinding.wrappedValue
            var radial = gradient.radialGeometry(in: CGRect(origin: .zero,size: gradientSize ?? CGSize(width: 100,height: 100)))
            let radius = key == \.radius.width || key == \.radius.height
            radial[keyPath: key] = radius ? min(1_000_000,max(0.005,value/100)) : min(3,max(-2,value/100))
            if radial.isValid,gradient.radial != radial { gradient.radial = radial; gradientBinding.wrappedValue = gradient }
        })
        return HStack {
            Text(title).font(.callout).foregroundStyle(EXPColor.textSecondary)
            Spacer()
            TextField("Radial \(title), percent",value: binding,format: .number.precision(.fractionLength(0...2)))
                .textFieldStyle(.exp).frame(width: 80).numericStepping(binding,step: 1)
            Text("%")
        }
    }

    private var gradientBinding: Binding<GradientFill> {
        Binding(
            get: { paint.gradientValue ?? GradientFill() },
            set: { paint = .gradient($0) }
        )
    }

    /// The stop the gradient controls show. `validateSelectedStop` repairs the
    /// stored selection only after a render, so without this the Picker draws
    /// once with no matching tag (Xcode: 'the selection "nil" is invalid') every
    /// time a gradient editor is created or its paint changes.
    private var stopSelection: Binding<UUID?> {
        Binding(
            get: {
                let stops = gradientBinding.wrappedValue.sortedStops
                let id = activeSelectedStopID.wrappedValue
                return stops.contains { $0.id == id } ? id : stops.first?.id
            },
            set: { activeSelectedStopID.wrappedValue = $0 })
    }

    private var activeSelectedStopID: Binding<UUID?> {
        Binding(
            get: { selectedGradientStopID?.wrappedValue ?? localSelectedStopID },
            set: { value in
                if let selectedGradientStopID {
                    selectedGradientStopID.wrappedValue = value
                } else {
                    localSelectedStopID = value
                }
            }
        )
    }

    private func validateSelectedStop() {
        if let mesh = paint.meshValue {
            if !mesh.points.contains(where: { $0.id == activeSelectedStopID.wrappedValue }) {
                activeSelectedStopID.wrappedValue = mesh.points.first?.id
            }
            return
        }
        guard case .gradient(let gradient) = paint else {
            activeSelectedStopID.wrappedValue = nil
            return
        }
        let selection = activeSelectedStopID.wrappedValue
        if selection == nil || !gradient.stops.contains(where: { $0.id == selection }) {
            activeSelectedStopID.wrappedValue = gradient.sortedStops.first?.id
        }
    }

    private func stopColorBinding(_ i: Int) -> Binding<RGBAColor> {
        Binding(
            get: { gradientBinding.wrappedValue.stops[safe: i]?.color ?? .white },
            set: { c in var g = gradientBinding.wrappedValue
                // A real color change replaces the link; an unchanged write keeps it.
                g.setColor(c, ofStopAt: i)
                if g != gradientBinding.wrappedValue { gradientBinding.wrappedValue = g } }
        )
    }

    /// "Stop 2", numbered in draw order like the stop picker.
    private func stopLabel(_ id: UUID) -> String {
        let n = (gradientBinding.wrappedValue.sortedStops.firstIndex { $0.id == id } ?? 0) + 1
        return "Stop \(n)"
    }
    private func stopPositionBinding(_ i: Int) -> Binding<Double> {
        Binding(
            get: { (gradientBinding.wrappedValue.stops[safe: i]?.position ?? 0) * 100 },
            set: { v in var g = gradientBinding.wrappedValue; guard g.stops.indices.contains(i) else { return }
                g.stops[i].position = min(1, max(0, v / 100)); gradientBinding.wrappedValue = g }
        )
    }
    /// Angle is kept in 0..<360, wrapping rather than clamping, so:
    ///  · typing -45 stores 315 instead of a value the 0...360 slider can't show
    ///  · typing 400 stores 40
    ///  · arrow-stepping down from 0 wraps to 359 instead of stopping
    /// The GETTER wraps too, so a legacy or imported gradient holding a negative
    /// angle displays correctly without rewriting the document to fix it.
    private var angleBinding: Binding<Double> {
        Binding(
            get: {
                let a = gradientBinding.wrappedValue.angle.truncatingRemainder(dividingBy: 360)
                return a < 0 ? a + 360 : a
            },
            set: { v in
                var g = gradientBinding.wrappedValue
                let size = gradientSize ?? CGSize(width: 1, height: 1)
                g = g.settingAngle(v, in: CGRect(origin: .zero, size: size))
                gradientBinding.wrappedValue = g
            }
        )
    }

    private func deleteStop(_ id: UUID) {
        var g = gradientBinding.wrappedValue
        guard g.stops.count > 2 else { return }
        g.stops.removeAll { $0.id == id }
        gradientBinding.wrappedValue = g
        activeSelectedStopID.wrappedValue = g.sortedStops.first?.id
    }

    private func addGradientStop() {
        var gradient = gradientBinding.wrappedValue
        let positions = [0] + gradient.sortedStops.map(\.position) + [1]
        guard let gap = zip(positions, positions.dropFirst()).max(by: {
            $0.1 - $0.0 < $1.1 - $1.0
        }), gap.1 > gap.0 else { return }
        let position = (gap.0 + gap.1) / 2
        let stop = GradientStop(color: gradient.color(at: position), position: position)
        gradient.stops.append(stop)
        gradientBinding.wrappedValue = gradient
        activeSelectedStopID.wrappedValue = stop.id
    }

    // MARK: Mode switching (converts the Paint)

    // MARK: Pattern anchoring (FEAT-064)

    /// Placement belongs to this fill. The shared source owns tile artwork;
    /// explicit placement preserves its physical repeat size during layer resize.
    @ViewBuilder private var anchoringControl: some View {
        if let id = paint.patternValue?.patternID,
           patternLibrary.sources().contains(where: { $0.id == id }) {
            HStack(spacing: 6) {
                Text("Anchor").foregroundStyle(EXPColor.textSecondary).font(.callout)
                Picker("Anchor", selection: anchoringBinding) {
                    Text("Document").tag(PatternAnchor.document)
                    Text("Shape").tag(PatternAnchor.shape)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 220)
                .accessibilityLabel("Pattern anchoring")
                .accessibilityHint("Changes only this fill. Shape anchoring moves the pattern with the layer without stretching its tiles.")
            }
        }
    }

    private var anchoringBinding: Binding<PatternAnchor> {
        Binding(get: {
            guard let ref = paint.patternValue,let source = patternLibrary.sources().first(where: { $0.id == ref.patternID }) else { return .document }
            return ref.anchor(for: source)
        },set: { anchor in
            guard let ref = paint.patternValue,let source = patternLibrary.sources().first(where: { $0.id == ref.patternID }),
                  let next = ref.anchored(anchor,source: source,reference: patternBounds?.size ?? gradientSize,origin: patternBounds?.origin ?? .zero),next != ref else { return }
            paint = .pattern(next)
        })
    }

    // MARK: Pattern (FEAT-065b)

    private let patternGrid = [GridItem(.adaptive(minimum: 46, maximum: 70), spacing: 6)]

    private var patternScalePercent: Binding<Double> {
        Binding(get: { Double(paint.patternValue?.scale ?? 1) * 100 },set: { percent in
            guard percent.isFinite, var ref = paint.patternValue else { return }
            ref.scale = CGFloat(percent / 100)
            guard ref != paint.patternValue else { return }
            paintSession.update { paint = .pattern(ref) }
        })
    }

    @ViewBuilder private var patternEditor: some View {
        let available = patternLibrary.sources()
        VStack(alignment: .leading, spacing: 8) {
            if available.isEmpty {
                // The tab is still here — consistency was the point — but it says
                // why it is empty and how to fill it, rather than showing a dead
                // control that reads as broken.
                Text("No patterns in this document yet.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: patternGrid, spacing: 6) {
                    ForEach(available) { source in
                        let isCurrent = paint.patternValue?.patternID == source.id
                        PaintSwatch(paint: .pattern(source.reference))
                            .frame(height: 34)
                            .overlay(
                                RoundedRectangle(cornerRadius: EXPMetric.radiusRow,
                                                 style: .continuous)
                                    .strokeBorder(EXPColor.accent, lineWidth: isCurrent ? 2 : 0)
                            )
                            .onTapGesture { paint = .pattern(source.reference) }
                            .help(source.name)
                            .accessibilityLabel(source.name)
                            .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
                            .accessibilityHint("Fill with this pattern")
                    }
                }
                if paint.isPattern {
                    HStack {
                        Text("Scale").font(.caption)
                        Spacer(minLength: 4)
                        TextField("Scale",value: patternScalePercent,format: .number.precision(.fractionLength(0...2)))
                            .textFieldStyle(.exp).frame(width: 88)
                            .numericStepping(patternScalePercent,step: 1)
                            .accessibilityLabel("Pattern scale, percent")
                        Text("%").font(.caption)
                    }
                    Slider(value: Binding(get: { min(400,max(1,patternScalePercent.wrappedValue)) },
                                          set: { patternScalePercent.wrappedValue = $0 }),
                           in: 1...400,onEditingChanged: paintSession.gesture)
                        .accessibilityLabel("Pattern scale")
                        .accessibilityValue(Text("\(patternScalePercent.wrappedValue.formatted(.number.precision(.fractionLength(0...2)))) percent"))
                    Text("Scale applies only to this fill. Enter 1–10,000% for an exact size.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false,vertical: true)
                    Button("Edit Pattern…") {
                        if let id = paint.patternValue?.patternID { paintSession.gesture(false); patternLibrary.edit?(id) }
                    }
                    .accessibilityLabel("Edit this pattern's tile")
                    anchoringControl
                    if let ref = paint.patternValue,ref.placement == nil,
                       patternLibrary.sources().first(where: { $0.id == ref.patternID })?.units == .objectBoundingBox {
                        Button("Keep imported tile size fixed") { anchoringBinding.wrappedValue = anchoringBinding.wrappedValue }
                            .disabled(gradientSize == nil)
                            .help("Keeps this imported pattern's current repeat size when the layer is resized.")
                    }
                    Text("Tile artwork edits apply everywhere. Anchoring and scale apply only to this fill.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Choose a pattern to fill with.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Button("New Pattern…") {
                guard let id = patternLibrary.create?(),
                      let pattern = patternLibrary.sources().first(where: { $0.id == id }) else { return }
                paint = .pattern(pattern.reference)
                choosingPattern = false
                paintSession.gesture(false)
                patternLibrary.edit?(id)
            }
            .disabled(patternLibrary.create == nil)
            .accessibilityHint("Creates a blank reusable tile, applies it to this paint and opens its editor.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var modeBinding: Binding<Mode> {
        Binding(
            get: { mode },
            set: { newMode in
                switch newMode {
                case .solid:
                    choosingPattern = false
                    paint = .solid(paint.representativeColor)
                    activeSelectedStopID.wrappedValue = nil
                case .linear, .radial:
                    choosingPattern = false
                    var g = paint.gradientValue ?? seededGradient(from: paint.representativeColor)
                    g.kind = (newMode == .linear) ? .linear : .radial
                    paint = .gradient(g)
                    validateSelectedStop()
                case .mesh:
                    choosingPattern = false
                    paint = .mesh(paint.meshValue ?? MeshFill.seeded(base: paint.representativeColor))
                    activeSelectedStopID.wrappedValue = paint.meshValue?.points.first?.id
                case .pattern:
                    // FEAT-065b. Show the picker; do NOT touch the paint yet. A
                    // `PatternRef` must point at a real tile, so the fill changes
                    // only once one is chosen — and if the user switches back to
                    // Solid without choosing, their original fill is untouched.
                    choosingPattern = true
                }
            }
        )
    }

    private func seededGradient(from c: RGBAColor) -> GradientFill {
        let lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
        let other: RGBAColor = lum > 0.5 ? .black : .white
        return GradientFill(kind: .linear,
                            stops: [GradientStop(color: c, position: 0),
                                    GradientStop(color: other, position: 1)],
                            angle: 90)
    }
}

// MARK: - Gradient stop bar

private struct GradientBar: View {
    @Binding var gradient: GradientFill
    @Binding var selectedID: UUID?
    @State private var dragID: UUID?
    /// Where the grab landed relative to the stop's own position, so a stop being
    /// dragged does not teleport its centre under the cursor on the first tick.
    @State private var grabOffset: Double = 0

    /// Marker diameter. The visual size; the GRAB radius is deliberately larger.
    private static let markerSize: CGFloat = 14
    /// Half of a 24pt target. The marker reads as 14pt but is grabbable at 24pt,
    /// which is what WCAG 2.2 §2.5.8 Target Size (Minimum) asks for and costs
    /// nothing visually. BUG-026.
    private static let grabRadius: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            // Inset the usable track by the marker radius so a stop at position 0
            // or 1 sits FULLY inside the bar.
            //
            // BUG-026 root cause: markers were centred at `position * w` and offset
            // by -7, so the 0.0 and 1.0 stops — which every gradient has by default —
            // hung half outside the bar. `.contentShape(Rectangle())` limits the
            // gesture to the bar's own rect, so that overhanging half was VISIBLE BUT
            // NOT CLICKABLE. Clicking the outer half of an end stop did nothing;
            // clicking slightly inward worked. Exactly the owner's report: "the
            // gradient points seem to need to be active slightly off-centre of the
            // actual circle."
            let r = Self.markerSize / 2
            let track = max(1, w - r * 2)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: EXPMetric.radiusField)
                    .fill(LinearGradient(stops: swiftUIStops, startPoint: .leading, endPoint: .trailing))
                    .background(Checkerboard().clipShape(RoundedRectangle(cornerRadius: EXPMetric.radiusField)))
                    .overlay(RoundedRectangle(cornerRadius: EXPMetric.radiusField).strokeBorder(EXPColor.borderSoft))

                ForEach(gradient.stops) { stop in
                    marker(stop, at: r + CGFloat(stop.position) * track)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let pos = clampD(Double((v.location.x - r) / track))
                        if dragID == nil {
                            // Tolerance in POINTS, converted through the track —
                            // it was a flat 0.05 of the bar's width, so how easy a
                            // stop was to hit changed with the panel width.
                            if let near = nearestStop(to: pos, within: Double(Self.grabRadius / track)) {
                                dragID = near
                                grabOffset = (gradient.stops.first { $0.id == near }?.position ?? pos) - pos
                            } else {
                                dragID = addStop(at: pos)
                                grabOffset = 0
                            }
                            selectedID = dragID
                        }
                        setPosition(dragID!, clampD(pos + grabOffset))
                    }
                    .onEnded { _ in dragID = nil; grabOffset = 0 }
            )
        }
    }

    private func marker(_ stop: GradientStop, at x: CGFloat) -> some View {
        Circle()
            .fill(stop.color.swiftUI)
            .overlay(Circle().strokeBorder(selectedID == stop.id ? EXPColor.accent : .white, lineWidth: 2))
            .frame(width: Self.markerSize, height: Self.markerSize)
            .offset(x: x - Self.markerSize / 2, y: 6)
            .shadow(radius: 1)
    }

    private var swiftUIStops: [Gradient.Stop] {
        gradient.sortedStops.map { Gradient.Stop(color: $0.color.swiftUI, location: $0.position) }
    }

    private func nearestStop(to pos: Double, within tol: Double) -> UUID? {
        guard let nearest = gradient.stops.min(by: { abs($0.position - pos) < abs($1.position - pos) }),
              abs(nearest.position - pos) <= tol else { return nil }
        let selected = gradient.stops.first { $0.id == selectedID }
        return selected?.position == nearest.position ? selected?.id : nearest.id
    }

    @discardableResult
    private func addStop(at pos: Double) -> UUID {
        let color = interpolatedColor(at: pos)
        let stop = GradientStop(color: color, position: pos)
        gradient.stops.append(stop)
        return stop.id
    }

    private func setPosition(_ id: UUID, _ pos: Double) {
        guard let i = gradient.stops.firstIndex(where: { $0.id == id }) else { return }
        gradient.stops[i].position = pos
    }

    private func interpolatedColor(at pos: Double) -> RGBAColor {
        let s = gradient.sortedStops
        guard let first = s.first else { return .white }
        if pos <= first.position { return first.color }
        guard let last = s.last else { return first.color }
        if pos >= last.position { return last.color }
        for i in 1..<s.count where s[i].position >= pos {
            let a = s[i - 1], b = s[i]
            let t = (pos - a.position) / max(0.0001, b.position - a.position)
            return RGBAColor(r: a.color.r + (b.color.r - a.color.r) * t,
                             g: a.color.g + (b.color.g - a.color.g) * t,
                             b: a.color.b + (b.color.b - a.color.b) * t,
                             a: a.color.a + (b.color.a - a.color.a) * t)
        }
        return last.color
    }
}

private func clampD(_ v: Double) -> Double { min(1, max(0, v)) }

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}


/// A paint editor that stays open while the canvas becomes key, so gradient
/// stops, angles and mesh points can be dragged ON THE CANVAS with the editor
/// still showing. SwiftUI's transient popover closes on that first click.
///
/// It is not "stay open forever", though — `PaintPopoverActivity` closes it on a
/// tool change, a selection change, or a click anywhere that is not the editor,
/// its own swatch, or the canvas (BUG, owner 2026-10-29: "it feels broken").
private struct PersistentPaintPopover<Content: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    @ViewBuilder var content: () -> Content
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView,context: Context) {
        context.coordinator.presented = $isPresented
        if isPresented {
            // CRASH FIX (2026-10-29, 3 reports: swift_abortRetainUnowned in
            // KeyViewProxy.nextResponder on a click in a tray window).
            //
            // This used to be `.environment(\.self, context.environment)` — the
            // anchor's WHOLE environment. That includes SwiftUI's private focus
            // plumbing, which belongs to the TRAY's hosting view. Focusable
            // controls inside the popover (EXPSegmented sets focus on click) then
            // registered as the tray window's first responder while living in the
            // popover's hosting view. Close the popover, that hosting view is
            // freed, the tray still points at its focus proxy, and the next click
            // in the tray aborts. Pass ONLY the values the editor reads.
            let env = context.environment
            let root = AnyView(content()
                .environment(\.patternLibrary, env.patternLibrary)
                .environment(\.paintEditSession, env.paintEditSession)
                .environment(\.dynamicTypeSize, env.dynamicTypeSize)
                .environment(\.controlSize, env.controlSize)
                .environment(\.colorScheme, env.colorScheme))
            context.coordinator.show(root,anchor: view)
        } else { context.coordinator.close() }
    }
    static func dismantleNSView(_ nsView: NSView,coordinator: Coordinator) { coordinator.close() }
    final class Coordinator: NSObject,NSPopoverDelegate {
        private var popover: NSPopover?
        private weak var anchorWindow: NSWindow?
        var presented: Binding<Bool>?
        func show(_ root: AnyView,anchor: NSView) {
            if let host = popover?.contentViewController as? NSHostingController<AnyView> {
                host.rootView = root
                return
            }
            guard anchor.window != nil else { return }
            // Same NSPopover ordering path that crashed via SwiftUI's popover
            // bridge (2026-11-03): presenting while a field editor is first
            // responder anywhere in the chain resigns it illegally. End text
            // editing first — see expEndTextEditing.
            expEndTextEditing(anchor: anchor.window)
            let popup = NSPopover(); popup.behavior = .applicationDefined; popup.delegate = self
            let host = NSHostingController(rootView: root); host.sizingOptions = [.preferredContentSize]
            popup.contentViewController = host
            popover = popup
            anchorWindow = anchor.window
            PaintPopoverActivity.shared.open(self, anchor: anchor,
                                             surface: { [weak popup] in popup?.contentViewController?.view.window },
                                             close: { [weak self] in self?.close() })
            popup.show(relativeTo: anchor.bounds,of: anchor,preferredEdge: .minX)
            host.view.window?.level = .floating
            host.view.window?.hidesOnDeactivate = true
            host.view.window?.orderFront(nil)
        }
        func close() {
            // Clear presentation before AppKit animates the close. A document
            // update during editor handoff must not re-present the old palette.
            let popup = popover; popover = nil
            if presented?.wrappedValue == true { presented?.wrappedValue = false }
            PaintPopoverActivity.shared.closed(self)
            PaintPopoverActivity.releaseFocus(popoverWindow: popup?.contentViewController?.view.window,
                                              anchorWindow: anchorWindow)
            popup?.close()
        }
        func popoverWillClose(_ notification: Notification) {
            // Any other close path — release focus while the hosting view is alive.
            PaintPopoverActivity.releaseFocus(popoverWindow: popover?.contentViewController?.view.window,
                                              anchorWindow: anchorWindow)
        }
        func popoverDidClose(_ notification: Notification) {
            popover = nil; PaintPopoverActivity.shared.closed(self)
            if presented?.wrappedValue == true { presented?.wrappedValue = false }
        }
    }
}

/// The ONE paint editor that may be open (panel paint popover or the canvas
/// gradient-stop popover), and the rules for when it closes.
///
/// It stays open for the things it exists for: working INSIDE it, dragging
/// gradient/mesh handles on the canvas, clicking its own swatch (the swatch's
/// toggle decides). It closes when the editing context is gone: a different
/// tool, a different selection (which also covers clicking empty canvas or
/// another element), a click anywhere else in the interface, app deactivation,
/// or another window/sheet taking over.
@MainActor final class PaintPopoverActivity: NSObject {
    static let shared = PaintPopoverActivity()
    private weak var active: AnyObject?
    private var closeActive: (() -> Void)?
    /// The control that opened the editor. A click on it is left to its toggle.
    private weak var anchor: NSView?
    /// The editor's own window, so clicks inside it (and anything it presents) keep it.
    private var surface: (() -> NSWindow?)?
    private var clickMonitor: Any?

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(self,selector: #selector(dismiss),
            name: NSApplication.didResignActiveNotification,object: nil)
    }
    @objc func dismiss() {
        let close = closeActive
        reset()
        close?()
    }
    var isVisible: Bool {
        if let popover = active as? NSPopover { return popover.isShown }
        return active != nil
    }
    func editorWindow(anchoredTo window: NSWindow) -> NSWindow? {
        guard isVisible, anchor?.window === window else { return nil }
        return surface?()
    }
    func open(_ coordinator: AnyObject, anchor: NSView? = nil,
              surface: (() -> NSWindow?)? = nil, close: @escaping () -> Void) {
        if active !== coordinator { closeActive?() }
        active = coordinator; closeActive = close
        self.anchor = anchor; self.surface = surface
        installClickMonitor()
    }
    func closed(_ coordinator: AnyObject) {
        if active === coordinator { reset() }
    }
    /// The active tool or the node selection changed (AppState calls this). The
    /// thing the editor was editing is no longer the thing in front of the user.
    func editingContextChanged() {
        guard active != nil else { return }
        dismiss()
    }

    private func reset() {
        active = nil; closeActive = nil; anchor = nil; surface = nil
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }

    private func installClickMonitor() {
        guard clickMonitor == nil else { return }
        clickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            self?.handleClick(event)
            return event
        }
    }

    private func handleClick(_ event: NSEvent) {
        guard active != nil else { return }
        // The canvas stop popover can be closed by its own Done button without
        // telling us; treat a hidden editor as closed.
        guard isVisible else { reset(); return }
        guard let window = event.window else { return }
        // Inside the editor, or a sub-window it presented (menus, nested popovers).
        if let editor = surface?(), Self.window(window, isWithin: editor) { return }
        // Pop-up menus and field tips sit at menu level; they are transient chrome.
        if window.level.rawValue >= NSWindow.Level.popUpMenu.rawValue { return }
        // The swatch that opened it — its button toggles the editor itself.
        if let anchor, anchor.window === window,
           anchor.convert(anchor.bounds, to: nil).contains(event.locationInWindow) { return }
        // The canvas: gradient stops, angle and mesh handles are edited there. A
        // canvas click that changes the selection or tool closes the editor via
        // `editingContextChanged()`, so clicking empty canvas still closes it.
        var view = window.contentView?.hitTest(event.locationInWindow)
        while let v = view {
            if v is CanvasNSView {
                if PanelHub.shared.activeApp?.testingMode == true {
                    DiagnosticLog.shared.log("[EXP input] paint kept for canvas click time=\(event.timestamp)")
                }
                return
            }
            view = v.superview
        }
        if PanelHub.shared.activeApp?.testingMode == true {
            DiagnosticLog.shared.log("[EXP input] paint dismissed on outside click time=\(event.timestamp)")
        }
        dismiss()
    }

    private static func window(_ window: NSWindow, isWithin editor: NSWindow) -> Bool {
        var w: NSWindow? = window
        while let current = w {
            if current === editor { return true }
            w = current.parent
        }
        return false
    }

    /// Hand first-responder status back BEFORE a popover's hosting view is freed.
    ///
    /// SwiftUI focus proxies hold their hosting view `unowned`. If a window's first
    /// responder is still one of those proxies when the hosting view goes away, the
    /// NEXT first-responder change in that window aborts the app (the 2026-10-28
    /// crashes). Clearing it here, while everything is still alive, is always safe.
    /// The anchor window is only touched when its first responder is a SwiftUI
    /// proxy (not a real NSView such as a text field the user is typing in).
    static func releaseFocus(popoverWindow: NSWindow?, anchorWindow: NSWindow?) {
        if let w = popoverWindow, let fr = w.firstResponder, fr !== w {
            w.makeFirstResponder(nil)
        }
        if let w = anchorWindow, let fr = w.firstResponder, fr !== w, !(fr is NSView) {
            w.makeFirstResponder(nil)
        }
    }
}

/// The link control beside a gradient stop, mesh point or mesh base color: link
/// it to a saved solid (it then follows that color in every mode) or unlink it.
/// Mirrors the Inspector's fill link menu.
struct ColorLinkMenu: View {
    /// What the color belongs to, for VoiceOver and the tooltip ("Stop 1").
    let label: String
    let linkedID: UUID?
    let link: (UUID, RGBAColor) -> Void
    let unlink: () -> Void

    var body: some View {
        let language = PanelHub.shared.activeDocument?.model.designLanguage
        let options = (language?.savedColorChoices(in: nil) ?? [])
            .sorted { $0.asset.name.localizedStandardCompare($1.asset.name) == .orderedAscending }
        let linkedName = linkedID.flatMap { id in options.first { $0.asset.id == id } }
            .map { $0.asset.name.isEmpty ? "Unnamed swatch" : $0.asset.name }
        if linkedID != nil || !options.isEmpty {
            Menu {
                ForEach(options, id: \.asset.id) { option in
                    let name = option.asset.name.isEmpty ? "Unnamed swatch" : option.asset.name
                    Button {
                        link(option.asset.id, option.color)
                    } label: {
                        if option.asset.id == linkedID { Label(name, systemImage: "checkmark") }
                        else { Text(name) }
                    }
                }
                if linkedID != nil {
                    Divider()
                    Button("Unlink \(label) Color", action: unlink)
                }
            } label: {
                if linkedID != nil {
                    Label(linkedName ?? "Missing color", systemImage: linkedName == nil ? "exclamationmark.triangle" : "link")
                        .lineLimit(1)
                } else {
                    Image(systemName: "link")
                }
            }
            .font(.caption)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(linkedID == nil ? "Link \(label) color"
                                : "\(label) color linked to \(linkedName ?? "a missing color")")
            .help(linkedID == nil ? "Link \(label.lowercased()) to a saved color"
                  : "Follows \(linkedName ?? "a missing color") in every color mode. Editing the color unlinks it.")
        }
    }
}
