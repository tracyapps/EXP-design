# Saved Paint Editor Mode Tabs Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mode tabs with override dots, a status line with an always-present Use Base button, fixed dialog size, full-width editor, collapsed gradient type.
**Architecture:** Opt-in options on shared controls (`EXPSegmented` badge; `PaintEditor` `fillsWidth`/`collapsesKind`) so the Inspector is unchanged; `DLSavedColorEditor` layout rebuilt on them.
**Tech Stack:** SwiftUI (macOS 26), Swift 6.2.
**Spec:** `docs/superpowers/specs/2026-12-13-saved-paint-editor-modes-ui-design.md`

## Global Constraints
- Inspector fill editor looks and behaves exactly as before (new options default off).
- Hidden tab content must not take keyboard focus or VoiceOver focus.
- Dialog width scales with `EXPInterfaceAccessibility.shared.textScale`.

## Review Focus
- Tab key on the Gradient tab must not land in the hidden Details fields → hidden content is `.disabled`.
- Increased text size: tabs/status must not clip → width scales; status text wraps.
- A mode aliased to another swatch reads "Linked to … in Dark" and Use Base is enabled.
- Selected mode tab with a dot: dot stays visible on the accent background (uses accent-foreground).
- Typography editor (shares the tabs) still switches sections.

### Task 1: Shared controls
**Files:** `UI/Controls.swift` (`EXPSegmented.Segment.badge: String?` → dot + accessibilityValue), `UI/DLTokenDetails.swift` (`DLTokenEditorTabs` → `EXPSegmented`), `Color/PaintEditor.swift` (`fillsWidth: Bool = false`, `collapsesKind: Bool = false` → "<Kind> · Change type…" toggle)
- [ ] Build app scheme; Inspector unchanged by default values

### Task 2: Editor layout
**Files:** `UI/DLSavedColorEditor.swift`
- [ ] Mode tabs (`EXPSegmented<UUID?>`, Base = nil, badge "overridden" when `draft.modeValues[id] != nil`)
- [ ] Status row + `Use Base …` (disabled when nothing to clear; on Base lists following modes)
- [ ] Value/Details in one ZStack (inactive: opacity 0, disabled, accessibilityHidden); fixed width
- [ ] PaintEditor calls pass `fillsWidth: true, collapsesKind: true`; "Press Return…" only for solids

### Task 3: Verify + log
- [ ] Both schemes build, `verify_design_tokens.sh` passes, no new warnings in touched files; Progress Log entry
