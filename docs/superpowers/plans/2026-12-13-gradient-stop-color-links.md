# Gradient Stop Color Links Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gradient stops, mesh points and mesh base colors can link to saved solid colors, follow them per mode, and export as references.
**Architecture:** An optional link UUID lives on each stop/point (and mesh base); `color` stays the resolved value. `DesignLanguage.paint(for:in:)` resolves links per mode; every commit refreshes stored colors. Exporters read links to write `var()` / `{color.x}`.
**Tech Stack:** Swift 6.2 / SwiftUI / AppKit; checks in `scripts/DesignTokensCheck.swift` via `scripts/verify_design_tokens.sh`.
**Spec:** `docs/superpowers/specs/2026-12-13-gradient-stop-color-links-design.md`

## Global Constraints
- Old files (no link fields) load unchanged; files with links still draw correctly in older builds (stored `color` is always the resolved value).
- A link only counts if it targets a solid swatch; otherwise the stop keeps its color.
- Hand-editing a linked color unlinks that one stop.
- Both schemes (`EXP [design]`, `EXPThumbnail`) must build; `Paint.swift`/`Document.swift` are shared.

## Review Focus
- Dragging a stop's position or reordering keeps its link (link is on the stop, ids stable) — Task 1 test moves a stop.
- Deleting a linked swatch keeps the last color and clears the link — Task 1 test.
- A linked swatch later changed to a gradient: stop keeps its color — Task 1 test.
- A file saved without link fields reopens identical — Task 1 round-trip test.
- Gradient swatch with linked stops plus a Dark override: override's own links resolve in Dark — Task 1 test.

---

### Task 1: Model — link fields, resolution, refresh, cleanup
**Files:** Modify `EXP [design]/Model/Paint.swift`, `EXP [design]/Model/Document.swift`; Test `scripts/DesignTokensCheck.swift`
**Produces:**
- `GradientStop.colorLink: UUID?`, `MeshPoint.colorLink: UUID?`, `MeshFill.baseLink: UUID?` (encodeIfPresent / decodeIfPresent)
- `Paint.colorLinkIDs: Set<UUID>`; `Paint.resolvingColorLinks(_ color: (UUID) -> RGBAColor?) -> Paint`; `Paint.removingColorLinks(to ids: Set<UUID>) -> Paint`
- `DesignLanguage.linkedColor(_ id: UUID, in modeID: UUID?) -> RGBAColor?` (solid swatches only)
- `DesignLanguage.paint(for:in:)` returns links resolved for that mode
- commit-time refresh inside `syncTokenBindings`: node fill/stroke/padding paints and artboard backgrounds per their mode; saved swatch `value` and `.paint` mode values to their base/mode colors
- `removeAppearanceAsset` / `removeBindingReferences` strip links to deleted ids; `tokenUseCounts()` counts stop links
- [ ] Check "gradient stops and mesh colors link to saved solids": round trip; Dark resolves; edit swatch → stop follows after `applyTokenBindings`; move stop position keeps link; delete swatch keeps color + clears link; target turned gradient → color kept; Dark override stops resolve in Dark; use count includes stop link
- [ ] Run `scripts/verify_design_tokens.sh` → fails to compile (no `colorLink`)
- [ ] Implement; run → all pass

### Task 2: Code view validator
**Files:** Modify `EXP [design]/Color/DesignLanguageCode.swift`; Test same check file
- [ ] Assert a JSON draft whose stop `colorLink` targets a gradient swatch is rejected with "links a gradient stop to a missing or non-solid swatch"; valid links round-trip with no changes
- [ ] Implement in the asset loop (base value + `.paint` mode values)

### Task 3: Exports keep references
**Files:** Modify `EXP [design]/Color/DesignLanguageIO.swift` (`cssGradient`/`css(for:)` gain `reference: (UUID) -> String?`), `Model/Paint.swift` (`MeshFill.cssBackground(..., reference:)`), `Color/DesignLanguageGuide.swift`, `Export/SemanticHTMLExporter.swift`
- [ ] Guide check: gradient swatch with stop linked to "Brand" → `tokens.css` contains `var(--brand) 0%`; tokens.json stop color is `{color.brand}`; a mode where only linked colors change emits no redundant mode line
- [ ] Semantic HTML: layer gradient stop linked → CSS contains `var(--exp-linked-brand, #` 
- [ ] Implement; run checks

### Task 4: Link controls in the paint editor
**Files:** Create `EXP [design]/Color/ColorLinkMenu.swift` (both targets? app only); Modify `Color/PaintEditor.swift`, `Color/MeshPaintControls.swift`, `UI/DLSavedColorEditor.swift` (gradient icon angle fix)
**Interfaces:** `ColorLinkMenu(linkedID: UUID?, onLink: (UUID, RGBAColor) -> Void, onUnlink: () -> Void)` reading saved solids from `PanelHub.shared.activeDocument`
- [ ] Stop color well, mesh point color well, mesh base: menu beside each; hand-edit setter clears the link; VoiceOver label "<Stop 1> color linked to <name>"
- [ ] Build both schemes

### Task 5: Artboard mode picker sizing + visible bezel
**Files:** Modify `UI/DesignLanguageModes.swift` (`DLArtboardModeHeader.width(for:)`, `nameInset` takes language/page), `UI/ArtboardNotesOverlay.swift`, `Canvas/CanvasView.swift`
- [ ] Width = measured mode name + arrow + padding, clamped 44…120; subtle fill + 1px outline from the wall label color; override keeps accent outline
- [ ] Build both schemes; owner checks zoomed in/out

### Task 6: Verify + log
- [ ] `claude-build.sh verify_design_tokens.sh verify_library_token_sync.sh` all 0; no new warnings in touched files; Progress Log entry
