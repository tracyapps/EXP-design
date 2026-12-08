//
//  EXP__design_App.swift
//  EXP [design]
//
//  Created by tapps on 6/3/26.
//

import SwiftUI
import AppKit

@main
struct EXP__design_App: App {
    init() {
        #if DEBUG
        // Opt-in packaged-runtime receipt; inert in ordinary launches and
        // compiled out of Release. See SanaaRuntimeAppProbe.swift.
        if SanaaRuntimeAppProbe.startIfRequested() { return }
        if SanaaActivityAppProbe.startIfRequested() { return }
        if SanaaPromptAppProbe.startIfRequested() { return }
        if SanaaResponseAppProbe.startIfRequested() { return }
        #endif
        AgentBridgeController.shared.startIfEnabled()
        // Single-letter tool shortcuts, centrally (BUG-028). Installed before any
        // view renders so there is no window in which the old canvas-focus-only
        // behaviour is the one in effect. See `ToolShortcuts` for why this is an
        // event monitor and not menu key equivalents.
        ToolShortcuts.install()
    }

    // Sparkle auto-updates (Phase 20): one UpdaterModel for the app's
    // lifetime drives the "Check for Updates…" item below. See
    // UI/UpdaterController.swift for the canImport guard + consent notes.
    @StateObject private var updaterModel = UpdaterModel()

    var body: some Scene {
        // DocumentGroup gives us New / Open / Save / Duplicate / Rename / Revert
        // and multi-window for free — each window hosts one ExpDocument.
        DocumentGroup(newDocument: { ExpDocument() }) { configuration in
            MainWindow(document: configuration.document, fileURL: configuration.fileURL)
        }
        // A roomier default window so the canvas + both panels have breathing room
        // on first launch (users can resize; this only sets the initial size).
        .defaultSize(width: 1500, height: 950)
        .commands {
            // ⌘G is the system "Find Next" by default, which would eat our Group
            // shortcut before the canvas sees it. Remove the text-find menu (this
            // is a graphics app, not a text editor) so ⌘G / ⇧⌘G dispatch through the
            // responder chain to the focused canvas.
            CommandGroup(replacing: .textEditing) { }

            // APP MENU ▸ Check for Updates… (right under "About EXP [design]").
            // App-chrome action, not a canvas action, so the command-coverage
            // rule's canvas/@objc/context-menu legs don't apply; enablement
            // comes from Sparkle via canCheckForUpdates.
            CommandGroup(after: .appInfo) {
                Button("Check for Updates\u{2026}") { updaterModel.checkForUpdates() }
                    .disabled(!updaterModel.canCheckForUpdates)
            }

            // HELP ▸ Send Feedback (in-app bug / idea reporter).
            CommandGroup(replacing: .help) {
                ARIARolesGuideCommand()
                Divider()
                Button("Send Feedback\u{2026}") { send("sendFeedbackAction:") }
                    .keyboardShortcut("/", modifiers: [.command, .shift])
                Divider()
                // Tester diagnostics (v1.3): the report bundles machine info,
                // document stats, and a geometry audit into one attachable file.
                Button("Save Diagnostic Report\u{2026}") { send("saveDiagnosticReportAction:") }
            }

            // FILE ▸ Export (alongside the DocumentGroup's New/Open/Save/Close).
            CommandGroup(replacing: .importExport) {
                FileCommandItems()
            }

            // EDIT ▸ selection + duplicate (after the standard Cut/Copy/Paste).
            // Cut/Copy/Paste/Delete + Undo/Redo come from the system Edit menu and
            // route to the canvas's standard action methods.
            CommandGroup(after: .pasteboard) {
                EditCommandItems()
            }

            // OBJECT ▸ structure + components + conversion.
            CommandMenu("Object") {
                ObjectCommandItems()
            }

            // TYPE ▸ text styling + outlines.
            CommandMenu("Type") {
                TypeCommandItems()
            }

            // ARRANGE ▸ z-order + align + distribute.
            CommandMenu("Arrange") {
                ArrangeCommandItems()
            }

            CommandMenu("Design Language") {
                DesignLanguageCommandItems()
            }

            // TOOLS ▸ every tool, reachable from the menu bar (BUG-028).
            CommandMenu("Tools") {
                ToolsCommandItems()
            }
        }
        .commands {
            // Keep each CommandsBuilder block within its ten-declaration limit.
            // VIEW ▸ zoom + overlays (added to the system View menu via .toolbar slot).
            CommandGroup(after: .toolbar) {
                ViewCommandItems()
            }

            CommandGroup(replacing: .appSettings) {
                EXPSettingsCommand()
            }

            // WINDOW ▸ appended after the system window list (which shows the
            // document window). Panels section reveals/focuses floating panels
            // (multi-window); dock section toggles the side panels (single-window).
            CommandGroup(after: .windowList) {
                WindowMenuItems()
            }
        }

        Window("Settings", id: SettingsWindow.sceneID) {
            SettingsWindow()
        }
        .defaultSize(width: 1000, height: 700)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        // A single-purpose learning surface rather than a general browser. The
        // guide owns its search/history UI; EXP supplies only a resizable native
        // window and keeps off-site navigation in the user's default browser.
        Window("ARIA Roles Guide", id: ARIARolesGuideWindow.sceneID) {
            ARIARolesGuideWindow()
        }
        .defaultSize(width: 1100, height: 820)
        .windowResizability(.contentMinSize)
    }

    /// Route through the shared dispatcher rather than hitting the responder chain
    /// directly — see `sendCanvasAction` for why the chain alone silently drops
    /// actions when focus is in a panel.
    private func send(_ selectorName: String) {
        sendCanvasAction(selectorName)
    }

}

private struct EXPSettingsCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Settings…") { openWindow(id: SettingsWindow.sceneID) }
            .keyboardShortcut(",", modifiers: .command)
    }
}

private struct ARIARolesGuideCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("ARIA Roles Guide") {
            openWindow(id: ARIARolesGuideWindow.sceneID)
        }
    }
}

private func sendEditorAction(_ selectorName: String) {
    sendCanvasAction(selectorName)
}

private func sendEditorPageTransfer(_ pageID: UUID,
                                    duplicate: Bool,
                                    nodeIDs: Set<UUID>,
                                    artboardIDs: Set<UUID>) {
    sendCanvasAction(duplicate ? "duplicateSelectionToPageAction:" : "moveSelectionToPageAction:",
                     from: CanvasPageTransferRequest(pageID: pageID,
                                                     nodeIDs: nodeIDs,
                                                     artboardIDs: artboardIDs))
}

private func sendEditorComponentCategory(_ role: AriaRole?) {
    let item = NSMenuItem(title: role?.friendlyLabel ?? "Uncategorized",
                          action: nil, keyEquivalent: "")
    item.representedObject = role?.rawValue
    sendCanvasAction("setComponentCategoryAction:", from: item)
}

private func sendEditorPlaceComponent(_ sourceID: UUID) {
    let item = NSMenuItem(title: "Place Component Instance", action: nil, keyEquivalent: "")
    item.representedObject = sourceID.uuidString
    sendCanvasAction("placeComponentAction:", from: item)
}

private func sendEditorTextContentRole(_ role: TextContentRole) {
    let item = NSMenuItem(title: role.friendlyLabel, action: nil, keyEquivalent: "")
    item.representedObject = role.rawValue
    sendCanvasAction("setTextContentRoleAction:", from: item)
}

private struct FileCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu

    var body: some View {
        Button("Place Image…") { sendEditorAction("placeImageAction:") }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            .disabled(menu == nil)
        Button("Export Selected Artboard(s)…") { sendEditorAction("exportSelectedArtboard:") }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(menu?.canExportSelectedArtboards != true)
        Button("Export Handoff Package…") { sendEditorAction("exportHandoffPackage:") }
            .disabled(menu == nil)
        Divider()
        Menu("Import") {
            Button("Adobe XD…") { sendEditorAction("importXDAction:") }
            Button("Figma File…") { sendEditorAction("importFigmaAction:") }
            Button("PDF…") { sendEditorAction("importPDFAction:") }
            Divider()
            Button("HTML/CSS…") { sendEditorAction("importRenderedHTMLAction:") }
            Button("CodePen Export…") { sendEditorAction("importCodePenPackageAction:") }
            Button("Storybook Build…") { sendEditorAction("importStorybookPackageAction:") }
            Divider()
            Button("Show Last Import Report…") { sendEditorAction("showLastImportReportAction:") }
        }
        .disabled(menu == nil)
        Menu("Export") {
            Button("All Artboards…") { sendEditorAction("exportAllArtboards:") }
                .disabled(menu?.canExportAllArtboards != true)
            Button("Semantic HTML…") { sendEditorAction("exportSemanticHTMLAction:") }
            Button("Send Current Artboard to CodePen…") { sendEditorAction("exportCurrentArtboardToCodePen:") }
                .disabled(menu?.canExportSelectedArtboards != true)
        }
        .disabled(menu == nil)
        Menu("Save a Copy") {
            Button("Package…") { sendEditorAction("savePackageCopyAction:") }
            Button("Legacy JSON…") { sendEditorAction("saveLegacyCopyAction:") }
        }
        .disabled(menu == nil)
    }
}

private struct EditCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu

    var body: some View {
        Button("Find in Document…") { sendEditorAction("findInDocumentAction:") }
            .keyboardShortcut("f", modifiers: .command)
            .disabled(menu?.canFindInDocument != true)
        Button("Duplicate") { sendEditorAction("duplicateSelection:") }
            .keyboardShortcut("d", modifiers: .command)
            .disabled(menu?.canDuplicate != true)
        Button("Deselect All") { sendEditorAction("deselectAllAction:") }
            .keyboardShortcut("a", modifiers: [.command, .shift])
            .disabled(menu?.hasAnySelection != true)
        Divider()
        Menu("Move to Page") {
            ForEach(menu?.pageTransferChoices ?? []) { page in
                Button(page.name) {
                    sendEditorPageTransfer(page.id, duplicate: false,
                                           nodeIDs: menu?.selectedNodeIDs ?? [],
                                           artboardIDs: menu?.selectedArtboardIDs ?? [])
                }
            }
        }
        .disabled(menu?.hasAnySelection != true || menu?.pageTransferChoices.isEmpty != false)
        Menu("Duplicate to Page") {
            ForEach(menu?.pageTransferChoices ?? []) { page in
                Button(page.name) {
                    sendEditorPageTransfer(page.id, duplicate: true,
                                           nodeIDs: menu?.selectedNodeIDs ?? [],
                                           artboardIDs: menu?.selectedArtboardIDs ?? [])
                }
            }
        }
        .disabled(menu?.hasAnySelection != true || menu?.pageTransferChoices.isEmpty != false)
        Divider()
        Button("Copy Effects") { sendEditorAction("copyLayerStyle:") }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(menu?.canCopyStyle != true)
        Button("Paste Effects") { sendEditorAction("pasteLayerStyle:") }
            .keyboardShortcut("v", modifiers: [.command, .shift])
            .disabled(menu?.canPasteStyle != true)
        Button("Copy Style") { sendEditorAction("copyPaintStyle:") }
            .keyboardShortcut("c", modifiers: [.command, .option])
            .disabled(menu?.canCopyPaintStyle != true)
        Button("Paste Style") { sendEditorAction("pastePaintStyle:") }
            .keyboardShortcut("v", modifiers: [.command, .option])
            .disabled(menu?.canPastePaintStyle != true)
        Button("Copy Style & Effects") { sendEditorAction("copyFullStyle:") }
            .keyboardShortcut("c", modifiers: [.command, .option, .shift])
            .disabled(menu?.canCopyStyle != true)
        Button("Paste Style & Effects") { sendEditorAction("pasteFullStyle:") }
            .keyboardShortcut("v", modifiers: [.command, .option, .shift])
            .disabled(menu?.canPasteFullStyle != true)
    }
}

private struct ObjectCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu
    @AppStorage(SanaaPreferences.enabled) private var sanaaEnabled = false

    var body: some View {
        Button("Group") { sendEditorAction("groupSelection:") }
            .keyboardShortcut("g", modifiers: .command)
            .disabled(menu?.canGroup != true)
        Button("Ungroup") { sendEditorAction("ungroupSelection:") }
            .keyboardShortcut("g", modifiers: [.command, .shift])
            .disabled(menu?.canUngroup != true)
        Divider()
        Button("Lock") { sendEditorAction("lockSelection:") }
            .keyboardShortcut("l", modifiers: .command)
            .disabled(menu?.hasNodes != true)
        Button("Unlock") { sendEditorAction("unlockSelection:") }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            .disabled(menu?.hasNodes != true)
        Divider()
        Menu("Mask") {
            Button("Mask with Top Shape") { sendEditorAction("maskWithTopShapeAction:") }
                .keyboardShortcut("m", modifiers: [.command, .control])
                .disabled(menu?.canMask != true)
            Button("Release Mask") { sendEditorAction("releaseMaskAction:") }
                .disabled(menu?.canReleaseMask != true)
        }
        Menu("Layout") {
            Button(menu?.autoLayoutTitle ?? "Add Auto Layout") { sendEditorAction("toggleAutoLayoutAction:") }
                .keyboardShortcut("a", modifiers: [.command, .option])
                .disabled(menu?.canAutoLayout != true)
            Button(menu?.autoPaddingTitle ?? "Add Auto Padding") { sendEditorAction("toggleAutoPaddingAction:") }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(menu?.canAutoPadding != true)
            Divider()
            Button("Move Item Forward") { sendEditorAction("nudgeItemForwardAction:") }
                .keyboardShortcut("]", modifiers: [.command, .option])
                .disabled(menu?.canMoveAutoLayoutItem != true)
            Button("Move Item Backward") { sendEditorAction("nudgeItemBackwardAction:") }
                .keyboardShortcut("[", modifiers: [.command, .option])
                .disabled(menu?.canMoveAutoLayoutItem != true)
        }
        Divider()
        Menu("Component") {
            Button("Create Component") { sendEditorAction("createComponentAction:") }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(menu?.canCreateComponent != true)
            Button("New Empty Component") { sendEditorAction("newEmptyComponentAction:") }
                .disabled(menu?.canNewEmptyComponent != true)
            Menu("Place Instance") {
                if let choices = menu?.componentPlacementChoices, !choices.isEmpty {
                    ForEach(choices) { choice in
                        Button(choice.name) { sendEditorPlaceComponent(choice.id) }
                    }
                } else {
                    Button("No compatible components") {}
                        .disabled(true)
                }
            }
            .disabled(menu?.componentPlacementChoices.isEmpty != false)
            Button("Edit Component") { sendEditorAction("editComponentAction:") }
                .disabled(menu?.canEditComponent != true)
            Button("Duplicate Component") { sendEditorAction("duplicateComponentSourceAction:") }
                .disabled(menu?.canDuplicateComponent != true)
            Button("Detach Component") { sendEditorAction("detachComponentAction:") }
                .disabled(menu?.canDetachComponent != true)
            Button(menu?.deleteComponentTitle ?? "Delete Component", role: .destructive) {
                sendEditorAction("deleteComponentSourceAction:")
            }
            .disabled(menu?.canDeleteComponent != true)
            Divider()
            Button(menu?.addComponentStateTitle ?? "Add Component State") {
                sendEditorAction("addComponentStateAction:")
            }
            .keyboardShortcut("n", modifiers: [.command, .control])
            .disabled(menu?.canAddComponentState != true)
            Button("Previous Component State") { sendEditorAction("previousComponentStateAction:") }
                .keyboardShortcut("[", modifiers: [.command, .control])
                .disabled(menu?.canCycleComponentState != true)
            Button("Next Component State") { sendEditorAction("nextComponentStateAction:") }
                .keyboardShortcut("]", modifiers: [.command, .control])
                .disabled(menu?.canCycleComponentState != true)
            Divider()
            Menu("Set Category") {
                Button("Uncategorized") { sendEditorComponentCategory(nil) }
                ForEach(AriaRole.grouped(), id: \.category) { group in
                    Section(group.category.label) {
                        ForEach(group.roles, id: \.self) { role in
                            Button(role.friendlyLabel) { sendEditorComponentCategory(role) }
                        }
                    }
                }
            }
            .keyboardShortcut("k", modifiers: [.command, .shift])
            .disabled(menu?.canSetComponentCategory != true)
            Button("Relationships…") { sendEditorAction("showRelationshipsAction:") }
                .disabled(menu?.canEditRelationships != true)
        }
        Divider()
        Menu("Pattern") {
            Button("New Empty Pattern…") { sendEditorAction("newEmptyPatternAction:") }
                .disabled(menu == nil)
            Button("Create Pattern") { sendEditorAction("createPatternAction:") }
                .disabled(menu?.canCreateComponent != true)
            Button("Pattern Scale…") { sendEditorAction("setPatternScaleAction:") }
                .disabled(menu?.canSetPatternScale != true)
            Menu("Pattern Anchoring") {
                Button("Document") { sendEditorAction("setPatternUnitsDocumentAction:") }
                Button("Shape — Fixed Tile Size") { sendEditorAction("setPatternUnitsShapeAction:") }
            }.disabled(menu?.canSetPatternScale != true)
            Button("Edit Pattern…") { sendEditorAction("editPatternAction:") }
                .disabled(menu?.canEditPattern != true)
            Button("Duplicate Pattern") { sendEditorAction("duplicatePatternAction:") }
                .disabled(menu?.canActOnPattern != true)
            Button(menu?.deletePatternTitle ?? "Delete Pattern", role: .destructive) {
                sendEditorAction("deletePatternAction:")
            }
            .disabled(menu?.canActOnPattern != true)
        }
        Button("Fit Source to Artwork") { sendEditorAction("fitSourceToArtworkAction:") }
            .disabled(menu?.canFitSourceBounds != true)
        Menu("Fill and Effects") {
            Button("Duplicate Effect") { sendEditorAction("duplicateSelectedEffectAction:") }
                .disabled(menu?.canDuplicateEffect != true)
            Menu("Mesh Fill") {
                Button("Use Mesh Fill") { sendEditorAction("applyMeshFillAction:") }.disabled(menu?.canUseMesh != true)
                Button("Add Color Point") { sendEditorAction("addMeshPointAction:") }.disabled(menu?.canAddMeshPoint != true)
                Button("Remove Color Point") { sendEditorAction("removeMeshPointAction:") }.disabled(menu?.canRemoveMeshPoint != true)
                Button("Move Point Back") { sendEditorAction("meshPointBackAction:") }.disabled(menu?.canMeshBack != true)
                Button("Move Point Front") { sendEditorAction("meshPointFrontAction:") }.disabled(menu?.canMeshFront != true)
            }
            Button("Add Duotone / Color Matrix") { sendEditorAction("addColorMatrixAction:") }
                .disabled(menu?.canAddColorMatrix != true)
            Button("Reset Color Matrix") { sendEditorAction("resetColorMatrixAction:") }
                .disabled(menu?.canResetColorMatrix != true)
        }
        Divider()
        Button("Polygon Corner Radius…") { sendEditorAction("setPolygonCornerRadiusAction:") }
            .disabled(menu?.canSetPolygonCornerRadius != true)
        Menu("Path") {
            Button("Convert to Path") { sendEditorAction("convertToPathAction:") }
                .disabled(menu?.canConvertToPath != true)
            Button("Outline Stroke") { sendEditorAction("outlineStrokeAction:") }
                .disabled(menu?.canOutlineStroke != true)
            Divider()
            Button("Cut with Line…") { sendEditorAction("cutWithLineAction:") }
                .disabled(menu?.canCutShapes != true)
        }
        Menu("Pathfinder") {
            Button("Unite") { sendEditorAction("pathfinderUniteAction:") }
                .disabled(menu?.canUnite != true)
            Button("Subtract Front") { sendEditorAction("pathfinderSubtractAction:") }
                .disabled(menu?.canPathfinder != true)
            Button("Intersect") { sendEditorAction("pathfinderIntersectAction:") }
                .disabled(menu?.canPathfinder != true)
            Button("Exclude Overlap") { sendEditorAction("pathfinderExcludeAction:") }
                .disabled(menu?.canPathfinder != true)
        }
        .disabled(menu?.canPathfinder != true && menu?.canUnite != true)
        if sanaaEnabled {
            Divider()
            Menu("Ask Sanaa") {
                Button("Critique this…") { sendEditorAction("askSanaaCritiqueAction:") }
                Button("Do repetitive work…") { sendEditorAction("askSanaaRepetitiveAction:") }
                Button("Complete this…") { sendEditorAction("askSanaaCompleteAction:") }
                Button("Draw variations…") { sendEditorAction("askSanaaVariationsAction:") }
                Button("Design directions…") { sendEditorAction("askSanaaDirectionsAction:") }
            }
            .disabled(menu?.canAskSanaa != true)
        }
    }
}

private struct DesignLanguageCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Design Language Guide") { sendEditorAction("openDesignLanguageGuideAction:") }
            .disabled(menu == nil)
        Button("Import Library Tokens…") { sendEditorAction("importLibraryTokensAction:") }
            .disabled(menu == nil)
        Menu("New Token") {
            ForEach(DLDimensionKind.allCases) { kind in
                Button("New \(kind.rawValue) Token…") { kind.newTokenAction() }
            }
        }
        .disabled(menu == nil)
        Divider()
        if let menu {
            if menu.canEnableColorModes {
                Button("Enable Color Modes") { DLColorModeEdit.enable.sendToCanvas() }
            }
            if menu.canAdoptLibraryColorModes {
                Button("Adopt Library Modes") { DLColorModeEdit.adoptLibrary.sendToCanvas() }
            }
            if let current = menu.documentColorMode {
                Menu("Document Color Mode") {
                    ForEach(menu.colorModes) { mode in
                        Button { DLColorModeEdit.document(mode.id).sendToCanvas() } label: {
                            if mode.id == current.id { Label(mode.name, systemImage: "checkmark") }
                            else { Text(mode.name) }
                        }
                    }
                }
                if !menu.selectedArtboardIDs.isEmpty {
                    Menu("Selected Artboard Color Mode") {
                        Button("Use Mode Background") {
                            DLColorModeEdit.artboardBackground(menu.selectedArtboardIDs).sendToCanvas()
                        }
                        Divider()
                        Button("Use Page Mode (\(menu.pageColorMode?.name ?? current.name))") {
                            DLColorModeEdit.artboards(nil, menu.selectedArtboardIDs).sendToCanvas()
                        }
                        ForEach(menu.colorModes) { mode in
                            Button(mode.name) {
                                DLColorModeEdit.artboards(mode.id, menu.selectedArtboardIDs).sendToCanvas()
                            }
                        }
                    }
                }
            }
        }
        Button("Manage Color Modes…") {
            UserDefaults.standard.set(false, forKey: AppPreferences.showDesignLanguageCode)
            UserDefaults.standard.set("designLanguage", forKey: AppPreferences.requestedSettingsPane)
            openWindow(id: SettingsWindow.sceneID)
        }
        .disabled(menu == nil)
        Button("Edit Design Language Code…") {
            UserDefaults.standard.set(true, forKey: AppPreferences.showDesignLanguageCode)
            UserDefaults.standard.set("designLanguage", forKey: AppPreferences.requestedSettingsPane)
            openWindow(id: SettingsWindow.sceneID)
        }
        .disabled(menu == nil)
        Divider()
        Button("Export Design Language Guide…") { sendEditorAction("exportDesignLanguageGuideAction:") }
            .disabled(menu == nil)
        Button("Export Guide and Token Files…") { sendEditorAction("exportDesignLanguageFolderAction:") }
            .disabled(menu == nil)
        Button("Export Design Tokens…") { sendEditorAction("exportDesignTokensAction:") }
            .disabled(menu == nil)
    }
}

private struct TypeCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu

    var body: some View {
        Button("Bold") { sendEditorAction("toggleBoldText:") }
            .keyboardShortcut("b", modifiers: .command)
            .disabled(menu?.canTypeActions != true)
        Button("Italic") { sendEditorAction("toggleItalicText:") }
            .keyboardShortcut("i", modifiers: .command)
            .disabled(menu?.canTypeActions != true)
        Button("Underline") { sendEditorAction("toggleUnderlineText:") }
            .keyboardShortcut("u", modifiers: .command)
            .disabled(menu?.canTypeActions != true)
        Divider()
        Menu("Content Role") {
            ForEach(TextContentRole.allCases, id: \.self) { role in
                Button(role.friendlyLabel) { sendEditorTextContentRole(role) }
            }
        }
        .disabled(menu?.canTypeActions != true)
        Button("Save as Type Style…") { sendEditorAction("saveTypeStyleAction:") }
            .keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(menu?.canTypeActions != true)
        Button("Use Mode Text Color") { sendEditorAction("useModeTextColorAction:") }
            .disabled(menu?.canUseModeTextColor != true)
        Divider()
        Button("Convert to Outlines") { sendEditorAction("convertTextToShapesAction:") }
            .disabled(menu?.canConvertTextToOutlines != true)
    }
}

private struct ArrangeCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu

    var body: some View {
        Button(LayerStackOrder.forward.rawValue) { sendEditorAction("bringForward:") }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(menu?.hasNodes != true)
        Button(LayerStackOrder.backward.rawValue) { sendEditorAction("sendBackward:") }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(menu?.hasNodes != true)
        Button(LayerStackOrder.front.rawValue) { sendEditorAction("bringToFront:") }
            .keyboardShortcut("]", modifiers: [.command, .shift])
            .disabled(menu?.hasNodes != true)
        Button(LayerStackOrder.back.rawValue) { sendEditorAction("sendToBack:") }
            .keyboardShortcut("[", modifiers: [.command, .shift])
            .disabled(menu?.hasNodes != true)
        Divider()
        Menu("Align") {
            Button("Left") { sendEditorAction("alignLeftAction:") }
            Button("Horizontal Centers") { sendEditorAction("alignHCenterAction:") }
            Button("Right") { sendEditorAction("alignRightAction:") }
            Button("Top") { sendEditorAction("alignTopAction:") }
            Button("Vertical Centers") { sendEditorAction("alignVCenterAction:") }
            Button("Bottom") { sendEditorAction("alignBottomAction:") }
        }
        .disabled(menu?.canAlign != true)
        Menu("Distribute") {
            Button("Horizontally") { sendEditorAction("distributeHorizontallyAction:") }
            Button("Vertically") { sendEditorAction("distributeVerticallyAction:") }
        }
        .disabled(menu?.canDistribute != true)
        Menu("Flip") {
            Button("Flip Horizontal") { sendEditorAction("flipHorizontalAction:") }
                .disabled(menu?.hasNodes != true)
            Button("Flip Vertical") { sendEditorAction("flipVerticalAction:") }
                .disabled(menu?.hasNodes != true)
        }
        Button("Round to Pixel") { sendEditorAction("roundToPixelAction:") }
            .disabled(menu?.canRoundToPixel != true)
        Divider()
        // Align and Distribute above already cover artboards — same command, routed
        // by what's selected. Clean Up is the one genuinely different idea (tidy
        // PLACEMENT, the way Finder's Clean Up does), so it keeps its own item.
        Button("Clean Up Artboards") { sendEditorAction("cleanUpArtboardsAction:") }
            .disabled(menu?.canCleanUpArtboards != true)
    }
}

/// Every tool gets a menu-bar home so it is reachable no matter where focus is
/// (BUG-028) and so the tools strip is not the only route to a tool.
///
/// **Why there are no single-letter key equivalents here.** EXP's tool shortcuts
/// (V, A, P, T, R, O, L, G, F, H) live in `CanvasNSView.keyDown`, and that is on
/// purpose. A menu key equivalent is checked by the main menu BEFORE the event
/// reaches the window and its first responder, so an unmodified letter equivalent
/// would very likely fire while the user is typing — renaming a layer, editing a
/// text node, filling in an inspector field — and swallow the character. Handling
/// them in `keyDown` means they only fire when the canvas itself has focus, which
/// is exactly why typing works today.
///
/// That correct behaviour is also what made BUG-028 possible: with focus in a
/// panel, the canvas never sees the key. The menu items below fix REACHABILITY.
/// The LETTERS are handled centrally by `ToolShortcuts` (see MainWindow.swift), which
/// can decline while the user is typing — the thing a menu key equivalent cannot do,
/// and the exact failure BUG-038 demonstrated in shipped code.
private struct ToolsCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu

    var body: some View {
        Button("Select") { sendEditorAction("selectToolAction:") }
        Button("Edit Points") { sendEditorAction("nodeToolAction:") }
        Divider()
        Button("Pen") { sendEditorAction("penToolAction:") }
        Button("Pencil") { sendEditorAction("pencilToolAction:") }
        Button("Knife") { sendEditorAction("knifeToolAction:") }
        Divider()
        Button("Rectangle") { sendEditorAction("rectangleToolAction:") }
        Button("Ellipse") { sendEditorAction("ellipseToolAction:") }
        Button("Polygon") { sendEditorAction("polygonToolAction:") }
        Button("Line") { sendEditorAction("lineToolAction:") }
        Button("Text") { sendEditorAction("textToolAction:") }
        Button("Frame") { sendEditorAction("artboardToolAction:") }
        Divider()
        Button("Eyedropper (Pick Fill) — i") { sendEditorAction("eyedropperAction:") }
            .disabled(menu?.canEyedropper != true)
        Button("Hand") { sendEditorAction("panToolAction:") }
    }
}

private struct ViewCommandItems: View {
    @FocusedValue(\.editorMenu) private var menu
    @AppStorage(SanaaPreferences.enabled) private var sanaaEnabled = false
    @State private var sanaaActivity = SanaaActivityController.shared
    /// Checked state for the two snap commands. A `Button` in a menu can only ever
    /// look the same whether the thing it toggles is on or off, which makes a
    /// toggle command unusable — you cannot tell what pressing it will do. These
    /// read the PERSISTED preference rather than the focused window's `AppState`:
    /// a Commands scene has no access to that state object, and every synced
    /// AppState toggle writes straight through to UserDefaults, so the preference
    /// is an accurate mirror. WRITING still goes through the responder chain, so
    /// the canvas stays the single place the value actually changes. `Toggle` in a
    /// menu also carries a real checked state for VoiceOver, which a Button cannot.
    @AppStorage(AppPreferences.snapToGrid) private var snapToGrid =
        AppPreferences.defaultSnapToGrid
    @AppStorage(AppPreferences.pixelSnap) private var pixelSnap =
        AppPreferences.defaultPixelSnap
    @AppStorage(AppPreferences.autoSelectLayers) private var autoSelectLayers =
        AppPreferences.defaultAutoSelectLayers

    var body: some View {
        Button("Zoom In") { sendEditorAction("zoomInAction:") }
            .keyboardShortcut("+", modifiers: .command)
            .disabled(menu == nil)
        Button("Zoom Out") { sendEditorAction("zoomOutAction:") }
            .keyboardShortcut("-", modifiers: .command)
            .disabled(menu == nil)
        Button("Actual Size (100%)") { sendEditorAction("zoomActualAction:") }
            .keyboardShortcut("0", modifiers: .command)
            .disabled(menu == nil)
        Button("Zoom to Fit") { sendEditorAction("fitToScreen:") }
            .keyboardShortcut("1", modifiers: .command)
            .disabled(menu == nil)
        Button("Center Selection in View") { sendEditorAction("centerSelectionAction:") }
            .keyboardShortcut("2", modifiers: .command)
            .disabled(menu?.hasAnySelection != true)
        Divider()
        Button("Toggle Selection Bounds") { sendEditorAction("toggleSelectionBounds:") }
            .keyboardShortcut("b", modifiers: [.command, .shift])
            .disabled(menu == nil)
        Toggle("Auto-select Layers on Canvas", isOn: Binding(
            get: { autoSelectLayers },
            set: { _ in sendEditorAction("toggleAutoSelectLayersAction:") }
        ))
        .disabled(menu == nil)
        Divider()
        Button("Expand All Layers") { sendEditorAction("expandAllLayersAction:") }
            .disabled(menu == nil)
        Button("Collapse All Layers") { sendEditorAction("collapseAllLayersAction:") }
            .disabled(menu == nil)
        Button("Reveal Selection in Layers") { sendEditorAction("revealSelectionInLayersAction:") }
            .disabled(menu?.canRevealSelectionInLayers != true)
        if sanaaEnabled {
            Divider()
            Menu("Sanaa Changes") {
                Button("Select Last Changes") { sendEditorAction("selectLatestSanaaChangesAction:") }
                Button("Go to Last Changes") { sendEditorAction("goToLatestSanaaChangesAction:") }
            }
            .disabled(menu == nil || !sanaaActivity.canActOnLatestReceipt)
        }
        Divider()
        Button("Show / Hide Rulers") { sendEditorAction("toggleRulersAction:") }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(menu == nil)
        Button("Show / Hide Guides") { sendEditorAction("toggleGuidesAction:") }
            .keyboardShortcut(";", modifiers: .command)
            .disabled(menu == nil)
        Button("Lock Guides") { sendEditorAction("toggleLockGuidesAction:") }
            .keyboardShortcut(";", modifiers: [.command, .option])
            .disabled(menu == nil)
        Button("Clear Guides") { sendEditorAction("clearGuidesAction:") }
            .disabled(menu == nil)
        Divider()
        Button("Show / Hide Grid") { sendEditorAction("toggleGridAction:") }
            .keyboardShortcut("'", modifiers: .command)
            .disabled(menu == nil)
        Toggle("Snap to Grid", isOn: Binding(get: { snapToGrid },
                                             set: { _ in sendEditorAction("toggleSnapToGridAction:") }))
            .keyboardShortcut("'", modifiers: [.command, .shift])
            .disabled(menu == nil)
        Toggle("Snap to Whole Pixels", isOn: Binding(get: { pixelSnap },
                                                     set: { _ in sendEditorAction("togglePixelSnapAction:") }))
            .keyboardShortcut("'", modifiers: [.command, .option])
            .disabled(menu == nil)
        #if DEBUG
        Divider()
        Button("Toggle Input and Performance Logging") { sendEditorAction("toggleTestingModeAction:") }
            .disabled(menu == nil)
        #endif
    }
}
