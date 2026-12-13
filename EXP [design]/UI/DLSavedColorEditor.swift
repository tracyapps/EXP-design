import AppKit
import SwiftUI

enum DLSavedColorEditorMode {
    case document, base, override(UUID)
}

/// Both Design Language surfaces use a draft and commit only on Save.
struct DLSavedColorEditor: View {
    @ObservedObject var document: ExpDocument
    let asset: DesignAsset
    let undoManager: UndoManager?
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DesignAsset
    @State private var modeID: UUID?
    @State private var tab: DLTokenEditorTab = .value
    @State private var details: DLTokenDetails

    init(document: ExpDocument, asset: DesignAsset, undoManager: UndoManager?,
         startingIn selection: DLSavedColorEditorMode = .document) {
        self.document = document
        self.asset = asset
        self.undoManager = undoManager
        _draft = State(initialValue: asset)
        _details = State(initialValue: Self.details(for: asset, in: document.model.designLanguage))
        let initialMode: UUID?
        switch selection {
        case .document:
            if asset.value.modeOverrideKind != nil { initialMode = document.model.designLanguage.colorMode()?.id }
            else { initialMode = nil }
        case .base: initialMode = nil
        case .override(let id): initialMode = id
        }
        _modeID = State(initialValue: initialMode)
    }

    private var language: DesignLanguage { document.model.designLanguage }
    private var originalDetails: DLTokenDetails { Self.details(for: asset, in: language) }
    private var changed: Bool { draft != asset || details != originalDetails }

    private static func details(for asset: DesignAsset, in language: DesignLanguage) -> DLTokenDetails {
        DLTokenDetails(name: asset.name, categoryID: language.category(asset.categoryID)?.id,
                       group: asset.group ?? "", notes: asset.notes, deprecated: asset.deprecated)
    }
    private var preview: Paint { language.paint(for: draft, in: modeID) }
    private var showsModes: Bool { draft.value.modeOverrideKind != nil && language.colorModeSet != nil }
    /// Gradient swatches switch per mode exactly like solids, with gradient values.
    private var isGradient: Bool { draft.value.modeOverrideKind == .gradient }

    private var canSave: Bool {
        language.asset(asset.id) == asset && document.model.libraryTokenLink(forAsset: asset.id)?.writable != false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(asset.name.isEmpty ? asset.value.savedPaintEditLabel : "Edit \(asset.name)")
                .font(.headline)
            DLTokenEditorTabs(valueLabel: valueLabel, selection: $tab)
            // Both sections share one space sized to the taller, so switching
            // tabs never moves the buttons under the pointer. The hidden one
            // can't be clicked, focused, or read by VoiceOver.
            ZStack(alignment: .topLeading) {
                DLTokenDetailsFields(details: $details, categories: language.categories) { }
                    .editorSection(visible: tab == .details)
                VStack(alignment: .leading, spacing: 14) { paintFields }
                    .editorSection(visible: tab == .value)
            }
            if !canSave {
                Text("This entry changed or became unavailable. Reopen the editor to edit the current entry.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Reset") {
                    draft = asset
                    details = originalDetails
                }
                    .disabled(!changed)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave || !changed || !details.hasValidCategory(in: language))
            }
        }
        .padding(20)
        .frame(width: 440 * EXPInterfaceAccessibility.shared.textScale)
        .expInterfaceTypeSize()
        .environment(\.patternLibrary, PatternLibrary(
            sources: { document.model.patterns },
            image: { PatternPreviewStore.shared.image(for: $0, document: document) }))
    }

    private var valueLabel: String {
        switch asset.value {
        case .solid: "Color"
        case .gradient, .mesh: "Gradient"
        case .pattern: "Pattern"
        }
    }

    /// "color" or "gradient", for labels that read the same for either kind.
    private var noun: String { isGradient ? "gradient" : "color" }

    @ViewBuilder private var paintFields: some View {
        if showsModes, let set = language.colorModeSet {
            modeTabs(set.modes)
            statusRow(set.modes)
        }
        PaintSwatch(paint: preview).frame(height: 54)
            .accessibilityHidden(true)
        if case .solid = draft.value {
            DLSavedColorMenu(language: language, modeID: modeID, excluding: asset.id,
                             current: preview.representativeColor) { color in
                if let modeID { draft.modeValues[modeID.uuidString] = .color(color) }
                else { draft.value = .solid(color) }
            }
            .disabled(!canSave)
        } else if isGradient {
            DLSavedGradientMenu(language: language, modeID: modeID, excluding: asset.id, current: preview) { paint in
                if let modeID { draft.modeValues[modeID.uuidString] = .paint(paint) }
                else { draft.value = paint }
            }
            .disabled(!canSave)
        }
        if let modeID, showsModes {
            modeEditor(modeID)
                .id(modeID)
        } else if !draft.modeValues.isEmpty, isGradient {
            // Mode values exist, so the base must stay a gradient.
            PaintEditor(paint: $draft.value, supportsOpacity: true, showsDesignLanguageLink: false,
                        editsDraft: true, gradientsOnly: true, fillsWidth: true, collapsesKind: true)
        } else if !draft.modeValues.isEmpty {
            ColorPopover(color: colorBinding(for: nil), supportsOpacity: true, showsDesignLanguageLink: false)
        } else {
            PaintEditor(paint: $draft.value, supportsOpacity: true, showsDesignLanguageLink: false, editsDraft: true,
                        fillsWidth: true, collapsesKind: true)
        }
        if case .solid = draft.value {
            Text("Press Return to apply a typed color code to the preview.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// Every mode at a glance. A dot marks a mode with its own value.
    private func modeTabs(_ modes: [DLMode]) -> some View {
        let base = EXPSegmented<UUID?>.Segment(
            value: nil, label: "Base", help: "The base \(noun), used by every mode without its own")
        let tabs = modes.map { mode in
            EXPSegmented<UUID?>.Segment(
                value: mode.id, label: mode.name,
                badge: draft.modeValues[mode.id.uuidString] == nil ? nil : "overridden")
        }
        return EXPSegmented(selection: $modeID, segments: [base] + tabs, equalWidth: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(isGradient ? "Edit gradient for" : "Edit color for")
    }

    /// Says whether the shown mode follows the base or overrides it, with the
    /// action to clear an override. The button stays put; it is disabled when
    /// there is nothing to clear.
    private func statusRow(_ modes: [DLMode]) -> some View {
        let override = modeID.flatMap { draft.modeValues[$0.uuidString] }
        let modeName = modes.first { $0.id == modeID }?.name ?? ""
        return HStack(spacing: 8) {
            if override != nil {
                Circle().fill(EXPColor.accent).frame(width: 6, height: 6).accessibilityHidden(true)
            }
            Text(statusText(override: override, modeName: modeName, modes: modes))
                .font(.callout)
                .foregroundStyle(override == nil ? EXPColor.textSecondary : EXPColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(isGradient ? "Use Base Gradient" : "Use Base Color") {
                if let modeID { draft.modeValues[modeID.uuidString] = nil }
            }
            .disabled(override == nil || !canSave)
            .help(override == nil ? "This mode already uses the base \(noun)"
                  : "Remove the \(modeName) value so this mode uses the base \(noun)")
        }
        .accessibilityElement(children: .contain)
    }

    private func statusText(override: DLTokenValue?, modeName: String, modes: [DLMode]) -> String {
        guard modeID != nil else {
            let following = modes.filter { draft.modeValues[$0.id.uuidString] == nil }.map(\.name)
            if following.count == modes.count { return "Base \(noun) · every mode uses it" }
            if following.isEmpty { return "Base \(noun) · every mode has its own" }
            let names = ListFormatter.localizedString(byJoining: following)
            return "Base \(noun) · \(names) \(following.count == 1 ? "uses" : "use") it"
        }
        if let alias = override?.aliasTarget {
            return "Linked to \(language.asset(alias)?.name ?? "a missing swatch") in \(modeName)"
        }
        return override == nil ? "Follows the base \(noun)" : "Overridden in \(modeName)"
    }

    /// A linked (aliased) mode shows only its status line; clear it to edit.
    @ViewBuilder private func modeEditor(_ id: UUID) -> some View {
        if draft.modeValues[id.uuidString]?.aliasTarget == nil {
            if isGradient {
                PaintEditor(paint: paintBinding(for: id), supportsOpacity: true, showsDesignLanguageLink: false,
                            editsDraft: true, gradientsOnly: true, fillsWidth: true, collapsesKind: true)
            } else {
                ColorPopover(color: colorBinding(for: id), supportsOpacity: true, showsDesignLanguageLink: false)
            }
        }
    }

    /// A gradient mode value. Writing the base value back unchanged does not
    /// create an override, matching `colorBinding`.
    private func paintBinding(for id: UUID) -> Binding<Paint> {
        Binding(
            get: { language.paint(for: draft, in: id) },
            set: { paint in
                let key = id.uuidString
                guard paint.modeOverrideKind == .gradient else { return }
                // Compare with what this mode shows from the base (links
                // resolved), so an unchanged write never creates an override.
                var baseOnly = draft
                baseOnly.modeValues[key] = nil
                if draft.modeValues[key] != nil || paint != language.paint(for: baseOnly, in: id) {
                    draft.modeValues[key] = .paint(paint)
                }
            })
    }

    private func colorBinding(for id: UUID?) -> Binding<RGBAColor> {
        Binding(
            get: { language.paint(for: draft, in: id).representativeColor },
            set: { color in
                if let id {
                    let key = id.uuidString
                    if draft.modeValues[key] != nil || color != draft.representativeColor {
                        draft.modeValues[key] = .color(color)
                    }
                } else {
                    draft.value = .solid(color)
                }
            })
    }

    private func save() {
        guard canSave, changed, details.hasValidCategory(in: language) else { return }
        var model = document.model
        guard let index = model.designLanguage.assets.firstIndex(where: { $0.id == asset.id }) else { return }
        var updated = draft
        updated.name = details.trimmedName
        updated.group = details.trimmedGroup.isEmpty ? nil : details.trimmedGroup
        updated.notes = details.notes
        updated.deprecated = details.deprecated
        updated.categoryID = details.categoryID(in: &model.designLanguage)
        model.designLanguage.assets[index] = updated
        document.setModel(model, undoManager: undoManager, actionName: "Edit Saved Paint")
        dismiss()
    }
}

/// The palette lives inside the editor, where the underlying sheet's dimming
/// cannot change the value being picked. The menu copies a color into the
/// draft; its title names the saved color the draft currently matches, and
/// goes back to "Choose Saved Color" once the draft is edited away from it.
struct DLSavedColorMenu: View {
    let language: DesignLanguage
    let modeID: UUID?
    var excluding: UUID? = nil
    /// The draft's current color, used to name the matching saved color.
    let current: RGBAColor
    /// Compare without alpha when the destination forces an opaque color.
    var opaque = false
    let select: (RGBAColor) -> Void
    /// The last pick wins when several saved colors share one value.
    @State private var chosenID: UUID?

    private typealias Choice = (asset: DesignAsset, color: RGBAColor)

    var body: some View {
        let choices = language.savedColorChoices(in: modeID, excluding: excluding)
        let base = modeID == nil ? [] : language.savedColorChoices(in: nil, excluding: excluding)
        if !choices.isEmpty {
            let match = matching(choices, base)
            Menu {
                items(choices)
                if modeID != nil, zip(choices, base).contains(where: { $0.0.color != $0.1.color }) {
                    Divider()
                    Menu("Base Colors") { items(base) }
                }
            } label: {
                Text(match.map(Self.displayName) ?? "Choose Saved Color")
                    .lineLimit(1).truncationMode(.middle)
            }
            .help(match.map { "Matches \(Self.displayName($0)). Choose another saved color to copy it into this draft." }
                  ?? "Copy a saved color into this draft")
            .accessibilityLabel("Saved color")
            .accessibilityValue(match.map(Self.displayName) ?? "None")
        }
    }

    nonisolated private static func displayName(_ asset: DesignAsset) -> String {
        asset.name.isEmpty ? "Unnamed swatch" : asset.name
    }

    private func key(_ color: RGBAColor) -> String {
        var c = color
        if opaque { c.a = 1 }
        return ColorMath.string(c, .hex)
    }

    /// The saved color the draft matches: the last pick if it still matches,
    /// otherwise the first match by name (this mode's values before base).
    private func matching(_ choices: [Choice], _ base: [Choice]) -> DesignAsset? {
        let target = key(current)
        let sorted = { (list: [Choice]) -> [Choice] in
            list.filter { key($0.color) == target }
                .sorted { $0.asset.name.localizedStandardCompare($1.asset.name) == .orderedAscending }
        }
        let hits = sorted(choices) + sorted(base)
        return (hits.first { $0.asset.id == chosenID } ?? hits.first)?.asset
    }

    private func items(_ choices: [Choice]) -> some View {
        ForEach(choices.sorted { $0.asset.name.localizedStandardCompare($1.asset.name) == .orderedAscending },
                id: \.asset.id) { choice in
            let category = language.categoryLabel(for: choice.asset)
            let name = choice.asset.name.isEmpty ? "Unnamed swatch" : choice.asset.name
            let hex = ColorMath.string(choice.color, .hex)
            let title = [name, category, hex].filter { !$0.isEmpty }.joined(separator: " · ")
            Button {
                chosenID = choice.asset.id
                select(choice.color)
            } label: {
                Label {
                    Text(title)
                } icon: {
                    Image(nsImage: Self.swatchIcon(choice.color)).renderingMode(.original)
                }
            }
        }
    }

    private static func swatchIcon(_ color: RGBAColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let shape = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 3, yRadius: 3)
            PaintRender.nsColor(color).setFill()
            shape.fill()
            NSColor.separatorColor.setStroke()
            shape.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }
}

/// The gradient counterpart of `DLSavedColorMenu`: copies another saved
/// gradient (as it resolves in this mode) into a gradient swatch's draft.
struct DLSavedGradientMenu: View {
    let language: DesignLanguage
    let modeID: UUID?
    var excluding: UUID? = nil
    let current: Paint
    let select: (Paint) -> Void
    @State private var chosenID: UUID?

    private typealias Choice = (asset: DesignAsset, paint: Paint)

    var body: some View {
        let choices: [Choice] = language.assets.compactMap { asset in
            guard asset.id != excluding, asset.value.modeOverrideKind == .gradient else { return nil }
            return (asset, language.paint(for: asset, in: modeID))
        }.sorted { $0.asset.name.localizedStandardCompare($1.asset.name) == .orderedAscending }
        if !choices.isEmpty {
            let hits = choices.filter { $0.paint == current }
            let match = (hits.first { $0.asset.id == chosenID } ?? hits.first)?.asset
            Menu {
                ForEach(choices, id: \.asset.id) { choice in
                    let category = language.categoryLabel(for: choice.asset)
                    let title = [Self.displayName(choice.asset), category].filter { !$0.isEmpty }.joined(separator: " · ")
                    Button {
                        chosenID = choice.asset.id
                        select(choice.paint)
                    } label: {
                        Label {
                            Text(title)
                        } icon: {
                            Image(nsImage: Self.swatchIcon(choice.paint)).renderingMode(.original)
                        }
                    }
                }
            } label: {
                Text(match.map(Self.displayName) ?? "Choose Saved Gradient")
                    .lineLimit(1).truncationMode(.middle)
            }
            .help(match.map { "Matches \(Self.displayName($0)). Choose another saved gradient to copy it into this draft." }
                  ?? "Copy a saved gradient into this draft")
            .accessibilityLabel("Saved gradient")
            .accessibilityValue(match.map(Self.displayName) ?? "None")
        }
    }

    nonisolated private static func displayName(_ asset: DesignAsset) -> String {
        asset.name.isEmpty ? "Unnamed swatch" : asset.name
    }

    private static func swatchIcon(_ paint: Paint) -> NSImage {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let shape = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 3, yRadius: 3)
            if let gradient = paint.gradientValue {
                let stops = gradient.sortedStops
                var locations = stops.map { CGFloat($0.position) }
                if let fill = NSGradient(colors: stops.map { PaintRender.nsColor($0.color) },
                                         atLocations: &locations, colorSpace: .sRGB) {
                    // EXP angles are y-down (0° points right); AppKit's are y-up.
                    if gradient.kind == .radial { fill.draw(in: shape, relativeCenterPosition: .zero) }
                    else { fill.draw(in: shape, angle: CGFloat(-gradient.angle)) }
                }
            } else {
                PaintRender.nsColor(paint.representativeColor).setFill()
                shape.fill()
            }
            NSColor.separatorColor.setStroke()
            shape.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }
}

extension Paint {
    var savedPaintEditLabel: String {
        switch self {
        case .solid: return "Edit Color…"
        case .gradient, .mesh: return "Edit Gradient…"
        case .pattern: return "Edit Pattern…"
        }
    }
}

private extension View {
    /// One of the editor's two sections, stacked in the same space: the hidden
    /// one keeps its size but can't be clicked, focused, or read aloud.
    func editorSection(visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .disabled(!visible)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}
