# EXP [design] — Backlog & Bug Tracker

A single, structured list of bugs, feature ideas, and performance work — written
so BOTH a human and an AI agent can pick something up cold. It complements
ROADMAP.md (which holds the phase plan + the Progress Log). Use ROADMAP for
"what's the plan / what happened"; use THIS for "what's the queue."

## How agents should use this
1. Pick the top **unclaimed** item at the priority you're asked for (P1 → P3).
2. Read its **Repro/Detail**, **Hypothesis**, and **Acceptance** before touching code.
3. **Assigning a NEW id: take the next number above the highest ALREADY USED
   anywhere in the repo, not the highest in this file.** Ids get referenced from
   ROADMAP's Progress Log, PERF-LOG.md, and PERF-TODO.md, so an id can be taken
   without appearing as a heading here. Run `scripts/verify_backlog_ids.sh`
   (it prints the next free id per prefix and fails on collisions). A PERF-005
   collision went unnoticed across four files from 2026-07-09 to 2026-08-11.
4. Set `Status: in-progress`, implement, then set `Status: needs-verify` (owner
   builds & confirms) and add a dated **Progress Log** entry to ROADMAP.md.
5. Respect the CLAUDE.md rules (command-coverage, shared-target files, a11y).

## Entry format (copy this)
```
### <ID> — <one-line title>
- Type: bug | feature | perf
- Priority: P1 (soon) | P2 | P3 (someday)
- Area: canvas | inspector | model | color | export | chrome | perf | infra
- Status: open | in-progress | needs-verify | done
- Repro/Detail: <what happens / what's wanted, concrete steps>
- Hypothesis: <suspected cause or approach — optional>
- Acceptance: <how we know it's done>
```

---

## 🐞 Bugs

### BUG-083 — Rendered HTML import drops all but the first CSS shadow
- Type: bug
- Priority: P1 — selected for v2.8 fidelity hardening November 4, 2026
- Area: import · export · fidelity
- Status: done — owner accepts the full import-fidelity/visual/export checklist November 9; 10 shadow regressions retained
- Repro/Detail: Import a painted box with two comma-separated box shadows.
  `RenderedHTMLImporter.shadowEffects` reports reduction and creates only the
  first shadow, although Node already supports an effects array. The four-shadow
  mixed outer/inset fixture loses three effects before save/reopen.
- Contract: [CSS Backgrounds §6.1](https://www.w3.org/TR/css-backgrounds-3/#shadow-layers)
  lists shadows front-to-back. EXP's renderer paints array order back-to-front
  within each shadow kind. Preserve every supported shadow's offsets, blur,
  spread, color and alpha, reversing order appropriately. No schema bump needed.
- Evidence: `bash scripts/verify_rendered_html_shadows.sh`: all 10 checks pass.
  Before the fix, three passed and seven failed on first-only import. Existing
  rendered-importer and production WebKit checks also pass. Unsupported shadow
  values are reported rather than guessed into a dark shadow.
- Component capture: same release now walks open shadow roots and rendered slot
  assignments/fallback once; WebKit checks nested roots, repeated authored IDs,
  assigned/fallback text and native button semantics. Closed roots/ElementInternals
  and cross-root ARIA reconstruction remain explicitly unassessed. Standards
  checked: [DOM slots](https://dom.spec.whatwg.org/#find-flattened-slottables),
  [WAI-ARIA 1.2 ID references](https://www.w3.org/TR/wai-aria-1.2/#document-handling_author-errors),
  [ARIA in HTML](https://www.w3.org/TR/html-aria/). Role-policy mapping is unchanged;
  raw ARIA values remain source receipts with separate tree-scope provenance.
- Acceptance: regression suite green; browser/native comparisons establish
  outer/inset paint order and transparency; save/reopen retains all effects;
  PNG/SVG/Handoff checks report known approximations accurately, including
  BUG-055's inset-spread limitation. See `IMPORT-FIDELITY-v2.8.md`.

### BUG-082 — Feedback rollout incomplete and owner community handle rejected
- Type: bug
- Priority: P1 — owner report October 20, 2026
- Area: hosted accounts · website · community
- Status: done — fixed live October 20, 2026; source 9b95738, migrations/grants/owner reservation, engagement enablement and signed-in Brave save/reload proof complete
- Repro/Detail: Production GET `/api/account` reports `engagementOpen:false`;
  all five migration-010 tables are absent. Feedback's disabled fieldset correctly
  reflects unavailable hosted service; removing disabled would not fix persistence.
  Community form used the reserved handle `tapps`, rejected with a generic bounds
  error; no owner draft was stored. Existing browser entries were left intact.
- Owner decision: allow `tapps` only for their verified owner account. Migration
  011 adds a private, operator-bound reservation with runtime SELECT only; the
  operator binding script uses exactly one verified, previously authorized owner
  grant and refuses ambiguous or conflicting ownership. Staff access alone is not
  sufficient. Other reserved handles remain unavailable.
- Fix: specific reserved-handle errors, owner-bound save exception, working public
  read/report paths for the eventual owner publication, and restored saved-draft
  preview on reload without publication consent. Account/Pro mail permissions and
  community publication flag are unchanged.
- Evidence: 113 real-PostgreSQL account tests pass; 233 selected Chromium/WebKit
  browser checks pass (0 failed/blocked; 144 incomplete/manual-review entries).
  Browser checks exercise rejected-input preservation and save → reload → preview
  → explicit publish. Production build passes through the browser harness.
  Report: `output/a11y/2026-10-21T04-31-49-166Z/report.md`.
- October 20 owner explicitly authorizes push and live setup. Authenticated live
  handle checks now report format/reserved/taken/locked reasons, preserve input,
  ignore stale checks and recheck concurrent claims on save. Client submit errors
  appear next to the button and focus the affected field; native browser validation
  cannot silently bypass the submit handler. WAI citations and expanded evidence:
  `launch/ACCOUNT-FIRST-GROWTH-v2.8.md` (approved live repair section).
- Hosted follow-up and exact files: `launch/ACCOUNT-FIRST-GROWTH-v2.8.md`,
  October 20 owner-reported rollout section. No live migration/flag/deployment or
  profile publication is implied by the source fix. The later approved live repair
  is complete; see the deployment receipt in that document.

### BUG-081 — Pattern Y pan mirrors, Shape anchor drifts and anchor switches snap
- Type: bug
- Priority: P1 — owner regression report October 19, 2026
- Area: canvas · color · model · inspector
- Status: done — owner verifies pattern anchoring October 19, 2026
- Causes: CGPattern receives current CTM without AppKit's layer/default-space
  mapping; native stamp coordinates omit the implicit device transform. Anchor
  switching recomputes the phase at the corner instead of retaining its offset.
- Fix: explicit layer-local default-space adjustment; device-space cache stamps;
  saved per-fill offset with no-jump conversion at actual nested/path paint bounds.
- Evidence: actual editor vertical pan, both anchor switches, Shape/Document
  movement, Undo/Redo/save; AppKit pan/cache and real stress parity; 96 patterns,
  owner SVG/Mesh comparisons and app/thumbnail pass. Physical monitor/live-drag/
  complex combinations remain owner checks. `PATTERN-ANCHOR-REGRESSION-v2.7.md`.
- API reference: Apple CGPattern matrix maps to default user space:
  https://developer.apple.com/documentation/coregraphics/cgpattern/init(info:bounds:matrix:xstep:ystep:tiling:iscolored:callbacks:) .
- Owner acceptance October 19: “the pattern anchoring and flip are also verified
  now as well.” Functional review is closed; broader AT/export combinations remain
  in the release checklist.

### BUG-080 — SVG pattern phase/viewBox and fractional repeat mismatch
- Type: bug
- Priority: P1 — owner artwork report October 19, 2026
- Area: export · color · canvas
- Status: done — owner verifies seamless repeats, per-fill scaling and real-artwork SVG export October 19, 2026
- Confirmed causes: SVG loses document-space artboard offset and defaults to meet
  viewBox fitting while EXP stretches the tile; native tiled images round fractional
  repeat periods. Mesh overlays themselves match after those pattern corrections.
- Fix/evidence: artboard-aware pattern transforms, explicit tile fitting, exact
  noDistortion lattice with constant translucent coverage. Real a11ycat board/crop
  WebKit/native mean differences 0.476/0.861 per channel; Quick Look renders repair.
  96 pattern checks and dense document cached/live parity pass. Original files intact.
- Acceptance: owner re-export/browser/Quick Look, nested/rotated/pattern-stroke matrix.
  `PATTERN-PLACEMENT-v2.7.md` records receipts, standards and limits.

- Owner acceptance October 19: “Yes, all three work” in response to the
  explicit seamless repeats/per-fill scaling/SVG browser or Quick Look check.
  Full accessibility/source-library combinations remain release gates.

### BUG-079 — Shape pattern stretching and shared anchoring scope
- Type: bug
- Priority: P1 — owner report October 19, 2026
- Area: model · color · inspector · canvas
- Status: done — owner verifies pattern anchoring October 19, 2026
- Confirmed cause: anchoring edits the shared PatternSource units, and Shape uses
  objectBoundingBox fractions, so all uses change and motifs stretch during resize.
- Fix: per-reference placement, frozen physical tile basis on explicit anchor change;
  fill picker/Object/context routes change only selected paint. Shared editor owns
  artwork/dimensions. Old imported fractions remain unchanged until explicit
  anchoring or Keep imported tile size fixed; no silent legacy rewrite.
- Evidence: native independent fills/nonuniform resize/Undo/save, fixed-size model
  checks, codec/appearance and 135% native/SVG parity. Owner two-fill test and
  full library/instance/stroke/AT matrix remain. `PATTERN-PLACEMENT-v2.7.md`.
- Owner acceptance October 19: “the pattern anchoring and flip are also verified
  now as well.” Functional review is closed; broader AT/export combinations remain
  in the release checklist.

### BUG-078 — Flip uses local axes on rotated triangles/paths
- Type: bug
- Priority: P2 — owner report October 19, 2026
- Area: canvas · inspector · transforms
- Status: done — owner verifies pattern anchoring and Flip October 19, 2026
- Repro/Detail: Rotated three-sided bowtie triangles appear unchanged with Horizontal
  Flip; conversion to a path preserves the issue. Commands toggled local flags before
  rotation instead of reflecting along canvas horizontal/vertical directions.
- Fix: Inspector and Canvas/menu/context routes use `SelectionTransform.flipped`;
  update rotation plus local flag, including the ancestor orientation. Preserve frame
  centre, editable geometry and existing stored/rendered artwork. Each selected
  layer still reflects about its own centre.
- Evidence: independent geometry/reflection/double-flip checks, rounded polygon/path
  and nested rotated/reflected ancestors, native/SVG pixels and codec, app/thumbnail.
  Native 90° triangle right→left, Undo/Redo and converted-path flip pass; saved flags
  confirm both. `CANVAS-AXIS-FLIP-v2.7.md` records receipts and remaining matrix.
- Acceptance: owner bowtie document, both directions, Undo/save/export; full release
  combinations remain open.
- Owner acceptance October 19: “the pattern anchoring and flip are also verified
  now as well.” Functional review is closed; broader AT/export combinations remain
  in the release checklist.

### BUG-077 — Persistent paint palette covers editors and other apps
- Type: bug
- Priority: P1 — regression reported October 19, 2026
- Area: color · chrome · windows
- Status: done — owner confirms overlap/window ordering on physical multi-monitor setup October 19, 2026
- Confirmed cause: persistent application-defined palette inherited the old global
  popUpMenu level. First repair used normal ordering, then owner found it below
  Sanaa. Current paint/color/stop palettes float above normal EXP peers, hide on
  app deactivation and dismiss on Settings/source-editor/Sanaa response handoff.
  Clear presentation before closing so document updates cannot re-open the palette.
- Acceptance: Canvas editing keeps the palette; pattern editing and app switching
  dismiss it; native handoff/return/Done verified. Owner confirms overlapping and
  window-order functions work on the multi-monitor setup October 19.
- Evidence: `PATTERN-PLACEMENT-v2.7.md`; build, native handoffs and transient-surface contract pass.

### BUG-076 — Thin gaps between fractional pattern repeats
- Type: bug
- Priority: P1 — owner report October 19, 2026
- Area: color · canvas · export
- Status: done — owner verifies seamless repeats, per-fill scaling and real-artwork SVG export October 19, 2026
- Confirmed causes: requested tile density did not cover the rounded bitmap extent;
  independently antialiased repeat rectangles added another transparent join.
  Exact extent mapping plus a continuous tiled sampler passes opaque/translucent
  coverage under fractional zoom/pan/rotation without overlapping alpha.
- Acceptance: Owner paisley tile and exports have no introduced joins; intentionally
  transparent artwork remains transparent. Fresh regression: 96/96 pattern checks;
  real dense-fill cache parity passes. `PATTERN-POLISH-v2.7.md`.

- Owner acceptance October 19: “Yes, all three work” in response to the
  explicit seamless repeats/per-fill scaling/SVG browser or Quick Look check.
  Full accessibility/source-library combinations remain release gates.

### BUG-075 — Pattern creation leaks into a path-anchor menu
- Type: bug
- Priority: P2 — owner-requested v2.7 polish, 2026-10-19
- Area: canvas · menus
- Status: done — owner accepts point-menu behavior October 19, 2026
- Repro/Detail: Right-click a path anchor to choose Make Curved/Make Corner;
  New Empty Pattern appeared above that unrelated point command. Confirmed cause:
  generic creation items were added before the specialized point branches returned.
- Fix: General creation items follow all specialized point branches. Native fixture
  right-click now shows only Make Curved. `POLYGON-ROUNDING-v2.7.md` records proof.
- Acceptance: Both point states omit pattern creation; general canvas menu retains it.

### BUG-074 — Undo with artboard notes open crashes in native text undo
- Type: bug
- Priority: P1
- Area: notes · undo · document
- Status: done — owner verifies repaired notes October 18, 2026
- Owner report 2026-10-18: Undo while notes remain open stops at objc_msgSend.
  Read the actual paused Xcode process: Foundation `_NSUndoStack popAndInvoke`
  and `undoNestedGroup`; failed selector is `_undoRedoTextOperation:`.
- Mechanism: native text-range operations share the document snapshot undo
  manager. A document restore can replace the text buffer before an older
  native operation is invoked. A focused real-AppKit interleaving reproduces
  an NSRangeException in NSUndoTyping; this is not claimed to reproduce the
  owner's exact EXC_BAD_ACCESS address. Lifetime-only first probe was inconclusive.
- Fix: private per-editor native text history; external model refresh clears
  only that local history before replacing text; unchanged refresh retains it;
  detach clears local entries. Existing coalesced Edit Notes document undo stays.
- Acceptance/evidence: 20 real AppKit cycles pass, five actual app text Undo/Redo
  cycles, document Undo/Redo after closing notes, actual save and document reopen
  pass in an isolated disposable build. Owner accepts the rebuilt notes slice
  October 18: “that all is verified working now.”
  Exact logs, boundary and owner repeat: `NOTES-UNDO-VERIFICATION-v2.7.md`.
- References: Apple UndoManager removeAllActions(withTarget:), NSTextView
  undoManager and shouldChangeText(in:replacementString:); no exported semantics
  or document codec change.

### BUG-073 — Notes Markdown tooltip is interpreted as styled help
- Type: bug
- Priority: P2
- Area: notes · chrome
- Status: done — owner accepts repaired notes October 18, 2026
- Repro: owner console repeatedly reports “Only unstyled text can be used with
  help(_:)”. FEAT-072's new tooltip used a Markdown link in a localized literal;
  the actual baseline accessibility help strips its label/URL syntax.
- Fix: explicit `Text(verbatim:)` with the shared plain help string. The repaired
  app's actual accessibility help retains `[label](https://example.com)` exactly.
- Boundary: small un-debugged SwiftUI logging fixture did not reproduce the
  owner's console warning, so it is not kept as a passing regression test. Native
  tooltip content is verified; owner subsequently accepts the rebuilt notes slice.
  This warning is not conflated with BUG-074's separately captured Undo crash.
- Reference: installed SwiftUI help overloads and Apple Text.init(verbatim:).
  Evidence: `NOTES-UNDO-VERIFICATION-v2.7.md`.

### BUG-072 — Detached palettes obscure Sanaa setup and cannot be raised predictably
- Type: bug
- Priority: P1
- Area: chrome · panels
- Status: done — owner-verified 2026-10-17 ("all of those passed. works well.")
- Repro/Detail: With palettes on a second display, Sanaa setup opens behind them;
  Window menu should reveal an existing panel without hiding it.
- Root cause: all detached trays use floating window level, which outranks ordinary
  Settings/source windows regardless of front ordering. Settings follows whichever
  palette requested it; the menu uses a show/hide toggle for already-visible trays.
- Fix: normal-level peer trays, stable glue links; explicit reveal/raise in the
  multi-window menu. Settings uses the active canvas display when presented.
- Acceptance: Sanaa setup and source editors are reachable above trays; choosing
  Window → Properties raises the existing tray; glued groups still move together;
  repeat on the owner's actual multi-display arrangement, including reactivation.
- Sources: Apple NSWindow.Level explains that level outranks within-level ordering:
  https://developer.apple.com/documentation/appkit/nswindow/level-swift.struct.
- Verification: `SOURCE-BOUNDS-VERIFICATION.md`; owner accepts the requested multi-monitor/window checks on October 17.

### BUG-071 — Edit Pattern in the fill picker loses its action target
- Type: bug
- Priority: P1
- Area: color · inspector · chrome
- Status: done — owner-verified 2026-10-17 ("all of those passed. works well.")
- Repro/Detail: Clicking Edit Pattern from a pattern-filled layer's paint popover
  can do nothing while the popover owns focus.
- Root cause: nil-target responder dispatch depends on a focused canvas; the paint
  popover already knows both the document and the actual paint's pattern identifier.
- Fix: document-bound library callbacks create/edit/change anchoring using the exact
  pattern. The pattern editor's anchoring picker commits against its own document.
- Acceptance: open the right tile from a fill popover, close/reopen it, retain edits;
  do not route edits to another selection or document.
- Verification: `SOURCE-BOUNDS-VERIFICATION.md`.

### BUG-070 — Properties overflows its default width with Auto Padding enabled
- Type: bug
- Priority: P1
- Area: inspector · chrome · accessibility
- Status: needs-verify — implementation and local runtime checks; owner visual review pending
- Repro/Detail: Owner's October 17 screenshot: enable Auto Padding on a group at
  default Properties width. Corner/stroke controls and other rows extend beyond the
  right edge; Pathfinder text buttons are oversized and unevenly spaced.
- Root cause: a fixed-width combined Corner/Stroke row (including a flexible paint
  well) requires more than the dock width; the ScrollView content accepts that wider
  intrinsic layout. Four fixed inset fields and larger align controls also lack reflow.
- Fix: bound Properties to its viewport; separate Corner/Stroke; flexible edge-marked
  padding/margin fields with full accessible names and a two-row fallback; responsive
  auto-layout spacing and align groups. Replace Pathfinder text buttons with four
  native vector glyphs in one compact row, unchanged responder-chain actions,
  full names/tooltips/hints, 28-point targets and optional larger targets.
- Regression: corrected native test run against the preserved old app reproduces
  Background stroke width at x=1667.5 beyond the x=1622 usable edge:
  `output/a11y/panel-fit-20261017/native/baseline-recheck.xcresult`.
  An earlier baseline attempt selected an artboard and stopped before Auto Padding;
  it was a harness selection error, not the geometry reproduction.
- Acceptance: no clipped/overlapping controls at default/narrow Properties width in
  Compact, Extra Large and larger-target modes, Auto Layout plus Auto Padding enabled;
  side-field edits work; four distinct Pathfinder icons align and keep their names;
  owner reviews 1x/2x/light/dark/floating panels. Do not hide overflow with clipping.
- Sources: `DESIGN-ASSETS.md`; Apple VoiceOver alternative labels rechecked:
  https://developer.apple.com/design/human-interface-guidelines/voiceover.
  Six final focused native tests pass with no skips/failures (Compact, Extra Large,
  larger targets, live Show/Hide and toolbar switching). Policy and build pass.
  Receipt: `output/a11y/panel-fit-confirmed-20261017/native/results.xcresult`.
  Verification receipts and remaining scope: `ACCESSIBILITY-VERIFICATION.md`.

### BUG-069 — Triage native accessibility audit findings in the default editor
- Type: bug
- Priority: P1
- Area: accessibility · chrome · inspector
- Status: release-accepted 2026-10-20 — bounded repairs locally checked; owner accepts extensive testing, with retained observations and Full Keyboard Access unverified
- Repro/Detail: INFRA-009's real Xcode UI audit on an isolated v2.7/build 18
  default editor fixture collected 27 findings in one pass: nine missing
  descriptions, five missing actions, six contrast failures, three near-threshold
  contrast warnings, two possibly untitled fields, one non-human-readable image
  label and one parent/child mismatch. This is an audit queue, not 27 automatically
  certified WCAG failures. Names include the default Grid size/subdivision fields,
  `rectangle.3.group` empty-state image and several menus/structural groups.
- Evidence: `output/a11y/2026-10-17T05-59-43-060Z/native/findings.md`,
  `findings.json`, `attachments/manifest.json` and `results.xcresult`, with
  individual element subtrees. All paths are local ignored verification receipts.
- FEAT-070 first semantics slice: the two grid fields are now named and the
  decorative `rectangle.3.group` illustration is hidden. Their focused native
  checks pass; other audit categories remain open. Retain original receipts.
- October 18 triage: the later October 17 receipt has 23 observations, not 27
  (`ACCESSIBILITY-VERIFICATION.md`). A fresh build passes, but the October 18
  isolated runner times out enabling macOS automation before either selected
  test executes. No fresh audit or regression pass is claimed. Prioritize visible
  text contrast and menu actions; structural/native-control findings still need
  behavior/reader evidence. Queue and exact receipts: `BUG-TRIAGE-v2.7.md`.
- Acceptance: investigate each finding with actual control behavior and standards;
  fix real defects and retest. Any platform/container false positive needs a
  narrowly documented reason and human AT evidence; no blanket suppression.
  Verify focus/VoiceOver after OS permissions are granted. Keep genuine source,
  owner and runtime evidence separate; no document-mutating behavior is changed
  merely to make an audit green.
- Sources: Apple app accessibility audits and installed XCUIAutomation/AX APIs;
  https://developer.apple.com/documentation/accessibility/performing-accessibility-audits-for-your-app
  Exact matrix/setup/evidence boundaries: `ACCESSIBILITY-VERIFICATION.md`.

- October 19 release refresh: full native suite records 10 passing tests, seven
  failed, one focus-permission skip and 36 audit observations. Real VoiceOver
  smoke does not reach both core control and canvas. Three failing cases use
  obsolete test selectors; all three corrected journeys pass in fresh isolated apps.
  Other failures remain unresolved; saved detached-workspace interference is a
  hypothesis. Final isolated run: four passing journeys / one failed audit / zero
  skipped; clean audit has 31 observations (11 descriptions, five actions, 12
  contrast, two near-threshold, one hierarchy). Default image check passes alone.
  `RELEASE-READINESS-v2.7-2026-10-19.md` has receipts and boundaries.

- October 20 repairs: named button semantics for detached headers/tear-out; readable
  text tiers and filename extension; bounded glass background; named artboard
  controls; scrollable Design Language instructions outside its view bar. Duplicate
  hover help no longer redirects VoiceOver away from its source control. Source
  control accessibilityHint remains complete, and actual hover/Escape checks pass.
  Real VoiceOver navigation now passes (44 moves to Select + Design canvas).
  Final named-control, viewport/bar geometry, detached header/settings/reveal and
  primary-display regressions pass. Test-only preferences are reset between cases;
  within-case persistence remains tested. Five text/reader guards and Debug builds
  pass. The direct AX focus permission gap, named-menu activation, two remaining
  contrast locations and human task/appearance checks remain; no broad AT pass.
- October 20 owner disposition: VoiceOver sounds fine; contrast, text size, click
  areas and save/open look good in owner testing. macOS will not enable Full
  Keyboard Access, so keyboard-only remains environment-blocked/unverified.
  Owner accepts this release evidence and proceeds toward packaging. Retain the
  raw audit observations without suppression or inferred conformance. Any
  confirmed user-reported accessibility barrier takes high-priority hotfix work.
- Standards rechecked before native naming/semantics changes: Apple
  https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)-9ek2h ,
  https://developer.apple.com/documentation/swiftui/view/accessibilityhidden(_:) ,
  https://developer.apple.com/documentation/appkit/nsaccessibilityprotocol ; contrast
  threshold: https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html .
  Group traversal follows Apple's VoiceOver guide and this Mac's public scripting
  dictionary. No ARIA role/state/HTML changes. All scope/receipts/remaining tasks:
  `NATIVE-ACCESSIBILITY-CLOSURE-v2.7.md`.

### BUG-068 — Eyedropper shortcut steals `i` while renaming or typing
- Type: bug
- Priority: P1
- Area: color · chrome
- Status: done — owner-verified 2026-09-06
- Repro/Detail: Owner 2026-09-06: typing `i` while renaming an artboard
  starts the eyedropper instead of inserting the character.
- Root cause: `ColorPopover` installs an app-wide key monitor that consumes
  plain `i` without checking text focus. Its old comment intentionally allowed
  this in the color-code field, but the monitor also receives unrelated edits.
- Fix: use the existing `isTypingInTextField()` guard before intercepting the
  event. This recognizes AppKit's shared field editor and editable text views,
  protecting rename, inspector, color-code, and canvas text fields alike.
- Verification: Debug app scheme built successfully with `xcodebuild`, macOS
  destination, `CODE_SIGNING_ALLOWED=NO`. Owner confirmed 2026-09-06:
  "yep. all fixed now. much better :)"
- Acceptance: type `Sign in` and uppercase `I` in artboard/layer rename fields
  and active text editors, including with a color picker visible; characters
  insert without sampling. With canvas focus, `i` still starts the eyedropper.

### BUG-067 — Pattern editor showed the document's artboards (from the first page)
- Type: bug
- Priority: P1
- Area: canvas · chrome
- Status: **fixed 2026-09-03 (needs owner confirmation)**
- Repro/Detail: Owner 2026-09-03, first use of the pattern editor: zooming out in
  the Edit Pattern window revealed a full set of artboards behind the tile — and
  "it's not even the page where the object is living, but the first page."
- Root cause: confirmed in source, and the owner's "first page" detail is what
  pins it. `isSourceScope` was `if case .source = scope`, so it answered FALSE for
  `.pattern`. Every guard that uses it to mean "this canvas has no artboards,
  guides or pages" — `currentArtboards`, `currentGuides`, `owningArtboard` — then
  fell through to the document's own content. The page came out as the FIRST one
  because the editor window builds its own `AppState`, whose `activePageID` was
  never set, and `page(for: nil)` resolves to `pages.first`.
- Fix: `isSourceScope` is now an exhaustive switch returning true for `.source`
  AND `.pattern`. Both `ComponentSource` and `PatternSource` are sources in the
  sense the name means here — reusable artwork with no artboards of its own — so
  every existing caller wanted both, and the name stays accurate.
- **Why the compiler did not catch this and Stage E's other 14 sites were caught:**
  `if case … = scope` is a pattern MATCH, not an exhaustive switch. Adding an enum
  case is only self-checking where the code switches. Any `if case`/`guard case`
  on a scope has to be reviewed by hand — the audit is in the Progress Log entry;
  the rest (component category, ARIA role, relationship anchoring, component
  states) correctly exclude patterns.
- Acceptance: the pattern editor shows only the tile's own content — no artboards,
  no guides, no page content — at any zoom; the component-source editor and the
  document canvas are unchanged.

### BUG-066 — Pattern fills were pinned to the viewport, not the artwork
- Type: bug
- Priority: P1
- Area: canvas · paint
- Status: **done — owner verified on canvas 2026-09-03.** Status reconciled
  October 18 from ROADMAP's September 3 owner acceptance; no new fix claimed.
- Repro/Detail: Owner 2026-09-03, first look at FEAT-062 Stage B on the canvas:
  "the pattern itself is not pinned to its container… like a background image
  placed in 'fixed' position, and zoom and panning moves the pattern itself
  independent of the box." Exactly right, including the CSS analogy.
- Root cause: the canvas does NOT put zoom and pan in the CTM — `docToView` bakes
  them into every rect handed to the drawing code. `tilePattern` anchored its
  lattice at the CONTEXT origin, which on the canvas is the viewport. So the
  tiling grid stayed nailed to the window while the shape moved over it, and the
  tile never scaled with zoom. The export path was unaffected (its space is a
  plain translation), which is why the fixture suite was green and the defect was
  still real — a reminder that a passing check bounds what it covers, nothing more.
- Fix: `PaintRender.fill` / `fillRect` take a `patternSpace` — document points →
  the coordinates the context is actually drawing in. The lattice is computed in
  document space and the tile is drawn through that transform, so the camera can
  no longer move artwork. `CanvasNSView.patternSpace` mirrors `docToView`
  (**if `docToView` changes, this must change with it**); `ExportRenderView`
  supplies the artboard-origin translation, or the identity while rasterising a
  tile.
  - Tile rasterisation resolution now reads the CONTEXT scale COMPOSED WITH
    `patternSpace`. Reading the CTM alone pinned every canvas tile at 1×, so
    patterns went soft the moment you zoomed in.
- **Original source-check boundary (superseded by owner acceptance below):** the fixture suite still passes
  38/38, but it exercises the export path, where `patternSpace` is a translation.
  The pan/zoom behaviour this entry is about is canvas-only and needs the owner's
  eyes; there is no harness for it here.
- Owner confirmation is recorded in ROADMAP's September 3 Progress Log:
  "pattern now being affixed to the object is now fixed" (alongside BUG-064).
  The earlier pending label was stale; the historical export-only test boundary
  is retained above so it is not mistaken for automated canvas proof.
- **Open design question this exposes, NOT a bug:** with the lattice anchored in
  document space, moving a SHAPE slides the pattern underneath it. That is
  correct SVG `patternUnits="userSpaceOnUse"` behaviour and it is what round-trips
  — but it is not necessarily what a design tool should feel like, where a fill
  usually belongs to its layer. Anchoring to the shape's own bounds instead is
  SVG's `objectBoundingBox`, and it is a per-pattern property, not a global
  choice. Worth deciding deliberately when the pattern editor lands rather than
  inheriting whichever the importer happened to produce.
- Acceptance: panning and zooming the canvas does not move a pattern relative to
  the shape it fills, and a zoomed-in pattern stays sharp; a pattern-filled shape
  exports identically to what the canvas shows.

### BUG-063 — Pattern tiles rasterised mid-render painted onto the artboard
- Type: bug
- Priority: P1
- Area: export · canvas · paint
- Status: **fixed 2026-09-03 (found by verification, never shipped)**
- Repro/Detail: Found while verifying FEAT-062 Stage B against the real fixtures,
  not reported. `ExportRenderView.patternTile` built a tile by creating a
  `CGContext` and calling `drawExportNode` into it. Called standalone the tile
  came out EMPTY; called during a render — which is when it is actually called,
  lazily, from inside `PaintRender.fill` — the tile's artwork was painted onto
  the ARTBOARD at tile coordinates instead.
- Root cause: the node drawers are only PARTLY CGContext-based.
  `PaintRender.fill`'s solid branch is `nsColor(c).setFill(); path.fill()`, and
  `NSBezierPath.fill()` draws into `NSGraphicsContext.current` — it ignores the
  `CGContext` argument entirely. With no current context pushed, solid fills went
  nowhere; with the artboard's context current, they went there.
- Why it presented so confusingly: it is invisible for tiles whose content is
  gradient-filled or stroked (both of those ARE CGContext calls, via
  `drawGradient` / `strokeAligned`), so `gradient-diamonds` and
  `spectrum-triangles` rasterised fine while the all-solid `quarter-orbs` tile
  came out blank. A colour-count check even scored the leaked render as "not
  flat" and passed it.
- Fix: `patternTile` pushes `NSGraphicsContext(cgContext:flipped:)` for the
  duration of the tile draw and restores the previous one.
- **Standing lesson for anything that draws nodes offscreen** (component
  thumbnails, future tile or preview rasterisers): pushing an NSGraphicsContext
  is not optional. A CGContext argument alone silently loses every solid fill.
- Acceptance: `scripts/verify_svg_pattern_import.sh` — the all-solid
  `quarter-orbs` tile rasterises with visible content, and every fixture renders
  its artwork rather than leaking it onto the board. Verified 2026-09-03, 38/38.

### BUG-064 — Path strokes always use a round join, so SVG miter corners are lost
- Type: bug
- Priority: P2
- Area: canvas · export · vector
- Status: **done — owner verified on canvas 2026-09-03** ("the triangles are
  triangles again"), matching the independent qlmanage reference render.
  Status synced 2026-09-22 from the Progress Log record.
- Repro/Detail: `spectrum-triangles.svg` imports and tiles correctly and renders
  as DOTS where it should be TRIANGLES. Verified against an independent render
  (`qlmanage`) rather than by eye — reference and EXP output are both in
  `docs/evidence/FEAT-062/`.
- Root cause: confirmed in source. Path strokes are drawn with a hardcoded
  `join: .round` (`CanvasView` ~6640, `ExportRenderer` ~1327) and
  `PathShape.strokeCap` defaults to `.round`; SVG's defaults are `miter` and
  `butt`, and nothing in the importer reads `stroke-linejoin`. The fixture
  strokes a 1.25×1 triangle at `stroke-width='60'`, so the shape is ENTIRELY
  made of its joins — round joins turn it into a disc.
- This is the already-listed "Stroke fidelity … explicit line cap/join/miter,
  miter limit" P0 in `docs/WEB-SVG-FIDELITY-INVENTORY.md`, now with a concrete
  reproducing fixture and a visible failure rather than a theoretical one.
- Implementation 2026-09-03: new `StrokeLineJoin` (miter/round/bevel);
  `PathShape` gains `strokeJoin` + `strokeMiterLimit`. The three hardcoded
  `join: .round` sites (`CanvasView`, `ExportRenderer`, `VectorPathGeometry`) now
  read the shape. `PaintRender.strokeAligned` takes a miter limit and sets it —
  CoreGraphics defaults to 10 and SVG to 4, and a miter that exceeds the limit
  falls back to BEVEL, so this changes corner shape, not just extent.
  - **The two defaults differ on purpose.** `PathShape.strokeJoin` defaults to
    `.round` so every path authored or saved before this keeps its exact
    appearance; `SVGImporter.Style.strokeJoin` defaults to `.miter`, which is
    SVG's own default, so imported art gets the corners its file asked for. Same
    for the on-disk shape: the key is written only when it is not `.round`, so
    documents that never touch a join encode byte-identically.
  - Importer reads `stroke-linejoin` and `stroke-miterlimit` through the existing
    presentation-attribute / inline-style / stylesheet cascade. A miter limit
    below 1 is invalid per spec and is ignored rather than applied.
  - Both exporters stopped hardcoding `stroke-linejoin="round"`; semantic HTML
    also stopped hardcoding the cap, which was overriding an imported one.
  - Inspector: a Miter/Round/Bevel `EXPSegmented` beside the stroke pattern
    control, with help text and an accessibility label. Placed OUTSIDE the
    open-path branch that holds the cap control — caps only matter on exposed
    ends, but corners exist on closed paths too, which is exactly the case that
    made this visible.
- Verified 2026-09-03: `spectrum-triangles.svg` now renders as triangles, matching
  the independent `qlmanage` reference. Both stored in `docs/evidence/FEAT-062/`.
  Fixture suite still 38/38; both schemes build clean.
- Acceptance: `stroke-linejoin` / `stroke-linecap` / `stroke-miterlimit` import
  and round-trip; the fixture renders as triangles; EXP's own authored strokes
  keep their current appearance unless the author changes the join.

### BUG-065 — Gradient strokes are not representable, so stroked-gradient art imports blank
- Type: bug (model gap)
- Priority: P2
- Area: model · import · paint
- Status: **done — owner verified 2026-09-22** ("all tested and verified")
- Repro/Detail: `hexline-weave-neon.svg` imports its pattern correctly — tile
  size, `patternTransform`, content nodes all verified — and still renders
  without its neon lines. Compare `docs/evidence/FEAT-062/hexline-weave-neon.png`
  against `reference/hexline-weave-neon.svg.png`.
- Root cause: confirmed in source. `PathShape.stroke` (and every other shape's)
  is an `RGBAColor`, not a `Paint`. Every line in that file is
  `stroke='url(#g)'`, which cannot be represented at all, so the importer's
  `Style.stroke` resolves to nil and the strokes are dropped. FEAT-062 cannot
  fix this: the pattern is fine, the stroke paint is the gap.
- Scope note: widening `stroke` from `RGBAColor` to `Paint` touches the same
  surface FEAT-062's Stage A did — every shape, both renderers, both exporters,
  the inspector, and a schema migration for the on-disk shape. It should be
  scoped as its own piece of work, not bolted onto pattern support.
- Acceptance: a shape can carry a gradient (and eventually a pattern) stroke;
  `hexline-weave-neon.svg` renders its lines; existing solid strokes decode and
  render unchanged from files written before the change.

### BUG-060 — SVG percentage lengths (`width='100%'`) parse as 0, dropping the layer
- Type: bug
- Priority: P1
- Area: import · SVG · vector
- Status: **done — owner verified 2026-09-22** (Wave 1 gate cleared:
  "ok looks good to me", on top of the 62/62 fixture suite and qlmanage
  reference renders)
- Repro/Detail: Owner 2026-09-03: four generated background SVGs
  (`quarter-orbs.svg`, `hexline-weave-neon.svg`, `gradient-diamonds.svg`,
  `spectrum-triangles.svg`, in
  `~/Dropbox/work/custom-work-tools/games/pencil-and-paper/designs/svg-backgrounds-export`)
  all import as a single flat color with none of the artwork. Every one of them
  has the same shape: an opaque background `<rect>` with explicit pixel
  dimensions, then a second `<rect fill='url(#p)' width='100%' height='100%'/>`
  that carries the entire design via a `<pattern>`.
- Root cause: confirmed in source, not yet run. `SVGImporter.num()` is
  `Double(attr.replacingOccurrences(of: "px", with: ""))` — it strips only the
  literal `px`. `Double("100%")` is nil, so the coalesce yields `0`.
  `rectNode()` then hits `guard w > 0, h > 0 else { return [] }` and discards the
  rect **before its fill is ever resolved**. Only the pixel-dimensioned
  background rect survives, which is exactly the reported symptom. The same zero
  reaches `ellipseNode`, `lineNode`, and `textNode` for any percentage-valued
  geometry attribute.
- Scope: percentage lengths on geometry attributes need a viewport to resolve
  against (the current viewBox/canvas size for the nearest establishing element).
  `em`/`rem`/`pt`/`%` on `font-size` and stroke widths are the same class of
  problem and should be considered together rather than patched one call site at
  a time. Note `canvasSize()` already survives `width='100%'` on the root `<svg>`
  by falling back to the viewBox, so the root case is not newly broken.
- **Sequencing — this must NOT ship alone.** With FEAT-062 unbuilt, fixing this
  in isolation makes the four files look *worse*: the carrier rect survives, its
  `url(#p)` fill falls through `paint()`'s unresolved-reference branch to
  `.solid(.black)`, and the result is a full-artboard black rectangle covering
  the background instead of just the background. Land with FEAT-062, or land with
  an explicit unresolved-paint behavior decided there.
- Implementation 2026-09-03: `SVGImporter` gains `length(_:_:_:_:)`, which
  resolves `%` against `Context.viewport` (the viewBox when there is one — inside
  a viewBox the viewport IS the box) on the horizontal, vertical, or normalised-
  diagonal axis per SVG 1.1 §7.10. `rectNode`, `ellipseNode` and `<line>` read
  through it. `num` is untouched for every other attribute, so nothing that
  worked before changes.
  - Landed WITH FEAT-062 Stage C exactly as this entry required. `paint()` no
    longer returns `.solid(.black)` for an unresolvable `url(#…)` either — it
    returns nil (i.e. `none`), because an unpainted shape is visibly missing and
    recoverable where a confident black looks like the author's intent.
- Verified 2026-09-03 by `scripts/verify_svg_pattern_import.sh` (new): the
  percentage-sized carrier rect survives WITH its pattern fill in all four
  fixtures, 38/38 checks.
- Acceptance: a rect/ellipse/line with percentage width/height resolves against
  the establishing viewport and imports at the right size; the four named
  fixtures import with geometry present; pixel-dimensioned and unitless
  attributes are unchanged; a regression fixture covering `%`, bare numbers, and
  `px` is added to `docs/EXPORT-FIDELITY-TEST-FIXTURES.md`.

### BUG-061 — SVG gradient `href` stop inheritance is ignored, producing stopless gradients
- Type: bug
- Priority: P2
- Area: import · SVG · color
- Status: **done — owner verified 2026-09-22** (Wave 1 gate cleared; stops
  and geometry were already qlmanage-verified per fixture)
- Repro/Detail: The common two-gradient idiom — define stops once, then derive a
  reversed or transformed variant by reference — imports wrong. From
  `hexline-weave-neon.svg`:
  `<linearGradient id='g'>…3 stops…</linearGradient>` followed by
  `<linearGradient id='h' xlink:href='#g' gradientTransform='rotate(180 .5 .5)'/>`.
  `gradient-diamonds.svg` uses the same shape.
- Root cause: confirmed in source. `collectGradients()` reads each gradient's own
  `<stop>` element children and never follows `href` / `xlink:href` to inherit
  stops or attributes from a referenced gradient. `#h` and `#t` therefore
  register with zero stops (`if stops.count >= 1` never fires, leaving
  `GradientFill()`'s defaults), so a shape painted `url(#h)` gets the default
  ramp rather than the reversed one the file describes.
- Related, already known and NOT fixed by this: `gradientTransform` is
  unsupported (there is an existing source comment saying so), and
  `userSpaceOnUse` keeps angle-only behavior. Both are separately listed under
  "Gradient geometry fidelity" in `docs/WEB-SVG-FIDELITY-INVENTORY.md`. Reversing
  a ramp via `gradientTransform='rotate(180 .5 .5)'` needs BOTH this entry and
  transform support to render correctly, so closing this alone will not make the
  neon fixture right — say so rather than claiming the file works.
- Implementation 2026-09-03: `collectGradients()` is now two-pass — index every
  gradient element by id, then resolve each through `gradientChain(from:byID:)`,
  which walks `href` / `xlink:href` nearest-first. Stops come from the nearest
  element in the chain that declares any (an element with its own stops never
  inherits); `x1`/`y1`/`x2`/`y2` and `gradientUnits` read through the chain via
  `gradientAttr` / the new chain-based `frac`. The referencing element's OWN kind
  wins, so a `radialGradient` borrowing a `linearGradient`'s stops stays radial.
  Cycles (`a` → `b` → `a`, which exporters do emit by accident) terminate on a
  visited set and the walk is depth-bounded at 16 regardless. The single-element
  `frac(_ el:…)` overload had no remaining callers and was removed.
- **Still not fixed, and this fixture still will not look right:**
  `gradientTransform` remains unsupported, so
  `<linearGradient id='h' xlink:href='#g' gradientTransform='rotate(180 .5 .5)'/>`
  now gets the correct stops but not the reversal. `hexline-weave-neon.svg` needs
  both. Do not report that file as working on the strength of this entry alone.
- Acceptance: a gradient declared only by `href` inherits stops (and unspecified
  geometry attributes) from its referent, per SVG 1.1 §13.2.3 / SVG 2 template
  inheritance; chains resolve; a self-referencing or cyclic `href` terminates
  without hanging; gradients that declare their own stops are unaffected.

### BUG-062 — Mask groups export unmasked; the mask shape is drawn as a visible shape
- Type: bug
- Priority: P1
- Area: export · SVG · handoff
- Status: **done — both halves owner-verified (SVG 2026-09-22; semantic HTML
  2026-09-23, "verified, mask bug is fixed")**
- Repro/Detail: Owner 2026-09-03: "if i have a masked shape, the shape used to
  create the mask, if i don't turn the color's transparency down to 0, it shows
  up as an actual shape over the top." Owner confirms this in **SVG export and
  the semantic HTML / Handoff Package**, not in PNG/JPG/PDF. Setting the mask
  shape's alpha to 0 is a workaround the owner should not need.
- Root cause: confirmed in source.
  - **SVG:** `ExportRenderer.svgElement()`'s `.group` case never reads
    `node.isMask`. It emits `children.filter { $0.isVisible }` unconditionally,
    so an `isMaskShape` child is written out as an ordinary `<g class="layer-…">`
    with its real fill, AND no clip is applied to the content children. Two
    defects from one omission: a phantom shape on top, and content that isn't
    masked at all.
  - **Semantic HTML:** `SemanticHTMLExporter` does know about masks, but only
    degrades to rectangular `overflow: hidden` and self-reports the loss —
    `maskClippingApproximation` plus `maskShape` ("may remain visible in the
    preview"). The report is honest; the output is still wrong.
  - **Correct for contrast:** `drawExportNode()` (raster/PDF) and
    `CanvasView.drawNode()` both build a clip from the `isMaskShape` children's
    silhouettes and draw only the non-mask children. That is the behavior the
    other two paths should match.
- Approach (hypothesis, not yet implemented): SVG emits a `<clipPath>` into the
  existing `defs` array built from the union of the mask children's silhouettes
  (reuse the path-data emitters, mirroring `appendExportSilhouette`'s additive
  union), references it as `clip-path="url(#…)"` on the group's `<g>`, and omits
  `isMaskShape` children from the body. Semantic HTML uses CSS `clip-path` from
  the same silhouette where the shape is expressible, and keeps the existing
  report entry only for cases that genuinely fall back.
- **Round-trip caveat to state plainly in the entry that closes this:** the SVG
  importer does not read `clip-path` (it is an open P0 in
  `WEB-SVG-FIDELITY-INVENTORY.md`). So an exported mask will render correctly in
  browsers and Preview but re-import into EXP unclipped until that lands. This is
  a fidelity tool; do not close this claiming a round trip that does not exist.
- Implementation 2026-09-03 (SVG only): `ExportRenderer.svgElement()`'s `.group`
  case now branches on `node.isMask`. It builds the clip from the mask children's
  silhouettes, emits `<clipPath clipPathUnits="userSpaceOnUse">` into the existing
  `defs` array, wraps the non-mask children in `<g clip-path="url(#…)">`, and
  omits every `isMaskShape` child from the output.
  - **Shared silhouette, not a second implementation.** `appendExportSilhouette`
    and `nsPath` moved from instance methods on `ExportRenderView` to `static`
    (they were always pure geometry — no drawing context), so the SVG exporter
    calls the SAME silhouette builder the raster exporter clips with. Per-corner
    radii, nested groups, rotation and flip therefore arrive already resolved and
    the two exports cannot drift. Winding agrees too: `CGContext.clip()` and
    SVG's default `clip-rule` are both nonzero. New helper
    `svgPathData(_ path: CGPath)` serializes that CGPath as SVG path data.
  - **The clip is nested INSIDE the wrapper `<g>`, deliberately.** SVG's rendering
    order is filter → clip, so `clip-path` alongside `filter` on one element would
    clip the node's own drop shadow. The raster path clips inside its effects
    (`drawExportNodeContent` runs within `drawExportNode`'s effect setup) and lets
    the shadow spread past the mask. The inner `<g>` still inherits the wrapper's
    rotate/flip transform, so clip and content stay registered.
  - An empty clip (every mask shape hidden) emits no clip at all, matching
    `drawExportNode`'s `if !clip.isEmpty` guard — a mask group must not blank its
    content because its mask shape was hidden.
  - Both `EXP [design]` and `EXPThumbnail` schemes build clean (ExportRenderer is
    a shared file); no new warnings in the touched files.
- Implementation 2026-09-23 (semantic HTML — the remainder that kept this open):
  the mask group now emits CSS `clip-path: path("…")` built from the SAME
  `appendExportSilhouette` union, and mask-shape layers stop being DOM elements.
  - **One silhouette, one serializer, three surfaces.** The CGPath→path-data
    serializer moved from a private instance method on `ExportRenderer` to
    `ExportRenderView.exportPathData(_:)` (static, internal) beside the silhouette
    builder. SVG path data is verbatim the CSS `path()` grammar, so the SVG
    `<clipPath>`, the raster `CGContext.clip()`, and the semantic-HTML
    `clip-path: path(...)` serialize identically and cannot drift — same
    nonzero winding on all three (CSS clip-path's default fill rule).
  - **Coordinate space is free, not computed.** Child frames inside a group are
    group-local and y-down; CSS `path()` measures from the element's border-box
    top-left with y down. A zero offset into `appendExportSilhouette` lands the
    clip in exactly the reference space CSS expects — no flip, no translation.
  - **`overflow: hidden` is gone, deliberately.** `clip-path` clips the whole
    element; keeping `overflow` beside it would re-clip a silhouette that
    legitimately runs past the group's bounds, where SVG and raster do not. An
    EMPTY silhouette (every mask shape hidden) emits no clip at all — the same
    rule as the SVG half's `if !clip.isEmpty` guard.
  - **Mask shapes leave the DOM, CSS, and id space together.** `render`'s group
    branch filters `isMaskShape` children (the "real shape over the top"
    artefact), `CSSWriter.append`/`appendState` skip their rules, and
    `collectDOMIDs` mirrors the skip so a relationship AIMED at a mask shape is
    reported `unresolvedRelationship` instead of emitting a dangling aria
    attribute — the DOM-id collector and renderer must agree, or every
    relationship silently becomes unresolvable.
  - **The fidelity report tells the new truth.** `maskClippingApproximation` is
    retired. Each acting mask shape reports whether its silhouette is the
    authored outline or the shared helper's bounds-rectangle fallback
    (text/image/line/open-path masks), an orphaned `isMaskShape` flag outside
    any mask group still reports as an ordinary layer, and the one genuine
    cross-surface drift is disclosed: a mask group with an auto-padding
    background paints it INSIDE the clip in CSS, where SVG/raster keep the
    padding box outside the mask (`maskAutoPadding`).
  - **The check that guards this had been un-runnable since BUG-065.** The
    golden fixture passed a bare `RGBAColor` where `PathShape.stroke` became a
    `Paint`, so `verify_semantic_html_package.sh` had not compiled — or run —
    since that commit. Fixed, and the manifest-only golden re-minted with the
    story recorded at the assertion: every embedded digest (design.json,
    tokens, CSS, HTML, README) still matches byte-for-byte; only the manifest's
    own serialization drifted, verified by generating from pre-BUG-062 code and
    comparing. The suite gained `Fixture.maskGroupDocument()` (diamond-polygon
    exact silhouette asserted VERBATIM in group-local coordinates, text-layer
    bounds fallback asserted verbatim, ellipse curves, auto-padding drift
    report, orphan flag, relationship-to-mask-shape resolution) and compiles
    `ExportRenderer` + paint deps now, so the check asserts the real shared
    silhouette rather than a parallel one.
  - Both schemes build clean; zero warnings in every touched file (5 files).
    Pattern suite 86/86 (SVG output byte-identical — the serializer hoist is
    output-neutral); semantic package check all-ok including the pre-existing
    goldens.
- **Round-trip caveat, unchanged and still true:** the SVG importer does not
  read `clip-path` (open P0 in WEB-SVG-FIDELITY-INVENTORY.md), so an exported
  mask renders correctly in browsers and Preview but re-imports into EXP
  unclipped. The semantic-HTML half adds the same class of caveat on the OTHER
  side: importing exported semantic HTML back is not a supported round trip.
- Acceptance: exporting a mask group to SVG produces no visible mask-shape
  geometry and clips the content to the mask silhouette; the same board exported
  to PNG and to SVG match visually; a mask shape at full opacity behaves
  identically to one at zero alpha (the workaround becomes unnecessary);
  semantic HTML either clips correctly or reports precisely what it approximated;
  non-mask groups are byte-identical to before.

### BUG-058 — Floating Sanaa trays can cover app-authored popovers
- Type: bug
- Priority: P1
- Area: chrome · windows · accessibility
- Status: **done — owner verified resolved 2026-09-02; Debug/Release builds and
  focused source gate pass**
- Repro/Detail: In multi-window mode, open the Inspector colour picker while a
  floating Sanaa tray overlaps it. The tray can draw over the picker because the
  owner-verified palette windows intentionally use `NSWindow.Level.floating`, while
  some SwiftUI/AppKit popovers arrive at an ordinary window level. The defect is not
  specific to colour: any app-authored transient surface with the same ordering can
  be covered by a sibling tray.
- Fix: one `expTransientWindowLevel()` seam promotes app-authored popover windows to
  the system pop-up-menu level without demoting the floating trays. It is applied to
  both colour/paint wells, the font picker, custom component-state naming, and the
  canvas gradient-stop editor. EXP's child-window field tips use the same level.
  Native `NSMenu`/SwiftUI `Menu` surfaces already use system transient ordering.
- Acceptance: with overlapping floating trays, each custom popover and field tip is
  wholly visible above every tray; native dropdown/menu/context-menu surfaces remain
  above trays; Escape, outside-click dismissal, keyboard focus, window dragging,
  app deactivation, and glued-tray behavior are unchanged on one and two displays.

### BUG-059 — Active Sanaa response reader stays beneath floating trays
- Type: bug
- Priority: P1
- Area: chrome · windows · accessibility
- Status: **done — owner verified the overlapping response experience 2026-09-02;
  Debug build and focused response-window gate pass**
- Repro/Detail: Open a full Sanaa response in multi-window mode and overlap it with
  a floating panel tray. Clicking the reader makes it key but the reader remains at
  `.normal`, below the `.floating` tray, so the active reading surface is obscured.
- Fix: the existing reader window delegate raises only a key reader to `.floating`
  and returns it to `.normal` on resign. It therefore joins the tray ordering while
  active without becoming an always-on-top palette; menus/popovers remain above both
  at `.popUpMenu`.
- Acceptance: an active reader orders above all floating trays; focusing a tray or
  document returns the reader below the trays; repeated open/focus, Command-W focus
  restoration, glued trays, app deactivation, and one/two-display behavior remain
  correct; transient menus and popovers still order above the reader.

### BUG-057 — Automatic artboard placement can cover loose wall artwork
- Type: bug
- Priority: P1
- Area: canvas · model · Sanaa
- Status: **done — owner verified 2026-08-31; focused model regression plus
  full unsigned Debug and optimized Release builds pass.**
- Repro/Detail: Put rectangles, text, or a brainstorm group directly on the wall
  rather than inside an artboard. Add an artboard from the toolbar, paste or
  command-duplicate an artboard, or ask Sanaa to create/duplicate a same-page
  variation. These paths could place the new board over the loose material. The
  toolbar and Sanaa only considered existing artboard bounds; paste and Duplicate
  used fixed `40,40` / `20,20` offsets.
- Root cause / implementation: `Document.contentBounds(on:)` is intentionally
  artboard-only (fit/centering should not change), but it had also become the
  implicit placement policy. A new `availableArtboardFrame` policy searches to
  the right from each path's preferred frame, treating existing artboards and
  visible top-level nodes with no owning artboard as obstacles, including group /
  mask descendant geometry. It preserves the configured artboard spacing. Hidden
  wall layers and artboard-owned children do not reserve duplicate space. Add,
  paste, command Duplicate, and Sanaa's automatic create/duplicate paths now use
  the shared policy; multi-artboard paste/duplicate preserves the copied set's
  relative layout. Explicit Sanaa coordinates, the Artboard drawing tool, and
  Option-drag duplication remain direct so the designer can intentionally put a
  board around wall content or place it under the pointer.
- Regression gate: `scripts/verify_canvas_pages.sh` exercises a visible loose
  wall node, an artboard-owned node, and a hidden wall node through the real
  document policy. It passes, and the full app Debug build succeeds.
- Acceptance: On a page with loose wall shapes/text/groups to the right of an
  artboard, toolbar Add, paste, command Duplicate, and a Sanaa same-page
  create/duplicate all land beyond the occupied material with the configured
  spacing, preserve copied layout and ownership, select the result, and undo in
  one step. Hidden loose layers do not block a slot. Drawing an artboard around
  loose work intentionally still adopts/encloses it, and explicit placement is
  not moved.

### BUG-053 — Raster export silently drops the `noise` and `dissolve` effects
- Type: bug (fidelity/divergence — the failure this tool exists to prevent)
- Priority: P1
- Area: export · effects · canvas
- Status: **done — owner verified resolved 2026-09-01.** Automated effect-export,
  token-bridge, app, and EXPThumbnail gates pass.
- Repro/Detail: Owner built layered light-leak graphics using overlay / color /
  color-dodge layers at various opacities, one of them a blue layer carrying a
  `noise` (feTurbulence) effect. PNG export does not match the canvas: the broad
  soft wash disappears, the periphery crushes to black, a hard-edged dark rectangle
  appears that matches no authored layer, and — the owner's decisive observation —
  *"the blue layer with the noise effect is not registering as color dodge."*
  Evidence screenshots are on disk at `docs/evidence/BUG-053/`, deliberately
  UNTRACKED per the repo's screenshots-are-local-evidence rule.
- **Root cause: three of the six effect kinds are not implemented in the raster
  export path at all.** `Effect.Kind` is
  `dropShadow, innerShadow, layerBlur, backgroundBlur, noise, dissolve`
  (`Document.swift:2361`). `ExportRenderView.drawExportNode` handles exactly
  `dropShadow`, `layerBlur`, and `innerShadow`. It never calls
  `EffectsRender.drawNoise` — that function has exactly ONE call site in the whole
  app, `CanvasView.swift:5906` — and it has no `dissolve` branch.

  | Effect kind | Canvas | SVG export | PNG / JPG / PDF export |
  |---|---|---|---|
  | dropShadow | yes | yes | yes |
  | innerShadow | yes | yes | yes |
  | layerBlur | yes | yes | yes |
  | **noise** | yes | yes | **silently dropped** |
  | **dissolve** | yes | yes | **silently dropped** |
  | backgroundBlur | `backgroundBlurEnabled = false` | n/a | n/a (feature off everywhere) |

  So the canvas and the SVG exporter agree with each other, and the raster exporter
  is the odd one out. The irony is documented in the code: `svgFilter`'s comment
  says its primitive order "mirrors the raster render exactly," and it does — it
  mirrors the CANVAS raster render, which is not the one that writes PNGs.
- **Why the whole image changes, not just the noisy layer.** A full-artboard noise
  layer composited with color-dodge lifts the entire backdrop. Drop it and the
  periphery collapses toward black while the untouched core bloom dominates —
  which is exactly the radial luminance measured on the owner's evidence: export
  2.31× the canvas at the bloom centre, crossing 1.0 near radius 50, 0.34–0.57×
  beyond radius 60. The apparent hue shift is the same story: the green/teal wash
  was a dropped layer's contribution, not a recolouring.
- **The mystery dark rectangle is the same bug, seen from the other side.** A layer
  whose `dissolve` eats most of its pixels renders as the SOLID, hard-edged shape
  underneath when the dissolve is dropped. That accounts for a square-cornered dark
  panel appearing behind a rounded box and matching no layer the owner can find —
  it IS a layer, drawn as authored geometry instead of as the texture it should be.
  Confirm by locating any node with a `dissolve` or `noise` effect near the box.
- Secondary suspect, lower confidence, worth a look once the above is fixed:
  `EffectsRender.drawDropShadow` uses `ctx.setBlendMode(.destinationOut)` for the
  preserve-transparency knockout (`EffectsRender.swift:205`), and the knockout
  closure fills the silhouette with **opaque black**. `.destinationOut` is a
  Porter-Duff compositing mode with no PDF equivalent, and PNG/JPG export
  rasterizes through a PDF intermediate (`ExportRenderer.pngData`). If CoreGraphics
  falls back to Normal when emitting that to PDF, the knockout paints a black
  silhouette instead of erasing one. The owner already tried disabling one
  preserve-transparency shadow without the artifact clearing, which argues against
  this being the cause of the rectangle — but the mode is genuinely unrepresentable
  in PDF, so verify it rather than assume. Test: disable preserve-transparency on
  EVERY drop shadow in the document at once.
  **MEASURED 2026-08-27 while fixing this entry: the PDF behavior is neither
  honored nor black — the knockout draw is silently IGNORED.** A preserve-
  transparency shadow exported pixel-identically to the same shadow without
  preserve-transparency: the shadow stays under semi-transparent fills, so those
  fills export darker than the canvas renders them (canvas knocks out, export
  does not). Fixed in the same pass (see implementation notes); the black-paint
  scenario does not occur.
  The sibling mode `.destinationIn` (the group-noise punch for silhouette-less
  nodes) behaves differently: it **falls back to Normal**, which painted the
  node's content over the grain and leaked noise outside the node's pixels.
  Also fixed — see implementation notes.
- **Decisive test before writing any fix: `docs/EXPORT-FIDELITY-TEST-FIXTURES.md`,
  Fixture A (~15 min).** Build instructions are exact and self-contained — artboard
  size, layer positions, effect values, which exports to take, and a table of what
  each outcome means. In short: three identical rects, one plain, one with a `noise`
  effect at Color Dodge, one with a `dissolve`; export PNG and SVG. Predicted result
  is that SVG matches the canvas for all three and PNG matches only the plain one.
  A failed prediction means this diagnosis is wrong — record that rather than
  adjusting the theory.
- Fix direction: the raster export needs `noise` and `dissolve`, in the canvas's
  order (dissolve first, so every later primitive including shadows sees the
  dissolved node — the order `svgFilter` already documents). The deeper problem is
  that `drawExportNode` and the canvas draw path are separate implementations that
  "mirror" each other by comment; adding two more branches to the copy leaves the
  next effect kind free to go missing the same way. Prefer one shared effect
  pipeline over a fourth hand-kept mirror. See also BUG-054, found the same day,
  which is the same drift in the blur geometry.
- **Implementation 2026-08-27.** `drawExportNode` now draws dissolve and noise in
  the canvas's exact order: dissolve masks clip everything the node draws (shadow
  casters included, so a dissolved node casts a dissolved shadow), drop shadows
  under, inner shadows over, noise last. Two structural pieces were required
  beyond the branches:
  1. *Synchronous turbulence tiles.* The canvas tile cache is deliberately
     non-blocking ("skip this frame, redraw on `tileReadyNotification`") — a
     one-shot export cannot skip a frame, and a cold cache would have reproduced
     exactly this bug's silence. `TurbulenceNoise` gained
     `noiseImageSync`/`dissolveMaskSync` (shared key + builder, shared LRU via a
     `cachedSync` counterpart to `cachedAsync`; no notification posted). The
     canvas render path is unchanged and never calls them.
  2. *PDF-safe composites for the two Porter-Duff sites.* CG honors
     `.destinationIn`/`.destinationOut` only in bitmap contexts; both measured
     behaviors above are fixed for the PDF-intermediate path only: silhouette-less
     noise clips through a content-alpha mask (`CGContext.clip(to:mask:)`, which
     CG emits as a PDF soft mask — the dissolve masks already proved that route),
     and preserve-transparency shadows render whole into a bounded offscreen
     bitmap via the same dance `drawLayerBlur` ships, then composite back. The
     canvas code paths are untouched.
  Quick Look thumbnails compile `ExportRenderer.swift`/`EffectsRender.swift`/
  `TurbulenceNoise.swift` directly, so the fix covers PNG, JPG, PDF export AND
  thumbnails in one change. `Effect.Kind` is now `CaseIterable` so checks can
  enumerate it.
- **Regression gate:** `scripts/verify_effect_export_coverage.sh` compiles the
  real renderer headlessly and passes **6/6** — the automated Fixture A (plain /
  noise-at-Color-Dodge / dissolve, asserting grain, backdrop lift, and speckle),
  an `Kind.allCases` sweep proving every renderable kind changes BOTH raster and
  SVG output vs a no-effect baseline (a future kind an exporter forgets fails
  here; `backgroundBlur` is allowlisted while it is globally feature-flagged
  off), the group-noise punch probe, the knockout probe (distinguishes honored /
  ignored / black), and BUG-054's oversized-layer probe. `verify_svg_token_bridge.sh`
  still passes; Debug builds of the app and EXPThumbnail targets succeed.
- **Historical implementation boundary:** the hand-kept mirror remains — `drawExportNode`
  still duplicates the canvas's effect ORDER by comment (the shared-pipeline
  refactor is future work); shadows on the raster path are still cast from the
  UNBLURRED source while `svgFilter` casts them from the blurred source
  (untested by the fixtures — stacked effects are explicitly out of their
  scope). The owner completed the acceptance and marked the bug resolved
  2026-09-01.
- Acceptance: every `Effect.Kind` renders in canvas, SVG, PNG, JPG, and PDF, or is
  refused at authoring time — no effect is silently ignored by an exporter. A
  regression fixture covering all six kinds exports identically across raster and
  SVG. Adding a new effect kind without wiring every exporter fails a check rather
  than shipping a silent divergence.

### BUG-054 — Effect blur radii live in three different spaces across two render paths
- Type: bug (fidelity/divergence)
- Priority: P2
- Area: export · effects · canvas · perf
- Status: **done — owner verified resolved 2026-09-01.** The silent fail-open is
  fixed and the owner accepted the shipped blur behavior; no residual release
  gate or scheduled follow-up remains.
- **Honest history:** this was first written up as the explanation for BUG-053's
  evidence. It is not. The owner's observation that a noise layer "is not
  registering" led to the real cause. The measurements that pointed here — light
  concentrated from the periphery into the core — are equally well explained by a
  dropped full-artboard noise layer, so this entry is a code-reading finding with
  no confirmed symptom attached. Keep it; do not credit it with BUG-053's evidence.
- Detail: `EffectsRender.maxShadowBlurPx = 200` is a PERFORMANCE guard applied in
  DEVICE space — `min(e.blur * scale, 200)` — and the canvas passes
  `scale: app.zoom` (`CanvasView.swift:5841,5853`) while export passes `scale: 1`
  (`ExportRenderer.swift:806,815`). The surviving model-space blur is therefore
  `min(blur, 200/zoom)` on canvas and `min(blur, 200)` in export: equal only at
  100% zoom. A blur wider than 200pt authored while zoomed out renders in full on
  canvas and truncated in export. A performance guard must not change the picture.
- Two more in the same family:
  1. `EffectsRender.drawLayerBlur` computes
     `sigma = min(200, effect.blur * max(1, deviceScale))`. The canvas passes
     `backingScale` and draws in VIEW space (already zoomed), so a model-point blur
     is multiplied by the backing scale but NOT by zoom, while its `bounds` and
     `pad` are view-space. Canvas layer blur is self-consistent only at 100% zoom;
     export (`deviceScale: 1`, model space) is self-consistent. They disagree by
     construction.
  2. `drawLayerBlur`'s size guards (`maxLayerDimension` 12000, `maxLayerPixels`
     32M) **fail open to `draw(ctx)` — the content with NO BLUR AT ALL**, silently.
     A large heavily-blurred layer is exactly what trips them. Degrading resolution
     is defensible; dropping the effect without a word is not.
- **Test: `docs/EXPORT-FIDELITY-TEST-FIXTURES.md`, Fixture B (~15 min, optional).**
  Exact build instructions and an outcome table live there. In short: two rows of
  four rects, one row with layer blurs and one with drop shadows, at 50 / 150 / 250
  / 400 points; export PNG from three different canvas zooms and at three scales.
  Predicted result is that the 250 and 400 rects are identical in every export
  (both clamped to 200), that exports do not vary with canvas zoom, and that the
  canvas does. `scripts/measure_export_divergence.py` quantifies any pair.
- Acceptance: a blur renders at the same MODEL-space radius on canvas at every zoom
  and in export at every scale. A blur too large to render at full resolution
  degrades in resolution, never in radius, and never silently.
- **Fixed 2026-08-27, the fail-open half:** `drawLayerBlur`'s size guards no longer
  drop the blur. A layer whose full-resolution bitmap would exceed
  `maxLayerDimension`/`maxLayerPixels` now renders at a reduced scale, blurs with
  the proportionally reduced sigma, and composites back at full size — radius in
  model space preserved, resolution degraded. This was BUG-053-class silence: an
  oversized heavily-blurred layer (the kind that trips the guards) exported with
  NO blur at all, and the canvas dropped it the same way. Proven by the
  oversized-layer probe in `scripts/verify_effect_export_coverage.sh` (13,000pt
  layer vs the 12,000pt guard renders blurred, not bare).
- **Historical code-reading observations, not open release work:** (1) the shadow/inner-shadow blur clamp
  `min(blur × scale, 200)` is still applied in DEVICE space, so canvas
  (scale = zoom) and export (scale = 1) agree only at 100% zoom. Moving the clamp
  to model space — `min(blur, 200) × scale` — unbounds the device sigma at high
  zoom, which is the exact "Surface too large"/render-thread hang the clamp was
  added to prevent; it needs the bounded offscreen shadow renderer (the same
  bitmap pattern the BUG-053 knockout fix introduced) before touching the live
  canvas path.
  (2) canvas `drawLayerBlur` still multiplies sigma by backing scale but not by
  zoom while its bounds/pad are view-space, so canvas layer blur is
  model-consistent only at 100% zoom; export is model-consistent. The owner
  verified the real shipped behavior and closed BUG-054 on 2026-09-01, so these
  observations carry no planned implementation date.

### BUG-055 — SVG export drops inner-shadow spread on every shape

- Type: bug (fidelity/divergence)
- Priority: P2
- Area: color · effects · export
- Status: **open — found 2026-08-26 while reviewing the first BUG-034 Stage 2
  attempt. Not fixed.**
- **Found by reading, not by report.** Nobody has hit this in a document yet. It was
  turned up while checking which BUG-034 disclosure cases would remain after Stage
  2. The attempted Stage 2 implementation was later rolled back; this independent
  divergence remains logged so a later session does not rediscover it as a surprise.
- **Divergence:** `ExportRenderer.svgEffectsFilter` emits
  `<feMorphology operator="dilate|erode" radius="|spread|">` in its DROP-shadow
  branch whenever `e.spread != 0`, and emits nothing of the sort in its INNER-shadow
  branch — that branch goes straight from `SourceAlpha` to `feGaussianBlur`. So a
  non-zero inner-shadow spread renders on canvas and in PNG (both call
  `EffectsRender.drawInnerShadow` with `hole: s.path(spread: -spread)`) and vanishes
  in SVG.
- **This runs the OPPOSITE way from BUG-034**, which is what makes it easy to miss.
  BUG-034 was "export shows more than the canvas". This is "the canvas shows more
  than the export". Same founding test fails either way: what you see is not what
  you get.
- Scope, from source reading (NOT from rendering anything):
  - rect / ellipse / image: canvas + PNG apply inner-shadow spread; SVG drops it.
    **This is the live divergence.**
  - polygon / closed path (`.custom` silhouette): `path(spread:)` returns the path
    unchanged, so canvas and PNG ignore it too — all three agree, all three ignore
    it. Consistent, and separately wrong; see the note below.
  - text / group / line / instance / open path: no silhouette, so canvas and PNG
    draw no inner shadow at all. Whether SVG emits one for those nodes was NOT
    checked — if it does, that is a bigger divergence than spread and belongs in
    this entry once someone looks.
- Likely fix, by symmetry with the drop-shadow branch: emit the same `feMorphology`
  on the inner-shadow path with the sign inverted (positive spread on an inner
  shadow shrinks the hole, so it is `erode` where the drop shadow dilates). Confirm
  the direction against a rendered pair before believing that sentence — it is
  reasoning about the code, not an observation.
- Second, separable half: `.custom` silhouettes ignore inner-shadow spread on both
  the canvas and PNG. The rolled-back BUG-034 Stage 2 attempt introduced a possible
  alpha-mask mechanism, but it proved unsafe and no longer exists in the source.
  Any future inner-shadow work needs its own bounded design and verification.
- Acceptance: an inner shadow with a non-zero spread renders the same in canvas, PNG
  and SVG within antialiasing tolerance, in both spread directions; a document
  importing inner-shadow spread from CSS/Figma/SVG still round-trips it untouched;
  and if the fix cannot cover a shape class, the Inspector says so rather than the
  canvas quietly disagreeing (the existing BUG-034 Stage 1 pattern).

### BUG-052 — Reveal in Layers and layer-tree commands lose the live floating panel
- Type: bug
- Priority: P1
- Area: layers · chrome · multi-window
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass; status synced 2026-09-22 from the ROADMAP record)
- Repro/Detail: In Multi-Window mode, select a canvas object whose row is nested or
  outside the visible Layers range and invoke Reveal in Layers. The floating Layers
  panel does not reliably expand/scroll to it. View ▸ Expand All Layers and Collapse
  All Layers cross the same connection and can target the wrong/no panel after dock
  ↔ tray, collapse/reopen, or active-document changes.
- Root cause/fix: the canvas stored two `@ObservationIgnored` closures installed by
  whichever `LayersPanel` view appeared last. Those closures captured view-local
  state and a `ScrollViewProxy`; when SwiftUI replaced that dock/tray tree, the
  command could keep calling a dead proxy with no observable lifecycle handoff. The
  callbacks are replaced by one sequenced `AppState.LayersPanelCommand` request that
  exactly one currently mounted Layers surface consumes. A request remains pending
  if Reveal has just created or uncollapsed the panel, so its new view consumes it on
  appearance. Reveal now distinguishes panel membership from visible content: it
  activates/expands a dock tab or creates/uncollapses the floating tray before asking
  the live list to open ancestors and scroll. Source-editor Layers uses the same route.
- Acceptance: in Single-Window and Multi-Window modes, Reveal in Layers opens a
  hidden Layers surface, activates it when it is an inactive dock tab, expands a
  collapsed floating section, opens every ancestor group/section, and centers a
  single selected row. Repeat after switching modes and active documents; only the
  correct document panel moves. View ▸ Expand/Collapse All works in docked,
  floating, and source-editor Layers. Ordinary canvas selection still opens required
  ancestors but never auto-scrolls. No duplicate request or scroll hang returns.

### BUG-051 — Floating panels do not return to the front across displays when EXP is reactivated by a canvas click
- Type: bug
- Priority: P1
- Area: chrome · workspace · multi-window
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass; status synced 2026-09-22 from the ROADMAP record)
- Repro/Detail: In Multi-Window mode, leave EXP's document on the main display and
  trays on a second display. After another app covers the second display, clicking
  and working on EXP's canvas does not bring those trays forward there. Command-Tab
  to EXP does, producing two inconsistent activation paths.
- Root cause/fix: tray windows were ordinary-level `NSWindow`s. They were shared and
  non-main, but nothing gave them palette ordering across display window stacks.
  Every tray is now an active-app floating palette and hides when EXP deactivates;
  AppKit therefore restores all trays above ordinary windows when EXP reactivates,
  whether activation came from Command-Tab or clicking the canvas. The document
  window remains main/key for canvas keyboard input.
- Acceptance: place independent and glued trays on a second monitor, cover them by
  activating another app, then reactivate EXP once by clicking its canvas and once
  by Command-Tab. Both routes restore every tray at its saved frame above ordinary
  windows without stealing canvas keyboard focus. Deactivating EXP hides its trays
  so they never float above the active application. Verify multiple EXP documents,
  tray text fields, panel drag/resize/glue, and Window-menu focus.

### BUG-050 — A layer selected in Layers does not consistently receive arrow-key nudges
- Type: bug
- Priority: P1
- Area: layers · canvas · keyboard
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass; status synced 2026-09-22 from the ROADMAP record)
- Repro/Detail: Click a buried layer in the Layers panel, then press an arrow key.
  Depending on which panel control previously owned focus, the layer may not move.
  This is especially costly when higher layers cover it, because canvas hit-testing
  selects the covering layer instead.
- Root cause/fix: Layers uses custom tap rows rather than native `List` selection,
  so AppKit did not reliably return first-responder ownership to the canvas after a
  row click. The first fix explicitly focused the document canvas and solved
  Single-Window mode, but owner verification exposed the missing window half: in
  Multi-Window mode the floating Layers tray remained the **key window**, so changing
  first responder inside the inactive document window could not redirect keyboard
  events. A row selection now makes its document window key and then focuses that
  canvas; the trays remain visually forward as non-key floating palettes.
- Acceptance: one click on any visible Layers row followed immediately by an arrow
  moves that layer by one point; Shift-arrow moves by ten. This works after focus
  was in the Inspector, from both docked and floating Layers panels, and
  for nested or visually covered layers. The click remains a normal accessible layer
  selection and does not start a move. Double-click rename and panel text fields can
  still reclaim key focus when deliberately invoked.

### BUG-056 — Transparent gradients diverge through the PDF intermediate
- Type: bug (fidelity/divergence — same family as BUG-053)
- Priority: P2 (v2.5 follow-up)
- Area: export · color · gradients
- Status: **deferred from v2.4 by owner decision 2026-08-31. The original
  opaque/stepped falloff and layered opacity/texture defects are repaired; the
  remaining colored-ring case is accepted as an edge case for this release.
  Resume in v2.5 by adding the focused failing fixture before changing code.**
- Repro/Detail: Owner extended the BUG-053 test file (FX-A-2: three panels of
  overlapping radial-gradient glows with noise effects and blend modes) and found
  the PNG export nothing like the canvas: gradients that fade to transparent
  rendered as hard-edged fully-saturated blobs, overlaps showed hard seams, blend
  modes looked lost (screenshot 2026-08-28 8.31 AM).
- **Root cause is in CoreGraphics, not EXP: CG's PDF emitter drops CGGradient stop
  ALPHA.** Proven at the raw-API level (2026-08-28): a bare `CGContext(PDF)` +
  `drawRadialGradient` with stops alpha 0.9→0.0 produces a fully opaque gradient —
  no EXP code in the path. PDF shading functions have no alpha component and CG
  flattens stop alpha to opaque rather than synthesizing a soft mask. Wrapping the
  draw in a transparency layer does not help (measured). Bitmap contexts (the live
  canvas) are exact; SVG export emits `stop-opacity` and is exact. So canvas and
  SVG agreed while PNG, JPG, PDF, and Quick Look thumbnails (all PDF-intermediate)
  silently flattened every gradient-to-transparent since gradients shipped. The
  BUG-053 fixture could not catch it — Fixture A uses solid fills only.
- Implementation 2026-08-28: `PaintRender.fill`/`fillRect`/`drawGradient` gained a
  `pdfSafeAlpha` flag. When set (all `ExportRenderer` call sites; the canvas keeps
  the default false — it is correct as-is) and any stop has alpha < 1, coverage is
  rendered as a rect-sized white×alpha RGBA bitmap and applied with
  `CGContext.clip(to:mask:)` — the PDF soft-mask route the dissolve and
  content-alpha masks already proved — while the COLOR ramp draws as an opaque
  vector shading. The mask is capped (4096 px max dimension, 8M px) so huge
  gradients cannot allocate huge bitmaps; a smooth ramp resamples gracefully.
  Symmetry note: for stops that vary color AND alpha, both routes show the
  lerped hue under lerped coverage, so canvas and export agree.
- **Follow-up 2026-08-28 (owner's 2× export, "still a little choppy"):** the PDF
  rasterizer nearest-samples the soft mask when scaling it — a 1×-baked mask at
  2× export advanced the falloff in uniform 2px runs (measured run-length
  histograms; 3px runs at 3×). Setting `interpolationQuality` on the rasterizing
  context changes nothing, so the mask is now baked at **3× supersample** (same
  caps; `drawLayerBlur`-style `scaleBy(scale, -scale)` CTM — the original mask
  CTM omitted the scale factor and worked only at 1×). Post-fix run-length
  distributions match a direct canvas-truth bitmap at 2× and 3× (max run 4 vs
  truth's 3 at 2×; quantization itself produces runs of 1–4).
- Regression gate: the `gradientAlphaThroughPDF` probe in
  `scripts/verify_effect_export_coverage.sh` (added as its seventh check; the
  suite now contains eight checks) renders a radial
  white 0.9→0 gradient, exports PNG, and compares five radii against a
  direct-bitmap render of the same gradient within ±3/255, plus asserts real
  falloff so the flat-opaque regression fails loudly, plus asserts at 2× and 3×
  that no run of ≥6 identical pixels appears in the falloff (the stepping
  signature the supersample fixes).
- **Remaining edge case found 2026-08-31:** the owner's WPS banner now exports
  accurately when a single effect/texture is present, and the previous thick
  outline plus background opacity/texture errors are gone. With many layers,
  however, the radial glows around the WPS mark gain vivid magenta/green/cyan
  rings that are absent on canvas. Read-only inspection of the live artboard found
  the repeated production pattern: an opaque saturated center, a saturated but
  alpha-zero stop near 0.32/0.33, then transparent black near 0.584, on nodes at
  0.2–0.93 opacity using Color Dodge, Overlay, Hue, Color, and Screen. The current
  PDF-safe path builds an opaque color shading from the stops and applies alpha as
  a separate mask. That preserves saturated RGB into the nearly-transparent
  falloff instead of reproducing the canvas bitmap's coupled/premultiplied RGBA
  interpolation; the layer blend modes can amplify that low-alpha color into a
  ring. The existing white 0.9→white 0 normal-blend fixture cannot expose this,
  and the blended-noise fixture samples only its center, not the falloff boundary.
  Treat this as the leading, code-backed hypothesis until a focused exporter
  fixture reproduces it. Acceptance now also requires differently colored
  alpha-zero stops, the 0.32→0.584 transition, stacked radial gradients, node
  opacity, and the production blend modes to match direct canvas truth without a
  colored annulus.
- Not claimed: gradient strokes (the model's strokes are solid `RGBAColor` —
  nothing to fix); text fills (attributed strings, solid only). Owner gate:
  re-export FX-A-2 and the original light-leak file and compare against the
  canvas at 1× and 2×+ (the mask is resolution-capped — at extreme export scales
  the alpha ramp softens slightly; the color ramp stays vector at every scale).

### BUG-049 — Keyboard point moves leave path bounds, hit-testing, and shadows stale
- Type: bug
- Priority: P1
- Area: canvas · vector · effects
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass; status synced 2026-09-22 from the ROADMAP record)
- Repro/Detail: Select several path points and move them with the arrow keys. The
  anchors move, but the object's selection box remains at its old frame. Geometry
  beyond that frame cannot be clicked and a drop shadow is clipped to the stale
  paint bounds (owner screenshot 2026-08-24).
- Root cause/fix: pointer point drags normalized the path frame at gesture close,
  but keyboard nudge, Inspector rotation, and point deletion wrote path coordinates
  directly and never ran that normalization. Frame refitting is now a shared in-place
  operation used by every point-edit route before the same single undo commit.
- Acceptance: arrow-nudge one or several anchors beyond every side of the original
  frame; the bounding box follows, all moved geometry remains clickable, and an
  outside drop shadow is fully painted. Repeat with Inspector point rotation and
  deletion, a multi-contour outlined-text path, and a rotated/flipped nested path.
  Each command remains one undo step and the rendered path does not jump.

### BUG-048 — Placed SVG `stroke-dasharray` imports as the wrong stroke pattern
- Type: bug
- Priority: P2
- Area: import · SVG · vector
- Status: **done — owner verified resolved 2026-09-02**
- Repro/Detail: Owner found during FEAT-031 export verification that placing an
  SVG carrying `stroke-dasharray` does not reconstruct the dashed/dotted stroke
  correctly. The same exported SVG renders correctly in a browser, so this is the
  editable SVG import path, not the SVG emitter or arrow/end-cap model.
- Root cause: confirmed in source. `SVGImporter.Style` has no stroke-pattern/dash
  field, `presentationAttributeKeys` omits `stroke-dasharray`, and `resolveStyle`
  never interprets it. Imported `LineShape` / `PathShape` therefore keep their
  default solid `StrokePattern` regardless of the SVG declaration.
- Implementation 2026-08-25: `SVGImporter.Style` gains `strokePattern`,
  `stroke-dasharray` joins `presentationAttributeKeys` (so it arrives from a
  presentation attribute, an inline style, or a matched stylesheet rule — all three
  flow through the same `props` dictionary), `resolveStyle` interprets it, and both
  `PathShape` and `LineShape` construction carry it through.
- **Read by RULE, not by matching EXP's own numbers.** EXP exports Dot as a
  zero-length dash with a round cap (`0.001 <gap>`) — the standard SVG dot idiom —
  and Dash as `<dash> <gap>` with a butt cap. The importer reads any array by that
  same rule, so a third-party dashed line imports as dashed rather than as "not our
  numbers, therefore solid." A dash length of effectively zero is read as Dot even
  when the cap is butt, where the author's own file would have painted nothing: the
  nearest EDITABLE intent is a dot.
- **Verified by table, not by eye.** The mapping was run standalone against 14 cases
  including EXP's own dashed and dotted exports at two stroke widths, comma and
  whitespace separators, `px` units, single-value arrays, all-zero arrays, `none`,
  and an unparseable value. All 14 match — importantly, EXP's own exports round-trip
  to the preset they were written from.
- **Optional future enhancement, not part of this closed bug: the import report.** An array EXP
  cannot represent (a four-value rhythm, say) is approximated to the nearest preset
  rather than announced. `SVGImporter` deliberately imports only Foundation and
  CoreGraphics and has no report channel — `Context` is passed by value, so notes
  collected during a parse do not reach the caller. Adding one is its own small
  piece of work (a returned notes array threaded through the entry point, or a
  summary surface at the place-SVG action) and should be logged as such rather than
  bolted on here. The owner accepted that bounded limitation 2026-09-02: authored
  dashes work in EXP and exported SVG renders correctly in Preview and browsers;
  Illustrator's differing behavior is downstream interoperability rather than an
  EXP release failure.
- Acceptance: placing SVGs with `stroke-dasharray` supplied as a presentation
  attribute, inline style, or matched stylesheet rule reconstructs EXP's Dash or
  Dot preset when the array matches one of those semantics. EXP's own dashed and
  dotted SVG exports round-trip to the same editable `StrokePattern`; exported SVG
  renders correctly in Preview and browsers. Stroke cap, markers, opacity,
  transforms, and geometry remain unchanged. Reporting approximation of arbitrary
  custom arrays is a separate optional enhancement.

### BUG-047 — Artboard-bound snapping cannot catch a layer approaching from the wall
- Type: bug (incomplete shipped behavior)
- Priority: P2
- Area: canvas · snapping · input
- Status: **done 2026-08-21 — owner verified.**
- Repro/Detail: Tester request relayed by the owner 2026-08-21: add a subtle,
  default snap to artboard bounds. The canvas already claimed this behavior, but
  `snapNodeOffset` took candidates only from `owningArtboard(of:)`. A wall layer
  does not acquire an owner until it overlaps more than 50%; when it is flush
  OUTSIDE an artboard it has zero overlap. So the exact placement where the snap is
  most useful could never see that artboard. Snapping inside an already-owned board
  worked, which hid the gap.
- Root cause/fix: artboard candidates now come from a selection-box probe expanded
  by the existing magnetic threshold (6 screen points). Any board the selection
  touches or is genuinely close to contributes its edges and centres; a far-away
  board that merely shares an x/y coordinate cannot pull the drag. With Smart
  Guides on, the existing dashed guide is drawn across the matched artboard bound.
  The snap box now uses the same visual-bounds path as Align, so nested, rotated and
  flipped selections do not snap from a stale parent-local frame.
- Related bug fixed in the same gate: BUG-036(b) made whole-pixel snapping a separate
  preference in the UI, but `mouseDragged` used `pixelSnap == false` as a reason to
  bypass `snapNodeOffset` entirely. That quietly disabled ruler guides, grid/layout
  grid, element guides, and artboard bounds along with pixel rounding. The gesture
  now has two explicit decisions: ⌘ bypasses all snapping temporarily; the persisted
  pixel preference controls only whole-point rounding.
- Acceptance: drag a shape from the wall toward each outside edge of an artboard and
  it catches flush within 6 screen points; the same edges and centres still catch
  from inside. With Smart Guides on, the matched artboard line appears; with it off,
  no line appears. Turn Snap to Whole Pixels off and confirm artboard/ruler/element
  snapping still works while free movement can remain fractional. Hold ⌘ and every
  snap is bypassed. A rotated shape and a nested selection snap by their visible
  bounds. A distant artboard sharing only one coordinate does not exert a pull.

### BUG-024 — The canvas ignores the first click after focus moves to it
- Type: bug
- Priority: P1
- Area: canvas · chrome · input
- Status: **closed 2026-08-11 — DUPLICATE of BUG-025.** Owner, after building the
  Wave 1 fixes: *"I can't seem to get close to that feeling of the tools not
  responding. So I think we got it."* No repro exists that does not involve
  Option-drag, which is what BUG-025 turned out to be. Two lessons recorded rather
  than quietly dropped: (1) this entry was created by splitting ONE owner report into
  two bugs on the strength of a guess about the cause, and the guess was wrong on both
  counts — the split and the mechanism; (2) the `acceptsFirstMouse` hypothesis was
  written into the backlog as though it were a finding, and a later session could
  easily have implemented it. Prefer "cause unknown, here is the observation" over a
  confident-sounding hypothesis that has not been checked against the source.
- Repro/Detail: Owner report 2026-08-11. "Sometimes clicking or actions only happen
  the second time." Owner notes other apps do not behave this way, so it is not a
  macOS convention being followed.
- **HYPOTHESIS DISPROVEN — do not re-file it.** The entry below guessed a missing
  `acceptsFirstMouse(for:)`. Checked the source before writing any code:
  `CanvasView.swift:149` already has `override func acceptsFirstMouse(for:) -> Bool
  { true }`, and `:148` already returns true from `acceptsFirstResponder`. `mouseDown`
  additionally calls `window?.makeFirstResponder(self)` on every click, with a comment
  explaining it exists precisely so a click reclaims keyboard ownership from a panel.
  All three of the obvious causes are therefore already handled.
- **AND the reported evidence may all belong to BUG-025.** Re-reading the owner's
  report, the whole paragraph is about Option-drag: *"especially with the drag to
  duplicate while holding down the option key... it works only if I have the button
  pressed for a time before moving."* BUG-025 is now confirmed and fixed, and it
  produces exactly a "nothing happened, do it again" symptom. So this entry may have
  been over-read from a single report describing one bug.
- **NEEDED BEFORE MORE WORK:** a repro that does NOT involve Option-drag. If the
  owner cannot reproduce a swallowed first click once BUG-025 is verified, close this
  as a duplicate rather than leaving a speculative bug open.
- Hypothesis: `CanvasNSView` almost certainly does not override
  `acceptsFirstMouse(for:) -> true`. By default AppKit treats the first click in an
  inactive window/view as a pure activation click and swallows it. This would fire
  constantly given the owner runs floating panel trays across multiple monitors —
  every trip from a panel back to the canvas costs a click. Check
  `acceptsFirstResponder` and the window's `acceptsMouseMovedEvents` in the same
  pass. Verify against `NSView.acceptsFirstMouse(for:)` documentation before
  changing, since returning true unconditionally can make destructive actions
  fire on an activating click — gate it to selection/drag, not to delete-like
  operations.
- Acceptance: with focus in any panel or floating tray, a single click on a canvas
  shape selects it. Same for starting a marquee, a drag, and a tool press. No
  destructive action becomes reachable on an activation click. Verified in both
  single-window and multi-window workspace modes.

### BUG-025 — Option-drag to duplicate requires precise, unforgiving key/mouse timing
- Type: bug
- Priority: P1
- Area: canvas · input
- Status: **done — owner verified 2026-08-11** ("feels much smoother and less picky, exactly what I'm expecting to happen")
- Root cause CONFIRMED in source: `CanvasView.mouseDown` read
  `event.modifierFlags.contains(.option)` ONCE and, if set, called
  `duplicateSelectedInPlace` immediately, before any drag threshold. macOS delivers
  `flagsChanged` and `mouseDown` as SEPARATE events, so pressing Option and the mouse
  button at nearly the same instant gives a nondeterministic order — press Option a
  hair late and the flag reads false and you get a move. That is precisely the
  owner's "sometimes I must hit the key and mouse down at more of the same time, or
  slightly staggered." A second, quieter bug fell out of the same line: duplicating at
  mouseDown meant a plain Option-CLICK with no movement minted a copy and, because it
  set `didEdit`, registered an undo step for it.
- Fix applied: the duplicate decision is DEFERRED out of `mouseDown` and re-sampled
  live in the `.nodes` case of `mouseDragged`, so Option can be pressed before
  mouse-down, after mouse-down, or mid-drag, and releasing it mid-drag reverts to a
  move. New `setDragCopy(_:startDoc:)` flips the gesture by rewinding to
  `dragBaseline` and re-applying, rather than trying to surgically delete the copies —
  the baseline is the model as of mouseDown, so it is immune to whatever else the drag
  has touched (artboard membership, reparenting, snapping). It runs only when the
  modifier actually changes, never per drag tick. Origins are re-read after a flip
  because duplicating swaps the selection to new ids. Undo is unaffected: gesture undo
  is registered once at mouseUp from `dragBaseline` and `withNodes` mutates live
  without registering, so any number of mid-drag flips still yields exactly one step,
  named for whichever state the drag ended in. Per-gesture state cleared in `mouseUp`.
- Repro/Detail: Owner report 2026-08-11. Holding Option and dragging a shape to
  duplicate it only works if Option is held for a moment before the drag begins, or
  if key-down and mouse-down land close to simultaneously — sometimes slightly
  staggered. Otherwise the drag moves the original instead of duplicating. Owner:
  "other programs respond to this so check the timing."
- Hypothesis: the Option modifier is read once, latched at `mouseDown`, rather than
  sampled live. Every other app that gets this right re-reads
  `NSEvent.modifierFlags` on each `mouseDragged` and can flip a move into a
  duplicate mid-gesture (and back). Fix shape: decide duplicate-vs-move at the
  moment the drag threshold is crossed, and keep watching `flagsChanged` for the
  duration of the drag so pressing or releasing Option mid-drag updates the
  operation. This is likely the same class of problem as BUG-024 but a distinct
  cause — fix both, do not assume one fix covers the other.
- Acceptance: Option can be pressed before mouse-down, after mouse-down but before
  moving, or mid-drag, and each produces a duplicate. Releasing Option mid-drag
  reverts to a move. One undo step per completed gesture. Same behavior for
  Option-drag of points, groups, and component instances.

### BUG-026 — Gradient stop handles need off-center or repeated clicks to activate
- Type: bug
- Priority: P1
- Area: color · inspector · input
- Status: **done — owner verified 2026-08-11**
- Root cause CONFIRMED in `Color/PaintEditor.swift` → `GradientBar`, and it was not
  a tolerance problem at all. Markers were centred at `position * w` and drawn with
  `.offset(x: x - 7)`, so the stops at position 0.0 and 1.0 — which EVERY gradient has
  by default — hung half outside the bar's rect. The drag gesture carries
  `.contentShape(Rectangle())`, which limits hit-testing to that rect, so the
  overhanging half of each end marker was VISIBLE BUT NOT CLICKABLE. Clicking the
  outer half of an end stop did nothing at all; clicking slightly inward worked. That
  is precisely the owner's "the gradient points seem to need to be active slightly
  off-centre of the actual circle."
- Second bug found in the same lines: the grab tolerance was `0.05` in NORMALISED
  units, i.e. 5% of the bar's width — so how easy a stop was to grab silently changed
  with the panel width. Third: `setPosition` ran on the very first `onChanged`, so
  grabbing a stop anywhere but dead centre teleported it under the cursor.
- Fix applied: the usable track is inset by the marker radius so a stop at 0 or 1 sits
  fully inside the bar and is hittable across its whole width; tolerance is expressed
  in POINTS (12pt = a 24pt target, per WCAG 2.2 §2.5.8 Target Size (Minimum) — the
  marker still READS as 14pt, only the grab area grew) and converted through the
  track, so it no longer varies with panel width; and a `grabOffset` is recorded on
  grab so dragging a stop moves it relatively instead of snapping it to the cursor.
- **NOT addressed — still open:** (a) keyboard focus cannot reach or move individual
  stops. The selected stop's position is editable via its numeric field, but SELECTING
  a different stop is pointer-only, so this control is not yet keyboard operable. That
  is a real gap against the original acceptance and needs its own entry or a follow-up
  here — do not treat this fix as closing it. (b) Adding a stop now requires clicking
  at least 12pt from an existing one; a dedicated Add control would be the durable
  answer if that proves annoying.
- Repro/Detail: Owner report 2026-08-11. In the gradient stop bar, clicking the
  visible center of a stop often does nothing; the stop only activates when clicked
  slightly off-center, or after several clicks. Makes recoloring a stop feel broken.
- Hypothesis: the hit-test rect for a stop is offset from where the stop is drawn —
  likely the drawn marker is centered on the stop position while the hit region is
  laid out from the marker's leading edge (a half-width offset), or a drag gesture
  is consuming the click before the tap recognizer sees it. Compare the draw origin
  and the hit origin directly rather than adjusting tolerances by feel.
- Acceptance: a single click anywhere within the drawn stop marker selects that
  stop and opens its color for editing. Hit target meets the 24×24 CSS-pixel
  minimum spirit of WCAG 2.1 AA §2.5.5 Target Size (Enhanced is AAA; AA §2.5.8 in
  2.2 is 24×24 — record which we are holding ourselves to). Keyboard focus can
  reach and move each stop.

### BUG-027 — Point-select tolerance biases too hard toward the base point
- Type: bug
- Priority: P1
- Area: canvas · vector · input
- Status: **done — owner verified 2026-08-11**
- Root cause CONFIRMED in `CanvasView.hitTestPathPoint`: the function returned the
  moment ANY anchor fell inside `handleGrab` (12pt), before the handle loop ran at
  all. So the anchor owned its entire 12pt radius outright and a handle anywhere
  inside it could not be reached at any practical zoom — the owner's "requires zooming
  several hundred percent in." The original intent (an anchor beats a handle collapsed
  on top of it, because the anchor square is what you see there) was right; expressing
  it as an exclusive radius rather than a tie-break was the error.
- Fix applied: both candidates are now collected and arbitrated. The anchor wins when
  `anchorDistance <= handleDistance + anchorPriorityBias` (3 view points, converted by
  zoom exactly as `grab` is, so the feel is zoom-independent). A handle collapsed onto
  its anchor still yields to the anchor; a handle a few points away is grabbable on the
  first click at 100%.
- Repro/Detail: Owner report 2026-08-11. A deliberate earlier change made point
  selection favor the anchor (base point) over its curve handles. It over-corrected:
  when a handle sits close to — but not on top of — its anchor, grabbing the handle
  now requires zooming in several hundred percent. Owner: "the tolerance just needs
  to be tightened up a bit."
- Hypothesis: the anchor's hit radius is a fixed screen-space value that swallows
  handles inside it regardless of whether the handle is actually the nearer target.
  Better rule: keep the anchor priority ONLY when the cursor is genuinely closer to
  the anchor, and shrink the anchor's exclusive zone so a handle more than a few
  points away wins. Ties should still go to the anchor — that was the right call.
- Acceptance: at 100% zoom, a handle offset by a small but visible distance from its
  anchor is grabbable on the first click. A handle exactly coincident with its
  anchor still yields to the anchor. No regression in the original complaint that
  prompted the bias.

### BUG-028 — The point tool does not always respond to the keyboard tool-switch shortcut
- Type: bug
- Priority: P1
- Area: canvas · tools · keyboard
- Status: **done — owner verified 2026-08-11**
- Root cause CONFIRMED: the letter shortcuts are handled in `CanvasNSView.keyDown`
  (`CanvasView.swift:6419`, `case "v": setTool(.select)`), which only runs when the
  CANVAS holds focus. With focus in Layers, the inspector, or a floating tray the key
  never reaches it. Same responder-chain boundary as BUG-016 and BUG-020.
- Fixed so far: every tool now has a menu-bar home. New `Tools` menu +
  `selectToolAction:`/`nodeToolAction:`/etc. `@objc` actions routed through
  `sendCanvasAction`, so a tool can be changed from ANY focus location. This is also
  what the command-coverage rule required regardless. No `validateMenuItem` cases: a
  tool is never unavailable, so there is nothing to gate — deliberate, not an omission.
- **Shortcut half RESOLVED 2026-08-11, decided on evidence rather than argument.**
  BUG-038 turned up mid-discussion and is precisely the predicted failure, already
  shipped: BUG-020's opacity digits swallowed numbers being typed into a layer name.
  That disqualified BOTH candidate routes at once — menu key equivalents (the menu is
  offered equivalents before the first responder, so it cannot ask whether the user is
  typing) and per-panel `.onKeyPress` (the route BUG-020 took, which is what produced
  BUG-038). Implemented the third option: a single local key monitor, `ToolShortcuts`
  in `MainWindow.swift`, installed from `EXP__design_App.init()`. It declines when any
  modifier other than Shift is held, declines while `isTypingInTextField()`, and
  declines when the first responder IS the canvas — that last check leaves the
  existing canvas-focus path bit-for-bit unchanged, so this can only add the missing
  routes, never alter what already worked. ⇧A keeps the Sketch/XD Artboard alias. When
  nothing answers, the event is passed through rather than silently eaten.
- Known minor behaviour, accepted deliberately: with a non-document window key
  (Settings, the ARIA guide) a tool letter still reaches the document through
  `sendCanvasAction`'s main-window fallback and changes its active tool. A
  "key window must host a canvas" guard would fix it but would ALSO break floating
  panel trays, which are the whole point of this bug — so the wart is the better trade.
- Superseded note, kept because the reasoning is worth preserving: The obvious next step is to
  give those menu items their letter shortcuts, and it is very likely the WRONG move.
  The main menu is offered key equivalents BEFORE the event reaches the window's first
  responder, so an unmodified single-letter equivalent would fire while the user is
  typing — renaming a layer, editing a text node, filling an inspector field — and
  swallow the character. Handling them in `keyDown` is precisely why typing works
  today. **NOT VERIFIED:** the exact AppKit arbitration between a plain-letter menu key
  equivalent and an active field editor was not confirmed against Apple's
  documentation. Verify before choosing this route; the failure mode is "no letter can
  be typed anywhere in the app," which is far worse than the bug being fixed.
  Safer alternative to evaluate: a single local key monitor
  (`NSEvent.addLocalMonitorForEvents(matching: .keyDown)`) that handles the tool
  letters ONLY when the first responder is not a text-editing view — one central
  place, works from every focus location, and can never steal a keystroke from a
  field because it explicitly checks first.
- Related but separate: FEAT-025 (point tool moves whole objects with nothing
  point-selected) makes the wrong-mode state far less punishing, but must not be
  treated as the fix for this — see that entry.
- Repro/Detail: Owner report 2026-08-11. While the point/direct-select tool is
  active, pressing the shortcut for the regular Select tool sometimes does nothing.
  Because the point tool will not move a whole object when no points are selected,
  the app then feels broken rather than merely unswitched — the failure is silent
  and easy to miss.
- Hypothesis: a responder-chain boundary, same family as BUG-016 (layer copy/paste)
  and BUG-020 (number-key opacity) — a focused SwiftUI view consumes the key event
  before the AppKit canvas `keyDown` sees it. Route tool shortcuts through the same
  focus-boundary handling those two bugs established, or promote them to menu-bar
  items with real key equivalents so the responder chain handles dispatch. Note the
  command-coverage rule: tool switching should have a menu-bar home regardless.
- Acceptance: the Select-tool shortcut switches tools from every focus location —
  canvas, Layers, Properties, and a floating tray panel. The active tool is visibly
  indicated. Fix this independently of FEAT-025; the better point-tool behavior must
  not be used to paper over a real event-routing bug.

### BUG-029 — Text editing is missing standard macOS caret and selection keys
- Type: bug
- Priority: P1
- Area: canvas · type · keyboard · a11y
- Status: **investigated 2026-08-19 — NO defect found in source. Needs one
  discriminating observation from the owner before any code is written.**
- **THE HYPOTHESIS BELOW IS WRONG — corrected 2026-08-19.** It says the editor
  "is handling keys itself rather than delegating to the standard `NSTextView` /
  `NSResponder` action methods." It is not. `CanvasNSView.beginEditingText` creates a
  stock `NSTextView`, adds it as a subview and makes it first responder; the only
  command the delegate intercepts is `cancelOperation:` (Escape commits the edit).
  There is no `doCommand(by:)` reimplementation, no `move*` override anywhere in the
  project, and no menu item bound to an arrow key. The two global key routes were
  checked as well: `ToolShortcuts`'s `NSEvent` monitor declines any event with
  ⌘/⌃/⌥, declines while `isTypingInTextField()`, and only matches single letters —
  arrows and Shift+arrows fall straight through it; `NumericStepping`'s
  `.onKeyPress` is attached to inspector fields, not the canvas. So with the text
  view focused, every standard caret, by-word, by-line and Shift-extension key
  should already reach AppKit unmodified.
- **Do not "fix" this speculatively.** Writing key handling here would REPLACE
  working AppKit behaviour with a hand-rolled version — exactly the failure the
  original hypothesis warned about, and it would break alternative input methods and
  users' own remapped key bindings.
- **What is actually needed:** the discriminating observation. Ask the owner, while
  editing text on canvas: (a) does typing a letter insert it, or switch tools? (if it
  switches tools, the text view never got focus and this is a first-responder bug,
  not a key-handling one); (b) does the text BOX itself nudge when an arrow is
  pressed? (same conclusion); (c) is the node a single line or multiple lines?
  (Up on the first line and Down on the last line moving to the very start/end of the
  text IS the standard AppKit behaviour the report describes as missing); (d) is a
  non-default keyboard layout or a key-remapping utility active?
- Owner also believed at intake that this may already be resolved; no BUG-029 code
  has ever been written, so if it is resolved, something else fixed it — most likely
  the Wave 1 focus/`acceptsFirstMouse` work. Worth re-testing on the current build
  before spending anything further.
- Repro/Detail: Owner report 2026-08-11, on a text node being edited on canvas.
  (a) Up-arrow does not jump to before the first character of the line and
  down-arrow does not jump to after the last character. (b) Shift+arrow does not
  extend the selection one character at a time. (c) The by-word and by-line
  selection shortcuts are not working.
- Hypothesis: the on-canvas text editor is handling keys itself rather than
  delegating to the standard `NSTextView` / `NSResponder` action methods. The right
  fix is almost certainly to stop reimplementing and instead forward to the standard
  selectors — `moveToBeginningOfLine(_:)`, `moveToEndOfLine(_:)`,
  `moveRightAndModifySelection(_:)`, `moveWordLeftAndModifySelection(_:)`,
  `moveToBeginningOfParagraphAndModifySelection(_:)` and friends — via
  `doCommand(by:)` / `interpretKeyEvents(_:)`. Reimplementing these by hand is how
  apps end up subtly wrong for users of alternative input methods, and it breaks
  users' own remapped key bindings.
- Acceptance: every standard macOS text navigation and selection key works in an
  on-canvas text node exactly as it does in a native text field — arrows, Shift+
  arrows, Option+arrows (by word), Command+arrows (line/document), and their
  Shift-extended forms. Verified with VoiceOver reading the selection changes, and
  with a non-default keyboard layout.

### BUG-030 — Dragging a multi-selection in Layers moves only the row under the cursor
- Type: bug
- Priority: P1
- Area: layers · model
- Status: **done — owner verified 2026-08-19**, including multi-drag and one-undo restore.
- **FIX APPLIED 2026-08-19.** `handleDrop` now moves a run of nodes instead of one,
  and the four decisions above were settled first rather than guessed:
  1. **Expansion** — new `dragSet(startingAt:)` returns the whole selection when the
     dragged row is part of it, that row alone when it is not. It reads
     `app.selectedNodeIDs` inside the panel, so no new binding plumbing. It also
     PRUNES any node whose ancestor is also selected: moving the ancestor already
     carries the child, and extracting both would orphan the subtree. The set comes
     back in MODEL order (a depth-first walk of `scopeNodes`), not click order.
  2. **Insertion order** — the run is inserted with ONE `insert(contentsOf:)` call
     (`insertSiblings`, and `insertIntoGroup` for a drop into a group) rather than
     one node at a time. That is simpler than the chaining the entry proposed and
     equivalent: a single block insert cannot be reversed by the model/display
     inversion, whereas re-anchoring on the target per node reverses it and inserting
     at a group's index 0 per node reverses it too.
  3. **Mixed parents — OWNER DECISION 2026-08-19: reparent, do not refuse.** Every
     moved node lands in the target's parent (or in the target group), Finder/
     Illustrator style. Each node is converted to document coordinates before the
     move and back into the destination parent's space after it, so nothing jumps on
     screen. Refusing was offered and declined as a rule users would have to learn.
  4. **One undo step, selection survives** — a single `commitNodes`, action named
     "Move Layer" or "Move Layers", then `app.selectedNodeIDs` is restored to the run.
  Also fixed in the same pass because they were the same bug wearing other clothes:
  - `attach(_:to:)` now takes the whole run and recentres it as ONE block on its
    union bounds. Per-node centring would have stacked a multi-selection into a pile
    at the artboard's midpoint.
  - The artboard-section-header drop (`moveLayers(_:toArtboard:)`) honours the
    selection too — it had the identical single-id shape.
  - A drop INTO a component instance (`moveIntoSource`) takes the whole run,
    all-or-nothing: `Document.canInsert` was already array-shaped and is now asked
    about the entire set, so a partial insert cannot happen.
  - Dragging a row that is NOT selected now replaces the selection at `.onDrag` time,
    so the highlight during the drag matches what the drop will actually move.
  - `LayerDropDelegate` refuses (cursor + no drop line) when the destination row is
    itself part of the moving selection. **Not covered:** dropping onto a DESCENDANT
    of a moving group is still refused silently by `handleDrop` rather than visibly
    by the delegate — the delegate has no view of the tree. Pre-existing behaviour,
    unchanged, recorded here rather than left to be rediscovered.
- **Owner verification 2026-08-19:** multi-drag works, including the one-undo
  restore. The mixed-parent/nested rules below remain the implementation contract.
- Repro/Detail: Owner report 2026-08-11, flagged as "a bug that is pretty big to
  fix." Select several layers in the Layers panel, then drag to reorder. Only the
  single row directly under the pointer moves; the rest of the selection stays put.
- **INVESTIGATED 2026-08-11 — hypothesis confirmed, fix deliberately NOT attempted
  yet.** `LayersPanel.swift:1308` `.onDrag` returns `NSItemProvider(object:
  node.id.uuidString)` and sets `draggingID = node.id`; `LayerDropDelegate
  .performDrop` passes that single id to `handleDrop(_:onto:place:)`, whose whole body
  moves exactly one node. So the selection is never consulted — confirmed.
  **Why it was not fixed in the same pass as BUG-032/033:** `handleDrop` is the most
  intricate function in the panel — parent-offset conversion, artboard attachment via
  `destinationBoard`, drop-into-group vs drop-into-component-source, and
  `insertSibling`'s `afterInModel:` inversion (visual order is the reverse of model
  order). Making it move N nodes as one undoable block means restructuring it to
  accumulate into a single `nodes` array and commit once, and getting the insertion
  ORDER right against that inversion. This is document-mutating code that cannot be
  compiled or run here, and the owner flagged it as "pretty big to fix." A wrong guess
  corrupts layer trees on drag. It deserves its own focused pass, not the tail of a
  long one.
  **Design decisions to settle first, all recorded rather than guessed:**
  1. Expansion rule — dragging a row that IS in the selection moves the whole
     selection; dragging one that is NOT makes it the selection and moves alone
     (Finder/Illustrator). Cheapest correct place is inside `handleDrop`, which
     already has `app.selectedNodeIDs`, so no new `@Binding` plumbing is needed.
  2. Insertion order — chain each node after the previously placed one rather than
     re-anchoring on the target each time, so relative order survives regardless of
     the model/visual inversion.
  3. Mixed-parent and nested selections need a stated rule; refusing with a visible
     reason is better than silently dropping members.
  4. One undo step for the whole move; selection preserved afterwards.
- Original hypothesis (correct as far as it went): the drop delegate carries one layer
  id (the dragged row) rather than
  the current selection set. The `onMove`/drop payload needs to be the full
  selection, reordered as a contiguous block inserted at the drop index, applied as
  ONE undoable mutation. Watch the ordering semantics: dragging a non-contiguous
  selection should collapse it into a contiguous run at the destination, which is
  what Finder and Illustrator both do. Nested/mixed-parent selections need a defined
  rule — likely reparent all to the drop target's parent, or refuse with a clear
  reason rather than silently doing something surprising.
- Acceptance: a multi-row selection drags as a unit and lands contiguously at the
  drop point, preserving relative order. One undo restores the whole move. Selection
  survives the operation. Mixed-parent and nested selections behave per the defined
  rule and never silently drop members. Keyboard-only reordering path still works.

### BUG-031 — Bring to Front / Send to Back ignore a Layers multi-selection
- Type: bug
- Priority: P1
- Area: layers · model · keyboard
- Status: **closed 2026-08-11 — working as designed; no code needed.**
- Repro/Detail: Owner report 2026-08-11. With several layers selected in the Layers
  panel, stepping one at a time (Bring Forward / Send Backward, ⌘] / ⌘[) works, but
  the jump-to-extreme commands (Bring to Front / Send to Back, ⇧⌘] / ⇧⌘[) do not.
- Status update 2026-08-11: **CLOSED — working as designed.** Owner ran the
  discriminating test: *"exactly how I expect it to. Something outside a group would
  just skip over the group; something in the group goes within that group. Exactly
  what it should be doing."* Per-parent z-order scoping confirmed correct and matching
  the owner's mental model, so NO feedback affordance is being built — it would be
  solving a problem that turned out not to exist. The "already at the extreme is a
  silent no-op" observation stands but was not raised as a complaint once the scoping
  was understood; left unbuilt rather than added speculatively.
  One loose thread was spun out to **BUG-039** rather than being waved through: a text
  layer briefly refused to move and then started working again.
- **RE-INVESTIGATED 2026-08-11 after owner testing. The macOS-tab hypothesis below is
  DEAD, and the original symptom did not reproduce.** Owner: *"I used the shift all
  the way to back, that worked. All the way to front/top, that worked."* So ⇧⌘[ and
  ⇧⌘] arrive fine and `reorderSelection` works on a multi-selection — both halves of
  the original report are unreproducible. What the owner DID hit is different and
  intermittent: *"then the down/back keyboard stepping one at a time wouldn't work...
  going from the bottom/back up worked one at a time... unselected and reselected the
  same group of layers, tried down/back, and only one moved."* Owner's own guess —
  *"it can't jump over a group in bulk"* — points at the right place.
- **Explanation, from reading `reorderInParents` (`CanvasView.swift:2883`):** it walks
  the tree and applies the reorder to EVERY parent array containing a selected node —
  the top level, and each group's children, independently. That is deliberate and
  matches Illustrator, where z-order is scoped to the containing group. But the Layers
  panel presents one flat-looking list, so the scoping is INVISIBLE. Two consequences
  produce exactly what was reported:
  1. **"Only one moved."** If a selection spans a group boundary — some layers at top
     level, one inside a group — each moves within its own parent. The nested one may
     already be at the bottom of its group and cannot move, so only the top-level ones
     shift. Nothing is broken; the command is doing per-parent work in a view that
     hides parents.
  2. **"Down/back stopped working."** Once the selection is at the back of its parent,
     Send Backward is a correct no-op. Having just pressed Send to Back, further
     backward steps do nothing — indistinguishable, from the outside, from a dead key.
- **So this is very likely NOT a logic bug — it is missing feedback.** `nudgeOrder`'s
  swap loops were traced by hand for contiguous, non-contiguous, and already-at-extreme
  selections in both directions and are correct in each. Changing the behaviour to move
  a selection across parent boundaries would mean REPARENTING layers on a ⌘[ press,
  which would be worse than the confusion it fixes.
- **NEEDED — a discriminating test before any code, because a verbal recount cannot
  separate the two causes.** Build a document with three top-level layers and one
  group containing two layers. (a) Select two TOP-LEVEL layers only and step down
  repeatedly: they should move together until they hit the bottom, then stop. (b)
  Select one top-level layer AND one layer inside the group, step down: they should
  move independently within their own parents — if so, cause 1 is confirmed and the
  fix is feedback, not logic. (c) Note whether the Layers panel shows them where you
  expect.
- Proposed fix once confirmed, deliberately NOT coded yet since it is a design
  decision: surface the scoping rather than change it. Options to weigh — a brief
  non-blocking note when a z-order command cannot move part of the selection, an
  indication when a selection spans multiple parents, or making the panel's nesting
  read more clearly. Any of these needs to reach VoiceOver, not just be visual.
- Superseded hypothesis (kept as a record of a wrong turn): macOS claims ⇧⌘[ / ⇧⌘] as
  Show Previous/Next Tab via `DocumentGroup`'s automatic window tabbing. Plausible, and
  it fitted the reported asymmetry, but the owner's testing showed both shortcuts
  working. Do not re-file it. `reorderSelection(toFront:)` in
  `CanvasView.swift` already handles the selection correctly: it filters the moved set,
  removes it, and re-inserts as a block via `Self.reorderInParents`, preserving
  relative order. It is not a single-node command. So the bug is almost certainly that
  **the shortcut never arrives.**
  **Leading hypothesis — macOS claims ⇧⌘[ and ⇧⌘].** Those are the system's
  Show Previous Tab / Show Next Tab shortcuts, and EXP uses `DocumentGroup`, which
  gets automatic window tabbing. That would explain the exact asymmetry the owner
  reported — plain ⌘[ / ⌘] work, the shifted pair does not — which no theory about
  EXP's own reorder code can explain.
  **VERIFY BEFORE CODING** (not verified here): open the Window menu and look for
  "Show Next Tab" / "Show Previous Tab" carrying ⇧⌘] / ⇧⌘[. If present, the fix is a
  product decision, not a bug fix — either set `NSWindow.allowsAutomaticWindowTabbing
  = false` (EXP's multi-monitor floating-panel workflow makes document tabs largely
  pointless, but this removes them for everyone) or move EXP's shortcut. Confirm
  first whether the menu-bar items (Arrange ▸ Order ▸ Bring to Front) work when the
  keystroke does not — that isolates dispatch from the command itself.
- Superseded hypothesis: the step commands were written to iterate the selection while
  the jump commands take a single node. Same fix shape as BUG-030 — operate on the
  selection set as an ordered block. Order of application matters: sending several
  layers to the back naively, one by one, reverses their relative order. Apply in
  the correct direction (or move as a block) so relative stacking is preserved.
- Acceptance: with a multi-selection, ⇧⌘] moves all selected layers to the front and
  ⇧⌘[ to the back, preserving their relative order among themselves. One undo step.
  Works from both the Layers panel and the canvas, from the menu bar, and from the
  context menu (command-coverage rule).

### BUG-032 — Creating a group jumps it to the very top of the layer stack
- Type: bug
- Priority: P2
- Area: layers · model
- Status: **done — owner verified 2026-08-16.**
- Root cause CONFIRMED in `CanvasView.group()`: both branches ended in `arr.append(g)`
  / `nodes.append(g)`, and later-in-array means higher z, so the group always landed
  at the very top.
- Fix applied: the group is inserted at the z-position of its TOP-MOST member. Count
  the unselected rows below that member; after removal that count is the insertion
  index, so the group sits above everything that was below its top-most member and
  below everything that was above it.
- Partial by design, recorded so it is not discovered later: the CROSS-PARENT branch
  anchors only on a top-most TOP-LEVEL selected node. When every selected node is
  nested there is no top-level anchor and the old append behaviour is kept. Resolving
  each nested node's top-level ancestor is a bigger change and this is the rarer case.
- Repro/Detail: Owner report 2026-08-11. Grouping a selection places the new group
  at the top of the layer list regardless of where its members were. Owner's
  expectation, which matches Illustrator and Figma: the group should take the
  z-position of its top-most member and go no higher.
- Hypothesis: group creation appends to the end of the parent's children array
  instead of inserting at the index of the highest-ordered selected member. Insert
  at that index after removing the members, and inherit the parent of that
  top-most member rather than always grouping at the root.
- Acceptance: grouping a selection that sits in the middle of the stack leaves the
  group at the top-most member's former z-position, with layers above it still
  above. Ungrouping restores the members to that same position. Group of a nested
  selection stays inside its original parent. One undo step.
- Owner verification 2026-08-16: the reported group-jumps-to-top bug is fixed.

### BUG-033 — A locked layer offers no unlock action in its context menu
- Type: bug
- Priority: P2
- Area: layers · chrome · a11y
- Status: **done — owner verified 2026-08-16.**
- Root cause CONFIRMED, and it was simpler than the entry guessed: `contextMenuEntries`
  in `LayersPanel.swift` had NO lock entry at all — not a disabled one, not for locked
  rows, not for unlocked rows. The hypothesis about the menu being built from an
  "is this editable" test was wrong; the item had simply never been added. The row's
  lock button was the only route.
- Fix applied: a Lock / Unlock entry reusing the row's existing `onToggleLock`
  callback, titled for what it will do to the right-clicked row, and always ENABLED
  including on a locked row — being un-actionable is the point of a lock, being
  un-UNLOCKABLE is a trap.
- Owner clarification 2026-08-16: "right click" meant the locked ITEM ON THE
  CANVAS/WALL, not only its row in Layers. The canvas context menu already contained
  an Unlock item, but its hit path deliberately excluded every locked node, so that
  item was unreachable by clicking the object it was meant to unlock. Fixed with a
  context-menu-only lock-aware hit path. Normal canvas selection still passes through
  locked nodes; right-clicking a locked object selects it and exposes only Reveal in
  Layers + Unlock, not editing/destructive commands. A locked group stops the context
  hit at the group rather than drilling through its lock to a child.
- Command coverage now includes Object-menu Lock/Unlock responder actions. The
  Layers-row context menu still acts on the clicked row rather than a mixed
  multi-selection; that broader behavior is a follow-up, not part of the verified
  canvas dead-end fix.
- Repro/Detail: Owner report 2026-08-11. Right-clicking a locked layer in the Layers
  panel does not offer Unlock, so the only route back is the lock affordance in the
  row. A locked layer being un-actionable is correct; being un-UNLOCKABLE from the
  menu is a dead end.
- Hypothesis: the context menu is built from the "can this layer be edited" test,
  which a locked layer fails wholesale, rather than from an explicit list where
  Unlock is always permitted. Split the menu: lock/unlock, visibility, and rename
  stay available on a locked row; geometry- and content-mutating items disable via
  `validateMenuItem(_:)` with the lock as the reason.
- Acceptance: right-clicking a locked layer row or locked canvas item shows an enabled
  Unlock route; the locked canvas item does not expose editing/destructive actions;
  normal canvas clicks still pass through locked content. Lock/Unlock is also
  reachable from the Object menu and keyboard. Mixed-selection behavior remains the
  explicitly recorded follow-up above.
- Owner verification 2026-08-16: right-click Unlock on the locked canvas item works.

### BUG-034 — Spread is silently dropped on canvas but IS applied in SVG export (text, paths, lines, groups)
- Type: bug (fidelity/divergence) + feature (implement spread for arbitrary silhouettes)
- Priority: **lowest / unplanned**
- Area: color · effects · export · canvas
- Status: **closed as an accepted limitation — Stage 1 disclosure remains;
  Stage 2 is removed from v2.4 and parked indefinitely by owner decision
  2026-09-01. There is no target release or plan to retry the risky renderer
  work.** The first implementation attempt was rolled back 2026-08-26 after
  repeated WindowServer watchdog failures and a whole-Mac kernel panic. The owner
  confirmed the note appears on a text node with a non-zero
  spread, and independently confirmed the other half of the divergence by finding
  `feMorphology radius` in the SVG export — which is exactly the gap Stage 1 exists
  to disclose and Stage 2 was originally proposed to close.
- **STAGE 1 APPLIED 2026-08-19 — disclosure only; nothing stored changed and nothing
  in export was suppressed.** Three parts:
  1. `EffectsRender.previewsSpread(_:)` — one predicate, living next to
     `Silhouette.path(spread:)` so it cannot drift from the renderer, answering
     whether the CANVAS can honour spread for a node (rectangle, ellipse, image yes;
     everything else no). Its doc comment records why the field survives at all.
  2. The Spread field's hover/VoiceOver detail now states the truth in full: where it
     is previewed, where it is not, and that it is still applied in SVG export.
  3. A one-line `info.circle` note appears under the shadow row ONLY when the value
     would otherwise lie — a non-zero spread on a node whose canvas preview ignores
     it. Text carries the message, not colour (WCAG 2.1 AA §1.4.1); it reuses the
     established tertiary caption token rather than introducing a new colour, and
     **that token's contrast was NOT re-measured for this change.**
- Verified for Stage 1: the app target and the EXPThumbnail extension target both
  build (`EffectsRender.swift` is shared with the extension); no stored value is read
  or written by any of the above. NOT verified: the note's wording and placement at
  narrow panel widths, and with VoiceOver.
- **STAGE 2 ATTEMPT 2026-08-26 — ROLLED BACK AS A P0 SAFETY INCIDENT.** Commit
  `2f64dc6` put `CIMorphologyRectangleMaximum` / `Minimum` synchronously in the
  canvas draw path for arbitrary drop-shadow casters. The small 200×200 kernel probe
  passed, but it did not exercise real canvas dimensions, redraw frequency, zoom,
  aggregate allocations, or WindowServer interaction.
  - Postmortem evidence: WindowServer watchdog reports at 23:07, 23:35, 23:35 and
    23:48 followed the 22:10 commit. The 23:07 report sampled EXP at 957,499,312
    resident bytes after 510 seconds with `CI_CGImageProviderCallbackQueue`,
    `CI::complete_intermediate`, and `com.Metal.CommandQueueDispatch` active. The
    23:48 report sampled EXP at 672,254,112 resident bytes after 310 seconds and
    298.19 seconds of user CPU. Between them, the 23:37 kernel panic says WindowServer
    failed to check in for 120 seconds after two induced crashes. WindowServer was
    observed blocked in `com.apple.SkyLight.mtl_submit`; thermal pressure was nominal
    and the panic reported healthy compression/swap pressure.
  - Root mechanism: `spreadMask` allowed one 32,000,000-pixel RGBA CGContext (128 MB)
    before accounting for the source CGImage, Core Image intermediates/result, and
    transparency layers, and performed that work synchronously per affected shadow
    redraw with no cache or aggregate frame budget.
  - Scale defect: the caster bounds were already converted by `docToView`, but
    `app.zoom` was passed again as the bitmap's device scale. Allocation dimensions
    therefore grew approximately with zoom squared. A 400×200 document node at 400%
    with spread 8 requested a 6,468×3,268 source bitmap: 80.6 MiB before the other
    surfaces.
  - Context defect: the dissolve-mask helper captured the outer canvas `ctx`; when
    the caster closure received the offscreen bitmap context, dissolve clipping was
    still applied to the live canvas context and restored on the wrong context.
  - Rollback: the four production files were restored exactly to parent `4285ab7`,
    the temporary morphology scripts were removed, and the truthful Stage 1
    disclosure was restored. No persisted model/schema changed, so documents and
    imported spread values remain intact.
  - Future gate: do not re-enter the live canvas with synchronous per-redraw Core
    Image morphology. Separate document-to-view spread from view-to-device backing
    scale; impose an aggregate byte budget, not only a per-surface limit; cache or
    move work off the interactive draw path; handle cancellation/invalidation; and
    prove memory, CPU, zoom stability and WindowServer responsiveness on realistic
    text/group fixtures before removing the Stage 1 disclosure.
- **The Stage 2 trace turned up a SECOND divergence, running the other way — see
  BUG-055.** SVG export's inner-shadow branch emits no `<feMorphology>` at all, so
  SVG drops inner-shadow spread that canvas and PNG both render. It is logged
  separately rather than folded in here, so its fix and its verification stay
  separable from this one.
- **OWNER DECISION 2026-08-11 — keep spread in the model, implement it everywhere
  when a safe Stage 2 design exists.** The owner first proposed REMOVING spread entirely — *"if
  'spread' wasn't there, I probably wouldn't miss it... I'd rather remove it for all
  instead of feeling like something is missing because it's inconsistent."* The
  consistency instinct was right; the premise did not survive checking the importers,
  so this was pushed back on with evidence and the owner changed the call.
  **Why removal was the wrong fix — the owner does not control whether spread enters
  their documents.** Three import paths read it today:
  - `Model/RenderedHTMLImporter.swift:2112` parses CSS `box-shadow`'s FOURTH value
    as spread. Ordinary, ubiquitous real-world component CSS.
  - `Model/FigmaImporter.swift:786` reads Figma's native shadow `spread` property,
    which Figma designers use routinely.
  - `Model/SVGImporter.swift:615` reconstructs spread from `feMorphology`, including
    the negative/erode direction.
  Deleting `Effect.spread` would therefore not remove spread from the world — it
  would make EXP SILENTLY DROP it on import from all three sources. That is a direct
  hit on job #1 in the Architecture decisions: *"read a component in accurately,
  losing no important data."* A control that does nothing is an annoyance; silent
  import data loss is the failure this tool exists to prevent. Weigh those
  differently.
  **Why stacking shadows is not a substitute** (the owner's proposed workaround,
  paired with FEAT-023 Duplicate): spread grows the SILHOUETTE before the blur is
  applied; stacking layers multiple blurred copies at the SAME size. At blur 0,
  spread produces a hard sticker/outline edge that cannot be reproduced by stacking
  at any count. More decisively, stacked shadows do nothing for IMPORTED content,
  which is where spread arrives regardless of authoring habits.
  **Historical resolution, superseded 2026-09-01:** keeping `Effect.spread` in the
  model still avoids import data loss, but implementing arbitrary-silhouette canvas
  spread is no longer planned. Stage 1's disclosure is the permanent honest
  behavior unless the owner explicitly reprioritizes the limitation someday.
- Repro/Detail: Owner report 2026-08-11: "shadow spread not working in effects."
  Clarified same day — **a drop shadow on TEXT**, i.e. a complex/content-based
  caster, not a rectangle or ellipse. So this is NOT a regression against Phase 10's
  documented behavior. But reading the source turned up something worse than the
  known limitation.
- **ROOT CAUSE — confirmed, and it is a canvas ≠ export divergence:**
  - `Color/EffectsRender.swift` → `Silhouette.path(spread:)` handles only
    `.rect`, rounded-rect (per-corner radii offset), and `.ellipse`. Its own comment
    says it plainly: *"Arbitrary custom paths ignore spread (returned unchanged)."*
    Text, open paths, lines, and groups cast from painted CONTENT rather than a
    silhouette path, and `drawDropShadow` then uses `ctx.setShadow(offset:blur:color:)`
    — which has no spread concept at all. **Canvas therefore renders spread = 0.**
  - `Export/ExportRenderer.swift` ~line 404 emits, for ANY node type, whenever
    `e.spread != 0`:
    `<feMorphology in="…" operator="dilate|erode" radius="…"/>` feeding the blur.
    **SVG export therefore renders the spread the canvas just ignored.**
  - Net effect: put a spread on a text drop shadow, see nothing on canvas, export to
    SVG, and the shadow is dilated. What you see is not what you get. By the
    project's own founding test that is the most serious class of defect here — it is
    exactly the round-trip infidelity EXP exists to prevent — so it outranks the
    "spread is unimplemented for complex shapes" framing the owner and Phase 10 both
    started from.
  - VERIFY BEFORE FIXING: (1) whether PNG/PDF raster export follows the canvas path
    (silently no spread) or the export path — if raster and vector export disagree
    with each other too, that widens the bug; (2) whether INNER shadows have the same
    gap — `drawInnerShadow` takes a `hole` described as *"clip shrunk by spread"*,
    which is again path-based, so text inner shadows are likely affected identically.
- **Fix in two stages, because they have very different costs:**
  - **Stage 1 (Wave 2, small) — disclose the gap; do not remove anything.** Waves
    2–6 sit between now and the real fix, and the divergence is live that whole time.
    So annotate the Spread control to say it is not yet previewed on canvas for
    text/paths/lines/groups, and surface the same note on export. Do NOT zero, clamp,
    or strip stored spread values, and do NOT suppress the `feMorphology` emission —
    both would destroy imported data that Stage 2 is intended to render correctly. This
    is a disclosure change only. No migration is required, because nothing is being
    removed.
  - **Stage 2 (Wave C, open; first attempt rolled back) — implement spread for
    arbitrary silhouettes without synchronous unbounded canvas/GPU work.**
- Hypothesis for Stage 2 — more tractable than it first sounds, with one trap:
  1. **Dilate the ALPHA MASK, not the path.** Offsetting glyph outlines as geometry
     (Minkowski sum / polygon offsetting) is genuinely hard and unnecessary. Text,
     groups, lines, and open paths already cast from rendered content, i.e. an alpha
     buffer — so spread becomes a morphological dilate/erode on that buffer before it
     is blurred and offset. This also covers every complex caster in one mechanism
     instead of special-casing each.
  2. **THE TRAP: `feMorphology` uses a BOX structuring element, not a circle.** The
     SVG spec defines the operation over a rectangle of `radius` rx/ry, which is why
     dilated SVG shadows look subtly squared-off at large radii rather than rounded.
     If the canvas implements a "nicer" circular dilation or a threshold-of-blur
     approximation, canvas and SVG export will STILL disagree — just differently, and
     more insidiously, because it would look correct in isolation. To actually match
     the export the canvas must use the same box kernel and accept the squared
     corners. **Verify against the SVG spec (SVG 1.1 §15.14 feMorphology / Filter
     Effects Module Level 1) before writing the kernel; this is from reading the
     export code plus recollection of the spec, and the exact rx/ry semantics and
     edge behavior have NOT been verified.**
  3. **Performance:** naive dilation is O(r²) per pixel. Box dilation is separable
     (horizontal pass then vertical), and each pass runs in O(1) per pixel amortized
     with a running-maximum algorithm (van Herk / Gil-Werman). That keeps it
     interactive. If large radii still cost too much, reuse the EXISTING async tile
     pattern from noise/dissolve (LIFO generation via `tileReadyNotification`) rather
     than inventing a second caching mechanism.
  4. **Resolution independence requires TWO distinct scales:** convert the document
     spread into view-space geometry with canvas zoom, but rasterize already-view-
     space bounds using the display backing scale. Never pass `app.zoom` as the
     bitmap device scale after `docToView`; that was the zoom-squared allocation bug
     in the rolled-back attempt. Export has its own explicit output scale. Computing
     the radius in raw device pixels would also make the shadow change shape as the
     user zooms — a classic and very visible bug.
  5. **Negative spread must erode**, matching the `operator="erode"` the exporter
     already emits. Both directions, both shadow kinds.
  6. **Glyphs merging into a blob at large spread is CORRECT** — it is what a true
     offset does and it is the sticker/outline text effect designers reach for. Do not
     let a later session "fix" it.
- Acceptance: (Stage 1) no control silently does nothing — the Spread field states
  where it is not yet previewed; no stored spread value is altered, zeroed, or
  stripped, and a document imported from CSS/Figma/SVG still round-trips its spread
  through save and export untouched.
  (Stage 2) spread visibly grows and shrinks a drop shadow on text, open paths,
  lines, and groups; negative spread contracts; inner shadows honor spread inversely;
  canvas output matches SVG export within antialiasing tolerance INCLUDING the
  box-kernel corner shape; appearance is stable across zoom levels; large radii stay
  interactive. Add golden fixtures covering (1) a text drop
  shadow with positive and negative spread and (2) a CSS `box-shadow` with a non-zero
  fourth value imported and re-exported unchanged — this is precisely the class of
  bug goldens exist to catch, and the import round-trip is the reason the field
  survives at all.

### BUG-035 — Resize/rotate handles disappear inconsistently for items inside groups
- Type: bug
- Priority: P1
- Area: canvas · selection
- Status: **DONE — owner verified 2026-08-19** against their own five-case matrix
  below; all three previously-failing rows now show handles and the two working rows
  did not regress. Diagnosis was confirmed by source reading first, then by that
  matrix.
- Owner also noticed that the edge-resize CURSOR can look flipped when resizing from a
  flat side deep inside repeatedly rotated/flipped groups. **They explicitly decided
  NOT to log it** — nothing is broken, it is a rare arrangement, and they will report
  it if it ever costs them functionality. Recorded here in one line only so a later
  session does not "discover" it and spend time on it uninvited.
- **OWNER'S TEST MATRIX 2026-08-19 (this is the acceptance checklist).** Screenshots
  attached to the report; the artboard's outer group is rotated, which is what makes
  the pattern legible:
  | selection | before | after |
  |---|---|---|
  | one element inside a group | handles ✓ | unchanged ✓ |
  | the whole outer group (a group of groups) | handles ✓ | unchanged ✓ |
  | a group inside a group | **no handles** | handles ✓ |
  | multiple layers inside a group | **no handles** | handles ✓ |
  | multiple groups inside a group | **no handles** | handles ✓ |
  The matrix matched the source reading exactly: the two working rows are the two that
  either pass the `isBoxResizable` type test or sit at the top level where document
  space is valid; the three failing rows are the ones the unified box refused.
- **FIX APPLIED 2026-08-19 — the unified selection transform now runs in the deepest
  COMMON ANCESTOR's local space instead of document space.** New `SelectionSpace`
  (`chain`, `nodes`, `offsets`) replaces `selectionTransformNodesDoc`. It collects the
  selected nodes (minus any with a selected ancestor), takes the longest common
  ancestor-chain prefix, and expresses every frame in that space. Inside a rotated
  group everything is axis-aligned again relative to that group, so one honest box
  exists and no shear can arise on write-back.
  - **Collapses to document space whenever the shared ancestors are a pure
    translation**, so every case that already worked takes the identical code path —
    that is what keeps the two passing rows above from regressing.
  - **Still refuses** (falls back to per-node chrome) when a rotated or flipped group
    sits BETWEEN the common space and a selected node — e.g. a selection spanning a
    rotated group and something outside it. There is no single axis-aligned box that
    is honest about that, so it says so by not drawing one.
  - Drawing, hit-testing and both write-backs were moved into the space together:
    `drawSelectionTransformBox` takes the chain and draws a mapped QUAD (empty chain
    keeps the original axis-aligned `ctx.stroke(rect)` path); `hitTestSelectionHandle`
    computes handle positions in the space and maps them, so handles are hit exactly
    where they are drawn; `snapshotSelectionBaseline` captures the chain for the whole
    gesture so the math cannot change space mid-drag; `.resizeSelection` brings the
    cursor back through the chain; `.rotateSelection` measures BOTH angles in the
    space rather than in view space — measuring in view space would let a flipped
    ancestor reverse the direction of the turn. The now-dead view-space
    `selectionAngle(of:around:)` was deleted rather than left lying around.
  - Perf: `selectionSpace` runs on every mouse-move through the hit-tests, so it walks
    with one mutable ancestor stack and copies the chain only for nodes that are
    actually selected, rather than allocating `stack + [node]` per group.
- **NOT verified:** the owner has not exercised it. Watch, in this order: the two
  previously-working rows (regression risk is highest there, since they now flow
  through a renamed path), then the three fixed rows — check that dragging a handle
  produces the geometry the handle implies inside the rotated group, that ROTATING a
  multi-selection turns the right way (the flip-handedness case), and that undo is one
  step. Instances still get no handles, by design and for the reason below.
- **CONFIRMED RULE (answers the entry's "confirm this first" question).** It is
  PARTLY the Session 61 Refinement item, and that item is now out of date: nested
  leaf nodes were fixed at some point. `drawTransformedSelectionBox` maps handles
  through rotated/flipped ancestor chains, and `hitTestHandle`'s own comment says
  handles "work under ANY ancestor chain … because the resize math itself runs in
  parent-local space." So a rectangle, ellipse, polygon, text, path or image gets
  handles at ANY depth, including inside a rotated group. What is left is two gaps,
  neither about depth:
  1. **`isBoxResizable` is a TYPE test** (`Canvas/CanvasView.swift`): true for
     rectangle / ellipse / polygon / text / path / image, false for group, instance
     and line. Both the drawing and the hit-testing gate on it.
  2. **The unified transform box refuses to engage under a transformed ancestor.**
     `selectionTransformNodesDoc` only collects a selected node when every ancestor
     above it is unrotated and unflipped (`ancestorsUntransformed`), because it lifts
     frames into DOCUMENT space and a doc-space non-uniform scale cannot be written
     back through a rotated ancestor without shearing. A group normally gets its
     handles from that box, so a group inside a rotated group falls through to the
     type test in (1), fails it, and draws a bare outline. Same for a multi-selection
     inside a rotated group: every member is dropped, so there is no box at all.
- **OWNER REQUIREMENT 2026-08-19, stated plainly and worth keeping in these words:**
  *"if a group is selected inside a group, the bounds of that group. or multiple
  layers, ensure the resize and rotate handles surround all that are selected."*
  So the acceptance is behavioural, not architectural: whatever is selected, the
  handles surround it.
- **Proposed fix — run the unified transform in the deepest COMMON ANCESTOR's local
  space instead of document space.** `SelectionTransform`'s own doc comment already
  invites this: *"The caller chooses the shared coordinate space (a group's local
  space or document space)."* Take the selected nodes (minus any with a selected
  ancestor), compute the longest common ancestor-chain prefix, and require only that
  there be no rotated/flipped group BETWEEN that prefix and each selected node. When
  the prefix is empty this is bit-for-bit today's behaviour. When several layers — or
  one group — live inside the same rotated group, that group IS in the common prefix,
  so the box is computed axis-aligned in its local space, drawn as a quad mapped
  through the chain (`parentLocalToDoc`, exactly as `drawTransformedSelectionBox`
  already does), and resize/rotate write-back runs in that same local space where no
  shear can arise. Genuinely ambiguous case that should still refuse visibly: a
  selection that spans a rotated group AND something outside it — there is no shared
  space in which one axis-aligned box is honest.
- Touches drawing, unified-box hit-testing, drag-start baselines and both
  `.resizeSelection` / `.rotateSelection` write-backs. Delicate coordinate code that
  cannot be run here — it deserves its own focused pass, the way BUG-030 did.
- **Instances are a separate question, not part of this fix.** An instance has no
  size of its own in the model: `resolvedSize(of:)` derives it from the source plus
  overrides and auto-layout re-hug, and `InstanceOverride` has no size case. Handle-
  resizing an instance would mean inventing an instance size override, which is a
  fidelity decision (what does a resized instance export as?) rather than a bug fix.
  Logged here so it is not silently folded in.
- Repro/Detail: Owner report 2026-08-11. Selecting some elements inside groups shows
  only a solid bounding box with no corner handles — no resize, no rotate. It is
  inconsistent: sometimes the handles are there, sometimes not, for what looks like
  the same kind of selection.
- Hypothesis: this is very likely the already-logged ROADMAP "Refinement backlog →
  Nested-selection edge cases" item, which records that *"resize/rotate handles are
  hidden for nested items (move-only)"* from Session 61. If so it is not random — it
  is deterministic on nesting depth, and the inconsistency the owner sees is the
  difference between a top-level and a drilled-into selection. Confirm that first;
  if the handles are also missing on some TOP-LEVEL selections, there is a second,
  separate bug. Fixing it properly means resolving the nested item's transform to
  document space, drawing handles there, and inverse-transforming the resize/rotate
  write-back through rotated or flipped ancestors — the same approach the
  align/distribute nested work already took.
- Acceptance: any single selection shows resize handles and a rotate affordance
  regardless of nesting depth, including inside rotated and flipped ancestors.
  Dragging a handle produces the geometry the handle implies. Handle visibility is
  deterministic and explainable, never "sometimes." Closes or explicitly supersedes
  the ROADMAP refinement-backlog entry. See also FEAT-026 (point-selection box).

### BUG-042 — Align/distribute inside a rotated or flipped group works in the group's axes, not the screen's
- Type: bug
- Priority: P1
- Area: canvas · selection · a11y
- Status: **DONE — owner verified 2026-08-19.**
- Repro/Detail: Owner report 2026-08-19 with screenshots, immediately after BUG-041:
  select several layers inside a group that is flipped/rotated and press Align Left
  (to Selection) — they cluster, but not on any edge the user can see. *"Ungrouping
  flips everything back and then alignment works"* — the giveaway, since ungrouping
  bakes the ancestor transform into the children.
- Root cause CONFIRMED, and it was a deliberate design decision that turns out to be
  wrong: `align()` chose parent-local space for siblings, with the comment *"Siblings
  align in their common parent-local coordinate system — even if that group is
  rotated."* The math was correct in that space. The problem is what the command
  MEANS. "Align Left" names a direction the user can see, and its button draws a
  vertical bar. Inside a FLIPPED group, local-left is screen-right, so the control did
  the exact opposite of what it showed; inside a ROTATED group it aligned along an
  axis the user was not looking at. This is an affordance-honesty bug, not a geometry
  bug — which is why it survived: every number was right.
- Fix applied: `selectionAncestorsAreTransformed()`, added to the existing
  `documentSpace` condition in BOTH `align` and `distribute`. Document space was
  already the path used for mixed parents and Align-to-Artboard, and it already
  inverse-transforms each movement through the node's ancestor chain on write-back,
  so this reuses a proven route rather than adding a second one. Untransformed
  ancestors keep the parent-local path exactly as before.
- **Trade-off, stated so it can be reversed on evidence:** inside a group rotated 30°,
  Align Left now produces a screen-vertical line rather than one along the group's own
  axis. That matches the button's icon and the owner's report. If working inside
  rotated groups later makes the group-axis behaviour feel better, the switch is this
  one condition.
- Acceptance: Align Left inside a flipped group aligns to the left edge ON SCREEN;
  the same inside a rotated group aligns to a screen-vertical edge; distribute spaces
  along the screen axis; alignment outside any transformed group is unchanged.

### FEAT-044 — Flip is unavailable in the inspector for a multi-selection
- Type: feature (missing affordance)
- Priority: P2
- Area: inspector · canvas
- Status: **DONE — owner verified 2026-08-19.**
- Repro/Detail: Owner request 2026-08-19: *"if I have multiple items selected,
  including multiple groups, I don't have access to any of the 'flip' buttons to flip
  multiple things at a time, and have to do each manually."*
- The capability already existed — `CanvasNSView.flipSelection(horizontal:)` loops the
  whole selection and commits ONE undo step, and `validateMenuItem` enables Flip for
  any node selection, so the Object menu and right-click already worked. Only the
  INSPECTOR was missing it, which made the panel imply flipping is a single-layer
  action. A good reminder that the command-coverage rule is about every route, and
  that the missing one is usually the one people actually look at.
- Fix applied: the single-selection Flip row was extracted into
  `flipControls(multiple:)` and added to the multi-selection inspector. Single keeps
  the panel's scoped mutation (which is what makes it work inside a component-source
  editor); multi routes through `sendCanvasAction("flipHorizontalAction:")` per the
  project's dispatch rule, so it reuses the existing one-undo-step implementation
  rather than growing a second copy. Help text and VoiceOver labels say "every
  selected layer" in the multi case so the two are not confusable.
- Acceptance: select several layers, including groups, and both flip buttons appear
  and act on all of them as one undo step; the single-selection behaviour is
  unchanged; the buttons work in a component-source editor window.

### BUG-041 — Bounds math ignores flips, so a flipped group's box lands in the wrong place
- Type: bug
- Priority: P1
- Area: canvas · selection · model
- Status: **DONE — owner verified 2026-08-19** ("the bounds look good").
- Repro/Detail: Owner report 2026-08-19 with screenshots, found while verifying
  BUG-036(a): selecting the OUTER group (a group of two groups) drew a selection box
  the right size but visibly in the wrong PLACE — offset up and to the right of the
  art it claimed to bound — while selecting either inner group drew a correct box.
  Owner's own read: *"either I didn't notice this before... or this is new."*
- **NOT new, and NOT caused by the ink-bounds change.** Checked before touching
  anything: `visualBounds` (the old path) and `paintedBounds` (the new one) have
  identical structure apart from the stroke outset, so on unstroked art they return
  the same rect — the ink change cannot move a box. What made it visible is that
  BUG-035 started drawing unified boxes for selections that previously drew none, and
  that the owner was looking closely at boxes for the first time.
- Root cause CONFIRMED by source reading: **neither `visualBounds` nor `paintedBounds`
  handled `flipH`/`flipV` at all** — both only applied `rotation`. The renderer
  disagrees: `CanvasNSView.parentLocalToDoc` mirrors a group's children about the
  group's STORED frame centre and then rotates. When a group's content union is not
  centred on that frame — the normal case once anything has been moved inside it —
  omitting the mirror shifts the computed bounds by twice the distance between the two
  centres. Right size, wrong place, exactly as reported. `drawNodeSelection` already
  carried its own hand-rolled mirror for the per-node hint, which is why the inner
  groups looked right and the outer one did not, and is a good sign the fix belongs in
  the shared math rather than at one call site.
- Fix applied: one shared `mirrored(_:forFlipsOf:frame:)` in `SelectionTransform`,
  applied in BOTH bounds functions after the content union and BEFORE the rotation
  step — matching the renderer's flip-then-rotate order. Leaves are unaffected (a
  leaf's flip mirrors content inside its own frame, so the mirror is the identity).
- **This also silently fixes align/distribute and the inspector's outer-dimension
  readout for flipped groups**, since both read these same functions. Worth checking
  as part of verification rather than assuming.
- Acceptance: the outer group's selection box sits on its art; align a flipped group
  against others and it lands where the box says; the inspector's W/H for a flipped
  group matches what is drawn. No change for anything unflipped.

### BUG-036 — Selection bounds exclude outside strokes and resize in whole pixels
- Type: bug
- Priority: P2
- Area: canvas · selection · model
- Status: **DONE — both halves owner verified 2026-08-19.**
- **(a) IMPLEMENTED 2026-08-19, exactly as decided: ink for the visible box, geometry
  for the math.** Most of the groundwork already existed —
  `SelectionTransform.paintedBounds` and `strokeOutset` were written for the
  inspector's outer-dimension display — so this was mostly a matter of routing the
  selection chrome through them.
  - New in `SelectionTransform`: `unionPaintedBounds`, an `InkInsets` value with
    `inkInsets(of:)` / `outset(_:by:)` / `inset(_:by:)`. The insets are per EDGE, not
    a single number, because a group's widest stroke may be on one side only.
  - The accent selection outline and all eight handles — single node, nested node
    under a transformed ancestor, and the unified box — are drawn at INK bounds, and
    the three hit-tests use the same rect, so grabbing a handle is never offset by the
    stroke width.
  - **The resize math now runs in INK terms and insets back to geometry before
    writing.** That is what makes the box track the cursor exactly while the model,
    align/distribute and export keep storing geometry. The insets are captured at drag
    start and are constant, because a resize does not change stroke width. Whole-pixel
    snapping is applied to the GEOMETRY, not the ink: "whole pixel" should mean the
    stored frame is whole, and a stroke width may legitimately be fractional.
  - **Deliberately still on geometry:** auto-padding overlay bands, component-instance
    chrome, the path outline trace, align/distribute, export, and the inspector's W/H.
    Those describe layout or the authored artifact, not paint.
  - With no stroke every inset is zero and each of these paths is byte-for-byte the
    previous geometry math — the regression guard for the ordinary case.
  - **NOT verified:** owner has not exercised it. Known imprecision to watch: for a
    node whose insets are ASYMMETRIC (a group with different stroke widths on
    different sides) AND which is itself rotated, the resize pivots about the ink
    centre rather than the geometry centre, so the anchored corner can drift by a
    fraction of the stroke width. Symmetric strokes — every uniform stroke, which is
    the normal case — are exact.
- **(b) CONFIRMED then FIXED 2026-08-19.** The hypothesis was right and the cause was
  one line: `CanvasNSView.mouseDragged` computed
  `let bypassSnap = event.modifierFlags.contains(.command)`, and all twelve
  `pxSnap`/`pxSnapRect` sites keyed off it. Whole-pixel rounding therefore ran on
  every drag — move, resize, draw, line endpoints, artboards — with ⌘ as the only
  escape, and was NEVER connected to Snap to Grid. Not the BUG-001 display-only
  rounding; the stored values really were being rounded.
  **OWNER DECISION 2026-08-19: a separate "Snap to whole pixels" preference, not a
  reuse of Snap to Grid.** They are different features — grid snapping also pulls to
  layout-grid columns, rows, baselines and guides — so folding them together would
  mean losing guide snapping just to drag by a half point. Shipped as
  `AppState.pixelSnap` (persisted, default ON so nothing changes for anyone who does
  not turn it off), gating that single `bypassSnap` line so all twelve sites obey it
  at once. Command coverage per the project rule: `togglePixelSnapAction:` on
  `CanvasNSView`, a View-menu item with ⌥⌘' beside Snap to Grid (⇧⌘'), the Grid
  panel toggle next to "Snap to grid", and a Settings default. ⌘ still bypasses
  snapping for a single drag either way.
- **(b) FOLLOW-UP 2026-08-19 — the menu commands had no checked state, which is a
  defect in the same change.** Owner: *"the menu item doesn't have an 'active' state
  so I can't tell if I'm turning it on or off."* Correct, and it applied to Snap to
  Grid too — a `Button` in a menu looks identical whether the thing it toggles is on
  or off, so a toggle command built from one is unusable. Both are now SwiftUI
  `Toggle`s, which render a checkmark and, unlike a Button, expose a real checked
  state to VoiceOver. They read the PERSISTED preference (a Commands scene cannot see
  the focused window's `AppState`, and every synced AppState toggle writes straight
  through to UserDefaults, so the preference mirrors it exactly); writing still goes
  through the responder chain, so the canvas remains the only place the value
  changes. **Not converted: "Show / Hide Grid"** — `AppState.showGrid` is deliberately
  session state with no preference behind it, so there is nothing for a menu checkmark
  to read. Worth revisiting if that menu's inconsistency starts to bite.
- **(b) "not responding" report 2026-08-19 — investigated, no defect found in the
  wiring; retest with the checkmarks.** Verified by reading: the menu dispatches
  through `sendEditorAction` → `sendCanvasAction` (the project's required route, not a
  raw `NSApp.sendAction(to: nil)`); `togglePixelSnapAction:` flips `AppState.pixelSnap`
  and persists it; `mouseDragged` reads it into the single `bypassSnap` gate that all
  twelve `pxSnap`/`pxSnapRect` sites use; `reloadSyncedPrefs` includes the new key, so a
  Settings change reaches open windows live through the existing UserDefaults observer;
  and no other unconditional rounding exists on the frame-write path. The screenshot
  attached to the report shows an OUTLINED-STROKE path whose fractional W/H (49.94 ×
  49.71) predate any drag — snapping only ever acts DURING a drag, so those values are
  not evidence either way. **Decisive test:** with Snap to Whole Pixels checked, drag a
  resize handle on a plain rectangle and watch W in the inspector — it should land on
  whole numbers; uncheck it and the same drag should show two decimals. Note that
  resizing a GROUP scales its children by a ratio, so child sizes stay fractional by
  nature; only the group's own bounds snap.
- **(a) OWNER DECISION 2026-08-19: ink for the visible box, geometry for the math.**
  The box you see encloses outside/center strokes; align, distribute and export keep
  using geometry bounds, and which operation uses which gets documented. NOT yet
  implemented, on purpose: the drawn box and its handles have to move together (a box
  at ink bounds with handles at geometry bounds looks broken), which means the resize
  write-back must inset by a constant stroke outset — the same drawing, hit-testing
  and resize code BUG-035 rewrites. Doing them in one pass is cheaper and avoids two
  conflicting edits to the most delicate geometry in the app.
- Repro/Detail: Owner report 2026-08-11, two related complaints. (a) The bounding
  box still does not enclose an OUTSIDE-aligned stroke, so the visible edge of the
  art sits outside the box that claims to bound it. (b) With snap-to-grid OFF,
  resizing still jumps in whole pixels instead of moving smoothly through fractional
  values.
- Hypothesis: (a) the selection bounds come from the geometric path bounds rather
  than the rendered bounds; outside/center strokes extend past the path by half and
  full the stroke width respectively. There is a real design question here worth
  deciding once and writing down: should the box bound the GEOMETRY or the INK?
  Illustrator offers both. Ink is what the owner is asking for and is the more
  honest default, but geometry must stay available because it is what exports and
  what alignment should use — check what align/distribute currently uses before
  changing anything. (b) sounds like a rounding step applied unconditionally in the
  resize path rather than only when snapping is on; see BUG-001, which records that
  measurements were displayed as whole numbers while the real values were
  fractional — confirm this is not the same display-only rounding.
- Acceptance: (a) selection bounds visibly enclose outside and center strokes, and
  the geometry-vs-ink choice is documented with which operations use which; (b) with
  snapping off, resizing moves through fractional values smoothly and the inspector
  shows them; with snapping on, behavior is unchanged.

### BUG-039 — A layer intermittently refuses to reorder, then starts working again
- Type: bug
- Priority: P2
- Area: layers · canvas · perf
- Status: artboard stack fix implemented and model-verified. Live keyboard and
  Undo verification and the separate deep-nesting report remain open.
- December 7 audit reproduced a distinct cause for this symptom. A root layer
  can consume a step crossing an adjacent layer from another artboard or the
  Wall in the page array. The Layers panel filters that array by ownership, so
  the visible stack keeps its order on that step. Bring to Front crosses the
  gap immediately. [Audit fixture and proposed scope](NATIVE-EDITOR-AUDIT-2026-12.md#input-and-correctness).
  The earlier report about deep nesting still needs an event and selection trace.
- Repro/Detail: Owner, 2026-08-11, while confirming BUG-031: *"there was a moment where
  a text layer wasn't moving up and down... but then it resolved itself moments later."*
  No reliable repro. Owner is watching for it, and suspects deep nesting —
  *"groups in groups in groups"* — may be involved.
- **Why this is logged rather than dismissed.** "It fixed itself" is the signature of a
  STALENESS bug, not of nothing happening. Transient misbehaviour that resolves without
  intervention usually means the model was correct all along and something downstream
  had not caught up. Closing it because the symptom went away would be the wrong call.
- Leading hypothesis: the LAYERS PANEL went stale, not the model. If the reorder
  committed but the panel did not re-render, the row would sit still while the document
  was already correct — and any later event that forced a refresh would make it "start
  working." Two prior notes support this shape: the SwiftUI panel-performance work
  (computed properties in `ForEach` rows causing multi-second hangs) and the
  `resolveGeneration` invalidation invariants around the instance cache. Deep nesting
  fits too — more recursion per row, more chance of a missed invalidation.
- **THE DISCRIMINATING OBSERVATION, next time it happens — this single check decides
  it:** does the CANVAS show the layer in its new z-order while the Layers panel still
  shows the old one? If YES → the model changed and the panel is stale; the bug is view
  invalidation and the panel is the place to look. If NO — the canvas is unchanged too
  → the mutation itself is being dropped, which is a different and more serious bug in
  `reorderInParents`/`commitNodes`. Also worth noting: whether Undo afterwards produces
  one step or none, and roughly how deep the nesting was.
- Do NOT guess a fix before that observation exists. The two branches lead to opposite
  files, and this session already produced three confidently-wrong hypotheses that
  reading source or owner testing had to correct.
- Acceptance: a reliable repro, or enough observations to identify the branch above;
  then the fix, plus whatever invalidation invariant it turns out to have violated
  written down so it does not silently regress.

### BUG-038 — Digits cannot be typed into a layer or component name (BUG-020's fix swallows them)
- Type: bug (regression)
- Priority: P1
- Area: layers · keyboard · a11y
- Status: **done — owner verified 2026-08-11**
- Repro/Detail: Owner report 2026-08-11, recalled while discussing the tool-shortcut
  hazard: *"I did notice a bug that I wasn't able to name something because the
  keyboard command kept activating... it was transparency. I couldn't add a number in
  a layer or object name."* Rename a layer in the Layers panel, type a digit — the
  character never appears and the layer's OPACITY changes instead. So layers cannot be
  named "Button 2", "Icon 24", or anything else containing a number.
- Root cause CONFIRMED: BUG-020 fixed opacity digits at the Layers focus boundary with
  `.onKeyPress(phases: [.down])` on the List, returning `.handled` for every unmodified
  digit. But the rename field's `editing` flag is `@State` declared INSIDE the row view
  (`LayersPanel.swift:1486`), while the key handler lives on the container
  (`:231`). The container therefore has no way to know a rename field is open, and
  swallowed the keystroke. A textbook case of a focus-boundary shortcut that forgot
  text entry is also a focus state.
- Fix applied: new shared `isTypingInTextField()` in `MainWindow.swift`, and the digit
  handler returns `.ignored` when it is true. The helper asks AppKit for the key
  window's actual first responder rather than tracking SwiftUI state, and checks the
  FIELD EDITOR as well as `NSTextField` — AppKit does not make the text field itself
  first responder while editing, it installs a shared `NSTextView` field editor, so
  testing only for `NSTextField` would miss the case that matters. That keeps it
  correct for the rename field, the component-name field, and any field added later
  with no plumbing at the call site.
- **This bug is also the evidence that settles BUG-028.** It is the exact failure mode
  predicted for giving tool letters unmodified key equivalents — a character shortcut
  firing while the user types — except it was already shipped and reached the owner.
  Any BUG-028 solution must use this same guard, and the per-panel approach is now
  disqualified on evidence: BUG-020 took it and produced this.
- Acceptance: a layer, artboard, and component can each be renamed to a string
  containing digits, and typing those digits does not change opacity. With the rename
  field CLOSED, digits still set opacity per BUG-020. Same for the component-name
  field. Verified with VoiceOver active, and with a non-default keyboard layout.
- Follow-up worth checking, not yet done: audit every other `.onKeyPress` /
  `onDeleteCommand` / `onMoveCommand` at a focus boundary for the same assumption.
  `NumericStepping` in `MainWindow.swift` was checked and is safe — it only handles
  arrow keys. The Layers `onDeleteCommand` and `onMoveCommand` were NOT audited.

### BUG-037 — Shift does not constrain new shapes or frames to a 1:1 ratio
- Type: bug
- Priority: P2
- Area: canvas · tools · input
- Status: **done — owner verified 2026-08-11**
- Root cause CONFIRMED: the `.draw` and `.drawArtboard` cases in `mouseDragged`
  never consulted `shift` at all — the constrain check existed only for RESIZING an
  existing node, exactly as hypothesised.
- Fix applied: shared `squared(from:to:)` helper; the larger dimension wins so the
  shape still follows the cursor's dominant direction, and the corner opposite the
  drag origin is the one that moves. Applied to both shape creation and frame/artboard
  creation, BEFORE the pixel snap so both edges round identically and the result stays
  square. `shift` is sampled live each tick, so it can be pressed or released mid-draw.
- STILL OPEN in this family: BUG-005 (Shift does not constrain a new Pen curve handle)
  was NOT covered — the pen path is separate and was left alone rather than guessed at.
- Repro/Detail: Owner report 2026-08-11. Holding Shift while drawing a new shape
  should produce a perfect square/circle; holding Shift while drawing a new frame
  should do the same. Neither constrains.
- Hypothesis: the constrain check exists for RESIZING an existing node but was never
  added to the creation drag. Related: BUG-005 already records that Shift does not
  constrain a new Pen curve handle — same family, likely worth one pass over every
  drag-creation path (shape, frame, line, pen, artboard) rather than three separate
  fixes. Sample the modifier live, per BUG-025, so Shift can be pressed mid-draw.
- Acceptance: Shift constrains during creation for shapes, frames, lines, and
  artboards; pressing or releasing Shift mid-draw updates the constraint live.
  Constraining from a center-drag (Option) composes correctly. Closes BUG-005 in the
  same pass if the shared fix covers it.

### BUG-021 — Cropped groups jump to the wall after child resize; masks do not reduce ownership bounds
- Type: bug
- Priority: P1
- Area: canvas · layers · model
- Status: done (owner verified 2026-08-03 — "Tapps approves")
- Repro/Detail: attach a group to an artboard, resize/move its children so the group
  becomes much wider than the board, then place it with only a small intentional
  sliver visible. EXP re-runs the >50% test as if the group had never belonged to
  the board, moves it into Wall, and removes the crop. "Mask with Top Shape" does
  not help because membership still uses the mask container's original union frame.
  A wall layer dragged into an artboard's Layers rows also has no explicit way to
  establish membership when its current geometry is below 50% overlap.
- Root cause: artboard membership was stateless and read only `node.frame`. The same
  >50% threshold controlled both entry and exit, unmanaged group descendant bounds
  were ignored, and mask content outside the clip still inflated the test geometry.
- Fix applied: schema-4 nodes now persist top-level `artboardID` membership. A wall
  layer still enters only above the existing 50% threshold, but an attached layer
  remains attached while any positive visible geometry overlaps and detaches only at
  zero overlap. Membership bounds use current descendants for unmanaged groups and
  the mask-shape/content intersection for masks; effects remain excluded. Canvas,
  Layers, export, Handoff, duplication, save/open, and artboard carry/delete paths
  use the node-aware resolver. Dropping a wall row on an artboard section header or
  beside/inside one of its rows explicitly attaches it: partial overlap preserves
  position; zero overlap centers it on the board. Group/mask creation and ungrouping
  preserve membership; header drop also covers an otherwise-empty artboard.
- Acceptance: (1) an unattached item at exactly 50% stays on Wall and above 50%
  attaches; (2) an attached group can be dragged to a 1-point visible sliver without
  leaving the artboard, but fully clearing the board moves it to Wall; (3) resizing a
  child does not cause a cropped group to jump; (4) a mask uses its crop bounds; (5)
  Layers drag from Wall into an artboard header/row preserves a partial-overlap
  position or centers a fully off-board layer; (6) save/open and Undo preserve it.

### BUG-020 — Number-key opacity shortcuts fail while the Layers panel owns focus
- Type: bug
- Priority: P1
- Area: layers · canvas · keyboard
- Status: done (owner verified 2026-08-03)
- Repro/Detail: activate Select, choose a group from the Layers panel, then press a
  number key. `1`…`9` should set 10%…90% opacity and `0` should set 100%, but the
  shortcut only worked after selecting the same group directly on the artboard.
- Root cause: the focused SwiftUI `List` consumes the digit key event before the
  sibling AppKit canvas's `keyDown` can see it. This is the same responder-chain
  boundary already handled explicitly for Delete, arrow nudging, and copy/paste.
- Fix applied: Layers now handles unmodified digit presses at its own focus boundary
  and routes them through the same recursive `LayerOpacityMutation` used by the
  canvas. Nested layers and groups update in one undoable **Opacity** mutation;
  Command/Control/Option combinations remain available to the system/app.
- Acceptance: select a top-level and a nested group from Layers, press `4`, confirm
  each becomes 40%, press `0`, confirm each returns to 100%, and confirm one Undo
  restores each change. Canvas-selected opacity shortcuts must continue to match.

### BUG-019 — Offscreen HTML capture imports entrance-animation groups at 0% opacity
- Type: bug
- Priority: P1
- Area: import · WebKit · CodePen
- Status: done (owner verified 2026-08-03; live CodePen ZIP sections visible)
- Repro/Detail: import the owner's CodePen 2.0 ZIP
  (`pure-css-glassmorphism-liquid-glass-ui-kit.zip`). Every `.section` group imports
  at 0% opacity even though the finished page shows those sections. Its CSS applies
  a delayed `cascade-in` entrance animation with an opacity-0 first keyframe and an
  opacity-1 destination.
- Root cause: WebKit may throttle an offscreen window's animations, so the importer
  sampled the finite entrance animation at its first frame after the normal settle
  interval. The CSS was rendered correctly; the captured point in time was not.
- Fix applied: immediately before DOM measurement, rendered-HTML capture enumerates
  Web Animations. It advances every finite animation to its computed end time and
  pauses it, producing the stable destination design. Infinite animations have no
  honest final state, so EXP pauses them at the current browser sample and reports
  that approximation in the Import Report instead of pretending to preserve motion.
- Acceptance: the live ZIP check finds all 26 imported `section.section` groups at
  opacity 1.0; the deterministic delayed-animation fixture passes at Phone and
  Desktop; owner re-import confirms the page sections are visible. Existing pure
  HTML and real-WebKit importer regressions remain green.

### BUG-018 — Nested landmark roles: `complementary` dropped, and the ancestry test was a proxy
- Type: bug
- Priority: P1
- Area: export
- Status: done (owner-verified 2026-08-01 — full package check green, including the
  new negative-case assertion)
- **Correction to the original entry (2026-08-01).** The first version of this entry
  claimed no ancestry check existed at all. **That was wrong.** `SemanticHTMLExporter`
  line ~345 already had
  `if (role == .banner || role == .contentinfo), !semanticAncestors.isEmpty`.
  I searched for `ancestry`/`landmark`/`sectioning` and the code says
  `semanticAncestors`, so the grep missed it. The bug is real but **narrower** than
  first written, and SEMANTIC-HTML-CONTRACT's B2 claim is accurate for two of the
  three roles.
- Repro/Detail: two genuine defects remained.
  1. **`complementary` was never escalated.** Give a component the role
     `complementary`, nest its instance inside a component whose role exports as
     sectioning content (`region` → `<section>`, `navigation` → `<nav>`, another
     `complementary` → `<aside>`, `tabpanel` → `<section>`), and export. The result is
     a bare nested `<aside>` with no `role`. Per HTML-AAM §3.5.10 an `<aside>` inside
     sectioning content computes as `complementary` ONLY with an accessible name, and
     `generic` otherwise — so the authored role is silently lost, with nothing
     reported in the handoff.
  2. **`!semanticAncestors.isEmpty` is not the spec's rule.** Only sectioning content
     and `main` rescope a nested header/footer/aside. An EXP `banner` inside an EXP
     `group`, `toolbar`, `list`, or any other `div`-hosted role is still scoped to
     `body` and already computes as `banner` — but the old condition added a
     redundant `role="banner"` anyway, which ARIA in HTML calls NOT RECOMMENDED.
- Fix applied: `AriaRole.hostRescopesNestedLandmarks` (true when the role's host tag
  is `article`/`aside`/`nav`/`section`/`main` — `search` and `form` deliberately
  excluded, since they are landmarks but not sectioning content) and
  `AriaRole.needsExplicitRoleWhenNested` (`banner`, `contentinfo`, `complementary`)
  in `SemanticHTMLContract.swift`; the exporter condition now uses both.
- Acceptance: `scripts/verify_semantic_html_package.sh` passes, including the new
  `Fixture.nestedLandmarksDocument()` case — three landmarks inside a `region` host
  each emit exactly ONE explicit role, and the same banner inside a `toolbar` host
  emits none, so both the positive and negative are covered.
- Still open, deliberately: `<header>` scoped to sectioning content (HTML-AAM §3.5.50)
  was **not read** — the spec fetch truncated at §3.5.49 — so `banner` is included by
  the same reasoning as `footer`/§3.5.44 rather than by citation. If that turns out to
  be wrong, `needsExplicitRoleWhenNested` is the one line to change. Also not changed:
  whether `complementary` should carry an `.accessibleName` requirement (APG advises
  naming when several exist; not a spec requirement, so not invented here).
- Found by: HTML-IMPORT-CONTRACT §8 reverse-mapping verification, 2026-08-01.

### BUG-017 — Artboard notes reach semantic HTML as an opaque HTML comment
- Type: bug
- Priority: P2
- Area: export
- Status: open
- Scope clarification 2026-10-18: this is an **export representation** issue,
  not absence of Markdown in the editor. The editor already styles basic
  emphasis, lists/tasks and `#` headings; FEAT-072 adds heading levels and links.
  Source line breaks/Markdown can survive inside a comment, but they are not
  exposed as structured HTML notes. That contract change remains open.
- Repro/Detail: put formatted notes on an artboard (heading, bullets, bold) and export
  standalone semantic HTML. `SemanticHTMLExporter` emits the whole note as a single
  `<!-- EXP artboard notes: ... -->` comment, so the structure a developer or a model
  would read is flattened into one escaped blob. The Handoff Package already does this
  correctly — `HandoffPackageWriter.orientationMarkdown` passes notes through
  `markdownBlockquote`, which does NOT escape, so `**bold**`, `# heading`, and
  `- bullet` survive as live Markdown. The two exporters disagree.
- Hypothesis: the comment predates notes carrying any structure. Notes should reach the
  HTML as real markup (or a structured `data-` payload / `<template>`) rather than a
  comment, since the point of the handoff package is that the artifact is readable.
  Changing this touches the semantic HTML contract and the deterministic package
  goldens, so it needs a contract decision first, not just an exporter edit.
- Acceptance: formatted notes appear in exported semantic HTML with their structure
  intact; SEMANTIC-HTML-CONTRACT.md records the chosen representation; golden fixtures
  updated deliberately; a note containing HTML-special characters is still escaped
  safely.

### BUG-016 — Layer copy/paste fails while the Layers list owns focus
- Type: bug
- Priority: P1
- Area: layers · canvas · clipboard
- Status: done (owner verified 2026-07-27).
- Repro/Detail: select a row in Layers and press Command-C / Command-V. The
  selection is valid, but nothing appears to happen. The layer-row context menu
  also lacked the expected Duplicate action even though the canvas menu and
  Command-D already supported it.
- Root cause: the editable canvas implements `copy(_:)` and `paste(_:)`, but a
  focused SwiftUI `List` is not in that sibling view's AppKit responder chain.
  Delete and arrow nudging already had explicit Layers handlers for the same focus
  gap; copy/paste had never received one. A canvas click also selected layers
  without explicitly reclaiming first-responder status from the last-used panel,
  so canvas-side selection could exhibit the same symptom after inspector work.
  The first fix also exposed two integration gaps: the custom clipboard UTI was
  used by SwiftUI without being exported from the app Info.plist, and SwiftUI
  hoisted nested-row context menus to their enclosing native List cell, causing a
  child-row Duplicate click to invoke the group's action.
- Fix: Layers now registers native Copy/Paste command handlers using the canvas's
  existing JSON pasteboard payload, so both keyboard shortcuts and Edit-menu
  commands work while the list is focused. Paste still routes through the canvas's
  one placement engine, and a canvas click now reclaims keyboard focus. Every
  editable layer-row context menu now includes Copy
  and Duplicate; duplication works recursively inside groups, is one undo step,
  selects the copy, and does not double-copy a child when its selected ancestor is
  also selected. Canvas and Layers duplication now share
  `Document.duplicatingNode`, which also gives copied relationships fresh ids and
  remaps both current and legacy targets. Follow-up after owner clarification:
  sibling insertion is also shared in `Document.duplicatingNodes`; its regression
  check proves a selected nested layer is inserted inside the same group, the
  enclosing group count does not change, and ancestor+child selection copies the
  subtree only once. Follow-up fix: `tapps.exp-design.nodes` is now exported as a
  JSON-conforming clipboard type, and pointer context clicks use an exact-row
  AppKit menu surface while the SwiftUI menu remains available to keyboard and
  accessibility users. Live UI verification in the isolated Debug app confirmed
  one group remains and its child count changes from two to three.
- Acceptance: select a top-level layer and a nested group child from Layers; for
  each, verify right-click Duplicate, Command-D, and Command-C then Command-V all
  create one independent copy in the correct scope. Repeat inside a component
  source editor; Undo must remove each copy in one step.

### FEAT-018 — Duplicate a component source as an independent working component
- Type: feature
- Priority: P1
- Area: components · model · canvas
- Status: done (owner verified 2026-07-27).
- Detail: “Create Instance” intentionally makes another use of the SAME source.
  The owner also needs “Duplicate Component” to fork the definition into a new,
  independently editable source.
- Implementation: Components list and grid context menus, an instance's canvas
  context menu, and Object ▸ Component now offer Duplicate Component. The copy is
  inserted beside the original, named `Name copy` / `Name copy 2`, and opened in
  its source editor. Source, child, state, and relationship ids are fresh;
  accessible-name/state/relationship targets are remapped; nested references to
  other components stay live; existing placed instances remain attached to the
  original source. One undo removes the new source. Live UI verification in the
  isolated Debug app confirmed the Components-row command opens an independent
  `Component 1 copy` source in its editor.
- Acceptance: duplicate a component containing states, nested components, public
  props, and relationships. Editing the copy must not change the original or any
  existing instance. Place an instance of the copy and verify its states,
  relationships, nested content, save/reopen, and handoff export remain intact.

### BUG-015 — Component-state blend-mode edits leak into the shared base
- Type: bug
- Priority: P1
- Area: model · components · canvas · export
- Status: done (owner verified 2026-07-27).
- Repro/Detail: while editing a named component state, change a layer's Blend
  Mode. The change appeared in Default and every sibling state instead of staying
  local to the active state, unlike opacity, fill, typography, outline, and
  visibility.
- Root cause: `InstanceOverride.Value` had no blend-mode case, so
  `ComponentStateEditing.capture` treated the edit as an unrecognized base change.
- Fix: blend mode is now a bounded state/instance override. Capture resets the
  shared base, state application restores the selected mode, instance resolution
  carries it through canvas/raster/SVG/Quick Look, and the parallel semantic HTML
  resolver emits the resolved `mix-blend-mode`. The focused check covers base
  isolation, state reapplication, and JSON round-trip.
- Acceptance: give Default, Hover, and Pressed visibly different blend modes;
  switching states changes only the active appearance; save/reopen preserves all
  three; placed instances, detach, SVG, semantic HTML, and Quick Look agree.

### BUG-014 — Deleting a component source moves its flattened instances off-canvas
- Type: bug
- Priority: P1
- Area: model · components · canvas
- Status: done (owner verified 2026-07-27).
- Repro/Detail: deleting a source from Components appeared to remove every placed
  instance from the canvas, despite the v2.1 preserving-flatten implementation.
- Root cause: `resolvedChildren` already returns source-local frames and the
  replacement group keeps the instance frame, but `flattened` also added the
  instance origin to every child. Group rendering then added the same origin a
  second time. The work remained in the model but was drawn at twice its original
  offset, commonly outside the visible canvas. The original headless check asserted
  the incorrect pre-offset child frame, so it blessed the bug.
- Fix: flattened children remain local to their replacement group. The regression
  check now asserts both local child coordinates and their composed document
  coordinates, while retaining the existing identity, nested-state, relationship,
  and no-data-loss checks.
- Acceptance: delete a source placed on the canvas, inside a group, and inside
  another source; every use becomes a plain group without moving or changing
  appearance; nested components remain live; one Undo restores the source and uses.

### BUG-011 — Reveal-target highlights inside the component, not on the canvas
- Type: bug
- Priority: P3
- Area: inspector · canvas
- Status: done (owner verified 2026-07-27). Owner 2026-07-24: the new reveal (crosshair) control
  works, but "since it's locked into it's own component, it only shows the
  highlight in the component and not on the artboard/canvas area."
- Resolution: owner verified the reveal behavior in the current build and could no
  longer reproduce the misplaced highlight. If it recurs, check active source-
  editor scope and off-screen selection before changing the endpoint logic.
- Low priority under the fidelity-not-prototyping principle: this is a
  verification convenience, not something that affects the exported artifact.

### BUG-012 — A relationship whose SUBJECT no longer exists vanishes silently on export
- Type: bug
- Priority: P1
- Area: export · a11y · fidelity
- Status: done (owner verified 2026-07-27).
- Found by inspecting a real export (owner's `five-tabtest.exph`, 2026-07-24).
  The tabs source held THREE authored relationships whose subject was node
  `658A38F8…` — a layer that exists nowhere in the document or the export. All
  three produced no attribute, no fidelity issue, and no trace of any kind. The
  owner reasonably concluded relationships "weren't working"; in fact they had
  been authored against a layer that was later removed, and the exporter dropped
  them without a word.
- Root cause: `anchoredAttributes` validated only the TARGET against
  `availableDOMIDs`. The subject's DOM id was composed and used as a dictionary
  key, and if nothing ever rendered with that id the entry was simply never
  claimed. A missing target was reported; a missing subject was not.
- Fix: the subject is now checked the same way, raising an `orphanedRelationship`
  fidelity issue that says a connection was authored on a layer that no longer
  exists and asks the designer to remove it or restore the layer.
- Why P1 despite being narrow: silent loss is the single failure mode a fidelity
  tool cannot have. Under the fidelity-not-prototyping principle, data that cannot
  be represented must be REPORTED, never discarded quietly.
- FOLLOW-UP, not done: an orphaned relationship is currently invisible in the UI
  too — its subject never appears as a participant, so the entry cannot be seen or
  deleted from the inspector. It can only be found by reading the file. Needs a
  cleanup affordance (an "unresolved connections" disclosure on the anchor, or a
  Handoff-report action that offers to remove them).

### BUG-013 — Selecting the group that holds both ends offers no anchor
- Type: bug
- Priority: P2
- Area: inspector
- Status: done (owner verified 2026-07-27).
- Detail: `relationshipAnchor` asked for the selection's ENCLOSING group. Selecting
  the group that actually holds a tab bar and its panel therefore looked for that
  group's parent, found none, and returned no anchor — a dead end with nothing on
  screen explaining why. Also made an earlier claim in this backlog wrong: that
  "selecting the enclosing group shows every participant" only held when the group
  was itself nested inside another group.
- Fix: a selected GROUP is now the anchor itself. Groups carry no role and are
  therefore never participants, only containers, so this loses nothing and matches
  what selecting a container is for.

### BUG-010 — Duplicating a group carries its relationships over pointing at the ORIGINAL
- Type: bug
- Priority: P1
- Area: model · canvas
- Status: done (owner verified 2026-07-27).
- Repro/Detail: owner 2026-07-24 duplicated an artboard, changed a link on one
  copy, and saw both behave as one.
- Root cause: `CanvasView.cloned(_:)` re-minted node ids recursively but copied
  `Node.anchoredRelationships` VERBATIM. The copy therefore held entries whose
  subject chain and target still named the original's nodes, so the duplicate
  described the original's structure rather than its own. Anchoring was correct;
  it simply was not carried through duplication.
- Fix: `cloned` now builds an old -> new id map (`freshIDs`) and runs the subtree
  through `Document.remappingAnchors(_:map:)`. Ids NOT in the map are left alone
  on purpose — a source child id is stable across every placement and must never
  be renamed, and a link that genuinely points OUTSIDE the copied subtree should
  keep pointing outside it. The same remap was added to `Document.flattened`,
  which already had an id map and had the identical latent bug.
- Known limit, deliberate: each top-level node is cloned with its OWN map, so a
  relationship anchored at the DOCUMENT root spanning two separately-cloned
  top-level nodes would not remap. Authoring cannot produce that case (the
  neighborhood rule requires a group anchor); only migration can. Revisit if the
  document-root anchor ever becomes authorable.
- Acceptance: duplicate a group holding a tab bar and its panel; set a target in
  one copy; the other is unaffected; both export distinct, non-colliding ids
  (the export half lands with FEAT-012 chunk I-d).

### FEAT-017 — Nested overrides: vary a nested component's content per placement
- Type: feature (model)
- Priority: P1 — the last big Chunk I model item, and the one the owner has hit repeatedly
- Area: model · inspector · export · handoff
- Status: done (owner verified 2026-07-28). All five chunks J-a…J-e are written
  and build clean. J-a…J-c were first owner-verified 2026-07-24 — nested content
  can now be varied per placement from the inspector. J-d built 2026-07-24; J-e's
  acceptance checks and the full signed Debug app, Quick Look, and helper build
  passed 2026-07-27. The complete placement/source/reset/duplicate/detach/save/
  Quick Look/export matrix passed 2026-07-28. J-c is the first chunk the
  owner can actually use. J-b makes nested overrides RESOLVE — they now
  affect drawing and export — but there is still no UI to author one, so the
  feature is reachable only from the headless checks until J-c. J-a is storage only and resolves nothing, so it is invisible
  at runtime — the same safety property that made FEAT-012's I-a easy to verify.
- Origin: owner, repeatedly and in their own words — *"i can't add or change tab
  names on an instance... because i can't set overrides in the nested components
  anyway. i only can edit the source, so i would have to duplicate the component."*
  That is the gap that pushed them toward forking components (FEAT-015) instead of
  reusing one, and it is why a single Tab Bar component cannot serve two tab sets.
- Root cause: `InstanceOverride.targetNodeID` is a BARE node id, resolved against
  the instance's own source children. A nested instance's children are one level
  further down, so nothing can address them — the same class of problem FEAT-012
  solved for relationships, and the fix is the same shape.
- PRECEDENT ALREADY IN THE MODEL, and it should be followed rather than reinvented:
  `NestedInstanceStateOverride` already addresses nested instances by
  `instancePath: [UUID]`, stored on the OUTERMOST placed instance, and
  `repairingStatePaths` already re-roots those paths when a source is deleted.
  Nested overrides are the same idea applied to values instead of state selection.
- DECISION: `ComponentInstance.nestedOverrides: [NestedInstanceOverride]`, each
  `(instancePath: [UUID], targetNodeID: UUID, value: InstanceOverride.Value)`,
  stored on the outermost placed instance. Reuse `InstanceOverride.Value`
  unchanged — text, fill, textStyle, opacity, stroke, componentState — so no new
  value vocabulary appears and every existing consumer already understands it.
- `publicProps` is NOT a gate. Its existing doc is explicit: false keeps an override
  local to EXP, true ADVERTISES it as part of the source's public contract. So all
  overridable fields stay overridable at any depth, and `PublicOverrideProps`
  continues to decide only what the handoff advertises. Do not repurpose it into
  permissions — that would break its stated meaning and make the feature feel
  arbitrary.
- Reset returns to the NEAREST source value: drop the nested override and the value
  falls back through the nested source, then the outer source. Same rule the flat
  case already follows, one level deeper.
- CHUNKS, in dependency order, each meant to land and be verified alone:
  - **J-a — type + storage.** `NestedInstanceOverride` with tolerant decode; no UI,
    no resolution. Invisible at runtime, like FEAT-012's I-a, so it can be verified
    safely before anything moves.
  - **J-b — resolution.** `resolvedChildren` applies nested overrides at the right
    depth. THE load-bearing chunk: every draw, hit-test, thumbnail, SVG, semantic
    HTML, Handoff, and Quick Look path already funnels through `resolvedChildren`,
    so getting this right makes the rest follow. Watch the depth cap and the
    instance cache invalidation (`resolveGeneration`).
    DONE (needs owner build): `Document.pushingNestedOverrides(_:into:)` hands each
    nested instance the overrides addressed to it, applied inside `resolvedLayout`
    BEFORE the reflow — ordering that matters, because a re-hug must measure the
    OVERRIDDEN content, which is the same mistake BUG-007 was about.
    Deliberately ONE level: a path `[a]` becomes an ordinary override on `a`, and
    `[a, b]` becomes a nested override on `a` with the head stripped. `a` then
    resolves through the same function, so arbitrary depth falls out of the existing
    recursion instead of needing its own walk. Appended LAST so the outer
    placement's value beats whatever the source baked in — which also makes RESET
    free: drop the entry and the nearest source value returns, no separate
    mechanism. Groups are descended but never named, matching relationship
    endpoints, so rearranging a layout group cannot break an override. An empty path
    matches nothing by construction (no node id equals nil), which is J-a's
    `isAddressable` contract holding without a filter someone could later delete.
    CACHE: checked, no change needed. `instanceResolveCache` keys on TOP-LEVEL
    instance node ids, which are unique, and nested instances already fall through
    to a fresh resolve. Nested overrides live on the top-level instance, so the key
    is already correct, and any override edit happens outside a drag where the
    normal `resolveGeneration` clear runs.
  - **J-c — inspector.** With an instance selected, expose overridable fields for
    nested children. Mirror the PARTICIPANTS pattern from FEAT-012 chunk I-c, which
    the owner reacted well to: a block per nested child, reached from an ancestor
    rather than by selecting the unselectable.
    DONE (needs owner build). Prompted by the owner seeing an "Overrides" header
    with NOTHING under it: `overridableChildren` recursed into groups but stopped
    dead at `.instance`, so a component whose children are all components had no
    overridable leaves to show. Nothing was broken — there was simply no address for
    a layer one level down, which is the entire point of FEAT-017.
    `overridableTargets` replaces it, returning `(instancePath, node, componentName)`
    and descending into nested components as well as groups. Rows are grouped under
    the nested LAYER's name rather than the source's, because two tabs from one
    component are told apart by their layer names, not by the component they share.
    The flat case keeps its existing bindings untouched — only a nested target
    routes through `nestedOverrides` — so nothing that already worked changes shape.
    Reset is still just the absence of an entry.
    Also fixed the honesty bug the owner actually reported: when there is genuinely
    nothing to override, the section now SAYS so instead of rendering a heading over
    empty space, which reads as broken.
    FOLLOW-UP, same day, owner-requested: rows now show the RESOLVED value — what
    the canvas draws — instead of the raw source value. It was wrong twice over: a
    nested instance normally carries its own overrides inside the parent source (a
    tab bar sets its three tabs to "one"/"two"/"three"), and an active STATE can
    change a value too, so the field said one thing while the canvas said another.
    This fixes the flat case as well, which had the same state-related mismatch.
    `hasOverride` still comes from the STORED entry, deliberately: "what does this
    show" and "has this been changed HERE" are different questions and answering
    both from one place would break the reset affordance. Resolution happens ONCE
    per body evaluation keyed by distinct path, never per row — a computed resolve
    inside a `ForEach` is precisely the shape behind the ~6.2s inspector hangs in
    PERF rounds 8 and 10, and the code says so at the point of temptation.
  - **J-d — export + handoff.** Overrides reflected in HTML/SVG; `publicProps`
    advertised per path so codegen knows what is a real prop.
    DONE (needs owner build). SVG/PDF and the canvas needed NO change — they route
    through `resolvedChildren`, so J-b already covered them. Semantic HTML did:
    `semanticHTMLResolvedChildren` is a PARALLEL resolver (it keeps hidden layers
    so it can emit `hidden`, which is why it does not call `resolvedChildren`), and
    it silently missed J-b's push-down entirely. Same call added, same position —
    before the reflow, so a re-hug measures the overridden content. The duplication
    is the real hazard here, not the logic, so `checkSemanticResolverSeesNestedOverrides`
    now fails loudly if the two resolvers ever disagree again.
    `publicProps` is now ADVERTISED. It had existed on `Node` for a long time and
    appeared nowhere in the package, so a reader had to infer a component's API from
    the raw model tree — exactly the guessing a handoff exists to prevent. The
    README gains a "Component Props" section listing every field marked public,
    including ones on layers inside nested components, addressed by the same path
    shape used elsewhere (groups add no step, since they are structure not
    identity). Its stored meaning is preserved rather than repurposed: this reports
    the declaration, it does not gate anything.
  - **J-e — checks + the acceptance matrix.** Two placements diverge independently;
    a source edit flows through to both unless overridden; reset returns the nearest
    source value; duplicate, detach, delete-source, save/reopen, Quick Look.
    DONE (needs owner build). DETACH needed no code at all — it bakes
    `resolvedChildren`, which J-b already covers, so a nested override survives into
    the detached tree by construction. Verified rather than assumed, and the check
    stays as a regression guard.
    Four acceptance checks added: a duplicate starts identical and then diverges
    without touching the original (BOTH halves matter — copying must preserve
    appearance, editing must not leak); detach bakes the resolved value instead of
    snapping back to source; deleting a component SOURCE leaves no override with an
    unusable path; and the whole document round-trips through save/reopen, which is
    the file the owner actually keeps.
    `AnchoredRelationshipCheck` now covers 17 cases across FEAT-012, FEAT-016 and
    FEAT-017.
- HAZARD, CORRECTED while writing J-a. The plan first said "duplication and flatten
  must remap nested override paths." Checking rather than assuming: DUPLICATION does
  NOT need it. `instancePath` names nested instance nodes that live inside the
  SOURCE, and cloning a placed node never renames source-internal ids — the same
  reason `nestedStateOverrides` already survives cloning untouched. FLATTEN does
  need it, because dissolving a source re-identifies the resolved children a path
  runs through. Handled in `repairingStatePaths` alongside the state-selection
  repair it already did, including remapping `targetNodeID`. Stated precisely here
  because a wrong hazard note is worse than none — it sends the next person to
  patch code that was already correct.
- DONE in J-a (needs owner build): `NestedInstanceOverride`
  (`instancePath` + `targetNodeID` + `InstanceOverride.Value`, reused unchanged),
  stored as `ComponentInstance.nestedOverrides` with tolerant decode so pre-v2.1
  files open unaffected. `isAddressable` makes the empty-path case an explicit
  question rather than a silent filter — an empty path would address the instance's
  own children, which `overrides` already covers, so resolution in J-b must not
  guess at it. Checks added to `AnchoredRelationshipCheck`: round-trip through
  JSON, a legacy instance with no key decoding to empty, and the empty-path rule.
- Acceptance: one Tab Bar component placed twice with DIFFERENT tab labels in each;
  editing the tab source updates both except where overridden; reset restores the
  source label; both export correct, independent HTML.

### FEAT-016 — Check the ROLE at the other end of a relationship, not just that it resolves
- Type: feature
- Priority: P2
- Area: export · a11y · handoff
- Status: done (owner verified 2026-07-28). Focused advisory/package checks and
  the real relationship-heavy acceptance pass both succeed.
  `SemanticHTMLFidelityIssue.Category` gains `.advisory`, kept separate from
  `.semanticRequirement` on purpose — a reader must be able to tell "a rule was
  broken" from "this is legal but probably not what you meant," and collapsing them
  makes the report either alarmist or ignorable. The Handoff README names all three
  distinctly.
  `AriaRole.expectedRelationshipTargetRoles(for:)` holds the pairings, and holds
  ONLY pairings with a spec citation in the doc comment. Two entries today: a tab's
  `aria-controls` expects a tabpanel, a tabpanel's `aria-labelledby` expects a tab
  (both quoted from the WAI-APG Tabs pattern). Everything else returns empty,
  because an advisory that fires on correct work is worse than no advisory.
  `anchoredAttributes` resolves BOTH ends to nodes so it can compare roles, raising
  `unexpectedRelationshipTarget`, and separately counts subjects per target to raise
  `sharedRelationshipTarget` when several tabs point at one panel — worded to say
  plainly that nothing is invalid, since no prohibition was found.
  `AnchoredRelationshipCheck` gained `checkAdvisoryTableIsNarrow`, which asserts the
  two verified pairings AND asserts emptiness for `describedby`, `tablist`, and
  `button` — a guard against someone quietly adding a pairing that feels right.
- Origin: reading the owner's `tab-test3.exph`. Every requirement passed and the
  export is valid, yet two things a reviewer would flag went unmentioned, because
  EXP currently only asks "does this relationship RESOLVE," never "does it point at
  the right KIND of thing."
- Case 1 — a `tabpanel` labelled by its own content. The owner's panel carries
  `aria-labelledby` pointing at a text layer INSIDE itself. `SemanticHTMLContract`
  requires `.labelledByRelationship` for `tabpanel`, and one is present, so nothing
  fires. VERIFIED against the APG Tabs pattern
  (https://www.w3.org/WAI/ARIA/apg/patterns/tabs/): "Each element with role
  `tabpanel` has the property `aria-labelledby` referring to its associated `tab`
  element." So the intended target is a `tab`, and pointing elsewhere is worth
  saying out loud — as ADVICE, since it is valid markup, not a violation.
- Case 2 — several tabs sharing one panel. All three of the owner's tabs resolve
  `aria-controls` to the SAME `tabpanel`. The APG describes a 1:1 association
  ("its associated tabpanel"), but does NOT state a prohibition, so this must be
  advisory and phrased as such. NOT VERIFIED: whether any normative text forbids
  it. Do not upgrade this to an error without finding one.
- Shape: extend the fidelity report with an advisory category — distinct from
  `semanticRequirement` (a rule was broken) and `visualFallback` (we approximated)
  — that says "this resolves, but points somewhere unexpected for this role."
  Reuse `AriaRole.expectedChildRoles` thinking: a per-kind, per-role table of what
  the far end is normally expected to BE.
- Why it matters under the fidelity principle: the export goes to a developer or a
  model that writes component code from it. A link pointing at a plausible-but-wrong
  element produces plausible-but-wrong code, and nothing in the current package
  would warn anyone.
- Acceptance: advisories appear in `manifest.fidelity` and the README, clearly
  separated from hard requirements; nothing is auto-corrected; a correct file
  produces none; each advisory cites the pattern it comes from.

### FEAT-015 — "Duplicate as New Component"
- Type: feature
- Priority: P2
- Area: model · components · menu
- Status: LOGGED 2026-07-24, NOT STARTED
- Origin: owner 2026-07-24, while working out how to make a SECOND tab set. There
  is currently no way to fork a component: you can place instances of it and you
  can edit the source, but you cannot say "give me a new component that starts as a
  copy of this one." The only workaround is rebuilding it by hand.
- Why it surfaced now: with nested overrides not yet built, a component's nested
  parts cannot be varied per instance, so a second tab set MUST be a second
  component. That makes the missing action acutely felt — but the need is not
  contingent on that gap. Forking a component to make a variant is ordinary design
  work, and every comparable tool has it.
- Design notes: fresh source id, fresh child ids, name defaulting to "<name> copy",
  and — the part that is easy to get wrong — `anchoredRelationships` and
  `a11y.rootRelationships` must be remapped through the new child id map, exactly
  as BUG-010 required for node duplication. Reuse `Document.remappingAnchors`.
  Nested instances INSIDE the copied source keep pointing at their own sources
  (a fork copies this component, not the whole dependency tree).
- Command coverage: Components panel context menu, Object menu, and the canvas
  context menu when an instance is selected.
- Acceptance: forking a component produces an independent source; editing the fork
  never affects the original or its instances; relationships inside the fork point
  at the fork's own layers; the dependency graph stays acyclic.

### BUG-009 — Expanding a component in Layers leaves a stale row height (scrollbar wrong until you scroll)
- Type: bug
- Priority: P2
- Area: chrome · layers · perf
- Status: done (owner verified 2026-07-27). If it recurs, the
  follow-up is below — do NOT reach for it first.
- Repro/Detail: owner 2026-07-24. Expanding a component in the Layers panel
  "sometimes" does not size to the expanded content — a scrollbar appears, and
  scrolling once corrects it.
- Root cause: `InstanceLayerRow` held its disclosure state in a private
  `@State var expanded`. Every visible layer inside a component lives in ONE
  `List` row (the top-level `LayerOutlineRow`), and `List` on macOS caches each
  row's measured height. A nested row expanding changed the outer row's height
  without the List being told, so the cached height stayed stale until a scroll
  forced re-measurement. The private state also explains the "sometimes":
  expansion silently reset whenever SwiftUI recycled a row.
- Fix: hoisted nested expansion to `LayersPanel.expandedNested`, a
  `Set<[UUID]>` keyed by a per-PLACEMENT row path (`rowKeyPath`), so the change is
  observable from the List row. Path-keyed rather than id-keyed because the same
  source child appears under every placement of its component — a plain node id
  would have expanded them all at once. `rowKeyPath` is deliberately separate from
  the existing `instancePath`, which addresses nested component instances for
  state overrides; overloading it would have quietly changed which layer a state
  selection applied to.
- IF IT RECURS: the remaining fix is to give each List row an explicit height, or
  to flatten the outline so every visible layer is its own List row (which would
  also make nested rows selectable and keyboard-reachable). Both are real
  refactors of a file with a documented performance history — see PERF-LOG rounds
  8 and 10, where per-row computed properties in this panel caused ~6.2s
  main-thread hangs. Any height computation MUST be hoisted out of the row bodies.

### BUG-007 — Auto layout positions component instances by a STALE stored frame, not their resolved size
- Type: bug
- Priority: P1 (soon)
- Area: model · canvas · inspector
- Status: done (owner verified 2026-07-27; fixed via `Document.reflowed(_:)`, which
  pre-sizes instances via `instanceSized(_:depth:)`, all call sites moved, depth
  capped at 24 so a cyclic legacy document still terminates; the two-tab repro
  now passes. Continue watching redraw perf on large documents.)
- Repro/Detail: Owner repro 2026-07-24. Make a component `tab` that is text
  wrapped in a group with auto padding. Place two instances side by side, group
  them, and give the group auto layout with a 2px gap. The gap and the instance
  positions are computed from something that is not the component's visible
  bounds: the drawn text spills outside the instance box, the magenta instance
  outlines are wider than the blue selection boxes and overlap each other, and
  the spacing does not match 2px. Overriding the text on one instance (e.g.
  "tab" → "tab one") makes the misalignment dramatic — the wider text runs
  straight over its sibling.
- Hypothesis: CONFIRMED by reading the code — an instance has two different
  sizes in the app and they are never reconciled.
  `AutoLayoutEngine.reflow(_:)` handles exactly two things: `.group` (recurse)
  and `.text` with `box == .auto` (re-measure). `.instance` hits neither branch
  and is returned untouched, so the stack/padBlock math uses the instance node's
  STORED `frame.size` — whatever it happened to be when the instance was placed.
  The engine cannot do better on its own: it is a pure `[Node] -> [Node]`
  function with no `Document`, so it has no way to look up a source and cannot
  call `resolvedSize(of:)`.
  Meanwhile every DRAW, hit-test, and selection path does exactly that:
  `CanvasView` lines ~1889, ~4478, ~4928, ~5252, ~5428 all size instances with
  `document.model.resolvedSize(of: inst)`, which re-hugs through
  `resolvedLayout(of:)` and therefore tracks overrides and state live. So the
  instance DRAWS at its resolved size and is LAID OUT at its stale frame. Any
  override that changes the resolved size — a longer text override is the
  obvious one — widens the drawing without moving the siblings.
- Proposed fix: give the reflow entry point document context rather than
  teaching the pure engine about sources. Add `Document.reflowed(_:)` that
  first walks the tree and sets each `.instance` node's `frame.size` to
  `resolvedSize(of:)` (recursively, so nested instances size innermost-first),
  then hands the pre-sized tree to `AutoLayoutEngine.reflowed(_:)`. Keep the
  existing pure engine entry point for callers with no document (EXPThumbnail).
  Then move the 17 `AutoLayoutEngine.reflowed(...)` call sites in
  `Document.swift`, `CanvasView.swift`, `LayersPanel.swift`, `MainWindow.swift`,
  and `DesignLanguagePanel.swift` onto the document-aware form.
  Termination is guaranteed by the Chunk I acyclic source graph. Watch PERF:
  this runs on the draw path, so it must ride the existing per-instance resolve
  cache (`ExpDocument.resolveGeneration`) rather than re-resolving per redraw —
  verify `instCacheHit/Miss` actually move (see PERF-006).
- Acceptance: with the owner's two-tab repro, the gap measures exactly 2px, the
  drawn text stays inside the instance bounds, magenta instance outlines match
  the blue selection boxes, and a text override on one instance re-hugs that
  instance AND pushes its sibling over by the same amount. Same behavior inside
  a source editor and on the document canvas. No measurable redraw regression on
  a large document.


### BUG-006 — Component-state typography and opacity leak into every state
- Type: bug
- Priority: P1 (soon)
- Area: model · inspector · canvas · export
- Status: done (v2.0.1 — owner reports fixed and pushed; extended the state-diff vocabulary with
  `.textStyle` (bounded typography) + `.opacity` cases; capture now diffs both
  into the active state and resets the base text node to pristine; apply,
  instance render, and semantic-handoff resolution all fold the new cases;
  both recorded leak repros closed)
- Repro/Detail: Create a component with Default, Hover, and Disabled states. In
  the source editor, activate Disabled, select its text layer, then change a
  typography property such as color, typeface, size, line height, tracking, or
  case; alternatively change the opacity of the text, background, or root group.
  The edit changes the shared component source, so Default and the other states
  change too. The owner reproduced both opacity and text-style leakage in the
  2026-07-23 Help recording at 37:17–38:45. This makes common state designs such
  as muted Disabled labels unsafe to author.
- Hypothesis: `ComponentStateEditing.capture` only records text-content strings,
  shape/group fills, and visibility. `InstanceOverride.Value` has only `.text`
  and `.fill`; every other visual edit intentionally falls through to the shared
  base. Extend the state-diff vocabulary for bounded typography and layer
  opacity, apply it recursively in state/instance resolution, and emit it in
  semantic handoff without turning geometry or relationships into state-local
  data. Preserve tolerant decoding for existing schema-v2 documents.
- Acceptance: changing a text layer's color, typeface/face, size, alignment,
  line-height unit/value, tracking, case, or a selected layer/group's opacity
  while a non-default state is active affects only that state. Default and sibling
  states remain byte-for-byte and visually unchanged; instances render the chosen
  state correctly; semantic HTML/CSS handoff preserves the state differences;
  undo/redo is one coherent step; old documents still open and save safely.

### BUG-005 — Shift does not constrain a new Pen curve handle
- Type: bug
- Priority: P2
- Area: canvas · vector
- Status: done (v2.0.1 — owner reports fixed and pushed; `penHandleDrag` now takes the live Shift state
  and snaps the dragged handle to axis/45° via `constrainLineEndpoint` (mirrors
  `pathPointDrag`); the opposite handle is re-derived so it stays mirrored;
  new-handle drawing now matches existing-handle constraint behavior)
- Repro/Detail: Choose Pen (P), place an anchor, then click-drag a new anchor to
  pull its Bézier handles. Hold Shift during the drag. The handle continues to
  rotate freely instead of snapping to the same axis/45-degree increments used
  when an existing handle is edited. Reproduced in the 2026-07-23 Help recording
  at 13:44–14:13.
- Hypothesis: the `.penHandle` drag branch calls `penHandleDrag` without its
  current Shift state, and `penHandleDrag` never calls `constrainLineEndpoint`.
  The existing `pathPointDrag` control-handle branches already implement the
  expected axis/45-degree constraint and can supply the behavior to mirror.
- Acceptance: while creating a curved Pen anchor, pressing or releasing Shift
  during the drag immediately toggles axis/45-degree snapping; the opposite
  handle stays mirrored; free dragging is unchanged; existing-handle editing
  remains consistent; one path draw remains one undo step.

### BUG-004 — Custom centered document title uses native popup anchor awkwardly
- Type: bug
- Priority: P2
- Area: chrome
- Status: open
- Repro/Detail: The main window draws a custom centered EXP-styled document title,
  but the native macOS rename/location bubble is still anchored to the left-side
  titlebar document controls. The centered "Edited" label can also fail to appear
  even while AppKit's native edited state is active.
- Hypothesis: AppKit's document rename/location popover is tied to private/native
  titlebar controls. The current implementation keeps those controls alive but
  visually transparent, then forwards clicks from the centered title. A robust fix
  may need either a custom rename/move popover that mirrors the native fields, or a
  better public AppKit anchor strategy using a titlebar accessory/custom view.
- Acceptance: only the centered EXP title is visible; edited state appears under it
  in `EXPColor.accent`; clicking the centered title opens rename/location UI near
  the centered title with no leftover native title glyphs or console warnings.

### BUG-003 — Gradient darkens (color shift) during pan/zoom blit
- Type: bug
- Priority: P2
- Area: canvas · color
- Status: done (v1.2 — verified by owner)
- Update (S174): switching the CGGradient space to sRGB did not resolve the darkening,
  so the root cause is elsewhere. Next hypotheses to test: (a) the offscreen backing is
  premultipliedFirst/BGRA and `cg.makeImage()` -> `ctx.draw` round-trips premultiplied
  alpha, darkening a gradient that has a SEMI-TRANSPARENT stop (check whether the
  affected gradient has an alpha<1 stop while the unaffected one is fully opaque);
  (b) the snapshot CGImage is tagged the window/offscreen space (P3) but drawn into a
  window drawRect context of a different space, so ONLY color-managed content shifts;
  (c) possible interaction with the new HSB/HSL/OKLCH authoring — verify the stored
  RGBAColor values are byte-identical before/after editing via the new picker modes;
  (d) instrument by dumping the affected gradient's stop colors + alphas.
- Update (v1.2): pan/zoom snapshots now render into a document-sRGB offscreen
  backing instead of inheriting the window/Display-P3 space. Other offscreen paths
  keep the old window-space default. Needs owner visual verification on the
  saturated semi-transparent gradient repro.
- Update (v1.2 follow-up): owner testing showed the sRGB snapshot still shifted,
  and that during node drags the moved gradient stayed correct while static
  gradients changed. That localizes the issue to bitmap flattening of static
  content. Current fix: visible gradients and enabled drop/inner shadows bypass
  pan/zoom bitmap blit and force true live compositing for drag gestures when any
  non-dragged visible gradient/shadow content is present. Plain content still uses
  the fast snapshot paths.
- Verified (2026-07-06): owner confirmed the gradient/shadow interaction shift is
  fixed.
- Repro/Detail: A saturated gradient on the canvas visibly darkens while panning or
  zooming, then snaps back to the correct color when motion stops. A near-neutral
  gradient elsewhere doesn't show it. (Anti-aliased text also shimmers slightly mid-
  gesture — that's a separate, expected blit artifact; see note.)
- Prior hypothesis: `PaintRender.drawGradient` built the `CGGradient` in
  `CGColorSpaceCreateDeviceRGB()` — an UNMANAGED device space — while its stop colors
  (and every solid fill) are sRGB. During pan/zoom the scene is drawn into the
  color-managed offscreen blit bitmap (window color space, usually Display P3); an
  unmanaged device-RGB gradient color-matches differently there than in the live
  window device context, so only the blit shifts. Live settle render looked correct.
- Fix attempt: keep gradient interpolation in sRGB, render pan/zoom snapshots in
  document sRGB for plain content, and bypass snapshot flattening entirely when
  visible gradient/shadow content would otherwise change color mid-gesture.
- Acceptance: gradient looks identical while moving and stopped; export unchanged.


### BUG-001 — Measurements shown as whole numbers while real values are fractional
- Type: bug
- Priority: P2
- Area: inspector · canvas
- Status: done (Session 161 — inspector DimFields show 0–2 truthful decimals, measure HUD matches, canvas snaps to whole px by default with ⌘ bypass)
- Repro/Detail: With snap-to-grid OFF, position it so auto-layout / free placement
  yields sub-pixel spacing. The on-canvas ⌥-hover measure labels and every inspector
  numeric field show WHOLE numbers, so a real gap of e.g. 12.4 reads as "12". You
  can't see or type sub-pixel values.
- Hypothesis: display-only precision loss. Every numeric `TextField` uses
  `format: .number.precision(.fractionLength(0))` (MainWindow) and the canvas
  measure/ruler labels round via `Int(...)` (`measureLabel`, `drawRulerNumber`).
  The model stores fractional `CGFloat`, so nothing is lost until the user TYPES a
  value (which then commits the rounded whole number).
- Acceptance: fields + measure labels show a sensible precision (e.g. up to 1–2
  fraction digits, trailing-zero-trimmed) and typing a fractional value keeps it.
  Decide a rounding policy (display vs. stored) and apply it consistently.

---

### BUG-002 — "Publishing changes from within view updates" (~40×) — repro: inspector ↑/↓ stepping
- Type: bug
- Priority: P1
- Area: inspector · chrome
- Status: done (2026-07-20 — owner reports the warning has not reappeared after
  the Session 162f deferred stepper writes and later inspector/menu cleanup; keep
  watching normal tester runs, but remove it from public known issues.)
- Repro/Detail: Owner isolated it (2026-07-02): using the KEYBOARD arrows to
  increase/decrease values in inspector fields fires the warning; it also
  floods ~40× at app launch. Session 124-era mystery, now reproducible.
- Hypothesis: `NumericStepping.onKeyPress` (UI/MainWindow.swift) writes the
  bound value SYNCHRONOUSLY inside the key-press handler, which runs during a
  SwiftUI view update — mutating an @Observable/@Published mid-update is the
  textbook trigger. Likely fix: defer the mutation one tick
  (`Task { @MainActor in value = next }` or `DispatchQueue.main.async`),
  keeping ⌥/⇧ step sizes + key-repeat acceleration identical. The launch-time
  flood may be a second site (window restoration / initial layout writing to
  AppState during body evaluation) — verify separately with a breakpoint on
  the warning after the stepper fix lands.
- Acceptance: zero warnings while arrow-stepping any inspector field (incl.
  held-key repeat), zero at launch; stepping behavior unchanged (±1, ⇧±10,
  ⌥±0.1, acceleration); undo granularity unchanged.

### BUG-040 — Idle PNG repeatedly flips blurry/sharp and drives excessive CPU
- Type: bug · performance
- Priority: P1
- Area: canvas · images · cache
- Status: **done — owner verified 2026-08-16.**
- Repro/Detail: Owner report 2026-08-16. With a screenshot PNG sitting untouched on
  the wall, it repeatedly changes from sharp to blurry and back for no user-driven
  reason. Activity Monitor simultaneously shows EXP consuming excessive CPU; no
  glaring logged error accompanies it.
- Root cause CONFIRMED in `CanvasView.cgImage(for:targetPx:)`: sharp decoded mips live
  only in a 256MB `NSCache`, which provides no retention guarantee. When the exact mip
  is evicted (especially a large screenshot near the cost limit), the next redraw
  returns the 256px fallback and launches the same async decode again. Completion
  stores the sharp mip and calls `needsDisplay`; if that entry is evicted, the redraw
  immediately starts the cycle again. That self-triggering decode/redraw loop explains
  BOTH the visual oscillation and high idle CPU. A second multiplier: requests larger
  than the source PNG produced distinct 4K/8K keys even though ImageIO decoded both to
  the same source-sized bitmap.
- Fix applied: exact image mips used by the latest full canvas render are strongly
  retained until a later full render no longer uses them; fallback mips remain pinned
  while their exact replacement is in flight. `NSCache` still owns the broader bounded
  working set. Requested mip size is clamped to the immutable source pixel dimensions
  before bucketing, so the same smaller PNG is not cached under duplicate oversized
  keys. Export remains on its independent full-resolution path.
- Acceptance: leave the reported PNG visible and do nothing: it stays sharp after its
  first decode and EXP CPU settles rather than continuously decoding. Pan/zoom may
  show one brief soft fallback when crossing a genuinely new mip bucket, then sharpens
  once and stays sharp. Moving away from an image lets the next full render release
  its strong residency; export resolution is unchanged.
- Owner verification 2026-08-16: the blur/sharp oscillation and excessive idle CPU are
  both fixed on the reported PNG document.

## ✨ Features

### FEAT-077 — Account-first website, private ideas and optional member credit
- Type: feature
- Priority: P1 — owner-selected October 20, 2026 website slice
- Area: website · accounts · launch
- Status: implemented locally; owner review and hosted migration/enablement pending
- Detail: Ungated downloads, paired free-account/Pro panels using the owner's SVG,
  separate optional follow-up choices, private general feedback/feature requests,
  explicit withdrawable testimonial permission, sharing tools/action receipts and
  recipient-selected signup credit. No rewards promised or automatic enrollment.
- Acceptance: server-verified ownership, explicit unchecked permissions, idempotency,
  concurrent limits, withdrawal/deletion and account cascade; keyboard/browser
  journeys in Chromium/WebKit, desktop/mobile, light/dark. Feature flag defaults off.
- Contract, data/rollout gates and evidence: `launch/ACCOUNT-FIRST-GROWTH-v2.8.md`.
  Unsent creator scripts: `launch/CREATOR-OUTREACH-v2.8.md`.

### FEAT-078 — Community resources and member showcase
- Type: feature
- Priority: candidate — owner roadmap request October 20, 2026
- Area: community · templates · sharing
- Status: planned; implementation slice and target release unselected
- Detail: Share resources, templates, components and design languages; showcase
  members' work. Extend the existing opt-in public-profile foundation.
- Acceptance before implementation: define ownership/licenses, attribution,
  moderation/reporting, publication consent, withdrawal and safe download/import.
  No public library, collaborative editing or delivery date promised today.

### FEAT-079 — Optional device and settings sync
- Type: feature
- Priority: candidate — owner roadmap request October 20, 2026
- Area: accounts · native · privacy
- Status: planned research; implementation slice and target release unselected
- Detail: Explore explicitly enabled device/settings continuity. Decide which
  preferences sync, conflict/version handling, storage, revocation and deletion
  before adding data flows. Design files remain local; document sync is not implied.

### FEAT-080 — Native account and news continuity
- Type: feature
- Priority: candidate — owner roadmap request October 20, 2026
- Area: native · accounts · news
- Status: planned; implementation slice and target release unselected
- Detail: Optional native account connection followed by basic profile/news display,
  then separately scoped community/resources. Build on FEAT-069's browser hub.
- Acceptance before implementation: system-browser authentication and secure token
  storage, session expiry/revocation, offline/sign-out states, accessible news and
  accurate current/planned copy. The shipped app currently opens browser accounts.


### FEAT-081 — Public sharing kit, social previews and chosen public photos
- Type: feature
- Priority: owner-selected website slice October 21, 2026
- Area: website · sharing · account/community photos
- Status: built locally; hosted migration/deployment and owner review pending
- Detail: Public `/share` page with real logo/screenshots, wide/square social PNGs,
  copyable descriptions and Say this / Not this / Because claims table in the
  owner's casual voice. Single editable `website/content/share-kit.html` source;
  build-generated static page works without JS. Site HTML has crawler-readable
  Open Graph/Twitter metadata. Existing private uploads remain private; members
  choose a copied private photo, a separate public upload or no public photo,
  then save/preview and explicitly publish an immutable revision.
- Acceptance: own-session image validation/normalization; private/public separation,
  stale-preview denial, removal/unpublish and account cascade; keyboard/radio
  behavior, desktop/mobile dark/light, copy fallback, downloads and no-JS content.
- Sources checked: W3C table scope/caption guidance
  https://www.w3.org/WAI/tutorials/tables/two-headers/ ; form notifications
  https://www.w3.org/WAI/tutorials/forms/notifications/ ; named region/status
  https://www.w3.org/TR/wai-aria-1.2/#region and
  https://www.w3.org/TR/wai-aria-1.2/#status ; native mappings
  https://www.w3.org/TR/html-aria/ and radio fieldsets
  https://www.w3.org/WAI/tutorials/forms/grouping/ .
- Contract, migration 012, Gravatar deferral and deployment handoff:
  `launch/SHARING-AND-PUBLIC-PHOTOS-v2.8.md`. Gravatar deferred because automatic
  email-derived identifiers/third-party image requests need explicit member choice.

### FEAT-102 — Design Language Table / Code

- Status: local editor owner-verified November 25 for viewing, copying,
  format switching, editing, preview and saving. Full-height editor,
  syntax highlighting, line numbers and folding implemented as a v2.9
  follow-up. Owner accepted the Code view and resizing November 25.
  Editor VoiceOver regression coverage remains open.
- Detail: Edit a document-scoped JSON draft alongside the graphical table.
  Retain IDs, modes and aliases, review additions, updates and removals, and
  apply in one undoable transaction. Copy CSS and SCSS from the Guide exporter.
  File-backed editing follows the library adapters and changeset work.
- Acceptance: a rename keeps a binding, invalid input keeps the document intact,
  and changing view preserves any unapplied draft. The review lists linked
  properties affected by removals. A stale draft can be copied before reload.
- Accessibility references: [SwiftUI accessibility modifiers](https://developer.apple.com/documentation/SwiftUI/View-Accessibility),
  [WCAG 2.1 error identification](https://www.w3.org/WAI/WCAG21/Understanding/error-identification.html),
  and [WCAG 2.1 status messages](https://www.w3.org/WAI/WCAG21/Understanding/status-messages.html).
- Owner checks: [Combined development build checklist](DESIGN-LANGUAGE-PLAN.md#combined-development-build-checklist).

### FEAT-101 — Find in Document and linked libraries

- Status: local document search owner-verified November 25. VoiceOver checks
  and connected-library search remain open.
- Detail: Search pages, artboards, component sources and visible instances.
  Filter by type, page and component name. Results identify the page, board,
  and group where relevant. Open a result to reveal it or edit the source.
  Extend to connected libraries after stable source links are available.
- Acceptance: distinguish equal names across pages and sources, navigate by
  keyboard, and verify the destination and VoiceOver focus.
- Accessibility references: [W3C keyboard operation](https://www.w3.org/WAI/WCAG21/Understanding/keyboard.html),
  [W3C focus order](https://www.w3.org/WAI/WCAG21/Understanding/focus-order),
  [Apple accessibility actions](https://developer.apple.com/documentation/swiftui/view/accessibilityaction(named:_:)).
- Plan: [Modular libraries in EXP](MODULAR-LIBRARY-PLAN.md).

### FEAT-100 — Independently versioned component library records

- Status: discovery. A local prototype extends FEAT-083–085 after v2.9 acceptance.
- Detail: Bind stable component IDs to a design record and the relevant source
  paths. Navigate the repo hierarchy in EXP. Consumer documents use pinned,
  read-only approved revisions and open the canonical source by ID. Drafts and
  review retain separate design and code baselines.
- Acceptance: prove a scoped two-component edit in Git, a source move, a shared
  token edit, stale-baseline detection and stable consumer previews during review.
  FEAT-086 holds the header, paired history and team workflow design.
- Plan: [Modular libraries in EXP](MODULAR-LIBRARY-PLAN.md).

### FEAT-099 — Resize behavior for a group's children (constraints)
- Type: feature
- Priority: owner idea November 17, 2026; release not yet chosen
- Area: layout · resize · auto layout · import/export fidelity
- Status: sized, not started
- Owner's words: resize the group but "set the objects inside to not scale, or
  scale it's current ratio.. or scale only along the x plane.. or the y plane".
- Why it came up (verified in `AutoLayoutEngine.stack` and
  `SelectionTransform.scaleInternal`): resizing a group ALWAYS scales every
  child's frame by the same factors. So Space Between — which pins the first
  and last item to the group's edges and shares the leftover space — never has
  leftover space to share: the items grow with the group. And cross-axis Align
  only does anything when items differ in height (row) or width (column).
- Small slice (one owner-verified step): a per-child "When the group resizes"
  setting — Scale (today), Keep size, Width only, Height only, Keep proportion.
  One model field with tolerant decode, one function to change
  (`scaleInternal`'s group case, 2 call sites), one Inspector control, command
  coverage, and tests. With Keep size, Space Between and Align start doing
  visible work. Estimate: comparable to S3.
- Full version (its own release theme): pin edges (left/right/center/both),
  Fill / Hug per axis inside auto layout, min/max sizes, Figma and XD constraint
  import (FigmaImporter already reports "advanced sizing constraints may need
  review"), and CSS export (flex-grow/shrink, align-self). Touches reflow,
  importers and the semantic export contract.
- Fidelity check before building either: every option must map to something
  that survives export (CSS flex/grid sizing), or it is canvas-only behavior.

### BUG-087 — Transparent raster images cast rectangular shadows and block selection through clear pixels
- Type: bug · Priority: P1 · Area: canvas, rendering and export
- Status: implemented for the next native stability release, live verification pending.
- Canvas and PNG/PDF cast drop shadows from image alpha, including interior holes.
  Existing SVG filters already use source alpha. Alpha drop-shadow spread is
  kept in the document and applied by SVG. The inspector discloses this for
  alpha images with a nonzero spread. Opaque image casting retains box spread.
- Canvas hit tests sample a small alpha map from the existing decoded preview
  using a bounded background queue. A cold or evicted map temporarily uses the
  image bounds. Any visible alpha in a sample is selectable. The Layers panel
  still provides direct image selection, including fully transparent images.
- Verify a cutout over another layer on a real canvas, including a transparent
  hole, flipped/rotated images, cold then warm navigation, and large alpha PNGs
  with effects stacked. Confirm no new stalls or missing shadows when panning
  and zooming. Use `scripts/verify_effect_export_coverage.sh --image-alpha-only`
  for the decoded alpha and end-to-end export regression fixture.

### FEAT-103 — Image Trace into editable paths
- Type: feature · Status: scoped candidate for a separate feature release.
- Start with **Trace Image…** for an alpha cutout or a high-contrast monochrome
  bitmap. Preview threshold and detail, then create editable multi-contour
  `PathShape` layers as a separate result in one undo step. Preserve holes,
  islands, placement, rotation and flips. Reuse the existing curve-fitting and
  point-editing tools where appropriate.
- Spike thresholded alpha/luminance contour extraction. Apple Vision offers
  bounded contour detection for high-contrast inputs. Compare its output with
  binary-mask contouring on a logo, ink drawing and the owner's cutout PNGs.
  Measure node and anchor counts, missing holes, and SVG output. Keep preview
  computation cancellable and off the main thread. Start with a single color.
- Color tracing adds palette quantization, segmentation, layer ordering, and
  a larger fidelity and performance test matrix. Size it from the monochrome
  prototype and actual artwork. [Apple Vision contour detection](https://developer.apple.com/documentation/vision/vndetectcontoursrequest).

### BUG-086 — Design Language gutter covers the Code view

- Status: owner verified the fix and resizing on November 25, 2026.
- Report: Settings → Design Language → Code showed line numbers while the source
  and top controls disappeared.
- Cause and fix: AppKit can pass a dirty rectangle larger than the view. The
  ruler filled the entire rectangle, covering the source and nearby controls.
  The ruler now intersects it with its own bounds and clips its drawing.
  [Apple AppKit drawing guidance](https://developer.apple.com/videos/play/wwdc2023/10054/?time=60)
- Verification: an oversized redraw reproduced the spill in the previous code.
  The interface check tests containment and the offscreen pane shows source,
  header and footer in both appearances after resizing.

### BUG-085 — Eyedropper can leave selected layers unchanged

- Status: fixed for v2.9. On November 23, 2026, the owner confirmed the
  eyedropper changed grouped and ungrouped layers as expected.
- Report: In public v2.8, clicking a color in the loupe sometimes left a selected
  loose rectangle or text layer unchanged. Canvas and detached panels were on
  separate displays. The report used layers on the Wall of a test page.
- Confirmed in source and with a routing fixture: `i` was missing from the shared
  shortcut monitor, and a color editor's own monitor could intercept it from
  another window. The shared shortcut now targets the focused picker or canvas
  and can reach the document canvas from a detached tray. Text editing keeps the
  keystroke.
- The canvas and picker share a single system sampling session per invocation.
  The canvas applies a valid result through its undo-aware commit in the original
  document/page or source editing context. The diagnostic report distinguishes an
  empty system result, a conversion failure, a changed context, an ineligible
  selection and an applied result.
- Verification checklist: with the canvas and Layers on separate displays, select a
  loose rectangle, text, and a plain folder. Try `i` after selecting on the canvas
  and after selecting in Layers, and sample pixels on either display. Verify Undo,
  Escape, and that `i` remains typeable in a layer name or the color-code field.
- AppKit callback contract: [NSColorSampler.show(selectionHandler:)](https://developer.apple.com/documentation/appkit/nscolorsampler/show(selectionhandler:)).

### BUG-084 — Script/swash fonts look cut off in auto-sized text boxes
- Type: bug
- Priority: follow-up after v2.9, agreed November 25, 2026
- Area: text · measurement · rendering
- Status: intermittent. The owner is gathering reproduction details.
- Report: "some of the more script-y fonts seem to appear cut off even when the
  text box is auto sized."
- Verified in source: `TextContent.measuredSize` (UI/Typography.swift) sizes an
  auto box from the typographic line box (`NSAttributedString.size()`, width =
  advance width + 2). It does not measure glyph INK.
- HYPOTHESIS (not checked): script faces draw swashes outside their advance
  width and above/below ascent/descent, so ink falls outside that box, and
  something clips to the frame (canvas draw, thumbnail, or export). Before
  fixing, find WHERE the clip happens and reproduce with a named font. The fix
  is probably "don't clip text ink to the frame" or "report ink overflow
  separately", not a bigger stored box (the measuredSize comment records why
  padding the box was removed).
- Relation to FEAT-098: trimming to cap height makes the box SMALLER, so wiring
  trim will not fix this by itself and could expose it more. Do BUG-084 first.

### FEAT-098 — Make the text box trim preference do something
- Type: feature
- Priority: follow-up after v2.9 and BUG-084, agreed November 25, 2026
- Area: text · measurement · settings · export
- Status: planned — needs a short design pass before code
- Finding (November 17): `exp.pref.textBoxTrim` is read only by its own
  Settings diagram; no canvas, text or export code consults it.
- To decide first: what it trims (auto-sized text layer frames? auto-padding
  measurement around text? both), whether it is an app default or a per-layer /
  per-type-style property that round-trips (fidelity principle: an app-only
  preference cannot survive export), and the CSS mapping (`text-box-trim` /
  `text-box-edge`) with a fallback for engines without it.
- Old documents must not reflow on open.

### FEAT-097 — "Export to…" destinations for the Design Language
- Type: feature
- Priority: owner-requested November 16, 2026; follows the guide export (S7)
- Area: design language · guide · export · integrations
- Status: local Guide and token folder export owner-verified November 25.
  See the plan for the remaining destinations and research.
- Detail: one Export to… menu fed by the guide HTML and the token files:
  file/folder, CodePen (reuse `CodePenPrefillExporter`), a repo folder for
  static hosts and pull requests, token pipelines, documentation platforms,
  EXP-hosted link (FEAT-092). Every destination previews what leaves the
  machine and sends only on an explicit action.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §7a.

### FEAT-096 — Standards-complete Design Language export
- Type: feature
- Priority: planned after FEAT-090b; not a v2.9 commitment
- Area: design language · export · DTCG · CSS · SCSS
- Status: planned
- Detail: DTCG 2025.10 with every token type and the color-object form, plus a
  `resolver.json` when modes exist; CSS custom properties with mode selectors;
  SCSS variables and maps. Each export reports what it could not express.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §8.

### FEAT-095 — Design-language import adapters
- Type: feature
- Priority: planned; not a v2.9 commitment
- Area: design language · import · DTCG resolver · Figma variables
- Status: planned
- Detail: DTCG multi-file + resolver (sets/modifiers → mode sets), Figma
  variables via DTCG export with `com.figma` extensions, Tokens Studio JSON,
  Style Dictionary sources. One review sheet, stable IDs, edits kept and
  reported, unmapped data preserved, `$extensions` round-trip untouched.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §8.

### FEAT-094 — Aliases, tiers and token structure
- Type: feature
- Priority: planned; not a v2.9 commitment
- Area: design language · model · panel
- Status: planned
- Detail: create/edit aliases in EXP, nested groups, primitive/semantic/component
  tier convention with advisory lint, role (scope) editing, deprecation with a
  replacement pointer.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §6.

### FEAT-093 — Token bindings beyond spacing
- Type: feature
- Priority: planned; follows FEAT-089 acceptance
- Area: design language · inspector · model
- Status: the owner verified creating, applying and changing radius and
  border width tokens on November 25. Opacity, size and effects remain planned.
- Detail: uniform or per-corner rectangle radius, polygon and auto-padding
  radius, and stroke width. Reuse numeric linking, mode resolution and
  unlinking behavior from spacing.
  Type-style links by identity landed in S5. Survey gradient stops, run color, artboard
  background and layout grids before promising them.
- Percentage radius implemented for rectangle corners and Auto Padding
  backgrounds. Horizontal and vertical radii resolve against the shape's
  box as it resizes. CSS keeps the percentage, and SVG uses two arc radii.
  The Design Language panel selects entries on one click and applies them
  on double-click. Dimension menus offer linked and unlinked application.
  [AppKit/SwiftUI tap gesture](https://developer.apple.com/documentation/swiftui/view/ontapgesture(count:perform:))
  [CSS Backgrounds and Borders §4.1](https://www.w3.org/TR/css-backgrounds-3/#border-radius)
- Plan: `DESIGN-LANGUAGE-PLAN.md` §4.3.

### FEAT-092 — Design Language Guide share link
- Type: feature
- Priority: planned; hosted work keeps its own consent/privacy gate
- Area: design language · guide · hosted · privacy
- Status: planned — no hosted design beyond the gate list
- Detail: publish the exported guide to an unlisted EXP-hosted URL. Requires
  explicit consent naming what is uploaded, revoke/delete, expiry, no viewer
  analytics. "Live" means re-publish to the same URL.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §7; OPEN-4.

### FEAT-091 — Design Language Guide (live, exportable, copyable code)
- Type: feature
- Priority: owner-requested November 16, 2026; recommended v2.9 slices S6–S7
- Area: design language · guide · export · accessibility
- Status: Guide export, basic keyboard and VoiceOver checks, and the larger
  initial window size owner-verified November 25.
- Detail: one bundled HTML template and a Swift data builder power both the
  live reference and the self-contained export. Both include mode values,
  contrast text, library revisions, alias chains and use counts. Per-token
  copy supports CSS, SCSS, DTCG references and raw values. Whole-set downloads
  use the same identifiers and retain unsupported data for reference.
- Accessibility references: [WAI-ARIA 1.2 status](https://www.w3.org/TR/wai-aria-1.2/#status),
  [WCAG 2.1 status messages](https://www.w3.org/WAI/WCAG21/Understanding/status-messages.html),
  [WAI table header guidance](https://www.w3.org/WAI/tutorials/tables/two-headers/),
  and [WAI form labels](https://www.w3.org/WAI/tutorials/forms/labels/).
- File format references: [DTCG 2025.10 format](https://www.designtokens.org/tr/2025.10/format/)
  and [DTCG 2025.10 resolver](https://www.designtokens.org/tr/2025.10/resolver/).
- Plan: `DESIGN-LANGUAGE-PLAN.md` §7.

### FEAT-090 — Unified editable token + binding model
- Type: feature
- Priority: foundation for FEAT-088/089/091; S1 of v2.9
- Area: design language · model · bindings
- Status: FEAT-090a (model, resolver, propagation; no UI) owner-verified
  November 17, 2026, with the S1/S2 checks.
  FEAT-090b radius and border width are implemented in v2.9. Remaining token
  types are planned.
- Detail: `DLToken` (type + role, per-mode values, aliases, preserved raw),
  `DLModeSet`, `Node.tokenBindings` keyed by property path. Bound fields keep
  their resolved value (materialized), so rendering/export/older versions are
  unchanged and a missing token never breaks artwork.
- Acceptance (090a): `scripts/verify_design_tokens.sh` passes; app and
  EXPThumbnail build; existing verify scripts pass; a v2.8 document re-saves
  with no new keys when no tokens are used.
- Plan: `DESIGN-LANGUAGE-PLAN.md` §3–§4, §6 "S1 detail".

### FEAT-088 — Design Language color modes
- Type: feature
- Priority: owner-selected v2.9 focus, November 9, 2026
- Area: design language · color · model · inspector · export
- Status: Owner accepted the S4 mode controls and palette table UI on
  November 23, and the S5 color, gradient and type-style links, unlink/Undo
  and save/reopen behavior on November 25.
- Detail: Turn preserved imported color modes into usable/editable named modes
  in Design Language. Define selection scope, alias/fallback behavior, local edits,
  linked-color updates and accurate exports before implementation. App appearance
  continues to respect macOS settings independently of document color modes.
- Acceptance: modes and edits survive JSON/package save/reopen and Undo/Redo;
  linked use updates predictably, legacy artwork remains unchanged, exports
  retain supported mode information and report limits; keyboard/VoiceOver usable.
- Scope and decisions: `DESIGN-LANGUAGE-PLAN.md` §4.2 and §6. First mode set
  starts with Light and Dark. Saved solid colors share a base fallback,
  and adopted mode aliases retain their target identity when available.
  Palette export writes the selected document mode and native files retain the
  editable modes. The guide and its multi-mode export are later slices.
- Accessibility references: [SwiftUI accessibility modifiers](https://developer.apple.com/documentation/swiftui/view-accessibility),
  [APG Menu Button](https://www.w3.org/WAI/ARIA/apg/patterns/menu-button/) and
  [WCAG 2.1 SC 4.1.2](https://www.w3.org/WAI/WCAG21/Understanding/name-role-value).
  Native menu keyboard and VoiceOver behavior await the running-app check.
- November 23 review: owner verified enablement and selector placement.
  Settings now shows Base and individual mode columns and editable defaults
  for board background and text. Swatch values and inheritance are in visible
  text and accessibility values [WCAG 2.1 SC 1.4.1](https://www.w3.org/WAI/WCAG21/Understanding/use-of-color.html).
  The owner checked the layout in-app. VoiceOver remains to be checked.
- Palette table uses the native [SwiftUI Table](https://developer.apple.com/documentation/swiftui/table)
  and [TableColumnCustomization](https://developer.apple.com/documentation/swiftui/tablecolumncustomization)
  for scrolling, sorting and persistent column arrangement. Verify keyboard
  and [VoiceOver table navigation](https://support.apple.com/guide/voiceover/mchlp2723/mac)
  in the running editor.

### FEAT-089 — Named spacing tokens with live layout bindings
- Type: feature
- Priority: owner-selected v2.9 focus, November 9, 2026
- Area: design language · spacing · auto layout · margin/padding · model
- Status: S2 and S3 owner-verified. Owner confirmed fluid gap reflow when
  resizing an artboard on November 23.
- Detail: Create/edit named spacing values and add an optional named-token
  selector beside existing numeric fields. First surfaces: fixed automatic
  spacing/gap and supported element margin/padding controls. Selecting a token
  shows its resolved number and links that property. A DL token change updates
  every linked use and reflows layout. Committing a different number severs only
  that property's link and returns the selector to None/default. Ordinary numeric
  entry keeps its existing behavior; other surfaces follow after a bounded survey.
- Acceptance: stable identity survives rename/save/reopen; token edits propagate
  everywhere linked; manual edits detach locally; cancelled/unchanged drafts do
  not detach. Clear-link retains the resolved number. Undo/Redo restores value,
  relationship and layout coherently. Unsupported units/expressions and missing/
  deleted tokens have explicit safe behavior. Verify per-side margin/padding,
  nested/component/page uses, both document formats, legacy export and AT.
- Example: Medium=16 links a gap and padding. Medium→20 updates both; typing 18
  into the gap detaches it; Medium→24 then updates padding only, leaving gap=18.
- Interaction brief: `DESIGN-LANGUAGE-v2.9.md`; dropdown is a proposed affordance,
  with final presentation still to design.

### FEAT-082 — Library tokens in the Design Language
- Type: feature
- Priority: owner-selected v2.8 native slice 1, October 22, 2026
- Area: design language · import/export · model
- Status: done — built October 23; owner accepts all token and saved-color/gradient editing checks November 9 (`TESTING-v2.8-RELEASE.md`)
- Detail: Import DTCG tokens with stable ID/path, type, alias, light/dark modes and
  origin revision; show and export source token names; bind layers by token ID.
  Unsupported tokens preserved and marked read-only, never flattened. Free.
- Acceptance: Start token set survives import → save → reopen with IDs, aliases
  and modes; unsupported values untouched; older-version save risk decided.

### FEAT-083 — Web components import as EXP components
- Type: feature
- Priority: owner-selected v2.8 native slice 2
- Area: components · import · model · inspector
- Status: planned follow-up after the v2.8 stability release; FEAT-082 accepted November 9
- Detail: Custom Elements Manifest elements become `ComponentSource`s with a
  contract (typed props, variants, slots, parts, CSS custom properties; events
  read-only). EXP auto-detects sources and renders previews itself from the
  library's built files; library needs no changes. Settings saved in `.expsync/`.
  Variants/states map to named states. Honest "static representation" label. Free.
- Acceptance: Start disclosure/card/callout import with all variants; instance
  variant switching; save/reopen keeps contracts/bindings; ARIA verified per spec.

### FEAT-084 — Changeset export to code
- Type: feature
- Priority: owner-selected v2.8 native slice 3
- Area: export · code bridge
- Status: planned; Start-side apply tracked in Start Workbench roadmap §7
- Detail: Diff against import baseline limited to the declared editable vocabulary;
  JSON changeset with target ID, expected old value/hash, proposed value. Out-of-
  vocabulary edits listed as developer tasks. Free conflict detection refuses stale
  targets; resolution UI is Pro.
- Acceptance: edit → changeset → Start apply → WP frontend/editor/guide → re-import
  shows no repeated changes.

### FEAT-085 — Refresh from library revision
- Type: feature
- Priority: owner-selected v2.8 native slice 4
- Area: import · code bridge
- Status: planned
- Detail: Re-import a newer library revision; keep local design edits; explicit
  decisions for deleted/changed IDs using baseline/current/proposed. Free.

### FEAT-086 — Pro collaboration layer for components and tokens
- Type: feature
- Priority: candidate — owner vision October 22, 2026; not v2.8
- Area: Pro · collaboration · accounts
- Status: planned research; depends on Pro offer gate, FEAT-080 and backend choice
- Detail: Changeset history with messages, branches, PRs, review/approve/merge,
  merge-conflict resolution, rollback, audit. Roles: viewer, contributor, reviewer,
  maintainer, admin. v2.8 changeset format must carry over unchanged.
- Owner direction 2026-10-24: grow the fixture comparison page (live side-by-side
  versions + source diff) into an all-in-one component library + governance site
  with a public view and role-based views.

### FEAT-087 — Storybook args/argTypes component adapter
- Type: feature
- Priority: owner-selected v2.8 follow-on, after FEAT-085
- Area: import · Storybook · components
- Status: planned
- Detail: Read props/variants from a static Storybook build's args/argTypes so
  libraries without a Custom Elements Manifest (React/Vue/Svelte) import as
  components through the same contract and `.expsync/` mapping.

### FEAT-076 — Matching rotatable ellipse controls for radial and Mesh gradients
- Type: feature
- Priority: P2 — owner request October 19, 2026, next v2.7 slice
- Area: color · canvas · inspector · model · export
- Status: done — owner resolves latest radial/Mesh handle updates October 19, 2026
- Detail: Independent X/Y radii and angle, matching center/axis handles for radial
  fill and each Mesh point. Primary radius can turn around the center; secondary
  axis narrows/widens the ellipse. Stop/color selection stays active in the palette.
- Acceptance: exact numeric alternatives, single-gesture Undo/save/reopen, legacy
  rendering, native/PDF/SVG/browser/own-import parity, shared target and AT checks.
  `GRADIENT-ELLIPSES-v2.7.md` records implementation seams and verification plan.
  Matching handles and exact percentage/angle fields now share the physical ellipse
  transform across native/PDF/SVG/HTML; legacy defaults and bounded own-import survive.
  Full math/render, native drag/Undo/save/reopen, appearance/interface/Handoff and
  app/thumbnail checks pass locally; owner accepts latest handle interactions.
  Full AT/source-library/export/display matrix remains a release gate.
  Standards/naming citations and measured error/automation limits are in that document.

### FEAT-075 — Per-fill pattern scale
- Type: feature
- Priority: P2 — owner-requested v2.7 polish October 19, 2026
- Area: model · color · canvas · inspector · export
- Status: done — owner verifies seamless repeats, per-fill scaling and real-artwork SVG export October 19, 2026
- Detail: Each pattern reference stores its own default-100% scale. Picker slider
  1–400%, exact field 1–10,000%; Object/context Pattern Scale dialog validates a
  single unlocked shape. Shared tile/anchor and other uses stay unchanged. Slider
  drag uses a grouped paint Undo; appearance/native codec/design-language remaps
  preserve scale. Standard SVG variants retain independent scales and precise
  lattice fractions; PNG/PDF/thumbnail use the shared resolver.
- Evidence/acceptance: `PATTERN-POLISH-v2.7.md`; native exact edit/Undo and accessible
  slider Increment, 16 SVG/PNG/PDF/re-import combinations, codec/defaults and two-fill
  source sharing pass. Owner drag/multi-display/real-artwork and full AT remain.
- Naming: descriptive native slider/percentage field follows Apple's labels/value
  API: https://developer.apple.com/documentation/swiftui/accessibility-fundamentals .
  No ARIA host changes; full VoiceOver interaction is not claimed.

- Owner acceptance October 19: “Yes, all three work” in response to the
  explicit seamless repeats/per-fill scaling/SVG browser or Quick Look check.
  Full accessibility/source-library combinations remain release gates.

### FEAT-074 — Editable polygon corner radius
- Type: feature
- Priority: P2 — owner-requested v2.7 polish, 2026-10-19
- Area: model · canvas · inspector · export
- Status: done — owner accepts corner-radius behavior October 19, 2026;
  wider release matrix remains open
- Repro/Detail: Add a radius beside polygon side count without converting the shape
  to a path. Shared circular fillets clamp before adjacent corners overlap; zero
  and old files stay sharp. Native appearance, path conversion, silhouettes and
  exports carry the outline. Inspector/Object/context routes share one Canvas action.
- Acceptance: Owner checks numeric edits/Undo, side count, resize, save/reopen,
  conversion and exports on real artwork; full AT/component/library matrix remains.
- Evidence: `POLYGON-ROUNDING-v2.7.md`; unsigned app/thumbnail, codec/geometry,
  appearance, pixel/export, semantic and isolated native UI checks pass.
- Naming: Descriptive field/dialog label follows Apple accessibilityLabel:
  https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)-1d7jv .
  ARIA mappings unchanged; full VoiceOver interaction is not claimed.

### FEAT-073 — Color Matrix sliders and image duotone
- Type: feature
- Priority: P1 — selected for v2.7 on 2026-10-18
- Area: color · effects · inspector · canvas · export · import
- Status: done — native effect/duotone/all twenty controls, bounded raster
  and SVG export/import implemented and owner-accepted October 18:
  “that works well, and all exports looked good as well.” Full release AT/display
  and stress verification remain separate gates.
- Owner request: add the SVG color-matrix effect, including sliders, to make
  duotone images and provide another visual feature to demonstrate at launch.
- Slice: friendly shadow/highlight colors and strength; Advanced exposes all
  twenty 4×5 coefficients with sliders plus exact keyboard-editable values and
  identity reset. Default duotone preserves source transparency. Coefficient
  values outside convenient slider ranges must survive import/save/reopen.
- Technical contract: finite matrix coefficients, explicit working color space,
  non-premultiplied channel math and correct output premultiplication. Preserve
  imported sRGB/linearRGB semantics or report unsupported combinations. Native
  canvas/PNG/PDF and exported SVG must agree. Existing effect grouping/order is
  not a general filter graph; define supported ordering before integration.
- Import scope: standalone/unbranched supported `feColorMatrix` chains first,
  including images. Other graphs retain explicit import reporting. No claim
  of general component transfer, displacement or all CSS filter functions.
- UI/commands: existing Effects Add/menu/context routes; contextual validation,
  labeled coefficient controls, numeric alternatives to dragging, one Undo per
  gesture, no default-width panel overflow. Shared targets/thumbnail/export,
  component states and appearance copy/paste require regression checks.
- Implementation and owner checks: `COLOR-MATRIX-VERIFICATION-v2.7.md`.
  Optional fields preserve old encodings; matrix runs after older effect kinds,
  before opacity/blend/transform. Preview/export and aggregate capture budgets
  are explicit; complex/rotated SVG graphs remain reported rather than guessed.
- Native accessible naming checked against Apple accessibilityLabel and Slider
  API/installed SDK: https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)-1d7jv .
  Full input/output-channel labels use native control roles; actual VoiceOver/FKA
  and the real-document/display/stress matrix remain unverified.
- Plan, dated sequence and release acceptance: `VISUAL-FEATURES-v2.7.md`.
- Sources reviewed 2026-10-18: W3C Filter Effects §9.6 and §10
  https://www.w3.org/TR/filter-effects-1/#feColorMatrixElement ; Apple CIColorMatrix
  https://developer.apple.com/documentation/coreimage/cicolormatrix . Source
  candidate, not proof of Core Image/SVG numerical parity or accessibility.

### FEAT-072 — Markdown heading levels and links in artboard notes
- Type: feature
- Priority: P2
- Area: notes · type · accessibility
- Status: done — owner accepts notes and BUG-073/074 repairs October 18, 2026;
  full physical AT/display release matrix remains separate
- Owner scope 2026-10-18: expand the existing small Markdown subset with headings
  and links. This is separate from BUG-017's structured HTML export contract.
- Implementation: `#` through `######` headings; basic `[label](URL)` web/mail
  links with native link attributes and underlining. Syntax stays visible/editable.
  No image loading or custom/file URL activation. Code samples stay inert.
  Existing heading/bullet/checklist actions replace heading markers without
  stacking them. Native text view extracted into `UI/NotesTextView.swift` so
  the production editor can be exercised directly without desktop automation.
- Acceptance: headings/links style without changing saved notes, existing emphasis
  and list editing work, links activate only through native interaction; review
  save/reopen/undo and actual VoiceOver/keyboard behavior in the app.
- Evidence and exact supported subset: `NOTES-FORMATTING-v2.7.md`.
- Sources checked: CommonMark ATX headings and links
  https://spec.commonmark.org/0.31.2/#atx-headings ; Apple native link API
  https://developer.apple.com/documentation/appkit/nstextview/clicked(onlink:at:)
  and `NSAttributedString.Key.link`; native descriptions guidance
  https://developer.apple.com/design/human-interface-guidelines/voiceover .
  Link distinction/purpose references:
  https://www.w3.org/WAI/WCAG21/Understanding/use-of-color.html and
  https://www.w3.org/WAI/WCAG21/Understanding/link-purpose-in-context.html .
  No exported ARIA/HTML semantics change; no claim of complete Markdown, contrast
  conformance or physical screen-reader acceptance.

### FEAT-071 — First-pattern creation and editable pattern/component bounds
- Type: feature
- Priority: P1
- Area: color · model · canvas · inspector
- Status: done — owner-verified 2026-10-17 ("all of those passed. works well.")
- Owner scope 2026-10-17: author the first pattern without SVG import; set exact
  pattern tile/component source dimensions and hug artwork; live tiling behind editor.
- Implementation: New Pattern in empty/nonempty paint picker and Patterns panel,
  plus Object/context command. Blank 100×100 tile opens immediately; creation from
  a paint picker applies it to that paint. Editors expose W/H, component X/Y and
  Fit to Artwork; pattern bounds handles resize the repeat without stretching art.
  Imported viewBox scaling, anchoring, transforms and hidden content are preserved.
- Components: manual bounds persist and override managed-root hugging; existing
  files decode with the original automatic behavior. Follow layout bounds restores
  managed-root behavior when available. Fit uses the currently edited state.
- Fit definition: existing selection geometry, including strokes, rotation and
  masks; hidden descendants/empty unpainted groups do not enlarge the fit. Managed
  container frames follow existing layout conventions. Soft shadows/effects are
  excluded, matching the inspector's geometry dimensions.
- Acceptance: first-tile creation, fill-editor reopening, numeric dimensions,
  handles, live repeat update, undo/redo and save/reopen on real imported patterns;
  component fixed bounds survive resolution/save while old auto-layout behavior stays.
- Accessibility: explicit native control names/hints; standard buttons/text fields,
  horizontal reflow for large type. Apple guidance rechecked for meaningful names:
  https://developer.apple.com/design/human-interface-guidelines/voiceover.
  Real VoiceOver traversal/full appearance matrix remain separate gates.
- Verification: `SOURCE-BOUNDS-VERIFICATION.md`; command parity is in the same change.

### FEAT-070 — Independent interface accessibility preferences and universal names
- Type: feature
- Priority: P1
- Area: accessibility · chrome · settings
- Status: implemented and locally verified; owner accepts first visual direction; full AT acceptance pending
- Owner scope 2026-10-17: universal missing labels/hints; independent larger text,
  larger click areas and visible guidance; follow public macOS preferences where
  possible and detect VoiceOver without imposing the same visual layout on everyone.
- Implementation: Settings → Accessibility; System/Compact/Standard/Large/Extra
  Large type choices; larger shared targets; explicit Panel help text (Automatic
  with VoiceOver / Show / Hide) for extra Properties explanations. Text size appears
  only here. General contains Drawing toolbar labels (Automatic with VoiceOver /
  Icons only / Icons and text). The vague Follow guidance choice is removed;
  legacy combined choices migrate to equivalent independent toolbar choices.
  Inactive panel headings no longer change with Properties help. Compact type is
  text size, while Hide suppresses optional panel notes; warnings/names/hints remain.
  Explicit presentation choices override automatic reader-based guidance. Existing
  preference keys migrate without reset; status stays local and is not persisted.
  `EXPType` fonts are observable/scalable, numeric fields widen, panel headings and
  tool strips scroll, layer rows can wrap. Public AppKit system-font/VoiceOver APIs;
  no protected preference reads or permission grant needed.
- Universal semantics: MainWindow numeric fields now have nonempty descriptive
  titles, grid hints, named polygon stepping and layer/group disclosure, Settings
  picker names; redundant Components illustration hidden. Default visuals remain
  compact unless the system signal or an explicit choice selects guidance.
- Local evidence: three focused native UI checks pass (actual expanded-field
  pointer/editing behavior, Settings live update, grid names/decorative icon), plus
  real-UserDefaults policy/precedence/persistence and two VoiceOver matcher tests.
  Combined native run has five passing workflows and 23 retained audit observations;
  AX focus is skipped for the new runner, strict reader traversal fails. Named
  Inspector/color fields/pickers have a compile/source pass; selected-object and
  color-popover AT remain pending. Tool-shortcut hints no longer get overwritten
  by an empty string. Receipts: `output/a11y/interface-final-20261017/` and
  `output/a11y/2026-10-17T14-25-39-868Z/`.
- Toolbar refinement evidence: three native checks pass, including live label-mode
  switching and icons only with Always show plus larger targets; production policy
  checks/build pass. Receipt: `output/a11y/toolbar-labels-20261017/native/results.xcresult`.
  Rechecked Apple VoiceOver guidance below; hidden visual labels retain alternative names.
- Acceptance: preserve documents/exports, standard size and existing explicit
  preferences; actual enlarged field padding focuses without replacing caller
  FocusState or disrupting text selection; Settings changes apply live. VoiceOver
  does not automatically choose larger text/targets. Test automatic/explicit policy
  combinations, persisted reload and names through real native controls.
- Remaining: full 1x/2x/light/dark/small-window/selected-object/floating/source-editor
  visual and real-reader matrix; individual legacy controls, remaining contrast/menu
  findings and broader persistent helper coverage. This is not blanket AT closure.
- Sources: https://developer.apple.com/design/human-interface-guidelines/voiceover,
  https://developer.apple.com/documentation/appkit/nsworkspace/isvoiceoverenabled,
  https://developer.apple.com/documentation/appkit/nsfont/textstyle,
  https://www.w3.org/WAI/WCAG21/Understanding/labels-or-instructions.html,
  https://www.w3.org/WAI/WCAG21/Understanding/non-text-content.html.
  Scope and evidence: `ACCESSIBILITY-VERIFICATION.md` → FEAT-070.

### FEAT-069 — Optional free member hub before paid subscriptions
- Type: feature
- Priority: P1
- Area: accounts · community · support
- October 20 native entry point: Settings → General → EXP account offers
  one “Account…” link in the default browser, with “Manage your account, or sign
  in/create a free account in your browser.” Owner-approved consolidation
  supersedes the initial separate manage/register links. Explains
  private profile, email preferences and beta/feedback choices, optional use,
  account-free editing/export, and website-only preferences/no settings or file
  sync. No native session, account data or future community/template/sharing
  functionality is implied. Public routes return HTTP 200; read-only account
  status returns `ok: true`, `registrationOpen: true`, `user: null` on October 20.
  Apple native Link titles/hints checked before implementation:
  https://developer.apple.com/documentation/swiftui/link and
  https://developer.apple.com/documentation/swiftui/view/accessibilityhint(_:).
  These are SwiftUI links with descriptive visible titles and browser-action
  hints; no HTML/ARIA change or full new AT verification is claimed.
- Follow-up direction accepted October 20: optional native connection can later
  show the verified account name, Manage account and Disconnect from this Mac;
  disconnected state offers sign-in/create-account. This needs the separately
  scoped system-browser authentication/callback/PKCE/Keychain flow, including
  session expiry/revocation and disconnect verification. Browser login is not
  silently inferred. Native authentication remains unimplemented and outside
  the current v2.7 packaging slice; no template/sharing/cloud sync claim follows.
- Status: account, beta/Pro, community, news and private tickets locally verified
  2026-10-17; hosted operator/privacy/retention and owner acceptance remain open
- Owner scope 2026-10-16: profile, preferences, feedback/beta participation, Pro
  interest, community profile, news/updates, opening/responding to private tickets,
  a future Discord link and optional support-the-developer page. Forums later.
- Sequence: privacy/hosting → established auth + profile/preferences → community/
  news → private ticket workflow. Full target and conditional dates in
  `launch/ACCOUNTS-AND-PRIVACY-v2.7.md`; website hub can roll out independently of
  the native v2.7 release. Better Auth 1.7.10 now implements optional email-code
  accounts/private profile/larger web-account text and session/deletion lifecycle
  locally. Private beta participation/separate invitation permission and retry-safe
  feedback/history/deletion are now locally verified too. Community draft/preview,
  explicit snapshot publication/unpublish, private reports and operator-hold boundary
  are local; hosted public rollout/moderation remains open. News/private tickets
  now have a local foundation too; hosted operator/retention gates remain. No invitation
  sender is implemented. Existing Pro connection is
  now local: email capability + verified-account proof, live source state,
  withdrawal/disconnect; no automatic email matching or permission migration.
- Boundaries: local editor/exports/download remain account-free; public profiles
  opt in, email/tickets private; account identity, email purpose and entitlement
  stay separate. List confirmation does not create an account. Discord begins as
  a real owner-configured external link; no bot/SSO or invite fabricated.
- Acceptance: verified sign-in/logout/recovery/deletion; per-user and staff access
  isolation; explicit profile publication/unpublish; consent provenance; ticket
  ownership/replies; keyboard/VoiceOver + hosted lifecycle proof. Use an established
  auth library; Better Auth 1.7.10 is pinned with reviewed migration 003.
- Local evidence: 25 account checks on real isolated PostgreSQL, including atomic
  code redemption, consent, limits/delivery failure, cross-user denial, revocation
  and recent-auth deletion. Browser + build receipts in the handoff. No hosted
  auth/mail proof or formal VoiceOver/FKA acceptance. Native app is unchanged.
- Beta continuation evidence: 35 total account service checks (10 additions),
  concurrent receipt dedup/cap enforcement, quota-independent withdrawal/deletion,
  paused enrollment, private ownership, storage failure/retry and deletion cascade.
  Four browser/keyboard variants; combined web suite 93 passes and 56 incomplete
  scans for shared-site contrast review. Migration 005, limits, data/permission
  boundaries and exact receipts in `launch/ACCOUNTS-AND-PRIVACY-v2.7.md`.
- Pro continuation: 45 total account checks, using separate real databases;
  malformed/foreign/pending/withdrawn proof refusal, source unchanged by linking,
  source deletion/replacement/outage, paused linking, idempotent withdrawal,
  disconnect and account-deletion isolation. Combined browser suite 109 passes;
  68 incomplete shared-site contrast scans still need review. Neon setup and
  environment reference prepared; no provisioning/hosted claims.
- Community continuation: 55 account checks, including exact public projection,
  saved-revision consent, private draft/public snapshot isolation, handle lifecycle,
  per-version report dedup/evidence, quota-independent unpublish, moderation holds,
  source errors and deletion cascades. Contract/setup/remaining moderation and
  hosted gates: `launch/COMMUNITY-PROFILES-v2.7.md`. Public flag defaults off.
  Owner separately accepts actual hosted email-code account creation/sign-in;
  remaining hosted lifecycle/retention/AT acceptance is open.
- News/ticket continuation: 71 account checks including a real restricted-runtime
  service journey with SELECT-only staff grants, permission isolation/withdrawal,
  author/staff denial and revocation, retry/concurrent revision protection, quotas/
  caps, pagination, plain text, deletion/anonymization and atomic storage failure.
  Public `/news` uses curated shipped copy, never internal progress entries. Private
  support inbox has operator-only staff grants and audited thread access. New-write
  flags default off; no attachments, ticket email alerts or news sender. Migration
  008/grants/setup and evidence: `launch/NEWS-AND-TICKETS-v2.7.md`.
- Ticket-mail/retention continuation: transactional event/recipient queue, brief
  content-free service notices, independent member opt-out, current-recipient/grant
  checks and bounded idempotent retries. Additive migration 009 and a restricted
  private job role/command; versioned read-only cleanup preview, guarded batches
  preserving open tickets/active accounts/unresolved reports. Proposed periods,
  source/test evidence and hosted setup in
  `launch/TICKET-NOTIFICATIONS-AND-RETENTION-v2.7.md`. Both features remain disabled
  in production; actual scheduling/delivery/retention/restore-erasure and AT are
  separate gates. A new focus assertion caught the temporary native-disabled
  checkbox losing focus in Chromium; retained-focus disabled semantics/activation
  guards replace it. Sources verified before that fix:
  https://www.w3.org/TR/wai-aria-1.2/#aria-disabled,
  https://www.w3.org/TR/html-aria/#el-input-checkbox,
  https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/#kbd_disabled_controls,
  https://www.w3.org/TR/WCAG21/#focus-order.
- October 18 photo/header continuation: private cropped photo upload/removal,
  circular account disclosure, shared in-memory session/cross-tab sign-out and
  `/accounts` explanation implemented. Download stays available; settings sync/
  Discord are future possibilities. The header intentionally adds one optional
  account GET to public React pages; public content remains usable during outage.
  Service suite: 153 passes total, including 101 account/job cases. Browser/build:
  201 passes, zero failures/blocked; 128 incomplete scans / 86 distinct rule-target
  contrast findings remain. Safari retry-focus race fixed by waiting for enabled
  controls to render. Historical failed runs are retained. Handoff:
  `launch/ACCOUNT-PHOTOS-AND-MENU-v2.7.md`. Before semantics/naming edits, verified
  https://www.w3.org/WAI/ARIA/apg/patterns/disclosure/examples/disclosure-navigation/,
  https://www.w3.org/TR/html-aria/,
  https://www.w3.org/TR/wai-aria-1.2/#aria-expanded,
  https://www.w3.org/TR/wai-aria-1.2/#aria-controls,
  https://www.w3.org/TR/WCAG21/#focus-order and
  https://www.w3.org/WAI/WCAG21/Understanding/label-in-name.html.
  Ordinary disclosure links/buttons are used rather than menu/menuitem roles;
  initials are included in the accessible name. Physical VoiceOver/FKA remains open.
- October 18 hosted job continuation: Neon migration 009/app grants applied;
  zero queued jobs verified. Owner chooses GitHub Actions; dedicated main-only
  environment and false repository flags prepared. Local protected Vercel POST
  endpoint/HTTP client and pinned workflow pass integration checks/Actionlint.
  GitHub gets only a narrow token; DB/Resend stay in Vercel. Job-role credentials,
  hosted preview/dispatch, policy approval and actual mail/deletion remain pending.
  Exact activation/rollback: `launch/TICKET-NOTIFICATIONS-AND-RETENTION-v2.7.md`.
- Subsequent owner-approved hosted setup: `cb38edc` production READY and protected
  endpoint returns 401 anonymously. Created SQL job role with NOLOGIN and exact
  restricted grants; catalog denies admin privileges/session token/ticket text/
  staff writes. Owner-only credential wizard prepared and syntax/static checked;
  no interactive run, new credentials, hosted preview or enablement inferred.
  Current handoff/receipts are in the same job document. Recheck role after password
  setup before read-only preview. Neon role/reset behavior checked against
  https://neon.com/docs/manage/roles (SQL identity preserved; no Add role).
- October 18 credential/preview completion: owner completes the private wizard
  and corrects the saved URL after the first preview fails at the TLS URL guard.
  Production deployment `dpl_4H9JfDZQRLT2cTL1gTdrfqPuPjXn` READY at `72f7a4e`;
  real GitHub preview run `39117511031` succeeds (HTTP 200, 12 zero cleanup counts,
  queue empty). Fresh Neon connection identity is `exp_account_jobs`; post-password
  restricted attributes/grants preserved. Readiness true; scheduled mail/retention
  switches false and their steps skipped. No send/delete operation invoked.
  Next: approved recipients/operating review and controlled ticket/inbox journey;
  retention policy/restore-erasure and physical AT remain open. Earlier setup
  statements above are historical; current receipt is in the job handoff.
- October 18 final local rehearsal: standard account verification now includes
  `tests/account-ticket-journey.test.mjs`, joining actual email-code auth/cookies,
  app/worker restrictions, ticket/reply/queue, HTTP CLI and loopback provider
  capture. Checks foreign-session denial, opt-out/no replay, revoked staff,
  duplicate suppression, local erasure/sign-out and denied privileged queries.
  Fresh full service suite: 154 cases pass plus native/wire checks; no production
  behavior/configuration or real deliveries changed. Hosted acceptance and pause
  procedure: `launch/TICKET-INBOX-ACCEPTANCE-v2.7.md`. Owner pushes next.
- October 18 controlled hosted inbox acceptance: actual author/support round trip,
  owner-confirmed secondary inbox delivery, Gmail support INBOX/authentication/
  minimal-content proof, no duplicate acceptance, signed-out/member support denial,
  opt-out/no replay and closed-thread reload pass. Three notices accepted total;
  owner confirms exactly two secondary reply messages, none for the opted-out
  event. Final closed/revision 5, five events, zero pending, one preserved support
  grant. Production test write/mail flags restored false and deployment READY;
  GitHub automatic mail/retention remain off. Temporary private session signed out
  and closed; owner support session preserved. Exact source/run links/receipts and
  remaining hosted erasure/revocation/recovery/AT gates in the same acceptance
  document. No application source change, public rollout, deletion or push.
- Accessibility sources checked before initial form/naming changes:
  https://www.w3.org/WAI/tutorials/forms/labels/ (explicit native labels),
  https://www.w3.org/TR/wai-aria-1.2/#status (polite status announcements),
  https://www.w3.org/TR/wai-aria-1.2/#aria-current (current page),
  https://www.w3.org/WAI/tutorials/forms/grouping/ (fieldset/legend),
  https://www.w3.org/TR/html-aria/#el-details (native disclosure),
  https://www.w3.org/WAI/WCAG21/Understanding/focus-order.html (focus after steps).
  Native fieldset/legend, radio/checkbox, buttons and details are preserved.
  Rechecked these native label/group/status/disclosure semantics before beta UI
  changes, plus https://www.w3.org/TR/html-aria/#el-input-checkbox and
  https://www.w3.org/WAI/WCAG21/Understanding/status-messages.html (2026-10-17).
  Reader usability and incomplete shared-site contrast scans remain unverified.
  News/ticket semantics/focus rechecked October 17 against the same native
  label/group/status/HTML sources, https://www.w3.org/TR/WCAG21/#focus-order and
  https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/.
- Sources: OWASP authentication; Better Auth database/email OTP; RFC 8252 for later
  native sign-in. Exact links and research-versus-execution boundary in the handoff.

### FEAT-068 — Three independent appearance copy/paste commands
- Type: feature
- Priority: P2
- Area: canvas · layers · keyboard · convenience
- Status: done — owner-verified 2026-10-01
- Owner acceptance: “excellent. all work great to me.” Shared gate closed;
  owner explicitly requests this bundle in the v2.6 release.
- Owner-authorized scope: ⇧⌘C/V keeps effects, opacity and blending; ⌥⌘C/V copies
  fill/gradients/patterns, stroke and corners without effects; ⌥⇧⌘C/V combines both.
  Each mode retains its own session clipboard. All six commands appear in Edit,
  canvas and Layers context menus, with compatible-target/clipboard validation.
- Implementation: shared model payload and one-pass batch application, recursive
  ordinary folders, auto-padding background without layout changes, fresh effect
  IDs and one Undo step. Unsupported text paints are not flattened; images and
  instances receive effects only; hidden/locked branches are protected.
- Verification: model checks including 800 icons and persistence; native keyboard
  pairs, independent effects clipboard, channel preservation, rendering and Undo;
  Debug app/thumbnail build pass. Owner checks and boundaries in
  `CONVENIENCE-UPDATE-2026-10-01.md`. One gate with PERF-005/FEAT-034/FEAT-019.

### FEAT-067 — Unite selected folders, including nested vector folders
- Type: feature
- Priority: P2
- Area: canvas · inspector · model
- Status: done — owner-verified 2026-10-01
- Repro/Detail: Owner wants to select a folder and Unite all its shapes, including
  nested folders, without manually selecting every leaf.
- Implementation: shared eligibility and operation code expands selected folders
  in paint order, deduplicates selected descendants, bakes nested rotations/flips,
  and creates an ordinary editable path. Same-parent operands keep that parent
  and the frontmost consumed slot. The selected frontmost root supplies identity
  and metadata; its frontmost vector supplies appearance. Removed child IDs have
  anchored connections cleaned through the existing commit route.
- Boundaries: at least two closed vector leaves; folders containing text, images,
  instances, open paths, hidden/locked layers, masks, or folder backgrounds,
  enabled effects, opacity or blend changes are rejected as a whole. Mixed-parent
  selection keeps Pathfinder's existing promotion to the current scope root.
  Subtract/Intersect/Exclude still require directly selected shapes.
- Verification: nested transform/flip parity, redundant descendant selection,
  unselected sibling preservation, consumed IDs, mixed-content rejection and
  persistence pass in `scripts/verify_vector_shape_editing.sh`. Disposable native
  app confirms folder → one path, selection and one-step Undo/Redo; a folder with
  text has Unite disabled and remains intact. Debug build passes.
- Acceptance: owner rebuilds, selects a nested vector folder in an everyday doc,
  presses Unite, edits the result, then Undo/Redo; verifies the result's location,
  stacking and chosen appearance. Rejection must never discard mixed content.
- Owner acceptance 2026-10-01: “spectacular. that works perfectly. exactly how
  i want. check that all off as verified.” Shared Knife/Unite gate is cleared;
  no separate formal assistive-technology audit is inferred from this acceptance.
- Evidence and closed owner gate: `VECTOR-EDITING-2026-10-01.md`.

### FEAT-066 — Freehand Knife, masks/images and editable straight-line preview
- Type: feature
- Priority: P2
- Area: canvas · inspector · model
- Status: done — owner-verified 2026-10-01
- Repro/Detail: Owner amended the original straight-line Knife: follow the actual
  drawn stroke without smoothing; select/cut artwork directly; include mask
  shapes and raster images; choose target types and layer/group scope. Numeric
  Cut with Line needed Up/Down stepping and a movable/rotatable canvas preview.
- Implementation: K click-selects eligible artwork and cuts under the sampled
  stroke on mouse-up. Independent Shapes/Lines/Paths/Images toggles and Top layer /
  All within group / All layers/groups scope live in Properties. Group scope
  includes nested folders within the frontmost hit's outer folder. Open lines and
  single-contour open paths split at crossings with exact cubic handles. Mask
  targets remain atomic; clip selection promotes to the masked container.
  Image/mask pieces use ordinary editable mask groups with original content/pixels
  retained. Visual and painted bounds clip hidden content from handles/dimensions.
  Cut with Line previews its selected-layer cutting axis, supports center/body
  movement and end-handle rotation, Shift snapping, numeric Up/Down stepping
  (Shift ×10 / Option ×0.1), canvas arrows, Cut/Return and Cancel/Escape. Session
  preview changes do not mutate artwork until Cut. Trial icon is contact.sensor.
- Boundaries: open strokes through closed shapes must begin/end outside the local
  shape bounding box; no invented interior extensions. Exact closed loops are
  supported without automatic closure. Text/instances and multi-contour open
  paths are unsupported. Hidden/locked artwork is protected; a locked descendant
  protects a mask. Images default off and retain full pixels per piece, which can
  grow saved files. Vector gradients/patterns fit new bounds and strokes follow
  new edges. Ordinary folders are not expanded by the selected straight command.
- Verification: initial mask and painted-bounds regressions fail before their
  fixes and pass afterward. Model suite covers sampled bends/loops, analytic open
  cubics/lines, masks/images/pixel transforms, types/scopes/protection, nested
  transforms, curves/holes/no-ops/styles/IDs, recursive Unite and persistence.
  Native builds verify selection, stepping/live preview, move/rotate handles,
  Cancel/Cut, raster/mask cuts, independent pixels, clipped bounds, image Undo/Redo
  and nested-group scope. Debug build, canvas pages and node-tree parity pass.
- Accessibility: native labels/checkboxes/picker and keyboard route follow
  [Apple's accessibilityLabel guidance](https://developer.apple.com/documentation/appkit/nsaccessibility-c.protocol/accessibilitylabel)
  and [Apple's keyboard guidance](https://developer.apple.com/design/human-interface-guidelines/keyboards/).
  AX labels and field stepping observed; full VoiceOver/Full Keyboard Access
  remains unverified. No ARIA/export-role contract is intentionally changed.
- Acceptance: owner rebuilds and tries actual bent strokes, every type/scope,
  masks/images, independent movement, point editing, preview/stepping/cancel,
  Undo/Redo, save/reopen and expected per-piece vector paint behavior. Decide
  whether contact.sensor is the preferred icon. Shared FEAT-067 gate cleared by
  the owner acceptance below.
- Owner acceptance 2026-10-01: “spectacular. that works perfectly. exactly how
  i want. check that all off as verified.” Shared Knife/Unite gate is cleared;
  no separate formal assistive-technology audit is inferred from this acceptance.
- Evidence and closed owner gate: `VECTOR-EDITING-2026-10-01.md`.

### FEAT-065 — Patterns become a first-class paint: swatch preview, any-shape fills, convert-to-pattern, design language, Patterns panel
- Type: feature (umbrella — five owner requests that share one dependency)
- Priority: P2
- Area: paint · inspector · chrome · design language
- Status: **done — owner verified 2026-09-22** (Wave 1 gate cleared
  together with the rest of the pattern system)
- **Owner sequencing decision 2026-09-03: FEAT-062 Stage D (SVG export of
  `<pattern>`) lands FIRST, then this.** Recorded because it is the right call and
  not the obvious one — the round trip is the reason patterns were modelled as
  document-level sources at all, and finishing it before widening authoring keeps
  every new way of MAKING a pattern exporting correctly from day one instead of
  accumulating art that silently flattens on export.
- Origin: owner 2026-09-03, after first use of the pattern editor.

- **65a — Pattern swatches show the pattern.** Today `PaintSwatch` paints
  `PatternRef.fallback`, so a pattern fill is indistinguishable from a solid until
  you open the paint editor. Owner: "just something to be able see at a glance."
  - The blocker is plumbing, not drawing: `PaintSwatch(paint:)` takes only a
    `Paint`, and rendering a tile needs the pattern library plus the rasteriser.
    Eight call sites, so do NOT thread a document parameter through them —
    put a resolver in the SwiftUI **environment**, set once per window, with a
    graceful default so a swatch with no resolver still paints the fallback.
  - Rasterise through `ExportRenderView.patternTile` at a preview scale so the
    swatch cannot disagree with the canvas.
  - **DONE 2026-09-03.** `PatternPreviewResolver` in the SwiftUI environment,
    provided by `expPatternPreviews(document)` at the main window, the floating
    panel host, and both editor windows. The default resolves nothing, so a
    swatch with no provider still paints the fallback instead of breaking.
    `PatternPreviewStore` caches 96px tiles keyed by pattern id AND the
    `resolveGeneration` they were built at — a shared instance is safe because
    pattern ids are freshly minted UUIDs, and every hit re-checks the generation.
    The swatch tiles at its own HEIGHT via `GeometryReader`, so a wide swatch
    shows the motif REPEATING rather than one stretched copy.

- **65b — Any shape can take a pattern fill.** Owner asked what makes a
  pattern-filled rectangle special. **Nothing** — it is an ordinary
  `RectangleShape` whose `fill` happens to be `.pattern`, exactly as another might
  be `.gradient`. So the Pattern segment in the paint editor should be selectable
  on any shape, not just shown when the fill already is one.
  - It is currently conditional for a real reason recorded in Stage A: with no way
    to CHOOSE a tile, an enabled Pattern segment could only mint an empty one or
    do nothing. That reason expires the moment 65d/65e give the user a library to
    pick from — so 65b is not independently shippable, and the segment should
    become a picker over available patterns rather than a bare mode switch.
  - **DONE 2026-09-03.** The Pattern segment is now ALWAYS present. Owner's
    reasoning, recorded because it is the right test: a tab that comes and goes
    "looks like a mistake or adds confusion" — consistency across every element
    matters more than hiding a control that is momentarily empty.
  - **Choosing the mode does not change the paint.** A `PatternRef` must point at
    a real tile, so selecting Pattern shows a picker (`choosingPattern`) and the
    fill changes only when a tile is actually chosen — switching to Pattern and
    back leaves the original fill untouched, and no dangling ref is ever minted.
    `mode` is derived from the paint EXCEPT in that pending state, so the editor
    body switches on `mode` rather than `paint`.
  - With no patterns in the document the tab still appears and explains itself
    ("No patterns in this document yet" + how tiles get added), rather than
    showing a dead control.
  - `PatternPreviewResolver` became `PatternLibrary` — it now carries the LIST as
    well as the preview image, because the picker needs both.

- **65c — Convert selection to a pattern.** Mirrors "Create Component" exactly:
  take the selection, make a `PatternSource` from it, and replace it with a shape
  filled by that pattern. The tile size question is the interesting one — the
  selection's bounds are the obvious default, and it should be adjustable
  afterwards (FEAT-064's control), because bounds-as-tile only tiles seamlessly if
  the artwork was drawn to.
  - Command coverage applies in full (CLAUDE.md), same as Create Component.
  - **DONE 2026-09-03.** `createPatternAction` mirrors `createComponent` step for
    step — same bounds maths, same naming rule (a single named layer keeps its
    name), same replace-the-selection shape — because they are the same idea and
    should feel the same. Works in all three scopes. Object menu + right-click +
    `validateMenuItem`.
  - Two guesses stated in the code rather than hidden: the selection's bounds
    become the TILE SIZE (the only defensible default, but it only repeats
    seamlessly if the artwork was drawn to tile — otherwise the seams show, which
    is visible and honest rather than subtly wrong), and the replacement rectangle
    takes the selection's own bounds so the canvas does not jump and one tile
    fills it exactly.

- **65d — Patterns in the Design Language.** `DesignLanguage.assets` already holds
  `Paint`, and `Paint` already has a `.pattern` case, so a pattern asset costs
  almost nothing structurally — clicking one applies it exactly as a colour does.
  - Two real consequences to handle rather than discover: the W3C token export
    currently OMITS patterns deliberately (Stage A — that format has no pattern
    type), and a design-language asset is a `PatternRef` pointing into
    `Document.patterns`, so copying an asset BETWEEN documents must carry the
    `PatternSource` with it or arrive as a dangling reference that paints its
    fallback. `DesignLanguageTransfer` is where that has to be answered.
  - **DONE 2026-09-03.** Saving and applying already worked once `Paint` gained
    the case — `DesignLanguage.assets` holds `Paint`, so the existing add-fill and
    click-to-apply flows carried patterns for free. The real work was the hole
    that would have shown up later: **portability**.
  - `EXPDesignLanguageFile` gains `patterns`, and `exportJSON` writes the tiles
    that pattern assets actually reference. `parseJSONAdoptingPatterns` re-homes
    them into the importing document with FRESH ids and remaps the assets, so
    importing the same design language twice — or into a document that already has
    a pattern with that id — cannot collide or overwrite artwork the target
    already had. An asset whose tile did not travel is left alone and paints its
    fallback rather than being silently dropped.
  - `decodeIfPresent` on the new key: every design language written before v2.5
    has no `patterns` and must still import. The W3C path is untouched — it is
    tried first and never carries patterns, so nothing there regressed.

- **65e — A Patterns panel.** Owner: hideable, "an easy way to access and edit the
  source patterns, just like the source components." Follows the Components panel:
  list, rename, duplicate, delete, and Edit Pattern (which already exists).
  - Delete needs a usage check — a pattern is referenced by id, so deleting one
    leaves every layer using it painting its fallback. Say what will happen and
    how many layers are affected, the way Delete Component names its source.
  - The panel is also where a pattern's own properties belong: tile size and
    FEAT-064's anchoring, both of which change every layer using the tile and so
    do not belong on a per-layer inspector.
  - **DONE 2026-09-03.** `PanelID.patterns` + `PatternsPanel`, built as the
    Components panel's sibling in shape and behaviour, because patterns and
    components are the same idea and a tool teaches itself faster when two things
    that behave alike look alike. Row = tiled preview swatch, name, and
    "1000×1000 · 3 layers" / "· unused". Click opens the Edit Pattern window;
    double-click renames in place (one undoable commit on submit or focus loss,
    never per keystroke).
  - **Hideability, answered by placement rather than a preference:** Patterns
    rides as a TAB alongside Components in the default workspace, not its own
    group. Tabs cost no extra vertical space, it sits beside its conceptual
    sibling, and the dock already lets anyone who never makes a pattern drop the
    tab. A Sanaa-style enablement preference was the alternative and was not
    taken — it hides the feature from the people most likely to discover it by
    seeing it.
  - **Duplicate and Delete got full command coverage**, not panel-only buttons:
    `duplicatePatternAction` / `deletePatternAction` on `CanvasNSView`, Object-menu
    items, right-click items, `validateMenuItem` cases. The panel's context menu
    ROUTES THROUGH those actions (`NSApp.sendAction` with the id in
    `representedObject`) rather than mutating the model itself, so all three paths
    run one implementation. `patternTarget(for:)` mirrors `componentSourceTarget`.
  - **Delete names its reach in the menu title** — "Delete Pattern "Orbs" (used by
    3 layers)" — the way Delete Component names its source. Fills referencing a
    deleted tile are deliberately LEFT ALONE: they already carry a fallback colour
    and will paint it, so the artwork degrades visibly rather than silently
    rewriting layers the user never selected, and undo restores everything.
  - `Document.patternUsageCount` counts across every page, artboard background,
    component source and OTHER pattern tile — excluding the pattern's own children,
    since a tile painting with itself is recursion, not a use.

- Acceptance: a pattern fill is recognisable at swatch size anywhere a swatch
  appears; any shape can be given a pattern fill by choosing from the document's
  patterns; a selection can be converted to a pattern in one undoable step;
  patterns can be saved to and applied from the Design Language, including a
  documented answer for cross-document transfer and token export; the Patterns
  panel lists, renames, duplicates, deletes (with usage warning) and opens
  patterns; everything created these ways exports as a real `<pattern>` because
  Stage D landed first.

### FEAT-064 — Per-pattern anchoring (tile follows the shape, or the document)
- **v2.7 revision, October 19, 2026:** owner requests independent anchoring and
  fixed-size motifs on resize. BUG-079 supersedes the shared authoring control
  described below; imported legacy SVG fractions remain unchanged until explicit
  placement/fix-size choice. `PATTERN-PLACEMENT-v2.7.md` is the current contract.
- Type: feature
- Priority: P2
- Area: paint · inspector · import · export
- Status: **done — owner verified 2026-09-22** ("patterns all verified")
- **Owner decision 2026-09-03: per-pattern, not a global mode.**
- Origin: fixing BUG-066 pinned pattern lattices to DOCUMENT space, which is
  correct SVG `patternUnits="userSpaceOnUse"` and is what round-trips. It also
  means moving a shape slides the pattern underneath it — true to the format, but
  not how a design tool usually behaves, where a fill belongs to its layer.
- Detail: this is already a per-pattern property in SVG, and `PatternSource.units`
  already carries it (`userSpaceOnUse` / `objectBoundingBox`), set from the file
  on import. So the model is done; what is missing is the other half of the
  behaviour and a way to choose it.
  - **Render:** `PatternTileStore.resolve` currently REFUSES `objectBoundingBox`
    and falls back to the flat colour. It needs the filled shape's bounds threaded
    in — a tile sized as a fraction of the shape cannot be cached per-pattern
    alone, since one pattern used on two different shapes yields two tiles. The
    cache key has to grow the resolved tile size, not just the pattern id.
  - **Inspector:** a control on the pattern (not the layer) — the tile is shared,
    so this is a property of the pattern, and flipping it changes every layer
    using it. That is worth making visible in the UI rather than surprising.
  - **Export:** emit the chosen `patternUnits` (FEAT-062 Stage D).
- Why it matters beyond feel: an imported `userSpaceOnUse` pattern that is
  silently re-anchored to the shape no longer means what its file said, so the
  export stops matching the import. Keeping it per-pattern is what lets authoring
  comfort and round-trip fidelity coexist instead of trading off.
- Acceptance: an imported pattern keeps the units its file declared and exports
  them unchanged; a pattern can be switched to shape-anchored in the inspector and
  then rides its layer; the change is visibly scoped to the pattern, not the
  layer; `objectBoundingBox` tiles render rather than falling back to flat colour.

### FEAT-062 — SVG `<pattern>` paint import
- Type: feature
- Priority: P1
- Area: import · SVG · paint · model
- Status: **done — owner verified 2026-09-22** (Wave 1 gate cleared on top
  of the round-trip assertions and independent qlmanage renders)
- Origin: owner 2026-09-03, four background SVGs that import as a flat color.
  Already listed as an unchecked P0 in `docs/WEB-SVG-FIDELITY-INVENTORY.md`
  ("SVG Pattern Paint … preserve `<pattern>` as an editable reusable tile
  (children + view box + transform + repeat) instead of substituting a flat
  fill. This is a primary logo/background/texture requirement.").
- Detail: `SVGImporter.paint()` resolves `url(#id)` against `ctx.gradients` only.
  Every other reference — patterns above all — returns `.solid(.black)`. The
  failure is silent: no report, no fallback raster, just a black shape. The
  `<pattern>` element itself is correctly not rendered when it sits inside
  `<defs>` (the `defs` early-return prevents the walk), so the missing piece is
  the paint, not the traversal.
- What the real fixtures actually require — read these before designing, they are
  not toy patterns:
  - `patternUnits='userSpaceOnUse'` (all four files).
  - `patternTransform` composing rotate + scale + translate, e.g.
    `rotate(21 1000 750) scale(0.26) translate(2846.15 2134.62)`.
  - Pattern content built from `<use>` graphs referencing `<path>`/`<g>`/`<rect>`
    defined outside the pattern, including nested `<use href='#b'>` where `#b` is
    itself a group of `<use>`. The existing `<use>` support handles this shape
    (verified: `x`/`y` are applied inside the element transform, which matches
    the SVG rule) — but see the symbol `viewBox` and `width`/`height` gap noted
    below, which these files do not exercise and a sprite sheet would.
  - Gradients referenced from inside pattern content (`fill='url(#s)'`), which
    ties this to BUG-061.
  - Tiling across the fill region, at a fill region defined by a
    percentage-sized rect (BUG-060).
- Two candidate approaches — this is the decision the owner should make, not one
  to assume:
  1. **Tile expansion.** Resolve the pattern content once and stamp instances
     across the carrier's bounds as editable native layers. Consistent with the
     existing "repeating SVG CSS backgrounds through editable tile groups" path,
     and shippable without a model change. Costs layer count: `spectrum-triangles`
     at `scale(0.9)` over 1500×1000 is roughly 30 tiles; `gradient-diamonds` at
     `scale(0.26)` is far more. And it does not survive a round trip — it
     re-exports as thousands of shapes, never as a `<pattern>`.
  2. **A real Pattern paint type** in the model (content + viewBox + transform +
     repeat), rendered by `PaintRender`, emitted by both exporters. Larger: model,
     Codable (see the CLAUDE.md UserDefaults/Codable decoding gotcha if it reaches
     defaults), canvas renderer, raster export, SVG export, semantic HTML,
     inspector. This is the answer that satisfies the fidelity principle.
- Recommendation on file: (2), because the guiding principle asks whether a
  change makes the exported artifact more faithful. (1) makes the canvas look
  right and the export worse. If (1) ships as an interim step it must be labeled
  an interim step in the Progress Log, not as pattern support.
- Whatever is chosen, the silent-black fallback in `paint()` is wrong on its own
  and should stop: an unresolvable paint reference should be reported, not
  invented.
- **OWNER DECISION 2026-09-03: approach (2), a real Pattern paint type.** Tile
  expansion was declined; the round trip is the point.

- **Architecture (decided from the model's own precedent, not invented).** The
  tile is a DOCUMENT-LEVEL source referenced by id, exactly as
  `Document.sources` holds `ComponentSource` and an instance node refers to one
  by id — "the reference-based heart of the model", as that property's own
  comment puts it. So: `Document.patterns: [PatternSource]` holds the artwork,
  and `Paint.pattern(PatternRef)` holds only `patternID` + a fallback colour.
  Three things fall out of that choice, and all three were reasons for it:
  - one tile can back many layers, and editing it updates every use — which is
    what "editable reusable tile" in the inventory actually asks for;
  - SVG export can emit ONE `<pattern>` in `<defs>` that many fills reference,
    which is what makes the round trip real rather than a bag of shapes;
  - `Paint` stays a small `Equatable` value type instead of becoming recursive
    (Paint → Node → Paint), which nesting the content inside the fill would have
    forced.

- **Stage A — model. DONE 2026-09-03, both schemes build clean.**
  - `PatternSource` (id, name, children, tileSize, units, transform, viewBox),
    modelled on `ComponentSource` and `Identifiable, Codable, Sendable` like it.
    `AffineValue` persists `patternTransform` as six named doubles rather than
    leaning on `CGAffineTransform`'s Codable conformance — the on-disk shape of a
    `.design` file is a contract worth controlling. `patternTransform` is kept as
    data rather than baked into the content at import, because baking it in would
    lose it on export.
  - `Paint.pattern(PatternRef)`. `PatternRef.fallback` is non-optional by design:
    a fill must always paint SOMETHING, and inventing a silent black for an
    unresolvable reference is the exact failure this feature exists to remove.
  - Schema 5 → 6. `Document`'s hand-written decoder reads `patterns` with
    `decodeIfPresent ?? []` (a property default does NOT save a synthesised
    decoder from throwing — the FEAT-022 tray-layout wipe), and encodes the key
    only when non-empty, so a document that never used a pattern keeps a
    byte-identical shape to what v2.4 wrote. `Paint`'s hand-written decoder falls
    through an unknown `kind` to `.solid(.white)`, so a v2.5 document still OPENS
    in v2.4 — degraded, never bricked.
  - The compiler found all nine exhaustive switches over `Paint`. Every one was
    handled deliberately, and the pattern of the handling is: **paint the ref's
    declared fallback, never a colour invented at the call site**, so canvas,
    raster export, SVG export, semantic HTML and the layer thumbnails cannot
    disagree about a degraded pattern. Two exceptions, both deliberate:
    `SanaaFacts.artboardBacking` returns `.unresolved` (a pattern has no single
    backing colour; handing the agent a contrast ratio for a surface that is not
    there would be worse than saying so), and the W3C design-token export OMITS
    patterns (that format has no pattern type, and a flat `$type: color` would be
    a lie a downstream tool cannot detect — Stage D decides between a custom
    `$type` and documented exclusion).
  - Nothing can CREATE a `.pattern` fill yet, so every one of those branches is
    unreachable in a shipping document. Stage A is a model landing, not a feature
    the owner can see.

- **Stage B — render. DONE 2026-09-03.** `PaintRender` gained `ResolvedPattern`
  (a rasterised tile + lattice interval + `patternTransform`) and
  `PatternResolver`, an optional parameter on `fill`/`fillRect`. It receives an
  IMAGE, not a `PatternSource`: drawing `[Node]` is the renderers' job, and
  teaching Color/ about the node tree would invert the dependency.
  - `ExportRenderView.patternTile` is the ONLY tile rasteriser, used by the
    canvas too. `CanvasNSView.drawNode` could not have served: it works in VIEW
    coordinates (`docToView` bakes in pan and zoom). But the reason it is shared
    rather than duplicated is BUG-062's lesson.
  - `PatternTileStore` caches tiles per RENDERER, not globally: a global would
    need a document-wide invalidation signal that does not exist on both sides
    (the canvas has `resolveGeneration`, a one-shot export has nothing), and a
    stale tile is a wrong picture. Exports get a fresh store; the canvas clears
    on `resolveGeneration`, keeping the cache warm through frame-only gestures
    for the same measured reason `resolvedChildrenCached` does.
  - The tiler bails to the fallback colour on a degenerate tile, a SINGULAR
    `patternTransform` (checked by determinant — `CGAffineTransform.inverted()`
    returns its input unchanged for those, which would silently tile the wrong
    region), or a tile count over 40,000.
  - Verification found BUG-063 here, a defect that would have shipped: tiles
    rasterised mid-render leaked their artwork onto the artboard. See that entry.
- **Stage C — import. DONE 2026-09-03.** `collectPatterns` builds a
  `PatternSource` per `<pattern>` — a PRE-PASS, because `paint()` takes `Context`
  by value and cannot hand a new tile back (the same constraint recorded in
  BUG-048). `paint()` resolves `url(#id)` against it and mints a `PatternRef`
  whose fallback is sampled from the tile's own first solid fill.
  - `importGroup` became `importDocument`, returning artwork AND patterns:
    a `Paint.pattern` carries only an id, so `placeSVGImports` files them into
    `Document.patterns` in the same commit or the fills resolve to nothing.
  - Only patterns actually reachable from a fill are carried over, computed as a
    FIXPOINT so a pattern used only inside another pattern's tile is kept (and a
    reference cycle terminates).
  - `pattern`, `clipPath`, `mask` and `marker` joined `defs` in the
    never-rendered list. They are not always inside `<defs>`, and the old default
    branch recursed into them and emitted their contents as real visible layers.
- **Verification, 2026-09-03 — `scripts/verify_svg_pattern_import.sh` (new).**
  Compiles the model + renderers standalone and runs all four owner fixtures:
  pattern count, tile sizes read from the markup, `patternUnits`,
  `patternTransform` survival, the BUG-060 carrier rect, tile rasterisation, tile
  content, and a rendered-artboard check. 38/38.
  - The rendered check measures **the fraction of pixels differing from the
    dominant colour**, not a distinct-colour COUNT. The count version passed a
    visibly broken render (`hexline-weave-neon`, 99% flat) because a handful of
    faint shapes cleared the threshold. Recorded because it is the kind of
    green check that hides a regression.
  - Outputs are in `docs/evidence/FEAT-062/`, with independent `qlmanage`
    renders in `reference/`. Comparing against those — not eyeballing EXP alone —
    is what surfaced BUG-064 and BUG-065.
  - **State of the four fixtures, plainly:** `quarter-orbs` and
    `gradient-diamonds` render correctly. `spectrum-triangles` tiles correctly
    but draws dots instead of triangles (BUG-064, stroke joins).
    `hexline-weave-neon` imports its pattern correctly and is still missing its
    neon lines (BUG-065, gradient strokes are not representable). Two of four are
    right; the other two are blocked on gaps outside this feature.
- **Stage D — export. DONE 2026-09-03. The round trip is real and asserted.**
  - `paintFillAttr`'s `.pattern` case emits `<pattern>` into the existing `defs`
    and returns `fill="url(#…)"`. The id is DETERMINISTIC from the source's UUID,
    which is what lets many fills share ONE def without carrying an id map
    alongside the `[String]` defs array — the payoff of holding tiles at document
    level rather than inside the Paint.
  - **The slot is reserved before the tile's content is serialised.** A tile can
    contain a shape painted with its own pattern (hand-authored SVG expresses it,
    and so can the editor), which recurses until the stack runs out. A placeholder
    carrying the id goes in first, so the nested lookup sees it as already emitted
    and just references it; the real def replaces the placeholder afterwards.
  - `patternUnits`, `patternTransform` (as `matrix(...)`) and `viewBox` are all
    emitted. `patternContentUnits` is left at its default, which is already the
    space the tile's children are expressed in.
  - A `PatternRef` with no tile behind it exports its fallback colour — the same
    thing the canvas and raster exporter paint for that case.
  - **Not done, deliberately:** the semantic HTML path still paints the fallback,
    and the W3C design-token question from Stage A is still open. Both are
    recorded rather than quietly skipped; neither blocks the SVG round trip.
- **Round-trip verification, 2026-09-03** — added to
  `scripts/verify_svg_pattern_import.sh`, now 62/62 across the four fixtures.
  Each file is imported, exported, and RE-imported: the export must contain a
  `<pattern>` def, exactly one per source (so shared fills are proven to share),
  a `url(#pat…)` reference, and the re-import must recover the same pattern count
  and tile sizes and still render real artwork.
  - Asserted in an INDEPENDENT renderer too: `quarter-orbs-exported.svg` was run
    through `qlmanage` and matches the original file's reference render. Our own
    importer round-tripping our own exporter only proves the two halves agree with
    each other — it does not prove the file is valid SVG anyone else will draw.
    Evidence in `docs/evidence/FEAT-062/`.
- **Stage E — pattern editing. DONE 2026-09-03. Owner chose "same window as the
  component editor", and that is literally what shipped.**
  - `CanvasScope` gains `.pattern(UUID)`. This is the whole trick: canvas,
    layers panel, inspector and editor menu were ALREADY scope-parameterised for
    the component-source editor, so a tile gets the real editing stack rather
    than a reduced imitation. The compiler found all 14 scope switches; a pattern
    is the simpler scope — no states, no managed bounds, no relationship anchor.
  - `ScopedEditorPanes` extracts the tools strip + layers/canvas/inspector split
    so `PatternEditorView` IS the component editor below the header, not a
    lookalike beside it. Only the header differs: pattern name, tile size, and
    "edits apply everywhere this pattern is used" — no ARIA category (a pattern
    is decoration, not a semantic element) and no states bar.
  - **A tile does NOT re-hug its content**, unlike a component source. Its size is
    the repeat interval, so growing it because a shape moved would silently
    re-lattice every layer using the pattern. Stated in both commit funnels.
  - Tile size is SHOWN, not edited, in the header for the same reason — changing
    it belongs behind a deliberate control (FEAT-064), not a field you can tab
    into while drawing.
  - Relationship anchoring returns nil in pattern scope: `PatternSource` stores no
    relationships, and letting the owner author a link that is dropped on save is
    worse than not offering it.
  - Cache invalidation is free: editing goes through `setModel`, which bumps
    `resolveGeneration`, which is what the canvas tile cache keys on.
  - Component instances ARE allowed inside a tile — a tile is not a node in the
    component dependency graph, so it cannot make that graph cyclic. A
    pattern → component → pattern loop is expressible, and `PatternTileStore`'s
    in-flight guard is what terminates it.
  - **Command coverage, all five ways** (CLAUDE.md): `editPatternAction` on
    `CanvasNSView`; an Object-menu item (no shortcut — contextual and
    low-frequency, like Edit Component); a right-click item that appears only when
    the layer under the cursor is pattern-filled; a `validateMenuItem` case; and
    the inspector's "Edit Pattern…" button, which replaced the Stage A placeholder
    text. The inspector is deliberately a DOORWAY, not a second editor.
  - `selectedPatternID` reads the selected layer's FILL, not the layer — a pattern
    is a paint. Only a single selection resolves: two shapes with different
    patterns have no one right answer, and picking the first silently is the kind
    of guess that loses work.
  - `SourceEditorWindowDelegate.sourceID` renamed `editedID`, since it now keys
    both kinds of window.

- Acceptance: the four named fixtures import with their artwork visible and
  positioned correctly under `patternUnits`/`patternTransform`; pattern content
  built from `<use>` graphs resolves; an unresolvable `url(#…)` no longer
  silently becomes black; the chosen representation's export behavior is stated
  explicitly in the closing entry (including, for approach 1, that it does not
  round-trip).

### FEAT-063 — Export panel: remember the last format, and separate size from format
- Type: feature
- Priority: P2
- Area: export · chrome
- Status: **done — owner verified 2026-09-22** (Wave 1 gate cleared; the
  owner exercised exports repeatedly through the pattern workstream)
- Origin: owner 2026-09-03, two requests against the Export Artboards flow from
  the Handoff panel.
- Detail, current state confirmed in `Export/ExportPanels.swift`:
  - **No persistence.** `buildAccessory()` rebuilds the popup on every open and
    selection lands on index 0, so the panel always reverts to PNG regardless of
    what was exported last.
  - **Scale is welded to format.** `pngScale` is a hardcoded
    `private let pngScale: CGFloat = 2` (its own comment says "a future Settings
    panel can expose it"), and the popup titles bake it in as `"PNG (@2×)"` /
    `"JPG (@2×)"`. There is no way to export 1× or 4×, or to export PNG and JPG
    at different sizes.
- Wanted:
  1. Remember the last chosen format and default to it next open.
  2. A separate **Size** popup — 0.5×, 1×, 2×, 4× — applying to the raster
     formats, so any size is available for both PNG and JPG. Strip `@2×` from the
     format titles once size is its own control.
- Design notes:
  - Persist as plain `UserDefaults` values (a format identifier string and a
    scale double), NOT a Codable payload — CLAUDE.md's synthesised-decoder gotcha
    (the FEAT-022 tray-layout wipe) applies to anything Codable in defaults.
    Validate on read and fall back to the current defaults (PNG, 2×) so a removed
    format or a junk value cannot leave the popup unselected.
  - Size is meaningless for PDF and SVG (both vector). Follow the existing
    `updateCheckboxesEnabled()` precedent and disable rather than hide it, so the
    control does not move under the pointer. For the trailing
    "All (PNG + PDF + SVG)" item the size applies to the PNG member only.
  - **Filename, owner decision 2026-09-03:** suffix only when the scale is not
    1× — `board@2x.png`, `board@0.5x.png`, plain `board.png` at 1×. Standard
    macOS convention, and it lets several sizes land in one folder without
    overwriting each other. Applies to the folder flow; in the single-file save
    panel the owner's typed filename wins, with the extension kept in sync as it
    is today.
- **Command coverage:** this adds no new user-facing *action* — it changes the
  accessory view of two existing panels — so the five-way wiring rule is not
  triggered. The existing Export menu items and their `validateMenuItem` cases
  stay as they are.
- **Accessibility:** the new popup needs a real label (`Size:`) associated the way
  the existing `Format:` label is, must be reachable and operable by keyboard in
  the panel's focus order, and its enabled/disabled state must be conveyed by
  more than color. Verify against the system appearance/accessibility settings the
  project already honors before closing.
- Implementation 2026-09-03: `ExportPanels` gains a `Size:` popup (0.5× / 1× /
  2× / 4×) beside the existing `Format:` popup; the format titles lost their baked
  `(@2×)`; the hardcoded `private let pngScale: CGFloat = 2` is gone in favour of
  `currentScale` read from the popup.
  - Persistence is two plain `UserDefaults` values — `export.lastFormat` (an
    `ExportFormat` rawValue, or the token `"all"`) and `export.lastScale` (a
    Double). NOT a Codable payload, per the CLAUDE.md synthesised-decoder gotcha
    that erased FEAT-022's tray layouts. Both reads validate and fall back, so a
    junk or removed value cannot leave a popup unselected, and a fresh install
    with nothing stored still opens on PNG at 2× exactly as before.
  - Choices are remembered on a COMPLETED export only, so cancelling a panel never
    changes what the next one opens on. The remembered format is clamped when
    reopening in the single-file flow, which has no "All" item.
  - `ExportFormat.isRaster` added. Size disables (never hides — no control moves
    under the pointer, matching the existing checkbox precedent) for PDF and SVG,
    and stays enabled for "All" because that set includes PNG.
  - Filename: `@2x` / `@0.5x` appended only when the scale is not 1× AND the
    format rasterises, in the folder flow only; the single-file save panel writes
    the name the owner typed. Combined `Artboards.pdf` is unsuffixed.
  - Accessibility: both popups carry explicit accessibility labels and each has a
    visible `NSTextField` label; the two labels share a width constraint so the
    popups align. Enabled state is conveyed by AppKit's own control state, not by
    color alone.
- Acceptance: reopening either export panel defaults to the previously used
  format; PNG and JPG can each be exported at 0.5×/1×/2×/4×; PDF and SVG disable
  the size control; the `@Nx` suffix appears only when the scale is not 1×; a
  fresh install with no stored defaults still opens on PNG at 2× exactly as
  today; the Size control is labeled and keyboard-operable.

> **Standing rule for every ARIA / semantics item below (BUG-008, FEAT-011, the
> Chunk I containment work, and anything that follows).** Verify each decision
> against the official documentation — WAI-ARIA 1.2, ARIA in HTML, the ARIA
> Authoring Practices Guide, WCAG 2.1 AA — BEFORE writing code, and record the
> citation in the entry. Owner instruction 2026-07-24: this holds *"even if I ask
> for the wrong thing by accident."* Push back with the source when a request
> contradicts the spec; it has already caught one (removing `aria-labelledby`
> from `tabpanel` would have broken the canonical APG tabs pattern). State
> plainly what was NOT verified. Full text in `docs/WORKING-AGREEMENT.md` →
> "Accessibility decisions are verified, not remembered."

### FEAT-047 — Easily accessible Auto-select Layers canvas policy
- Type: feature
- Priority: P1
- Area: layers · canvas · input
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass; status synced 2026-09-22 from the ROADMAP record)
- Repro/Detail: The topmost hit-tested layer always replaces the current selection,
  so moving or resizing an object underneath other content requires hiding or
  locking every layer above it. Owner requested Photoshop's explicit Auto-select
  policy, but placed where it does not take multiple clicks to reach.
- Implementation/decision: `Auto-select` is a persistent checkbox in the Layers
  header, mirrored in View and Canvas Settings. It defaults ON to preserve EXP's
  current direct-selection behavior. OFF makes the Layers-panel selection
  authoritative: pressing or dragging the selected object's real geometry moves it
  even through a covering layer; clicking another visible object does not silently
  replace the selection. The normal move route is reused, including Option-copy,
  snapping, nesting, and one-step undo.
- Acceptance: with Auto-select ON, clicking the canvas selects the topmost eligible
  layer as before. Turn it OFF, choose a buried layer in Layers, and drag its visible
  or covered geometry without selecting the layer above it. Arrow nudge, Shift-arrow,
  Option-drag, nested-group movement, locking, and undo remain correct. The checkbox
  is keyboard- and VoiceOver-operable, persists across relaunch, and stays in sync
  between Layers, View, and Settings.

> **Sanaa cluster (FEAT-048 … FEAT-060).** EXP's optional design assistant —
> pen.dev-style "look at the canvas and draw" on the EXISTING agent bridge
> (agents reach in; no LLM or API keys in EXP; everything OFF by default).
> The full design, placement rules, architecture, and per-chunk agent
> instructions live in **`docs/SANAA-PLAN.md`** — read it before starting any
> entry below. Sequencing rule: FEAT-048 must not start until the current
> v2.4 slice (BUG-049…052, FEAT-047, FEAT-027) passes owner verification, and
> 048 → 049 → 050 is the intended order. FEAT-054–060 (Part II — the knowledge pack + facts tool, SANAA-PLAN §10):
> 054/055 plus the FEAT-050 amendment are v2.4 Wave D additions (non-mutating;
> build order 054 → 055 → 050 amendment); 056–060 are v2.5 candidates
> awaiting owner gates.

### FEAT-048 — Sanaa: `apply_edits` consented, undo-safe write-back (F3 spine)
- Type: feature
- Priority: P2
- Area: export · model · chrome
- Status: **done — owner end-to-end verified 2026-08-26/27** (11/11 automated
  cases, manual MCP approval + per-document consent + named undo, then the
  final three-artboard batch/fidelity/VoiceOver pass; status synced
  2026-09-22 from the ROADMAP Wave B record)
- Repro/Detail: The agent bridge is read-only. Add ONE transactional write tool,
  `apply_edits` (typed ops: createPage/createArtboard/duplicateArtboard/
  insertNodes/replaceNode/removeNodes), gated behind new default-off switches
  (Settings ▸ Sanaa "Enable Sanaa" + "Allow Sanaa to draw" + a per-document
  first-draw consent sheet). One call = one `setModel` = one undo step named
  "Sanaa: <summary>". In-place ops (replace/remove/insert into pre-existing
  artboards) additionally require the per-document consent. Ops carry an explicit
  `placement` per the owner's 2026-08-25 rules (SANAA-PLAN §3). Fragments
  validate by decoding the real Codable model; any failure rejects the whole
  batch. Caps ≤200 ops/call. New settings are plain Bool defaults — no persisted
  Codable struct (FEAT-022 decoder trap).
- Hypothesis: no model/schema change needed ("Sanaa's desk" is an ordinary page
  by convention), so no EXPThumbnail membership impact — verify when placing any
  new file.
- Acceptance: SANAA-PLAN §6/FEAT-048 test list — socket-script create/undo pass,
  full gate matrix (each switch off ⇒ distinct error, zero mutation), real
  Claude Code batch that saves/reopens/exports identically to hand-drawn
  content, owner AX/appearance pass, and no visible trace of Sanaa when off.
- Implementation 2026-08-25: new app-target-only `Export/SanaaEdits.swift` holds
  the switches (`SanaaPreferences`, plain Bool defaults — no persisted Codable
  struct, per the FEAT-022 trap), the session-scoped per-document consent
  (`SanaaConsent`), and the whole op engine. `Export/AgentBridge.swift` gains one
  tool and becomes async end to end so a tool call can ask the designer a question
  before it answers; `apply_edits` is not even advertised in `tools/list` while
  Sanaa is off. Settings gains a Sanaa pane — the one Sanaa surface that exists
  while Sanaa is off, because it is where you turn it on — and turning either
  switch off clears live consent. The Handoff agent capsule now reads CAN DRAW or
  READ ONLY from the live switches (text, not colour). Follow-up 2026-08-26:
  both Sanaa controls now use native switch presentation, and their on-state plus
  Handoff's agent-access switch observe EXP's effective app accent instead of
  staying on the macOS blue when an app accent override is active.
- Two design decisions worth keeping: (1) **consent is asked after a dry run, not
  before.** The batch is applied to a copy of the document first, so a call that
  was never going to work ("no node exists with id …") cannot put a permission
  sheet in front of the designer. (2) **The committed value is rebuilt after
  consent returns**, against the document as it stands then — the sheet is
  asynchronous and the designer may have kept drawing while it was up; committing
  the pre-sheet value would silently discard that work.
- Placement/reference detail: agents cannot know an id EXP has not generated yet,
  so `artboardId` and `placement.pageId` accept `"$last"` and `"$<op index>"`
  alongside real UUIDs. That also cleanly decides consent: a batch reference can
  only point at something this batch created, so `insertNodes` is "in place" —
  and consent-gated — exactly when its `artboardId` is a real UUID.
- **What is NOT verified.** First live gate run 2026-08-26 returned 8 pass / 3
  fail, but that headline hid two verifier defects: nested tool-result JSON was
  matched as if it were the outer response, and `artboard_count` counted the two
  JSON-RPC envelope ids rather than artboards. The owner confirmed a one-artboard
  scratch document became three: Phase 1 unexpectedly created `Gate probe` while
  the master switch was intended off, and Phase 3 successfully created `Sanaa
  gate test` with the right undo-step payload but was falsely reported as an
  unexpected reply. Phase 2's write switch and all seven malformed-input error
  messages behaved correctly. The script now counts escaped artboard ids and
  recognizes the nested success payload; a focused invalid call proved the new
  accounting held the live document at 3 → 3. The owner then relaunched the
  rebuilt switch UI and the complete automated matrix passed **11/11**, including
  the disabled master-switch case that had written during the first run. Still
  open: verify the undo labels, run both manual consent choices/re-ask timing,
  real-client save/reopen/export, and the owner AX and appearance pass.

### FEAT-049 — Sanaa: dedicated panel, presence, activity, and announcements
- Type: feature
- Priority: P2
- Area: chrome · canvas
- Status: owner-verified 2026-08-27 (distribution signing/notarization remains a
  release-packaging gate)
- Repro/Detail: Sanaa gets a dedicated first-class dockable panel, available only
  while her master setting is enabled. Off means absent from Window menu, docks,
  and floating trays without destroying saved placement; on restores availability
  and may remain visible while idle/disconnected. The panel holds a scrollable,
  session-only chronological transcript: editable designer prompts, explicitly
  agent-posted progress/replies, and applied-batch receipts (client, time, summary,
  affected ids) with "Select Sanaa's changes" and "Go there". The prompt composer
  stays anchored at the bottom. A one-pulse canvas highlight (static outline under
  Reduce Motion) and VoiceOver announcement accompany each batch. Standard
  multi-window trays already provide the floating form; a separate single-window
  "Pop Out Sanaa" command is deferred pending real use. Depends on FEAT-048.
- Transport boundary: the MCP bridge cannot initiate an external agent turn or
  capture arbitrary host output. The first honest composer action remains "Copy
  prompt for my agent"; a bounded non-mutating tool may let an already-running
  agent explicitly post status/replies. Direct Send/streaming requires a separate
  host/auth/privacy/cancellation research gate and must not be faked.
- Acceptance: SANAA-PLAN §6/FEAT-049 — scripted batches show correct feed
  order/highlights/announcements, reduced-motion variant verified, menu
  enablement matrix passes, disabling Sanaa clears every surface without
  relaunch.

### FEAT-050 — Sanaa: "Ask Sanaa" prompt starters with placement dialogs
- Type: feature
- Priority: P2
- Area: chrome · canvas
- Status: **needs-owner-verify — base built 2026-08-31; facts-first amendment
  built 2026-09-01; universal Debug/Release builds and expanded prompt contract probe pass**
- Repro/Detail: Right-click + Object menu "Ask Sanaa ▸ Critique this… / Do
  repetitive work… / Complete this… / Draw variations… / Design directions…".
  Sheets collect the owner's placement
  decisions up front (complete: in-place vs duplicate-beside, default
  duplicate; variations: count + same page vs new page, default new page) and
  compose an id-rich prompt into Sanaa's panel for editing. The configured local
  runtime sends it from that existing composer; "Copy for my agent" remains the
  honest host-unavailable fallback. Full
  five-way command coverage; the sheet is the parameter surface. Depends on
  FEAT-048 and pairs with the FEAT-049 panel.
- Acceptance: SANAA-PLAN §6/FEAT-050 — enablement matrix across selection
  shapes, pasted prompts drive correctly-placed `apply_edits` batches in a real
  agent, sheets pass keyboard/VoiceOver checks.
- Implementation 2026-08-31: Object ▸ Ask Sanaa and the canvas selection context
  menu route through three validated `CanvasNSView` responder actions. With Sanaa
  off there is no menu trace; with no document selection the Object submenu is
  disabled; node, multi-node, and artboard selections capture stable page/node/
  parent-artboard ids before presenting the sheet. Complete defaults to a safe
  duplicate, Variations defaults to three artboards on a new page, and Repetitive
  work requires a non-empty instruction plus explicit in-place-consent language.
  Add to composer reveals the real Sanaa panel, inserts an editable prompt, and
  focuses the editor without auto-sending. Cancel/Return use native sheet keyboard
  actions and every parameter control has a label/hint. A Debug-only contract
  probe proves ids, placement kinds, variation count, consent wording, and composer
  focus; a full unsigned Debug build passes. **Not yet verified:** owner selection
  matrix; real Codex placement batches; host-missing Copy fallback; VoiceOver and
  appearance.
- Amendment implementation 2026-09-01: Critique and Design directions use the
  same captured ids but need no parameter sheet or placement because each asks
  only for a read-only response. They place editable drafts without auto-sending,
  stop on a changed live selection, require `get_design_facts` before analysis,
  load bounded task-specific guidance, and explicitly forbid `apply_edits`.
  Critique preserves the five-group facts/observations/limitations contract;
  directions asks for three genuinely axis-divergent options with rationale and
  tradeoff. Both menu surfaces use the planned critique/cleanup/complete/
  variations/directions order. The expanded in-app probe, facts/source-pack
  checks, and fresh universal Debug/Release builds pass. **Owner-verified
  2026-09-02 against the real critique mockup: every intentionally planted issue
  was caught, including gradient contrast; the owner rated the critique/guidance
  pass “perfect.”** The owner signed off FEAT-050 in full 2026-09-02 and chose
  broad public testing over additional speculative pre-release edge-case work.

### FEAT-061 — Sanaa: compact response cards and a full Markdown reader
- Type: feature
- Priority: P1 (v2.4, Wave D; owner-added 2026-09-01)
- Area: chrome · conversation · accessibility
- Status: **done — owner verified 2026-09-02; Debug/Release builds, deterministic
  presentation probe, and source-level transient check pass**
- Repro/Detail: Completed assistant replies currently render as an unlimited plain
  `Text` block in the Sanaa tray. Markdown markers, raw URLs, and UUIDs remain
  visible, while a full critique can consume several small-screen panel heights.
  Every assistant reply needs a calm panel-sized preview and an explicit **Open full
  response** action into a normal, resizable companion window. The reader renders
  bounded Markdown (headings, lists, emphasis, code, and links); explicit `http`,
  `https`, and `mailto` links open in the default app, never inside arbitrary HTML.
- Interaction contract:
  - During streaming, keep the compact preview live and clearly unfinished. The
    reader may update live, but critique actions stay unavailable until completion.
  - A completed panel card shows a rendered overview capped to a small number of
    lines plus Open full response; the full source remains selectable/copyable in
    the reader. Short replies may still be opened, so the behavior is predictable.
  - Opening the same reply focuses its existing window rather than creating copies.
    Report windows are ordinary app windows, not floating palettes; closing one does
    not clear the session transcript. A cleared/disabled session closes stale readers.
  - Markdown is presentation only: raw HTML/scripts and non-web custom URL schemes
    are never executed. Descriptive link labels replace pasted citation URLs when
    Sanaa follows the response contract; malformed Markdown falls back to readable
    text without losing content.
  - Response choice buttons are explicit structured suggestions, never inferred
    from arbitrary prose. Activating one puts a plain-language choice into the
    composer for review; it does not auto-send or bypass `apply_edits` consent.
- Acceptance: long/short/malformed/streaming replies; Markdown headings/lists/code;
  default-browser links and rejected unsafe schemes; one-window reuse; transcript
  clear/disable; single-window and narrow multi-window layouts; selectable/copyable
  content; keyboard-only/VoiceOver focus return; light/dark/increased-contrast/
  reduced-transparency/Reduce Motion; no document write from opening or choosing.
- Implementation 2026-09-01: assistant transcript rows render a Markdown-aware
  Overview/fallback excerpt capped to seven lines and expose Open full response.
  Each response owns at most one normal-level AppKit reader window; it live-updates
  from the session entry, restores the originating window/focus on close, renders
  native headings/paragraphs/lists/quotes/code/inline Markdown, intercepts links
  through an `http`/`https`/`mailto` allowlist, and copies the untouched Markdown.
  Disabling Sanaa closes all readers before clearing memory. Critique/directions
  prompts now request a four-bullet human overview, stable finding labels, descriptive
  Markdown citation links, and no generic trailing question. Structured suggestion
  buttons remain part of the explicit-metadata acceptance above, not inferred from
  prose. FEAT-056 owns the critique rail and element actions.

### FEAT-051 — Sanaa: guided setup assistant for non-technical designers
- Type: feature
- Priority: P2
- Area: chrome · infra
- Status: **resolved for v2.4 — copy-first guided flow built and verified
  2026-09-02; `.mcpb` packaging remains an optional future transport experiment**
- Repro/Detail: Three-step guided flow (pick agent → one-click/copy setup →
  "say hello" verification using the existing connection state). Plain-language,
  honest privacy copy.
- **Research gate CLOSED 2026-08-25. Findings below are from current docs; the one
  that decides feasibility has NOT been tested and must be, first.**
- **The format.** DXT was renamed: `.dxt` files are now `.mcpb`, and the CLI is
  `@anthropic-ai/mcpb` (`init`, `validate`, `pack`, `sign`, `verify`, `unsign`,
  `info`). A `.mcpb` is a zip of a local stdio MCP server plus `manifest.json`;
  users install by double-click, drag-and-drop, or Settings ▸ Extensions ▸ Advanced
  ▸ Install Extension. Signing is PKCS#7 with PEM certificates and self-signed is
  supported. **Whether signing is REQUIRED to install, and what a user sees when
  installing an unsigned bundle, is not stated in the docs — do not promise a
  frictionless install until that is observed on a real machine.**
- **Node is the recommended runtime because Claude Desktop ships one.** The docs say
  Node.js "ships with Claude Desktop on macOS and Windows, so users need no separate
  runtime," and strongly recommend it. `manifest.json` also supports a Binary server
  type.
- **Recommendation: port `exp-mcp` from Swift to Node for the bundle.** It is
  `exp-mcp/main.swift`, ~4 KB, and owns no design logic — it is a stdio ↔ Unix
  socket relay. In Node that is roughly 60–80 lines over `net.connect`. Two reasons
  beyond convenience: it uses the runtime Claude Desktop already ships, and it
  sidesteps a real Gatekeeper problem. **A bare Mach-O binary cannot have a
  notarization ticket stapled to it** — stapling supports `.app`, `.dmg`, and `.pkg`
  only, and the workaround is to wrap the binary in a `.dmg`/`.pkg`, which is
  exactly what shipping it inside a `.mcpb` zip does not do. A quarantined Swift
  binary unpacked from a downloaded bundle would depend on an online notarization
  check. Keep the Swift helper for the already-verified Claude Code path; the Node
  one exists for the bundle.
- **THE GATING QUESTION, untested: can a helper launched by Claude Desktop even
  reach EXP's socket?** The socket is at
  `~/Library/Containers/tapps.EXP--design-/Data/Library/Application Support/EXP/agent.sock`
  and `AgentBridgeLocation` notes the sandbox permits AF_UNIX bind only inside EXP's
  container, so it cannot simply be moved. Direct evidence from 2026-08-25: a shell
  running under this project's automation was **denied** even `ls` on
  `~/Library/Containers/tapps.EXP--design-/Data/Library/` — macOS protects other
  apps' container data behind TCC. The shipped Claude Code path works because the
  terminal it runs from has been granted that access. A child process of Claude
  Desktop inherits Claude Desktop's TCC, not the terminal's, and whether that is
  sufficient is unknown.
  **Five-minute test, do this before writing a line of FEAT-051:** hand-write a
  minimal `.mcpb` that does nothing but `stat` the socket path and report the
  result, install it in Claude Desktop, and call it. If it cannot see the socket,
  the one-click extension is not merely harder — it is blocked until the transport
  changes, and FEAT-051 becomes "make the copy-paste setup excellent" instead.
- **Agent detection.** EXP is sandboxed, so do not scan the filesystem for
  `/Applications/Claude.app`. Ask `NSWorkspace` for an application URL by bundle
  identifier instead, read the identifier off the installed app rather than guessing
  it, and treat a nil result as "not detected" rather than "not installed."
  Whether that call succeeds under EXP's entitlements is itself unverified. The
  fallback the owner already specified stands and should be built FIRST, not as a
  degradation: plain "which of these do you have?" buttons, so the flow never
  depends on detection working.
- Acceptance: SANAA-PLAN §6/FEAT-051 — fresh-account walkthroughs with Claude
  Desktop only, Claude Code only, and neither (kind failure naming what to
  install); full screen-reader pass; owner copy review.

### FEAT-052 — Sanaa: the avatar/character
- Type: feature
- Priority: P3
- Area: canvas · chrome
- Status: **deferred from v2.4 by owner decision 2026-09-01 — unplanned future
  possibility with no target release.** Sanaa works fully without it.
- Repro/Detail: Optional cute avatar (owner-designed assets via
  docs/DESIGN-ASSETS.md manifest) rendered in the canvas overlay near Sanaa's
  latest work; states idle/listening/drawing/done; separately toggleable
  (default follows "Show Sanaa's avatar" switch); decorative
  (`accessibilityHidden(true)`) because every state also surfaces as FEAT-049
  text; honors Reduce Motion; never its own window. Depends on FEAT-049.
- Acceptance: SANAA-PLAN §6/FEAT-052 — state transitions during scripted
  batches, zero trace when off, Reduce Motion swap, no Testing-Mode frame-time
  regression while animating, light/dark/increased-contrast pass.

### FEAT-053 — Sanaa: capability pack / agent etiquette guide
- Type: feature
- Priority: P3
- Area: export · infra
- Status: **resolved 2026-09-02 — canonical bundled resource/tool plus packaged
  runtime instruction and focused verification gate**
- Repro/Detail: Canonical Sanaa usage guide as a new MCP resource
  (`exp://sanaa/guide`) + repo doc: ids as reference currency, ALWAYS ask for
  unspecified placement (plan §3 verbatim), small honest batches (summaries
  become undo labels), respect Design Language tokens, no removeNodes beyond
  the ask, graceful no-app/no-consent behavior. Host-specific wrappers only
  after real-client testing; raw MCP setup must keep working without them
  (matches the existing deferred capability-packs roadmap item). Depends on
  FEAT-048; refine after FEAT-050.
- Acceptance: SANAA-PLAN §6/FEAT-053 — a cold real-agent session run through
  the three starter scenarios scores clean against the etiquette list, and a
  vague "finish this" makes the agent ask about placement instead of guessing.

### FEAT-054 — Sanaa: design knowledge pack (versioned MCP resources)
- Type: feature
- Priority: P2 (v2.4, Wave D)
- Area: export · infra
- Status: **resolved 2026-09-02 — direct, packaged Codex, and provider-neutral
  MCP client transport plus owner behavior/appearance all verified**
- Repro/Detail: Sanaa's advice quality depends on design knowledge the host
  agent does not reliably have. Ship versioned markdown modules as app-bundle
  resources served via MCP resources (`exp://sanaa/knowledge/<module>` +
  `exp://sanaa/knowledge/index`): design-principles, color (incl. dark-mode
  section), typography, spacing-layout (descriptive only — no spacing tokens
  exist in the model), components-states, copy-microcopy, `styles/<name>` (6–8
  named aesthetics with concrete attribute descriptors; public taxonomies:
  uistyleguide.com, DesignerUp), anti-generic (incl. steering rules from
  Anthropic's public frontend-design skill, named as a public source),
  critique-framework, directions, a11y-foundations (standards map with URLs:
  508 → WCAG 2.0 AA; DOJ Title II → WCAG 2.1 AA with the Apr 2026 IFR
  deadline extension, entity-scoped, re-verify before citing; WCAG 2.2 current
  REC; EN 301 549 v3.2.1; EAA from 28 Jun 2025; APCA advisory-only; automation
  coverage 30–40% (UK GDS/DWP guidance), up to ~57% (Deque vendor study),
  with sources), voice.md, INDEX + pack CHANGELOG. Frontmatter
  (name/version/updated) + TL;DR-first; baseInstructions gains ~3 pointer
  lines only. **RESEARCH GATE first:** verify a packaged Codex thread can call
  resources/list + resources/read through exp-mcp; if not, serve via a
  `get_design_guidance` read tool added to BOTH `AgentBridge.toolDefinitions`
  and the runtime `enabled_tools` allowlist. NON-mutating; the pack adds no
  write path. Module specs: SANAA-PLAN §10/FEAT-054. Builds on the FEAT-053
  resource seam (either may land first); full value with FEAT-055.
- Acceptance: SANAA-PLAN §10/FEAT-054 — cold-agent behavior tests (critique
  cites computed facts, directions diverge on named axes, copy matches
  voice.md, "make it good" prompts get questions + options instead of silent
  restyling), token-budget check (INDEX + modules bounded, thread instructions
  grow ≤ 3 pointer lines), `scripts/verify_sanaa_write_gate.sh` unchanged
  (no write path added), real-client pass through Codex + one non-Codex MCP
  client.
- Implementation 2026-08-29/30: 21 flat-named markdown modules under
  `EXP [design]/Resources/SanaaKnowledge/` (no pbxproj edit — the
  filesystem-synchronized target auto-bundles them; bundle resources flatten,
  hence the unique flat filenames, loaded Bundle.main-style per the
  FontRegistration precedent). `AgentMCPRouter` now serves the pack:
  `resources/list` returns the orientation entry plus 20 knowledge entries
  from a static table; `resources/read` keeps the orientation branch
  (document-gated) unchanged and adds a knowledge branch with NO
  activeContext gate (works with no document open), unknown URIs → -32602,
  missing bundle file → -32603. The deterministic live-socket gate now proves
  21 resources list, all 20 served modules are byte-identical to source and
  bundle, unknown URIs fail honestly, and the existing orientation resource
  still reads. A packaged Codex thread read the resource once but timed out on
  a focused repeat, so that transport is not reliable enough to ship alone.
  The specified contingency is therefore built: `get_design_guidance` is in
  both `AgentBridge.toolDefinitions` and the runtime `enabled_tools` allowlist,
  needs no open document, returns the same bundled bytes, rejects unknown
  modules honestly, and baseInstructions points to it in three compact rules.
  `scripts/verify_sanaa_knowledge_pack.sh` covers both resource and tool paths;
  the packaged harness adds `--knowledge-read[-only]`. The source pack is
  63,084 bytes total and the index is 2,584 bytes, keeping on-demand loading
  bounded. Relaunched-build verification 2026-08-31: the deterministic socket
  gate passed every module byte-identically through both `resources/read` and
  `get_design_guidance`, plus unknown-module and orientation regressions. The
  focused packaged Codex gate then called `get_design_guidance` without an
  approval boundary while retaining all 4/4 negative trust gates. The owner
  rebuilt and accepted the tested guidance behavior/appearance on 2026-08-31.
  The critique-cites-computed-facts behavior was owner-verified 2026-09-02 on a
  purpose-built mockup, including a correctly caught gradient contrast case.
  **What is NOT verified:** one non-Codex MCP client.
- Guidance v2 integration 2026-08-31: the timed-out external delivery had not
  reached the repository. Pack v2.0.0 now contains 25 files (24 served modules
  plus the changelog), totaling 104,855 bytes; its 3,743-byte INDEX keeps every
  module load on demand. `directions` is replaced with the nine-axis genome,
  explicit from→to divergence, silent candidate enumeration, and sibling check;
  `procedural-tasks`, `bulk-adjustments`, `a11y-applied`, and `style-profile`
  are registered additively. The style module was adapted to current truth:
  v2.4 can infer style from the document and current conversation, but has no
  persistent Style Profile editor, preference log, or per-request injection.
  The applied-a11y facts were re-verified 2026-08-31 against official W3C
  sources and corrected where needed: SC 2.5.8's spacing exception uses
  non-intersecting 24 CSS px diameter circles, SC 2.4.13 requires indicator area
  equivalent to a 2 CSS px perimeter (not literally a 2px outline), and SC
  2.4.11 permits partial visibility at AA. Sources:
  https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html ·
  https://www.w3.org/WAI/WCAG22/Understanding/focus-appearance.html ·
  https://www.w3.org/WAI/WCAG22/Understanding/focus-not-obscured-minimum.html ·
  https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html ·
  https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html ·
  https://www.w3.org/WAI/WCAG22/Understanding/name-role-value.html ·
  https://www.w3.org/WAI/ARIA/apg/. The source gate, unsigned Debug build, and
  byte-identical app-bundle resource check pass. The relaunched-app live socket
  returned 24/24 modules byte-identically through both read routes, and the
  packaged Codex read plus owner behavior/appearance pass are complete. One
  non-Codex MCP-client pass remains; the facts-backed critique case is now
  runnable because FEAT-055 is closed.

### FEAT-055 — Sanaa: computed design facts read tool (`get_design_facts`)
- Type: feature
- Priority: P2 (v2.4, Wave D)
- Area: export · model
- Status: **done — owner verified 2026-09-01.** Deterministic saved-document,
  source-registration, adjacent regression, Debug/Release, live/public, packaged-
  Codex, and owner behavior gates pass.
- Repro/Detail: New NON-mutating MCP read tool `get_design_facts` (artboardId
  or selection) built on the shipped `Color/ContrastMath.swift`: colorPairs
  (resolved vs alpha-flattened backing; flattened pairs labeled as estimates
  with the base reported — WCAG defines no alpha-blending method; 4.5:1 /
  3:1 large-text thresholds cited to SC 1.4.3; large-text bold via fontName
  heuristic, labeled as heuristic — TextRun has no weight flag),
  nonTextContrast (3:1, SC 1.4.11, only where determinable), textSizes,
  targetSizes (heuristic interactive classification via NodeSemantics roles /
  component a11y roles / control relationships — no isControl flag exists;
  24×24 CSS px ≈ points at 1× per SC 2.5.8 with the five exceptions listed),
  spacingInventory (descriptive only — no spacing tokens exist, no
  rule-checking implied), fontInventory, and an explicit `notAssessed` list.
  Output = measured values + criterion citations + heuristics used; NEVER
  verdicts ("non-compliant"/"fails ADA" forbidden — measured facts, not
  verdicts). Must extend `AgentBridge.toolDefinitions` AND the hard-coded
  `enabled_tools` string in `sanaa-runtime/CodexAdapter.swift` (both, or the
  adapter kills the host). Instance overrides resolved via the deterministic
  model path; caps + explicit `truncated` flag for large boards; no model
  changes (new app-target-only `Export/SanaaFacts.swift` expected). Spec:
  SANAA-PLAN §10/FEAT-055.
- Acceptance: SANAA-PLAN §10/FEAT-055 — golden fixtures with known ratios
  match ContrastMath unit expectations (4.5:1 / 3:1 boundaries, large-text
  cases); honesty cases (alpha reports its flattening base, gradients and
  rotated text → notAssessed with reason, truncation flag on oversized
  boards); both-allowlist regression through the packaged Codex thread;
  no-write proof (document state untouched); FEAT-048 gate matrix unchanged.
- Implementation 2026-09-01: new app-only `Export/SanaaFacts.swift` walks a
  bounded artboard/selection scope without AppKit or mutation dependencies,
  resolves instance children through the existing override/reflow path, and
  emits the specified fact/heuristic/estimate/omission schema. AgentBridge
  advertises and routes the optional `artboardId`; CodexAdapter includes it in
  the exact EXP-only allowlist and tells Sanaa to respect `notAssessed`.
  `scripts/verify_sanaa_facts.sh` saves/reopens a real `.design` model fixture
  and passes known black/white and #767/white ratios, 4.5/3 thresholds,
  regular/bold large-text boundaries, alpha, gradient, rotation, semantic-role,
  component-root controls, target, spacing, font, resolved override, selection,
  truncation/byte-cap, deterministic, and byte-for-byte no-write checks.
  `verify_sanaa_facts_live.sh` adds public discovery/error/no-write coverage;
  the packaged runtime harness adds `--facts-read[-only]`. Fresh unsigned Debug
  and Release builds, canvas pages, semantic HTML contract, guidance source, and
  backlog-id regressions pass. The live script, packaged facts call, and owner
  inspection of artboard/selection scope were verified 2026-09-01. The existing
  FEAT-048 live write matrix was not rerun because this
  slice adds no write path and that matrix intentionally requires a scratch
  document/settings choreography.

### FEAT-056 — Sanaa: structured critique report
- Type: feature
- Priority: P1 (v2.4, Wave D; promoted by owner 2026-09-01)
- Area: chrome · canvas
- Status: **done — implemented and owner verified 2026-09-02**
- Repro/Detail: "Ask Sanaa ▸ Critique this…" renders structured, severity-
  sorted findings in the panel — What works / Measured findings (citing
  `get_design_facts` values + criteria) / Design observations (judgment,
  rationale required) / Open questions / Couldn't assess (the facts tool's
  `notAssessed` values plus the design-stage coverage note) — per the
  critique-framework module.
  Each finding references node ids with tap-to-select reusing FEAT-049's
  receipt Select/Go action infrastructure (findings are a NEW transcript row
  kind, not applied-batch receipts — receipts are minted only by the apply
  path today). Fixes are opt-in follow-ups per finding only; critique alone
  never writes. Never unprompted (SANAA-PLAN §7). The FEAT-050 amendment proved
  the facts-first content path; the owner's real critique run then promoted the
  structured consuming UI into v2.4. Depends on FEAT-055 + FEAT-054 and reuses
  FEAT-061's full-response reader. Spec: SANAA-PLAN §10/FEAT-056.
- Acceptance: SANAA-PLAN §10/FEAT-056 — on golden documents every measured
  finding traces to a facts value; the Couldn't-assess group matches the
  facts tool's notAssessed list; tap-to-select hits exactly the referenced
  nodes; severity sort holds; zero writes from critique alone; voice pass
  against voice.md.
- Implementation/verification 2026-09-02: `SanaaResponseWindow` consumes bounded
  structured response metadata, renders the finding rail with deterministic human
  aliases, provides per-element and Show-all canvas actions, and routes Explore to
  the editable composer without auto-send. The owner tested the real critique
  report and said it passed with flying colors; the one-click actions were easy and
  Show on canvas worked correctly.

### FEAT-057 — Sanaa: design directions engine (v2.5 candidate)
- Type: feature
- Priority: P3 (v2.5 candidate)
- Area: chrome · canvas
- Status: open
- Repro/Detail: Upgrades the "Draw variations" composition to 3–4 DISTINCT
  directions along named axes (layout strategy, density, color strategy, type
  mood), each with a one-line rationale + tradeoff; style anchor field
  (default: the document's own language via tokens + existing artboards;
  optional named aesthetic via styles modules); anti-generic rules from
  anti-generic.md (slop-tell blocklist, one signature element, subject
  grounding); diversity ≠ extremes; respect the document's tokens unless the
  designer asks to depart. Non-mutating code — prompt composition only.
  Depends on FEAT-054. Spec: SANAA-PLAN §10/FEAT-057.
- Acceptance: SANAA-PLAN §10/FEAT-057 — owner-rubric divergence scoring over
  golden prompts shows genuinely axis-divergent directions with honest
  rationales and no repeat of the same default cluster.

### FEAT-058 — Sanaa: cleanup & repetitive ops (`apply_edits` v2) (v2.5 candidate)
- Type: feature
- Priority: P2 (v2.5 candidate)
- Area: export · model
- Status: **done — owner-verified 2026-09-23 (consent paths "flying colors";
  phase-3 re-run clean after the two same-night fixes)**
- Repro/Detail: MUTATING — the §8 sequencing rule applies in full. New op
  kinds inside the existing parse → dry-run → consent → rebuild pipeline:
  `restyleNodes` (property set by predicate), `applyToken` (Design Language
  value matched BY VALUE — no fill↔token links exist; sets values, creates no
  links), `normalizeSpacing` (snap auto-layout gaps/sibling deltas to a stated
  scale), `renameNodes` (pattern/prefix/sequence). The consent receipt shows
  the exact affected ids + count BEFORE apply (dry-run pass already exists);
  default predicates narrow; component-SOURCE restyle warns "this changes
  every use of <component>"; instance internals are skipped (document-level
  writes only) and the receipt says so; caps ≤200 ops, one consent, one undo
  step "Sanaa: <summary>" unchanged. Preview and apply must resolve
  predicates through the SAME code path (assert identical id sets). Anchored-
  relationship remapping discipline preserved (BUG-010 hazard). Spec:
  SANAA-PLAN §10/FEAT-058.
- Acceptance: SANAA-PLAN §10/FEAT-058 — gate-matrix extension (new ops under
  every switch state); predicate-safety cases (empty match, unexpected broad
  match, preview-equals-apply proof); source-restyle warning; 201-op cap;
  undo label correct.
- Implementation 2026-09-23:
  - **One predicate, one resolution.** `NodePredicate` (scope selection/
    artboard/page/document + `types` + `nameContains`; SELECTION is the
    default) resolves in ONE Builder function, `resolveMatches`, which the
    dry run (pass 2) and the real apply (pass 4) both run through `perform`.
    Preview-equals-apply is by construction, not assertion: there is no second
    resolution path to diverge. An empty match refuses the whole batch
    ("matched no layers — nothing was changed") rather than applying zero
    changes quietly.
  - **Scopes are honest about blast radius.** Broad scopes (page, document)
    label themselves "broad" on the consent sheet and in receipts; `document`
    is the only scope that reaches component sources, and every matched
    source produces the "every placement of <component> changes" warning —
    on the sheet AND in the receipt.
  - **The consent sheet now shows what the batch will do.** `SanaaConsent`
    takes preview lines collected by the DRY run — counts first, scope
    statement, warnings — bounded (≤12 lines), so Allow is informed. Batches
    with no bulk ops show the same sheet as before.
  - **Receipts.** The apply result gains `operations`: per-bulk-op
    matched/changed/skipped + sample names (≤8) + bounded notes.
    `applyToken` receipts state values were SET, not linked. `renameNodes`
    returns from→to pairs (first 50). Instance internals are stated as never
    edited.
  - **The four ops.** restyleNodes: fill/stroke/strokeWidth/cornerRadius/
    opacity via the REAL `Paint` decoder (gradients/patterns restyle exactly
    as they render), per-kind applicability with skipped counts.
    applyToken: color assets → fill/stroke, type styles → text runs +
    paragraph properties; property/token-kind mismatches refuse with the fix.
    normalizeSpacing: packed managed gaps snap to the unit; free spacing
    snaps the gaps between a board's TOP-LEVEL layers along the board's
    dominant axis (nested free layers untouched, stated); touched pages
    settle through the existing reflow/ownership pass. renameNodes:
    find/replace, prefix, suffix, sequence (document order, bounded list).
  - **Caps/undo unchanged:** ≤200 ops, one consent, one
    "Sanaa: <summary>" undo step. Receipt sizes are bounded regardless of
    matched-set size (samples + counts, never full id lists per op) — the
    4 MB socket concern in the plan is answered by construction.
  - **Gate matrix extended** (`verify_sanaa_write_gate.sh`): bulk ops refuse
    under both switch states (phases 1–2); twelve scripted refusal cases in
    phase 3 (unknown keys, empty set, bogus scope/type, selection-scope
    normalize, missing unit, empty find, ambiguous rule, unknown token,
    unknown artboard, empty match on a real board) — all fail BEFORE any
    consent sheet, so the script stays unattended-safe; the consent-gated
    happy paths (receipt contents, sheet preview, source warning, set-not-
    linked note, undo label) are listed as an eyeball checklist.
  - Both schemes build clean; zero warnings in touched files (SanaaEdits,
    AgentBridge). BUG-010 hazard: none of the four ops replace or remove
    nodes, so no relationship remapping is triggered — recorded here because
    the plan called for the check, not because code was needed.

### FEAT-059 — Sanaa: a11y guided fixes (v2.5 candidate)
- Type: feature
- Priority: P2 (v2.5 candidate)
- Area: export · model
- Status: open
- Repro/Detail: MUTATING — consented `apply_edits` fix batches composed from
  `get_design_facts` findings. Contrast fixes via
  `ContrastMath.suggestForeground` (hue/chroma-preserving) with a
  nearest-token option; when a token value is the culprit, propose "fix the
  token, not the instance" (edit the Design Language value) instead of
  repainting instances. Target-size proposals are version-scoped: ≥24×24
  CSS px supports SC 2.5.8 (WCAG 2.2 AA — beyond the WCAG 2.0/2.1 baselines
  US law references), ≥44×44 meets SC 2.5.5 (AAA); spacing is common
  practice (no WCAG criterion sets spacing values); the tool reports sizes,
  never pass/fail (the five 2.5.8 exceptions require judgment). Design-stage vs implementation-stage honesty: canvas fixes cover
  color/size/spacing only — keyboard, focus, and ARIA semantics live in the
  Handoff export + `docs/SEMANTIC-HTML-CONTRACT.md`, and Sanaa never claims
  canvas fixes for implementation-stage criteria. Claim copy value-first and
  judgment-last ("This pair reads 4.53:1 — above the 4.5:1 minimum in SC
  1.4.3 (large-text rules and unmeasurable fills excluded). Apply, or look
  at the token instead?"), never unscoped "meets WCAG" / "ADA compliant";
  the notAssessed list rides along in every proposal;
  suggested fills respect the document palette. Depends on FEAT-055 +
  FEAT-058. Spec: SANAA-PLAN §10/FEAT-059.
- Acceptance: SANAA-PLAN §10/FEAT-059 — suggestions round-trip ContrastMath
  unit expectations; token-culprit case proposes the token edit; proposal
  copy passes criteria-level claim checks; consent/undo gates unchanged.

### FEAT-060 — Sanaa: design-quality evaluation harness (v2.5 candidate)
- Type: feature
- Priority: P3 (v2.5 candidate)
- Area: infra
- Status: open
- Repro/Detail: `scripts/verify_sanaa_design_quality.sh` (matching the repo's
  verify-script culture) drives a fresh agent through golden documents +
  golden prompts and saves full transcripts for owner review. Automated
  checks ONLY for deterministic parts: placement respected (SANAA-PLAN §3
  rules), valid facts JSON (schema + criterion citations present, no verdict
  vocabulary), voice-lint on transcripts (banned words, compliance-claim
  patterns). Aesthetic quality stays a human gate — LLM-judge agreement with
  humans on design quality tops out around ~70% (WebDevJudge), with
  position/verbosity biases, so a judge may only nominate candidates, never
  grade. Lite version (golden set + hand review) is folded into FEAT-054/055
  acceptance and ships with them; this chunk is the full runner. Transcripts
  stay session-local (they contain designer content). Spec: SANAA-PLAN
  §10/FEAT-060.
- Acceptance: SANAA-PLAN §10/FEAT-060 — runner produces reviewable
  transcripts; deterministic checks fail correctly on doctored transcripts
  (seeded verdict words, placement violations, malformed facts JSON); script
  output states plainly that green means "behaved," not "good."

### FEAT-021 — Named workspace presets ("Laptop", "Dual-monitor")
- Type: feature
- Priority: P1
- Area: chrome · workspace
- Status: **done — owner verified 2026-08-21.**
- **The entry's "cheaper than it looks" hypothesis was HALF right, and the missing
  half is the whole point of the feature.** Session 79 does persist the docks, the
  mode and dock visibility to `exp.workspaceLayout.v1` — but that is per-document
  `AppState`. The floating trays, and crucially their window FRAMES, live somewhere
  else entirely: app-wide on `PanelHub` under `exp.trays.v1`. A preset built from the
  first store alone would have restored panel ORDER and left every window exactly
  where it was — the opposite of "sick of resizing the panels back to my other
  monitors". `WorkspaceSnapshot` therefore captures BOTH halves.
- Fix applied 2026-08-19:
  - `WorkspaceSnapshot` (workspace + mode + dock visibility + trays) and
    `WorkspacePreset` (id, name, snapshot) in `PanelDock.swift`;
    `AppState.workspaceSnapshot` / `applyWorkspaceSnapshot(_:)` read and write both
    stores, writing the dock half inside one `restoringLayout` pass so the property
    observers do not save four intermediate states.
  - Presets live app-wide on `PanelHub` (`exp.workspacePresets.v1`) with save /
    update / rename / delete, plus `activePresetID` for the checkmark. Saving under an
    existing NAME replaces it rather than duplicating — two workspaces called "Laptop"
    help nobody.
  - **DECISION 1 (the entry asked for it): switching does NOT auto-save the outgoing
    preset.** Update is an explicit command. Photoshop's rule, and the less surprising
    one: an arrangement you nudged while working should not silently become the saved
    one.
  - **DECISION 2: a preset whose monitor is missing is clamped onto an attached
    screen.** `clampedToAttachedScreen` requires a real overlap — 80pt wide, enough to
    grab the tray's grab bar — before it accepts a frame, otherwise it moves the
    window onto the main screen. macOS will happily place a window somewhere with no
    way back, and a workspace feature that can strand your panels is worse than none.
  - **`PanelWindowManager.applyTrayFrames()` is new and was necessary:** `reconcile()`
    only OPENS and CLOSES windows, because in normal use frames flow the other way
    (the window moves, the delegate records it). Restoring a preset is the one case
    that needs the reverse, so it is an explicit call rather than making reconcile
    fight the user's dragging.
  - Command coverage: the same `WorkspacePresetMenuItems` view is used by **Window ▸
    Workspace** and by the toolbar's existing workspace control, so there is one
    implementation of each command and both routes agree. Naming uses an `NSAlert`
    with a labelled text field — invoked from the menu bar, where there is no view to
    hang a sheet on, and keyboard/VoiceOver operable as-is. The suggested name is
    derived from how many screens are attached ("Laptop" / "Dual-monitor").
- **FOLLOW-UP 2026-08-19 — workspace MODE is now app-wide.** Owner found it while
  testing: with two documents open, switching one window to Multi-Window left the
  other in single mode, yet the other window still showed the checkmark on the saved
  preset. The checkmark was not the bug — presets are app-wide and correctly so; the
  MODE was, because it lived per document window.
  It has to be app-wide: Multi-Window has ONE shared set of floating panels pointed at
  the frontmost document, so a second window left in single mode would show docked
  panels while the shared trays simultaneously claimed to serve it. The value still
  lives per window (each keeps its own dock arrangement, which is right), but the
  CHOICE propagates: `PanelHub` now keeps a weak registry of every open document's
  state, `propagateWorkspaceMode(_:from:)` pushes a change to the others, and a
  `propagatingMode` flag breaks the loop each `didSet` would otherwise start. A window
  opened while the app is already in Multi-Window mode joins in that mode rather than
  appearing with docks. Owner's own framing of the trade, which is the right one:
  single-window mode legitimately shows one set of panels per document window, and
  that difference between the modes is expected.
- Owner verification 2026-08-21 covered the preset workflow and multi-window
  behavior. The regression checks that matter for future changes remain: save a preset on
  the multi-monitor setup, rearrange, switch back, and confirm the floating panels
  return to the right SCREENS; save a second preset and switch between them; unplug a
  monitor and apply the preset that used it — every window must still be reachable;
  confirm presets survive relaunch; confirm rearranging after switching does NOT
  quietly change the saved preset; and with two documents open, switch modes and
  confirm BOTH windows follow, including a document opened after the switch.
- Repro/Detail: Owner request 2026-08-11, opened with "the time has come" — the
  single most-wanted item on the list. Owner runs multiple monitors (including a
  vertical 27") and is "sick of resizing the panels back to my other monitors."
  Wanted: save the current arrangement under a name, switch between saved
  arrangements, and have the app restore the right one. This is the already-open
  ROADMAP Phase 13d box: *"Save / name / switch multiple named workspace presets
  (e.g. 'Laptop', 'Dual-monitor'); a picker in the mode/workspace control."*
- Hypothesis: cheaper than it looks, because the hard half already shipped. Session
  79 persists the whole arrangement — panel order/column, collapse state, group
  weights, column widths, workspace mode, dock visibility — to UserDefaults under
  `exp.workspaceLayout.v1`, and `AppState.trays` is the multi-window arrangement
  model. A preset is that same payload keyed by a user-supplied name, so the work is
  a dictionary of blobs plus Save / Save As / Rename / Delete / Switch and a picker
  in the existing mode control. Two decisions worth making deliberately: (1) whether
  switching presets auto-saves modifications to the outgoing preset (Photoshop does
  not; it requires an explicit re-save, which is less surprising) and (2) what
  happens when a preset references a monitor that is not currently attached —
  clamping windows back onto an available screen is the humane behavior, and macOS
  will otherwise happily place a window somewhere unreachable.
- Acceptance: an arrangement can be saved under a name, listed, switched, renamed,
  and deleted. Switching restores panel positions, sizes, collapse state, and
  workspace mode. A preset whose monitor is missing restores onto an attached screen
  with every window reachable. Presets survive relaunch. The picker is fully
  keyboard operable with sensible VoiceOver names, and Reset Panel Layout still
  works. Command-coverage: menu-bar items under Panels, plus the picker control.

### BUG-046 — Workspace checkmark shown against a preset that is not active
- Type: bug
- Priority: P3
- Area: chrome · workspace
- Status: **fixed 2026-08-20, builds clean, owner verified 2026-08-20.**
- Repro/Detail: Owner 2026-08-20 — *"the workspace name has a checkmark next to it
  pretty much always."*
- Cause: the checkmark tracked `PanelHub.activePresetID`, which is set when a preset
  is applied or saved and — by FEAT-021's own deliberate decision — never cleared
  when the user rearranges panels. That decision was made to stop the checkmark
  flickering during a drag, and it traded a flicker for a checkmark that means
  nothing.
- Fix: `WorkspaceSnapshot.matches(_:)` compares the CURRENT arrangement against each
  preset — mode, dock visibility, a dock signature (groups, order, active tab,
  collapsed, weights, widths), and the trays matched by content rather than array
  position, with their glue grouping compared structurally rather than by group
  UUID so re-making the same pairing by hand still counts. Window frames compare
  with a 2pt tolerance, which is what kills the flicker without lying: a one-point
  nudge, or macOS rounding a frame as it clamps a window onto a screen, does not
  drop the tick.
- `activePresetID` is unchanged and still drives Update / Rename / Delete. Those act
  on the preset you are WORKING ON, which is a different question from what is on
  screen — updating a preset you have drifted away from is the entire point of
  Update.
- Acceptance: the checkmark appears beside exactly the preset whose arrangement is
  displayed, disappears as soon as the layout is changed, and returns if the layout
  is changed back. No preset shows a checkmark when the current layout matches none.

### FEAT-022 — Panel edge-snap ("magnet") with an explicit pop-apart control
- Type: feature
- Priority: P2
- Area: chrome · workspace
- Status: **done — owner verified 2026-08-21.** Two earlier cuts merged the windows into one; the
  owner's second round of feedback killed that approach outright and they chose the
  replacement (see "THE MODEL CHANGED" below). Everything from the merge cuts that
  survives — the dwell gesture, the seam, the unlink control — is unchanged in
  intent; only the container changed. Built to the
  owner's design below, on the one-window/two-columns implementation, and the one
  detail flagged as "needs designing, not assuming" (item 4's leftover area) was
  decided by the owner: transparent, NOT click-through.
- **OWNER REPORT 2026-08-20, first use — two blockers and a third found chasing them.**
  Their words: *"connecting two panels does not honor the individual heights or
  position where they currently are"* and *"connecting a panel/group of panels turns
  the other one into the exact same thing."*
  1. **DUPLICATE COLUMN IDS — the visible catastrophe.** `PanelTray.allColumns`
     synthesises column 0 with `id: tray.id`. Gluing DEMOTES a whole tray into a
     column, so the merged tray held two columns carrying the same UUID.
     `ForEach(id:)` rendered one of them twice — hence "turns the other one into the
     exact same thing" — and every column-keyed lookup (`movePanel`,
     `toggleCollapsed`, `unglue`) resolved to column 0. Fixed by
     `PanelHub.uniqued(_:trayID:)`, applied inside `rebuilt` so every write funnels
     through it rather than each call site remembering.
  2. **The connect realigned the windows — and that was a DESIGN mistake, not a
     bug.** The first cut forced a shared top and kept height only, on the reasoning
     that item 2's "you shouldn't have to line them up" was about the gesture rather
     than the result. It is not: item 4 says the glue spans "the height the two
     panels actually SHARE", which only means anything if they are allowed to sit at
     different heights. `TrayColumn` now carries `topFraction` as well as
     `heightFraction`, the merged window is the vertical UNION of the two, each
     column keeps its exact on-screen rect, and the glue strip spans the
     INTERSECTION of the two spans.
  3. **Found while fixing those: every pre-FEAT-022 tray silently failed to
     decode.** `PanelTray` used SYNTHESISED `Codable`, and Swift's synthesised
     decoder does not fall back to a property's default for a missing key — it
     throws. So the first launch after FEAT-022 hit `keyNotFound(extraColumns)`,
     `loadTrays()` swallowed it, and the whole saved panel arrangement reverted to
     the seeded default with no error anywhere. `PanelTray` and `TrayColumn` now
     have hand-written `init(from:)` using `decodeIfPresent` for every post-v1
     field. **Rule this earns: any Codable persisted to UserDefaults in this app
     needs hand-written decoding the moment a field is added to it.**
- **OWNER'S DESIGN 2026-08-19 (their words, condensed — this is the spec):**
  1. Drag a panel so its edge is right next to another panel's edge and a **vertical
     insertion line** appears between them, like the Layers drag indicator.
  2. **Vertical alignment does not matter.** No lining up headers to connect.
  3. **PAUSE and the line transitions** to signal the about-to-connect state.
  4. Connected state adds a **narrow vertical "glue" strip**, spanning ONLY the
     height the two panels actually share — full height if equal, the shorter one's
     height if not.
  5. A **small unlink button** sits at the vertical middle of the glue strip.
  6. Dragging anywhere else in the glue, or any panel's header in the group, **moves
     the whole group**.
  7. Width of the glue needs tuning, and **resizing either column must still work**.
  8. Vertical stacking within a connected column keeps working exactly as it does now
     (owner: that already works great).
  9. Resizing a glued panel taller or shorter **re-spans the glue**, and the unlink
     button re-centres.
  10. **Not pausing long enough leaves them independent** — so anyone who wants panels
      merely adjacent is not forced into a connection.
  11. **⌘` window cycling treats a glued group as ONE window.**
- **Dwell timing — use the system's, not a guess.** The owner asked for a proven
  standard rather than their estimated ~1s. macOS already has one for exactly this
  gesture class (hold a drag over a target to make it act): spring-loading, read from
  `com.apple.springing.delay`, which is **0.5s** on the owner's machine, with
  `com.apple.springing.enabled` on. Reading the preference rather than hardcoding also
  means someone who has lengthened it for motor reasons gets this feature at their own
  pace, and someone who has disabled springing entirely can be given the explicit
  route instead.
- **THE CAVEAT, stated plainly because this repo has scar tissue here.** Item 6 —
  "dragging moves the whole group" — is, implemented literally as N separate windows
  moved together, EXACTLY what Session 80 did and Session 82 removed for being choppy:
  it syncs N windows on every drag tick. The approach phase in this design is cheap
  (just an indicator), but the post-connection phase would walk straight back into the
  known problem.
- **RECOMMENDED IMPLEMENTATION — one window, two columns.** Connecting MERGES the two
  trays into a single `PanelTray` window laid out as two columns, which is what Phase
  13c deferral (a) proposed. Every item in the owner's design then falls out of the
  window rather than being simulated across windows:
  - (6) moving the group is moving ONE window — smooth by construction, no per-tick
    syncing;
  - (11) ⌘` treats it as one window because it IS one window;
  - (5)(9) the glue strip and its unlink button are just a divider VIEW inside that
    window, so re-spanning and re-centring are ordinary layout;
  - (7) resizing either column is a splitter inside the window;
  - (8) vertical stacking inside each column is the existing tray behaviour untouched;
  - (5) unlink reuses the header pop-out mechanism Session 82 already shipped, which
    deferral (b) records as the answer to "drop-outside is not catchable in SwiftUI
    drag-and-drop".
- **The one detail that needs designing, not assuming:** item 4's partial-height glue.
  A window is a rectangle, so two columns of different heights inside one window leave
  an empty region. Options to decide before coding: let the shorter column's leftover
  area be transparent AND click-through (closest to the owner's picture, needs a
  hit-test opt-out so clicks reach whatever is behind); or make the columns equal
  height on connect (simplest, but silently resizes a panel the user just placed).
  Pick deliberately and write down which, because it is the difference between the
  feature looking like the sketch and looking like a normal split window.
- **THE MODEL CHANGED 2026-08-20 — one window with columns is GONE.** Owner, on the
  second cut: *"the dead space is not going to work. because it's NOT just the narrow
  space between the panels, but it is removing access to the ENTIRETY of my screen"*,
  *"the close button is really awkward"*, and *"i can only drag the panel from the
  very top bar."* All three are the same fault. Merging two panels into ONE window
  forces that window to be the UNION of both rectangles, and once the two sit at
  different heights the union is most of the screen. That gives you: a vast
  transparent region that eats every click aimed at what is behind it, one set of
  traffic lights stranded in empty space belonging to no panel, and a window whose
  only reliable drag handle is a title bar floating nowhere near a panel.
- **The replacement, chosen by the owner from three options: `NSWindow.addChildWindow`.**
  A glued group is N SEPARATE windows sharing a `PanelTray.groupID`. Each keeps its
  own size, its own position and its own close button; macOS moves and orders them
  together. There is no union rectangle, so there is no dead area to make
  click-through and nothing is ever realigned on connect.
- **This is NOT the Session 80 mistake, and the difference is exact.** Session 80
  moved N windows from OUR code on every drag tick. Here the window server does it.
  The only per-drag work is ONE re-parent at `windowWillMove`: whichever window the
  user grabbed is promoted to its group's AppKit parent, so the rest follow it
  (item 6). After that, zero work per tick. `applyGrouping()` is idempotent for the
  same reason — it runs on every `trays` change, and `trays` changes on every
  recorded move, so it must do nothing in steady state.
- **What each design item maps to now:** (4) the seam is drawn INSIDE the right-hand
  window along its glued edge and spans only the vertical range the two frames
  overlap; (5) the unlink button rides at the middle of that span; (6) the seam's
  move areas are AppKit `mouseDownCanMoveWindow` views placed as SIBLINGS of the
  button — the first cut put one UNDERNEATH the button and SwiftUI's hosting view ate
  the drag, which is exactly the "only the unlink button responds" report; (9) the
  seam reads both live frames, so resizing either window re-spans it and re-centres
  the button with no bookkeeping; (11) only a group's parent takes part in ⌘`
  cycling (`.ignoresCycle` on the rest), so the group is one stop.
- **Also fixed from that round:** every tray window now has a grab bar, even a
  single-panel one. It previously appeared only for a tray with 2+ panels, so a lone
  panel's window had no drag handle at all except the empty titlebar strip.
- **RESOLVED 2026-08-20 — the header-drag conflict.** Item 6 says "any panel top moves
  the entire group", but a panel HEADER's drag already means "move this panel to
  another tray" (Session 82, and the only way to rearrange panels between windows).
  Owner's call: *"the smaller 'panel header' for moving is fine"* — the grab bar and
  the seam move the group, header drag keeps meaning "move this panel". No modifier,
  no second gesture.
- **CRASH on first run of the third cut, then AGAIN after the first fix.
  EXC_BAD_ACCESS (code=2) at a stack address — a ~27,500-frame stack overflow.**
  - **First diagnosis (WRONG, kept as the record of a misread):** the trace showed
    `windowWillMove` → `promoteToGroupParent` → `applyGrouping` → `addChildWindow`
    and I read it as our own mutual recursion — `addChildWindow` orders the window
    it adopts, posting that window's `willMove`, which promotes it, which re-parents
    again. A re-entrancy guard plus a "mouse button is actually down" precondition
    were added. **It crashed again in exactly the same place**, which was the clue:
    the ~27,500 repeated frames contained NONE of ours. Our recursion would have
    shown our frames.
  - **Real cause: a parent/child CYCLE.** `applyGrouping` detached and attached in a
    single pass over an unordered dictionary. When the parent role swapped (A was
    B's child; A must now be B's parent) the loop could reach B first and attach B
    to A *while A was still a child of B*. AppKit then recurses without bound inside
    `addChildWindow` trying to order a cycle. Fixed by making it TWO passes: every
    stale link is removed before any new one is made, plus a `want !== window` guard.
  - **And the mid-drag re-parent is gone entirely, because it was the wrong idea.**
    Handing the parent role to whichever window was grabbed meant re-parenting live
    windows during an active drag — the thing that created the cycle in the first
    place. A group's parent is now STABLE for the life of the group, and a window
    that merely follows it redirects its own drag: `WindowMoveArea` reports
    `mouseDownCanMoveWindow` only when this window IS the one that should move, and
    otherwise takes the mouse itself and moves the parent one `setFrameOrigin` per
    event. Still ONE window moved per tick — the Session 80 failure was N.
  - **Lessons for this file:** any AppKit call that moves or orders a window is heard
    by our own window delegates; and **when a stack overflow's repeated frames are
    all system frames, the recursion is in the framework, not in your callback** —
    look for a structure you handed it that cannot terminate.
- **DECISION on the open detail (item 4's leftover area).** The owner was given the
  trade plainly: transparent-and-click-through matches the sketch but needs a global
  mouse-moved monitor to hit-test, which this app's input-to-frame budget cannot
  absorb. Their instruction: *"IF the cursor-tracking hack will not affect performance
  of the app, then do that. If it would add or threaten to add 'delay' to anything in
  the app, then the dead spot would be slightly better."* It would. So the leftover
  area below a shorter column is **transparent but a dead zone** — the window is
  `isOpaque = false` and nothing is drawn there, so it genuinely disappears; clicks
  land on it rather than passing through. No global monitor was added.
  **_MOOT as of the third cut_** — with separate windows there is no leftover area at
  all. Kept because the reasoning still applies to any future one-window idea: the
  moment a panel container is the union of two rectangles, this question comes back.
- Fix applied 2026-08-20:
  - `TrayColumn` + `PanelTray.extraColumns` / `firstWidth` / `firstHeight` / `isGlued`
    / `allColumns` in `PanelDock.swift`. Column 0 IS the tray's own `panels` /
    `collapsed`, so every operation written before columns existed keeps working on an
    unglued tray untouched — that is what makes item 8 (vertical stacking works
    exactly as it does now) true by construction rather than by re-testing. Trays
    written before this decode unchanged: `extraColumns` defaults to empty.
  - `PanelHub.glue(_:into:movingOnLeft:)` merges two trays into one window whose
    columns keep the widths and heights they had, `unglue(columnID:from:)` detaches a
    column in place and shrinks the window by exactly the width that left, and
    `resizeColumns` / `setColumnHeight` / `normalizeColumnHeights` drive the splitters.
    `movePanel`, `toggleCollapsed`, `tearOutPanel`, `togglePanel` and `isPanelInTrays`
    are all column-aware.
  - `TrayWindowView` renders a glued tray as an HStack of columns separated by a glue
    strip: the strip spans only the shared height (item 4), carries the unlink button
    at its vertical middle (item 5), drags the whole group from its body (item 6 — one
    window, so this is a native window drag, not per-tick syncing), and puts the column
    splitter in a 5pt hot zone at each of its edges so item 7 does not eat item 6.
    Re-spanning and re-centring (item 9) are ordinary layout, so they are free.
  - `GlueGesture` is the connect gesture: a tray window's `windowDidMove` looks for
    another tray's facing edge within 14pt with at least 40pt of vertical overlap
    (item 2 — no lining up), shows a vertical insertion line between them (item 1),
    and arms after the drag PAUSES for the system spring-loading delay (item 3).
    Releasing while armed glues; releasing early leaves them independent (item 10).
  - `tearOutPanel` on a glued column's last panel routes to `unglue`, so the pop-out
    button Session 82 shipped is the unlink control too, rather than a second
    mechanism.
- **Dwell is the SYSTEM's, read not hardcoded** — `com.apple.springing.delay` (0.5s on
  the owner's machine). Someone who has lengthened it for motor reasons gets this
  gesture at their own pace; someone who has turned `com.apple.springing.enabled` off
  gets no dwell gesture at all, and reaches the same result through the pop-out button
  and the drag-a-header-into-a-tray route, both of which already existed.
- **The "transition" (item 3) is a state change, not a blink.** The owner's words were
  "blink/transition". A looping flash is a vestibular and photosensitivity hazard, so
  the armed state is expressed as the line going from 2pt at 55% opacity to a 6pt
  rounded bar at full opacity, with no animation and no repeat. Reduce Motion needs no
  special case because nothing moves.
- **Why a 30 Hz timer and not an event monitor.** Ending the gesture needs "mouse
  released", and a native window drag runs its own event loop a local monitor cannot be
  relied on to see. A global mouse-MOVED monitor is the exact thing the dead-zone
  decision above ruled out. The timer exists only while two panels are actually near
  each other and reads `NSEvent.pressedMouseButtons` directly.
- **OWNER TEST 2026-08-20 — connect, group-move and chaining all confirmed working**
  (*"docking a panel/panel group to another works great. line, pause, snapping. no
  resizing or weird location jumping. A+"*, and a third panel chains onto a pair).
  Two things broke, both now fixed:
  - **Only the group's PARENT window carried the others.** Dragging any follower moved
    just that window. Two facts shaped the fix. First, these windows are
    `fullSizeContentView`, so their top strip belongs to the TITLEBAR — a drag there
    never reaches our `WindowMoveArea`, which is why "make the follower's grab bar
    move the parent instead" cannot work. Second — and this took a failed attempt to
    learn — **letting the follower drag itself and then applying its delta to the
    parent is Session 80 in miniature.** Owner on that build: *"the dragging is super
    laggy... the panels don't always move at the same pace, so if i stop before one
    has caught up, it leaves an empty space."* Of course: the group was being animated
    by our code one tick behind the mouse.
    **The fix is `performDrag(with:)`.** `TrayWindow.sendEvent` intercepts a
    left-mouse-down in a follower's drag regions and hands the gesture to AppKit's own
    window-drag loop running on the PARENT. The follower never moves under its own
    power at all — it moves because it is a child window. Zero code per tick, the same
    path as dragging any macOS window by its titlebar. Intercepting in `sendEvent`
    rather than a view is what lets it cover the titlebar strip too.
  - **Resizing a glued window left a gap or overlapped its neighbour.** `trayDidResize`
    now slides the rest of the group by the change at the edge that moved, so they
    stay flush. Guarded both ways: a move that comes with a size change is not
    treated as a drag, and the reflow's own window moves are not treated as the user
    dragging them.
- **Seam gutter, 2026-08-20.** The seam is drawn exactly on top of the right-hand
  window's own resize border, so its move areas were swallowing the resize. Owner:
  *"if we need to narrow the click area to 'move' between panels to a very small
  area, i'm fine with that."* The seam's leading `GlueMetric.seamResizeGutter` (9pt
  of its 14) is now left to the window's resize edge; the move area is the inner
  strip. Resizing is the more frequent gesture at that spot, and the group can still
  be moved from any panel's top strip.
- **THE ONE THAT MADE FOLLOWER PANELS UNUSABLE, 2026-08-20.** Owner: *"the whole
  panel is draggable and no buttons can be clicked. no layers can be selected."*
  Nothing to do with the seam — `TrayWindow.sendEvent` was claiming the ENTIRE
  follower window. Two faults, either enough on its own: the titlebar strip was
  measured as `frame.height - contentLayoutRect.height` with **no ceiling**, and the
  fallback asked a generic `mouseDownCanMoveWindow` of whatever view the point hit —
  which an `NSHostingView` can answer yes to. Every click in a follower became a
  group drag. Fixed by clamping the strip to 40pt and testing for one specific marker
  class, `WindowDragRegionView`, instead of a property anything may return true for.
  **`sendEvent` interception is all-or-nothing: a predicate that is slightly too
  generous does not degrade, it removes the window's entire UI.**
- **The seam carries NO drag, 2026-08-20 — item 6 partially withdrawn by the owner.**
  The seam sits on top of the window's leading resize border AND over the Layers
  list, so a move area there first fought the column resize and then broke layer
  reordering. Owner: *"remove the dragging from within that gutter... keep the moving
  of the linked panels only on the header bars."* The seam is now hit-test
  transparent except for the unlink button. Item 6's "dragging anywhere in the glue
  moves the group" is therefore NOT implemented, deliberately; moving a group from
  any panel's top strip covers the need. Do not re-add it without asking.
- **Unlink button moved off the resize border, 2026-08-20.** Adding the gutter above
  made the button unclickable: centred in a 14pt seam sitting at the window's leading
  edge, most of it fell inside the resize border, which wins every click there. It is
  now drawn last, starts where the gutter ends, and is allowed to overhang into the
  panel — clear of the border, and easier to see for it.
- **OPEN, worth deciding rather than drifting into:** dragging the seam resizes the
  RIGHT panel's left edge, and the reflow then slides the left panel to stay flush —
  so the pair keeps its total width and the left panel moves rather than growing. A
  real split-view divider would grow one and shrink the other. Not built, because the
  owner asked only for the click areas to stop fighting; ask before assuming.
- **Still needs owner verification (re-verify after the 2026-08-20 rebuild):** two
  panels at different heights AND different vertical positions staying exactly where
  they were on connect; each column showing its OWN panels; connect from both sides;
  the pause threshold
  feeling right; the glue strip WIDTH (item 7 explicitly called this out as needing
  tuning — it is one constant, `GlueMetric.stripWidth`, currently 14pt); column resize
  and column height-drag; unlink from a 2- and a 3-column group; ⌘` seeing one window
  (item 11); and a glued arrangement surviving a FEAT-021 preset save/restore.
- Original hypothesis retained below; it predicted the columns-in-one-tray shape, and
  the owner's design is compatible with it.
- Repro/Detail: Owner request 2026-08-11, paired with FEAT-021: revisit the "magnet"
  behavior where a panel attaches to the side of another panel, with a way to pop
  them apart again — owner suggests a button, and notes this is only needed in
  multi-window view.
- Hypothesis: this is ROADMAP Phase 13c deferral (a), *"side-by-side docking within
  one tray (multi-column / vertical insertion line) — panels currently stack
  vertically only."* Important history to not re-litigate: Session 80 tried
  free-window snapping and it was CHOPPY, because it synced N windows on every drag
  tick; Session 82 replaced it with the tray model, where one window holds a stack
  and the grab bar moves the whole unit smoothly. So the right implementation is
  almost certainly horizontal columns WITHIN a tray, not magnetism between separate
  NSWindows. Do not rebuild the thing that was already removed for being choppy. The
  pop-apart affordance already exists in one direction: Session 82 shipped a header
  pop-out button that tears a panel into its own tray, because deferral (b) records
  that drop-outside is not catchable via SwiftUI drag-and-drop. Extend that same
  button to the horizontal case rather than inventing a second mechanism.
- Acceptance: in multi-window mode a panel can be dropped beside another within a
  tray (vertical insertion line) to form a column, and the header pop-out button
  separates it again. Dragging the tray grab bar moves the combined unit smoothly,
  with no per-tick multi-window syncing. Arrangement persists and is captured by
  FEAT-021 presets. Fully keyboard reachable; Reduce Motion respected. Closes Phase
  13c deferral (a) and extends (b).

### FEAT-023 — Duplicate an effect, and move Delete out of misclick range
- Type: feature
- Priority: P2
- Area: inspector · effects
- Status: **done — owner verified 2026-08-21.**
- Implementation 2026-08-21: each effect row now has one clearly labelled actions
  menu. Duplicate and destructive Remove are separated inside it, and the same
  operations are available from the row context menu. Edit ▸ Duplicate Effect adds
  the keyboard/menu-bar route through the responder chain. A duplicate is inserted
  directly above the source, receives a new identity, becomes the selected row, and
  is one undoable edit. Shadow controls also moved to an adaptive two-by-two grid
  with unabbreviated labels. Follow-up 2026-08-21: every effect row now has an
  independent disclosure. Collapsed rows retain enable, type, a one-line live
  settings summary, and the actions menu; the summary is also a large expand target.
  New and duplicated effects start expanded, and disclosure state remains Inspector
  UI state rather than leaking into the saved design document. Live keyboard/
  VoiceOver, collapse/expand, tooltip handoff, and action behavior are owner-verified.
- Repro/Detail: Owner request 2026-08-11: a Duplicate action for an effect in the
  Effects section, noting this "might need a rework of where the delete effect is to
  make this easy, and avoid accidentally deleting when trying to duplicate."
- Hypothesis: the layout concern is the real content of this request — adding
  Duplicate next to a Delete that is already easy to hit makes an existing hazard
  worse. Two reasonable shapes: a per-effect overflow menu holding Duplicate /
  Delete (safest, one click deeper), or Duplicate inline with Delete moved to the
  row's trailing edge with clear separation. Prefer whichever the FEAT-010 panel
  pass lands on so the Effects rows do not become a one-off pattern. Duplicating
  should insert the copy directly above the original and select it, since the next
  move is almost always to change one parameter.
- Acceptance: an effect can be duplicated from the inspector, from the menu bar, and
  from a context menu, in one undo step; the copy lands adjacent to the original and
  becomes the edited row. Delete is not adjacent enough to Duplicate to invite a
  misclick, and remains undoable. Both are keyboard reachable with distinct VoiceOver
  labels. Stacking order of the duplicated effect is preserved on export.

### FEAT-024 — Select the existing text when entering a text field or text node
- Type: feature
- Priority: P1
- Area: type · inspector · canvas · a11y
- Status: **(a) shipped 2026-08-19, builds clean. Owner verified fix 2026-08-19.**
- **FIX APPLIED 2026-08-19 — part (a) only, exactly as the recommended shape put it.**
  `CanvasNSView.beginEditingText` now opens with the node's full contents SELECTED
  instead of placing a caret. The `at viewPoint:` parameter that used to put the
  caret under the double-click was removed rather than left unused, so the double-
  click call site reads honestly. A brand-new or empty node just gets a caret.
  Because the editor is a live, focused, stock `NSTextView`, part (c) comes for
  free: one more click inside it places a caret normally, so a one-character edit
  is still one click away.
- Accessibility: the opening selection is announced with an explicit
  `NSAccessibility.post(element:notification:.selectedTextChanged)` — AppKit posts
  that for ordinary selection changes, but here the range is set as part of taking
  focus, and a VoiceOver user needs to hear that the text is selected BEFORE typing
  replaces it. **NOT verified with VoiceOver running** — owner check required.
- (b) Tab into an inspector field selecting its contents is SwiftUI/AppKit default
  behaviour and was not touched; verify rather than assume.
- No Settings toggle was added, per the entry: the behaviour is the design, a
  preference is the fallback if it proves annoying in practice.
- Repro/Detail: Owner request 2026-08-11: "make text easier to select and edit
  (auto select all option?)... most of the time I want to remove that text or type
  over it. So if it's highlighted by default then I'm not clicking, double clicking,
  multiple times to get the whole line of text to be selected."
- Hypothesis: this is the standard macOS behavior for a field entered by KEYBOARD
  (Tab focus selects all) but not for one entered by CLICK (click places a caret) —
  and that distinction is deliberate, because select-all-on-click makes it hard to
  place a caret to make a small edit. Recommended shape rather than a blanket
  toggle: (a) entering a text node's edit mode from the canvas selects all, since
  the user has already committed to editing that node; (b) Tab into an inspector
  field selects all, which it should already do — verify; (c) a click inside a field
  that is ALREADY focused places a caret normally. That gets the owner what they
  want without destroying precise editing. Offer the preference in Settings if (a)
  proves annoying in practice, but try the behavior first — a setting is the fallback,
  not the design. Pairs with BUG-029, which fixes the caret keys that make the
  "click several times" workaround necessary today.
- Acceptance: double-clicking a canvas text node to edit selects its full contents,
  ready to be typed over; a subsequent click inside places a caret. Tab into any
  inspector text field selects its contents. Escape reverts, Return commits. The
  selection change is announced by VoiceOver. No regression in placing a caret for a
  one-character edit.

### FEAT-025 — Direct-select tool moves whole objects when no points are selected
- Type: feature
- Priority: P1
- Area: canvas · tools · vector
- Status: **done — owner verified 2026-08-25** ("feels natural. exactly what i
  expect to happen").
- Owner verification 2026-08-25 covered the core behaviour AND the flagged change:
  pressing a different object's body now selects and drags in one gesture, and the
  owner confirmed that is what they expect. The wider regression list below
  (Option-drag, snapping, groups, rotated/flipped ancestors, locked objects,
  click-without-drag) was not part of that first pass. The owner reconfirmed the
  feature working for the v2.4 release on 2026-09-01.
- Repro/Detail: Owner request 2026-08-11. Because the point tool will not move a
  whole object when nothing is point-selected, a failed tool switch (BUG-028) leaves
  the app feeling broken rather than merely in the wrong mode. Owner's proposal:
  follow Illustrator, where the direct-selection tool does move whole objects when
  no individual points are selected.
- Hypothesis: agreed, and it is the correct interaction model — Illustrator's Direct
  Selection drags the whole path when you press inside a filled object with no
  points selected, and drags points when points are selected or when you press
  directly on one. Precise shape: press on a point or handle → edit that point;
  press on a path segment → edit that segment; press inside the fill with no point
  selection → move the whole object. This is a real improvement independent of the
  bug. CRITICAL: it must NOT be treated as a fix for BUG-028. Making the wrong mode
  less painful is not the same as making the tool switch work, and shipping only
  this would hide a live event-routing bug.
- Implementation 2026-08-25, in `nodeToolMouseDown` (`CanvasView.swift`). The
  press-target ladder now reads: (1) an anchor or handle wins, unchanged; (2) a
  point selection on the object under the cursor wins, unchanged; (3) **new** — the
  press landed on an object's body with nothing finer to edit, so the whole object
  moves. Reaching step 3 is itself the proof that a point edit was not what was
  asked for, which is why no extra "is anything point-selected" test is needed.
  `.last` of the hit chain is the deepest leaf rather than its enclosing group,
  because addressing individual objects IS the direct-selection semantic.
- **It reuses `beginSelectedNodeDrag`, the route the select tool and Auto-select
  already share**, so Option-copy, snapping, nested movement, smart guides, and
  one-step undo remain one implementation rather than a second copy that drifts.
  That also means arming the drag costs a plain click nothing: the `.nodes` case in
  `mouseUp` registers undo only `if didEdit`, so a press that never moves still just
  selects, exactly as before.
- **One deliberate behaviour change beyond the literal acceptance text — please look
  at this specifically.** Pressing a DIFFERENT object's body previously only
  switched which object the tool addressed; it took a second press to move it. It
  now switches AND arms the drag, so the tool behaves the same way wherever you
  press. That is Illustrator's model and it removes exactly the two-step friction
  this entry was filed about, but it IS a change to existing behaviour and it is the
  most likely thing to feel wrong. If it does, the fix is one `if` — restore the
  early return in the switching branch.
- **Not implemented, and not claimed:** the Hypothesis paragraph above also
  describes "press on a path segment → edit that segment." EXP has no segment
  hit-test or segment drag today, and this change did not add one. A press on a
  segment that is not near an anchor falls through to the whole-object move. Segment
  editing remains unbuilt; log it separately if it is wanted.
- **Still NOT a fix for BUG-028.** The code carries that warning at the call site so
  a later reader cannot mistake one for the other. BUG-028 remains open, live, and
  separately verifiable.
- **What was verified:** `xcodebuild` Debug for the `EXP [design]` scheme succeeds
  with signing disabled, zero errors, and no new warnings (46 total, all
  pre-existing; none in the edited range). `CanvasView.swift` is app-target only, so
  the EXPThumbnail scheme is unaffected. **That is the entire claim** — no pointer
  interaction has been exercised, so every line of the acceptance below is open.
- Acceptance: with the point tool active and nothing point-selected, dragging inside
  an object's fill moves the whole object in one undo step. With points selected,
  dragging moves the points as before. Pressing directly on a point or handle always
  wins over the whole-object drag. BUG-028 is fixed separately and verified
  separately.
- Owner regression pass to run alongside the acceptance above: Option-drag copies,
  snapping and smart guides, dragging a node that lives inside a group, dragging
  inside a rotated or flipped ancestor, a locked object (must stay unmovable), a
  plain click with no movement (must select and register no undo step), and
  switching between two objects by pressing each in turn.

### FEAT-026 — Transform box (resize + rotate) for a selection of points
- Type: feature
- Priority: P2
- Area: canvas · vector · selection
- Status: **done — owner verified 2026-08-19.** Closes Wave 3.
- **BUILT 2026-08-19, on the box BUG-035 produced, as the entry asked.** Selecting two
  or more points with the node tool now draws a transform box with eight handles and
  the same outside-corner rotate region every other selection uses.
  - **Space: the path's NODE-LOCAL space** — the space `PathPoint.point` already lives
    in. The box, its hit-tests and the write-back are all expressed there and mapped
    with the existing `nodeLocalToView` / `viewToNodeLocal`, so the node's own
    rotation and flip and every ancestor transform come for free. That is what
    satisfies "works inside groups and inside rotated/flipped ancestors" without a
    single new coordinate case.
  - **The two design questions the entry asked are now answered, one by precedent and
    one by the data model.** (1) Control handles ALWAYS travel with their selected
    anchor — already the convention in `moveSelectedPoints`, `rotateSelectedPoints`
    and arrow-nudge, and now written down. A handle whose anchor is not selected is
    left alone, so the curve into an unselected neighbour changes shape only because
    one of its endpoints moved, which is correct. (2) A handle canNOT be transformed
    independently, because `PointAddress` names ANCHORS only — there is no such thing
    as a selected handle in the model. Recorded as a `PointBaseline` typealias comment
    so the next session does not re-litigate it.
  - **The box is padded outward** by a constant on-screen amount rather than being
    tight to the anchors. Without that, the corner handle sits exactly ON the extreme
    anchor and makes that anchor impossible to grab. The padding is also what makes it
    safe to hit-test the box BEFORE the anchors in `nodeToolMouseDown`.
  - **Drawn DASHED**, so a point-selection box cannot be mistaken for an object
    selection — it bounds points inside a shape, not the shape.
  - Baselines are captured at drag start and every tick transforms from them, so no
    rounding accumulates. Shift constrains proportion on resize and snaps rotation to
    15°, matching the rest of the app. Both gestures close out through
    `normalizePath` + `registerUndoForGesture`, so the frame is refitted to the moved
    points and the whole drag is ONE undo step.
  - A degenerate axis (all selected points on one line) holds its scale at 1 rather
    than dividing by ~0. Dragging a handle past the opposite edge does NOT mirror the
    points, because `resizedFrame` normalises — same as shape resize, noted here
    because Illustrator does mirror and someone will ask.
- Owner verification 2026-08-19 is recorded in the ROADMAP Progress Log. The
  degenerate-axis and transformed-ancestor cases below remain the regression matrix.
- Repro/Detail: Owner request 2026-08-11, raised alongside the missing-handles bug:
  select a group of points — for example one end of a line — and get a bounding box
  with resize and rotate handles, "just as if they were their own object... just...
  attached still."
- Hypothesis: this is the natural companion to BUG-035 and should reuse whatever
  transform-box code that fix lands on, rather than growing a parallel
  implementation. The math is the standard one: compute the bounds of the selected
  points, apply the resize/rotate transform to those points only, and leave the
  unselected points of the path untouched. The genuinely fiddly part is curve
  handles — when an anchor is inside the selection but its neighbor is not, the
  handle between them has to be transformed consistently or the curve kinks. Decide
  and document whether handles belonging to a selected anchor always travel with it
  (they should) and whether a selected handle can be transformed independently.
- Acceptance: selecting two or more points shows a transform box with resize and
  rotate handles; dragging them transforms only the selected points, and the rest of
  the path stays anchored. Shift constrains proportion, and rotation snaps with
  Shift as elsewhere. One undo step per gesture. Works inside groups and inside
  rotated/flipped ancestors. Blocked by BUG-035 — build on the same box.

### FEAT-027 — Create Outlines / Outline Stroke on groups and mixed selections
- Type: feature
- Priority: P2
- Area: canvas · vector · type
- Status: **done — owner verified 2026-08-27** (v2.4 Wave A Xcode acceptance
  pass, including the fill/stroke recursion regression; status synced
  2026-09-22 from the ROADMAP record)
- Repro/Detail: Owner request 2026-08-11: add Create Outlines / Outline Stroke for a
  group or a multi-element selection. Explicit requirement, and it is the
  inclusive-design instinct applied to command design: *"only apply to layers that
  it is relevant to, but don't prevent me from the action if one of the layers
  doesn't apply."*
- Hypothesis: both operations already exist for single eligible nodes — Phase 16
  records convert-type-to-shapes (Session 53) and outline-stroke (2026-07-20,
  including center/inside/outside and open round-capped strokes). So this is a
  traversal and reporting problem, not new geometry: walk the selection recursively,
  apply to each eligible descendant, skip the rest, and do it in ONE undo step. The
  part worth designing carefully is the report. Silent partial success is the
  failure mode here — the user cannot tell whether nothing happened or everything
  did. Prefer a brief, dismissible summary ("Outlined 6 of 9 layers; 3 had no
  stroke") over either a blocking dialog or silence, and make it available to
  VoiceOver rather than as a purely visual flash.
- Implementation 2026-08-24: Convert to Outlines, Convert to Path, and Outline
  Stroke now treat a selected group as a recursive operation scope. Eligible leaves
  at any nesting depth are transformed in place while unrelated text, images,
  existing paths, and other ineligible layers remain untouched. Type outlines retain
  the original layer identity and non-text contracts (visibility/lock, transforms,
  opacity/effects/blend, auto-layout placement, masks, relationships, public props,
  and recovered semantics); the vector operations preserve hierarchy and run in one
  commit. Menu, context-menu, and Inspector enablement now inspect selected subtrees.
  The existing Fill/Stroke Inspector route was source-verified to already recurse
  through groups and groups-within-groups, so it required no duplicate implementation.
  **The originally proposed sighted non-blocking partial-success summary remains a
  follow-up; no new toast/status surface was invented in this input-and-traversal
  slice.** Commands beep only when nothing was changed.
- Acceptance: the command enables whenever at least one selected layer (at any
  nesting depth) is eligible, and applies to exactly those, preserving z-order and
  group structure; ineligible layers are untouched. One undo restores everything. A
  non-blocking, screen-reader-available summary states what was and was not
  converted. `validateMenuItem(_:)` disables only when nothing at all is eligible,
  with the reason discoverable. Command coverage: action, Object menu, right-click,
  validation.

### FEAT-028 — Outline (stroke) on live text
- Type: feature
- Priority: P2
- Area: type · canvas · export
- Status: **done — live-text stroke owner-verified working 2026-09-01.** Preserving
  that stroke through Convert to Outlines remains unimplemented but is now an
  unplanned optional follow-up, not part of FEAT-028's closed scope or v2.4.
- Repro/Detail: Owner request 2026-08-11: "outline text (even just as type)" — i.e.
  a stroke applied to text that is still editable text, not converted to paths.
- Hypothesis: the model already carries stroke on shapes and paths; this extends it
  to text nodes, rendered by stroking the glyph outlines. The fidelity question
  decides the design, per the project's own test — CSS has two competing mechanisms:
  the widely supported non-standard `-webkit-text-stroke`, which centers the stroke
  on the glyph outline, and `paint-order: stroke fill` with SVG-style `stroke`/
  `stroke-width`, which is what actually lets a stroke sit BEHIND the fill so thick
  strokes do not eat the letterforms. SVG export is straightforward (`stroke` +
  `paint-order`). Verify current browser support and the semantic-HTML/CSS export
  contract before committing to which one EXP's model mirrors, and record the
  citation — getting this wrong means text that looks right on canvas and wrong in
  handoff, which is the failure this tool exists to prevent. Also decide stroke
  alignment (outside/center/inside), since designers overwhelmingly want outside.
- **Research gate CLOSED 2026-08-25 — and the premise above was wrong.** This entry
  described `-webkit-text-stroke` and `paint-order: stroke fill` as two competing
  mechanisms to choose between. They are not competing; they compose, and you need
  both. There is no standard CSS `stroke` property for HTML text, and MDN is
  explicit that for HTML text `paint-order` only has an effect when the stroke comes
  from `-webkit-text-stroke`. So the HTML/CSS handoff emits the pair:

  ```css
  -webkit-text-stroke-width: <2 × authored width>;
  -webkit-text-stroke-color: <color>;
  paint-order: stroke fill;
  ```

  The doubling is the outside-stroke convention: `-webkit-text-stroke` centers the
  stroke on the glyph outline and that is not adjustable, so half of it is painted
  over by the fill once `paint-order` puts the stroke underneath. A 2× width
  therefore reads as an outside stroke of the authored width. Canvas, PNG, and PDF
  must use the SAME convention or the four disagree — which is the failure this
  feature exists to avoid.
- **Support, measured 2026-08-25, not remembered:** `-webkit-text-stroke` is
  non-standard but Baseline **Widely available** (since April 2017), ~96.4% global —
  Chrome 4+, Edge 15+, Safari 3.1+, Firefox 49+, iOS Safari 3.2+. The CSS
  `paint-order` property is Baseline **Newly available** (March 2024), ~96.4% global
  but only 90.3% FULL support: Chrome and Edge were partial from 35/79 through 122
  and full only at **123**, with Firefox 60+ and Safari 11+ full. That partial band
  is the caveat that has to be stated rather than implied: those browsers honour
  `paint-order` for SVG but not for HTML text, so the stroke renders CENTERED over
  the fill and a thick stroke eats the letterforms. Roughly 6% of traffic sees the
  wrong picture, and it degrades toward "too heavy," not toward "no stroke."
- **SVG is the easy half and stays live text.** `ExportRenderer` already emits real
  `<text>`/`<tspan>` rather than outlining, so the stroke is
  `stroke` + `stroke-width` + `paint-order="stroke"` on the `<text>` element, with
  the same doubling convention. SVG `paint-order` support predates and exceeds the
  HTML-text case.
- **Alignment decision:** support OUTSIDE (the default designers want) and CENTER.
  INSIDE is not expressible for HTML text in CSS at all — it needs a clip, which
  only SVG can do — so either leave it out of v1 or state plainly that it does not
  survive the HTML round trip. Do not offer a control that silently lies in handoff.
- **Owner decision 2026-08-25 — the limitations are ACCEPTED, do not reopen this.**
  Having read the mechanism, the owner is fine shipping live-text stroke with the
  centered-stroke fallback on older Chrome/Edge and with no inside alignment: it is
  a small use case, and **Convert to Outlines is the full-control escape hatch**
  when exact stroke geometry matters. That reframes the feature's job — live-text
  stroke is the convenient path, outlines are the guaranteed one — so the UI should
  make that route discoverable at the moment it matters rather than hiding the
  limitation. State the caveat in the handoff output; do not build a workaround.
- **Accessibility note, flagged not solved:** a stroke changes the effective contrast
  at glyph edges, and FEAT-005's checker compares fill against background. Stroked
  text can pass the checker and still read badly. Decide before shipping whether the
  checker should account for a stroke or say that it does not; do not leave the
  question implicit.
- Implementation 2026-08-25, built straight from the closed research gate.
  - **Model:** `TextContent` gains `strokeColor`, `strokeWidth`, `strokeAlignment`,
    with hand-written decoding so every existing document opens as width 0 = no
    stroke. `TextStrokeAlignment` is `outside | center` — **INSIDE is absent by
    decision, and the enum says why at the declaration** so a later session cannot
    "helpfully" add it.
  - **One predicate, four renderers.** `TextContent.paintedStroke` answers "is there
    a stroke, and what is it" in one place, so "is there a stroke" cannot come out
    differently in the canvas and in an exporter. That is the direct lesson of
    BUG-053, applied before the drift could happen rather than after.
  - **One attribute builder, two passes.** The stroke lives in
    `TextContent.attributedString(strokePass:)`, which BOTH the canvas layout cache
    and the raster exporter already call. Centre alignment is one pass with a
    NEGATIVE `.strokeWidth` (AppKit paints that fill-then-stroke, the same centred
    result `-webkit-text-stroke` gives alone). Outside is a `.strokeOnly` underlay at
    DOUBLE width with a clear fill, drawn first so the fill covers the inner half.
    Note `.strokeWidth` is a PERCENTAGE OF FONT SIZE in AppKit, not points — and
    because the font is already scaled, the scale cancels out of the percentage, so
    it is correct at every zoom.
  - **Canvas:** `TextLayoutEntry` gained an optional stroke layout, built and cached
    beside the fill layout and nil for the common no-stroke case, so a stroked text
    node costs one extra layout per cache fill rather than one per frame. The
    fingerprint now includes the stroke fields — without that a stroke change would
    reuse a stale layout and appear to do nothing.
  - **SVG** keeps the text LIVE: `stroke`, `stroke-width` (doubled for outside),
    `stroke-linejoin="round"`, `paint-order="stroke"` on the `<text>` element.
  - **HTML/CSS** emits `-webkit-text-stroke-width` (doubled for outside),
    `-webkit-text-stroke-color`, and `paint-order: stroke fill` TOGETHER, because
    they compose rather than compete — the finding that closed the research gate.
    The ~6%-of-traffic caveat is written at the emission site with the date it was
    measured.
  - **Inspector:** a Stroke width field in the Type panel, with colour and an
    Outside/Center control appearing only once width > 0, plus a caption stating the
    browser limit and pointing at Convert to Outlines for exact control. The
    limitation is disclosed where the decision is made, not buried in a doc.
- **What was verified at the implementation checkpoint:** `xcodebuild` Debug succeeds for both the `EXP [design]` and
  `EXPThumbnail` schemes (`Document.swift` and `Typography.swift` are both shared, so
  both targets matter here), zero errors, no warnings in any touched file. **That is
  the entire claim at that checkpoint** — the later owner verification that closes
  the feature is recorded in the status above.
- **Not done, and no longer part of the closed feature:** "converting the text to outlines
  afterward preserves the appearance" has NOT been implemented or checked. Convert to
  Outlines produces a path from the glyph fill; whether it carries the stroke across
  is unknown and is the most likely gap. Also untouched: the FEAT-005 contrast
  checker still compares fill against background and knows nothing about a stroke —
  retained as an unplanned optional follow-up rather than a release gate.
- Acceptance: a text node can carry a stroke with color, width, and alignment while
  remaining editable text; canvas, PNG, PDF, and SVG all agree; the HTML/CSS handoff
  emits a documented, verified equivalent with its browser-support caveat stated
  rather than implied. The owner accepted this live-text scope and verified it
  working 2026-09-01.

### FEAT-029 — Pencil tool (freehand draw auto-fitted to bezier points)
- Type: feature
- Priority: P2
- Area: canvas · tools · vector
- Status: **done — owner verified 2026-08-25** ("much better. works great").
- Owner verification 2026-08-25 was iterative and is worth reading as a record of
  what four rounds of fixes actually cost: the fitting was wrong at corners (fixed),
  fast strokes lost their points to event coalescing plus per-sample publishing
  (fixed), and then the two performance fixes cancelled each other and made the
  stroke invisible (fixed). The owner confirmed each round. **Not separately walked
  through in that first pass:** save/reopen, SVG and PNG export of a pencil path,
  drawing inside a group or a rotated ancestor, and the proximity-close behaviour.
  The owner reconfirmed the feature working for the v2.4 release on 2026-09-01.
- Repro/Detail: Owner request 2026-08-11: "add pencil, to just click/draw which turns
  into pen points automatically."
- Hypothesis: the standard approach is capture the pointer polyline, then fit cubic
  beziers to it — Philip Schneider's curve-fitting algorithm ("An Algorithm for
  Automatically Fitting Digitized Curves," *Graphics Gems*, 1990) is the one nearly
  every drawing app uses, and it produces far fewer, better-placed points than
  naive per-sample conversion. `PathShape.contours` already stores multi-subpath
  cubic contours, so the output has a home with no model change. The one control
  that matters to users is fit tolerance — Illustrator calls it Fidelity, and it is
  the difference between a usable tool and an unusable one; expose it. Consider
  pressure/tilt from `NSEvent` as a later addition, not part of this entry.
  Accessibility note: a freehand tool cannot be the ONLY way to do anything, so it
  must produce a path that is then fully editable by the existing keyboard-operable
  point tools — which it will be.
- Implementation 2026-08-25.
  - **`Model/CurveFitting.swift` (new, app-target only)** — Schneider's algorithm
    as the entry specified: chord-length parameterisation, a least-squares solve
    for the two control points with endpoints and tangent directions fixed,
    Newton-Raphson reparameterisation when the fit is close, and recursive
    splitting at the worst sample when it is not. Pure geometry — no AppKit, no
    model mutation, no drawing — so it is testable on its own.
  - **One deliberate deviation from the paper, called out at the code site.**
    Schneider writes `iterationError = error * error`, which is unit-ambiguous:
    `error` is compared against a SQUARED distance, so squaring it again means
    something different at every scale. This reparameterises when the fit is within
    4× the tolerance in real distance (16× squared) — scale-independent, and a
    judgement call rather than a value from the paper.
  - **Two defensive limits, both chosen to fail loose rather than wrong.** A
    recursion ceiling of 16 accepts the current fit instead of splitting forever on
    a tight scribble at a small tolerance; and a singular least-squares solve falls
    back to Schneider's own one-third-chord heuristic rather than emitting inverted
    handles.
  - **Capture.** Samples are taken in DOCUMENT space, so zoom changes only how
    densely a stroke is sampled on screen, never what gets drawn. Samples closer
    than 1.5pt are dropped. The live preview during the drag is the RAW polyline —
    cheap, honest about what was captured, and replaced by the fitted curve on
    release; re-fitting per tick would cost far more and show a curve rewriting
    itself under the cursor.
  - **The frame is refitted live, not just at the end**, because `nodeHit` uses it
    as its bounding-box reject and culling uses it too — a stale frame mid-stroke
    makes the ink unclickable and can make it vanish while being drawn.
  - **Closing:** proximity, the freehand convention — the stroke closes if the
    release lands within 12 VIEW points of where it began AND there are at least 8
    samples, so a short scribble that happens to end near its start is not closed
    behind the designer's back. Measured on screen so the gesture means the same
    thing at every zoom. **This is the most likely thing to feel wrong; if it
    does, both numbers are one constant each.**
  - **Fidelity control:** `exp.pref.pencilFidelity` (Double, default 2.0 points of
    allowed deviation), exposed as Settings ▸ Canvas ▸ Pencil ▸ Fidelity, a slider
    from 0.5 to 10 labelled Accurate ↔ Smooth with the live value in points. The
    footnote states which direction is which, because "fidelity" alone tells a
    designer nothing, and states that it affects new strokes only.
  - **Command coverage:** Tool case + symbol + label, ToolsStrip button beside the
    pen, `N` in `keyDown` (Illustrator's Pencil key), `@objc pencilToolAction:`,
    and a Tools-menu item routed through `sendCanvasAction`. Switching tools
    mid-stroke finishes the stroke rather than abandoning it.
  - **A click is not a stroke:** fewer than two samples removes the node, restores
    the baseline, and registers no undo step at all.
- **The output is an ordinary path and nothing about it is special afterwards** —
  that was the accessibility requirement in this entry (a freehand tool cannot be
  the only way to do anything), and it is satisfied structurally rather than by a
  promise: the pencil emits the same `PathShape` the pen does, so every existing
  keyboard-operable point tool, the Inspector, export, and Convert to Outlines all
  work on it with no new code.
- **Not implemented, and not claimed:** pressure and tilt from `NSEvent`, which the
  entry explicitly scoped out as a later addition. Also no smoothing pass before
  fitting — the tolerance is the only control, deliberately.
- **Lag reported by the owner on first use, 2026-08-25 — two defects, both mine,
  fixed the same day.** Neither was in the curve fitting; both were in how the live
  stroke talked to the canvas.
  1. **`applyPencilPoints` used `updateNode` during the drag.** That is the
     SEMANTIC-change funnel, and it runs `model.reflowed(nodes)` — a full auto-layout
     reflow across every node on the page — on every captured sample. `updateNode`'s
     own comment states the rule I broke: "live drags use withNodes directly and
     reflow on mouse-up." It now takes a `live` flag and uses `updateNodeLive` for
     samples, `updateNode` only for the one commit.
  2. **`.pencilStroke` was missing from `activeDragNodeIDs()`**, so it fell through
     to `default: return nil` and `drawDragBlit` refused the gesture. Every sample
     therefore re-rendered the ENTIRE scene instead of compositing the stroke over
     the static below/above snapshots the drag machinery already builds. A pencil
     stroke is a node drag like any other and now says so.
- **One cost considered and deliberately NOT changed:** each sample still rebuilds
  the whole point array and its bounding box, which is O(n) per sample and O(n²)
  over a stroke. For a realistic stroke (a few hundred samples at 1.5pt spacing)
  that is tens of microseconds of array work per tick — real, but orders of
  magnitude below a page reflow or a full scene render. It was left simple on
  purpose. If profiling ever says otherwise, the fix is an incremental bbox that
  re-bases the locals only when the origin actually moves.
- **Owner findings on second use, 2026-08-25 — three reports, two fixed, one NOT
  reproduced.**
  1. *"Shows only straight lines while drawing."* Working as built: the live preview
     is the raw captured polyline. Left as-is for now, because the real complaint
     underneath it is (3) — when the fit tracks the stroke, preview and result stop
     disagreeing. If it still reads wrong afterwards, the fix is to fit the tail of
     the stroke live, not to change the capture.
  2. **Sharp corners were fitted as smooth curves — FIXED.** Schneider's algorithm
     assumes smooth data. At a genuine corner it splits and computes the shared
     tangent as the AVERAGE of the incoming and outgoing directions, which describes
     neither and very nearly cancels; the solve then returns enormous handle lengths
     chasing an impossible tangent. `CurveFitting` now finds corners FIRST
     (direction measured over a 3-sample window, 55° threshold, minimum arm length
     so tremor does not register) and fits each run between them independently. The
     two runs meet at an anchor whose handles were fitted separately — which is what
     a corner point is. Verified on a synthetic 7-vertex zigzag: all 5 interior
     corners detected.
  3. **Unbounded handle length — FIXED.** Schneider's least-squares solve has no
     upper bound, and an unbounded handle is exactly the "one node flew way beyond
     where I drew" failure: a control point placed far outside the stroke draws a
     large loop. Handles are now clamped to 1.5× the segment chord (a quarter-circle
     needs ~0.39×, a half-circle ~0.67×, so real curves are untouched). A clamped
     handle merely fits worse, which the error test then resolves by splitting.
- **NOT REPRODUCED, and therefore NOT claimed fixed.** A standalone port of the
  fitter was run against synthetic zigzags — clean, and with ±0.8pt noise and 60%
  speed variation — at tolerances 0.5 through 4.0. Worst deviation stayed under 3pt
  and no control point escaped the drawn bounds by more than 3.3pt. **Nothing in
  those runs resembles the large excursion in the owner's screenshot.** Both fixes
  above are defensible on their own terms, but the actual failure has not been
  demonstrated, so it must not be marked fixed on this evidence.
- **The decisive next step is real data, not another hypothesis.** A `.design` file
  stores every `PathPoint`, so one bad stroke saved into the connected folder gives
  the exact anchors and handles the fitter produced. That answers in one read
  whether an ANCHOR landed outside the stroke (impossible by construction — every
  anchor is an input sample — so it would mean the sample list is wrong) or a HANDLE
  did (a fitting problem, which the clamp now bounds). Those two causes need
  completely different fixes and guessing between them has already cost one wrong
  answer today.
- **Owner verification 2026-08-25 (partial): the corner and overshoot fixes work.**
  "the points are landing much better now. no weird strange wild curves." The
  not-reproduced excursion has not recurred. Corner detection and handle clamping
  are therefore confirmed in practice even though the original failure was never
  reproduced synthetically — recorded that way rather than as "diagnosed correctly."
- **Fast strokes lost most of their points — two causes, both addressed 2026-08-25,
  NOT yet verified.** The owner drew a fast shading line and got a near-straight
  line instead of the path they drew; slow strokes were faithful. Their instinct
  that this was related to the lag was right, and the mechanism connects them:
  1. **macOS coalesces mouse-dragged events.** Move fast and several moves are
     merged into one, so a quick stroke arrives as a few far-apart points and is
     drawn as straight lines between them. `NSEvent.isMouseCoalescingEnabled` is now
     set false for the duration of a stroke and restored in `finishPencilStroke`'s
     `defer`, which runs on every exit path including a tool switch mid-stroke.
  2. **`ExpDocument.model` is `@Published`, and the stroke was writing it per
     sample.** Every write publishes to every view observing the document — Layers,
     Inspector, all of it. That is enough work to back the event queue up, and a
     backed-up queue is coalesced HARDER by macOS. So the cost did not present as a
     low frame rate; it presented as lost points. **Nothing is written to the
     document during a stroke now.** The in-flight stroke is chrome, painted from
     `pencilSamples` in the overlay pass exactly as the marquee is, using the
     destination node's own stroke colour and width so the preview looks like what
     is about to exist. The document is written once, with the fitted curve, on
     release.
- **The stroke went INVISIBLE while the mouse was down — my two fixes fought each
  other, fixed 2026-08-25.** Moving the in-flight stroke to the overlay chrome was
  right, and registering `.pencilStroke` in `activeDragNodeIDs()` was right, but
  together they cancelled out: **`drawDragBlit` RETURNS from `draw(_:)` before the
  chrome pass ever runs.** So the blit painted the static scene, the placeholder node
  in the document was (correctly) still empty, and nothing drew the stroke. It was
  briefly visible at the very start because the blit takes a tick to arm — which is
  exactly the "starts drawing, then goes away" the owner described. The preview is
  now drawn in BOTH branches: inside the blit path before it returns, and in the
  ordinary chrome pass for when the blit is unavailable.
- **General lesson worth keeping:** `draw(_:)` has three early-return fast paths
  (pan/zoom blit, drag blit, background-blur offscreen). Anything drawn as chrome
  during a gesture must be drawn on the path that gesture actually takes, not only
  in the full-render chrome section.
- Also removed the stray mark at the press point: the placeholder node was being
  selected at mouse-down, so selection chrome drew around its 2×2 frame. Nothing is
  selected until the finished path exists.
- This also removes `pencilFrame` and the live/commit split in `applyPencilPoints`:
  with one write per stroke there is no live path left to get wrong.
- **Still not verified:** whether fast strokes now capture faithfully, and whether
  the lag is gone. Both are one stroke to check. If lag persists with no document
  writes and no coalescing, the remaining suspect is the full-scene redraw per
  frame, and Testing Mode's perf HUD is the instrument.
- **Lag: one more per-sample cost removed, still unmeasured.** Each sample used to
  re-base every existing point to a moving frame origin — O(n) per sample, O(n²) per
  stroke. The origin only moves when the stroke extends past its own left or top
  edge, so the common case now appends ONE point and touches nothing else. Whether
  that is enough is unknown; Testing Mode's perf HUD names the frame cost directly
  and is the right instrument rather than a third guess.
- **What was verified:** `xcodebuild` Debug succeeds for both the `EXP [design]`
  and `EXPThumbnail` schemes with signing disabled, zero errors, and no warnings in
  the new file or any edited range. **The lag fix itself is NOT measured** — the
  two defects are unambiguous and the reasoning is above, but nobody has drawn a
  stroke since. If it still lags, Testing Mode's perf HUD names the frame cost
  directly and is the right next step rather than more guessing. `CurveFitting.swift` is app-target only, as the
  synchronized-group exception set confirms. **That is the entire claim** — no
  stroke has ever been drawn with this tool, so every acceptance line below is open,
  and the fitted output has never been looked at.
- Acceptance: dragging with the pencil produces an editable `PathShape` with a
  sensible number of anchors and handles; a fidelity/smoothing control adjusts it;
  the result is indistinguishable in the model from a pen-drawn path and is fully
  point-editable, exportable, and undoable in one step. Closing the path is
  possible. Tool is reachable per the command-coverage rule.
- Owner pass to run: draw slow and fast strokes, and a deliberate circle to test the
  proximity close; check the anchor count looks sane rather than one-per-sample;
  move the fidelity slider to both ends and confirm the difference is obvious;
  edit a pencil path with the node tool including keyboard nudge; undo one stroke in
  one step; save, reopen, and export it to SVG and PNG; draw inside a group and
  inside a rotated ancestor; switch tools mid-stroke; and confirm a single click
  leaves nothing behind and nothing in the undo stack.

### FEAT-030 — "Balanced" curve handle mode
- Type: feature
- Priority: P3
- Area: canvas · vector
- Status: **done — owner verified 2026-08-26 and reconfirmed resolved 2026-09-02.**
  The current derived symmetric/smooth/corner behavior plus Option-break workflow
  is the accepted interaction. Explicit inspector/context/menu conversion commands
  remain unbuilt and were dropped as unnecessary v2.4 scope by the owner's sign-off.
- Repro/Detail: Owner request 2026-08-11: "add 'balanced' curve handle option?
  unsure how."
- Hypothesis: the owner's uncertainty is about naming, not concept. There are three
  standard anchor behaviors and EXP presumably has two: SMOOTH (handles locked
  collinear, lengths independent), CORNER (handles fully independent), and the third
  — variously called SYMMETRIC, mirrored, or in Affinity Designer "Smooth" —
  where handles are collinear AND equal length, so dragging one mirrors the other
  exactly. "Balanced" is almost certainly this symmetric mode. Confirm with the
  owner which of the three is missing before building. Implementation is small: an
  enum on the anchor plus a constraint applied on handle drag, with a way to convert
  an existing anchor between modes (Illustrator uses Option-drag on a handle to
  break symmetry).
- **Owner decision 2026-08-26: symmetric — mirror direction AND length.**
- **The entry's premise was wrong, and the truth is more useful.** It guessed EXP
  "presumably has two" of the three anchor behaviours. Source says EXP has exactly
  ONE for editing: `pathPointDrag` sets `controlIn` or `controlOut` and nothing
  else, so every anchor edits as a CORNER. Meanwhile `penHandleDrag` creates
  perfectly mirrored handles — its own comment says "so it stays mirrored." **So the
  pen makes symmetric anchors and the node tool breaks them on the first drag.**
  That asymmetry between the two tools is almost certainly what prompted "add
  'balanced' curve handle option? unsure how."
- **Implementation 2026-08-26: the mode is DERIVED from the handles, not stored.**
  `partnerHandle` classifies the pair and returns where the opposite handle belongs:
  collinear and equal length → symmetric, mirror exactly; collinear and unequal →
  smooth, stay collinear and keep your own length; anything else → corner, untouched,
  which is exactly what EXP did before. Option breaks the pair for that drag — the
  Illustrator convention, and the way a symmetric anchor becomes a corner.
- **Why derived rather than stored, which is the whole design decision.** (1) It
  round-trips through everything for free. SVG records only the resulting
  coordinates, so a stored mode could not survive an export and re-import — the
  hypothesis above flags exactly that risk and asks for it to be stated rather than
  implied. A derived mode survives because it IS the coordinates. (2) `PathPoint`
  is untouched, so every existing document opens unchanged and no hand-written
  decoder is needed (the FEAT-022 synthesized-decoder trap). (3) It gives the pen's
  existing output meaning immediately, with no migration.
- Tolerances are RELATIVE to handle length (2% on both collinearity and length
  match), so the classification means the same thing on a 10pt glyph curve and a
  1000pt sweep.
- **A bug the test caught before the owner did:** the first version classified the
  pair using the DRAGGED position against the not-yet-moved partner, so the two
  stopped being collinear the moment a handle was rotated and the mirroring silently
  switched itself off. The mode is now read from the pair's state BEFORE the drag and
  the constraint applied to where the handle is now. Verified against seven cases
  (symmetric rotate, symmetric extend, smooth rotate, already-corner, Option-break,
  missing partner, zero-length drag) — all correct.
- **Not built; no longer a v2.4 requirement:** the explicit "set this anchor to symmetric / smooth / corner"
  commands in the inspector, context menu, and menu bar. Dragging and Option-drag
  cover converting in practice, but the acceptance asks for the commands and they are
  a separate piece of surface with a command-coverage obligation.
- **What was verified:** Debug build clean, zero errors; the pairing maths checked
  against a seven-case table. No handle has been dragged in the app.
- Acceptance: dragging a handle on a derived balanced/symmetric anchor mirrors the
  opposite handle in direction and length; smooth handles stay collinear while
  retaining independent length; corner handles remain independent; Option breaks
  the pair. Edits are undoable without moving the anchor and resulting geometry
  round-trips through save and SVG export. Explicit mode-setting commands were
  considered and waived by the owner 2026-09-02.

### FEAT-031 — Line end options (square / arrow / round), settable per point
- Type: feature
- Priority: P2
- Area: canvas · vector · export
- Status: **done 2026-08-21 — owner verified canvas, save/render, and SVG export.**
- Repro/Detail: Owner request 2026-08-11: line ending options — square, arrow,
  rounded (currently the only option) — and the ability to set each end
  differently when the point-select tool is active on that point.
- Hypothesis: two different mechanisms are bundled here and should be separated in
  the model. Square/round/butt are stroke LINE CAPS (`CGLineCap`, CSS
  `stroke-linecap`) and are a property of the whole stroke, not of a point — SVG has
  no per-end linecap. Arrows are MARKERS (SVG `marker-start` / `marker-end`), which
  genuinely are per-end. So: expose caps as a stroke property, and arrowheads as
  separate start/end marker slots. This split is what makes the feature export
  faithfully; modeling arrows as "a kind of cap" would produce something EXP could
  draw but not hand off. The model decision was verified against SVG 2: `stroke-linecap`
  is whole-stroke, while `marker-start` / `marker-end` are endpoint properties;
  `markerUnits="strokeWidth"` gives the requested proportional arrow sizing
  ([SVG 2 painting](https://www.w3.org/TR/SVG/painting.html),
  [SVG markers](https://www.w3.org/TR/svg-markers/)). Markers on an open path
  also want `marker-mid` eventually.
- Result: lines and open paths now persist a whole-stroke Flat / Round / Square
  cap plus independent None / Arrow start and end markers. Existing files decode
  as Round + None, preserving their appearance. Canvas and PNG/PDF share one
  Core Graphics marker geometry; SVG emits `stroke-linecap` plus per-node markers
  with `markerUnits="strokeWidth"` and `auto-start-reverse`. EXP SVG import restores
  these fields, supported Figma `strokeCap` values map into them, Convert to Path
  preserves them, and selection/culling bounds include arrow ink. The inspector
  uses labelled, keyboard-operable controls; with the node tool, selecting an open
  path or line endpoint offers just that endpoint's marker slot. Public document
  schema is now 5. Owner visual review caught the first marker geometry anchoring
  the triangle point at the endpoint, which consumed line length. Corrected the
  shared canvas/PNG/PDF geometry and SVG marker so the flat base is the authored
  endpoint and the triangle point projects outward, at both start and end. Owner
  verified the corrected canvas result and clean SVG rendering in a browser.
- Known interop note, non-gating: macOS Preview/Quick Look shows small transform
  differences, while Illustrator and Affinity do not reconstruct these SVG markers
  and nested transforms faithfully. The same file renders correctly in a browser,
  which is the actual SVG rendering target, so FEAT-031 remains verified rather than
  being reopened for downstream importer/preview behavior.
- Acceptance: a line/open path exposes start and end treatments independently; caps
  and arrow markers render identically on canvas, PNG, PDF, and SVG; selecting an
  endpoint with the point tool offers that end's options. Arrow size scales sensibly
  with stroke width. All controls keyboard reachable with distinct VoiceOver labels
  ("Start marker", "End marker"), not icon-only.

### FEAT-045 — Edit gradient stops directly on the canvas (add, recolour, right-click)
- Type: feature
- Priority: P2
- Area: color · canvas · a11y
- Status: **done — core interaction owner-verified 2026-08-19; selected-stop and
  angle synchronization owner-verified 2026-08-21.**
- Repro/Detail: Owner request 2026-08-19, straight after FEAT-032's handles landed:
  add a stop by clicking the line; change a stop's colour (or eyedrop it) from the
  knob itself, because *"if I'm editing and modifying the gradient using the inspector
  panel, the color pickers on/near the points can disappear"*; and a right-click menu
  on a stop for exact position/colour/opacity plus delete.
- **The conflict question, answered before building.** Shape POINTS are safe: path
  anchors only exist under the node tool and the gradient line only under select, so
  the two can never be on screen together. The real conflict is with DRAGGING THE
  SHAPE, since a click inside a filled shape currently picks it up and the line runs
  through the middle of that area.
  **OWNER DECISION 2026-08-19: single click on the line adds a stop, and the CURSOR
  carries the discoverability** — crosshair over the line, open hand over a knob. The
  line wins over the shape drag; grab the shape anywhere else.
- **OWNER REQUIREMENT, and the more interesting half:** the line must be clickable
  along its whole length *"even when there is technically nothing underneath it"* — a
  hole in the shape, a gap between contours, or empty canvas beyond the ink — and
  clicking it must never deselect the object being edited. The line is CHROME for the
  selected object, not part of the object. Implemented as a purely geometric
  segment hit-test that runs before ordinary picking and returns early, so nothing
  falls through to selection.
- Fix applied 2026-08-19:
  - Hit priority is ends → stops → line. A stop at 0 or 1 sits under an end, and every
    stop sits on the line, so the order is what makes each reachable.
  - **Adding never changes the gradient.** A new stop takes the colour already showing
    at that point (`GradientFill.color(at:)`), so a stray click is visually a no-op —
    then the same gesture continues as a drag, so click-and-drag places a stop in one
    motion.
  - **Click a knob → the stop's editor opens as a popover anchored to that knob.** It
    wraps the existing `ColorPopover`, so the eyedropper, the HEX/RGB/OKLCH field, the
    WCAG contrast strip and "add to Design Language" all come with it — the canvas
    gains a second PLACE to edit a colour, not a second colour editor. Position lives
    there too, as a percentage. Press-and-release with no movement is a click; a drag
    is a drag.
  - Right-click on a stop: **Edit Stop…**, **Add Color to Design Language**, Copy
    Stop, Paste Stop Here, Delete Stop. Delete is disabled below three stops — a
    gradient with one stop is not a gradient. Paste is disabled with nothing copied.
  - **"Copy Color" was replaced by "Add Color to Design Language"** (owner 2026-08-19,
    after using it): copying a hex only to turn around and paste it into the library
    was a step that did not need to exist, and the library is where a colour worth
    keeping belongs. It uses the same `save` + `remember` pair as the picker's own Save
    button, with `provenance: "gradient stop"`, so a colour added from the canvas is
    indistinguishable from one added anywhere else. **This also partly delivers
    FEAT-034** ("Add to Design Language" from the gradient controls) for this surface.
    Note the earlier Copy-Stop-vs-Copy-Color redundancy question is now settled by
    deletion rather than by choosing between them.
  - **Paste puts the stop WHERE THE POINTER IS** (owner revision 2026-08-19, after
    using it: *"tweak the paste stop just a bit, and put it where the mouse is"*).
    Pasting onto an existing stop lands on its position and recolours it rather than
    stacking an unseparable duplicate.
  - **The bare LINE is right-clickable too**, which the owner spotted falls out of the
    same change: if paste goes where the pointer is, the empty stretches of line have
    to be reachable or there is nowhere to paste into. Its menu is **Add Stop Here** /
    **Paste Stop Here**. The two END knobs deliberately have no menu — they are not
    stops.
  - Paste no longer uses the position stored by Copy Stop. The position is still
    copied because it honestly describes the stop; it is simply unused for now. The
    redundancy this created with Copy Color resolved itself when Copy Color was
    replaced by Add Color to Design Language.
  - `AppState.selectedGradientStopID` is the shared idea of "the" stop. It had to be
    lifted out of `PaintEditor`, where it was `@State` private to the picker — the
    same shape of problem as BUG-038, where state hidden inside a row view was
    invisible to the thing that needed it.
- **REMAINDER CLOSED 2026-08-21:** `PaintWell` / `PaintEditor` now accept an optional
  selected-stop binding, so document Inspector wells share
  `AppState.selectedGradientStopID` while Design Language and other isolated wells
  safely retain local state. Canvas selection receives the same ID and draws a
  non-colour-only accent ring. The Inspector angle field now updates explicit
  endpoint gradients by rotating their existing line about its midpoint, preserving
  line length and midpoint instead of writing an angle that the endpoint renderer
  ignores. Dragged endpoints and the Inspector angle therefore remain two views of
  one gradient geometry. Both directions are owner-verified.

  Also not done: Delete/Backspace on a selected stop. Menu only, on purpose — the
  Delete key currently deletes the selected SHAPE, and quietly changing what it
  destroys based on an invisible sub-selection is how people lose work.
- Owner verification 2026-08-19 covered adding, copying, editing, and the subsequent
  pointer-position paste revisions. The selected-stop and angle synchronization
  additions need the 2026-08-21 owner pass; retain the hole/undo/delete cases as
  regressions.

### FEAT-032 — On-canvas control for linear gradients
- Type: feature
- Priority: P2
- Area: color · canvas
- Status: **COMPLETE 2026-08-19 — model, export AND the on-canvas handles. Builds
  clean; owner verified the export half, the handles need verification.**
- **The model decision this entry asked for, taken and implemented 2026-08-19.**
  `GradientFill` now carries an optional `start`/`end` gradient LINE in UNIT space
  (0…1 of the fill rect — the objectBoundingBox convention CSS and SVG already use).
  `nil` means "derive from `angle`", which is exactly what every existing document
  contains, so old files load and draw identically. Decode is tolerant and a
  half-written line falls back to the angle rather than guessing. `angle` stays in
  sync with the line (`settingLine(start:end:in:)`) so the inspector's numeric field
  and every angle reader stay truthful — the entry's accessibility requirement that
  the numeric route keep working is a property of the model, not of the UI.
- **The entry told us to "check what SVG export currently emits in objectBoundingBox
  units." It was wrong, and had been for a while.** `ExportRenderer.svgGradientDef`
  built the line inside a unit SQUARE (`0.5 ± 0.5·cos/sin`) while the canvas builds it
  with CSS's aspect-aware construction (`half = (|w·cosθ| + |h·sinθ|)/2`). On any
  non-square shape at any angle other than 0/90 the exported SVG and the canvas
  quietly disagreed. Both now derive from one `unitLinearPoints(in:)`, which is exact
  for the explicit and the angle-derived case alike, because objectBoundingBox units
  ARE the rect-normalised coordinates. The element's frame is threaded to the def for
  this; call sites without a frame fall back to the unit square, which is still exact
  for square elements and for 0/90° in any element.
- **CSS keeps the line too.** `linear-gradient(<deg>, …)` always sweeps the full
  angle-derived line, so an offset start or shortened line has no direct syntax — but
  it has an exact equivalent: the two lines are parallel, so projecting one onto the
  other turns offset and length into stop percentages, which CSS permits outside
  0–100%. `cssStopPositions(in:)` does that, and returns the stops untouched when
  there is no explicit line, so ordinary gradients export byte-for-byte as before.
- **SVG import stopped throwing the line away.** `SVGImporter` collapsed x1/y1/x2/y2
  to an angle, normalising every imported gradient to a centred full-width sweep.
  It now keeps the line when `gradientUnits` is objectBoundingBox (the default);
  `userSpaceOnUse` keeps the angle-only path because those coordinates are absolute
  and would be nonsense as unit values. `gradientTransform` is still unhandled — it
  was before too, recorded so it is not mistaken for a regression.
- **THE HANDLES, built 2026-08-19.** Selecting a shape with a linear gradient draws
  the gradient line on the canvas: a knob at each end and one knob per stop, sitting
  at its position along the line and filled with that stop's own colour.
  - The line lives in UNIT space and maps through `nodeLocalToView` /
    `viewToNodeLocal`, so it follows the shape through its own rotation and flip and
    every ancestor transform — the same route the point box uses, rather than a second
    coordinate story.
  - Dragging an end sets direction AND extent, because the model now stores a line
    rather than an angle. Shift snaps to 15°, measured in the node's LOCAL POINT space
    — snapping in unit space would mean a different real angle on every aspect ratio.
  - Dragging a stop projects the cursor onto the line **in local points, not unit
    space**: on a non-square shape those are not the same direction, and projecting in
    unit space slides the stop to the wrong place.
  - `settingLine` refreshes `angle` on every tick, so the inspector's numeric field
    stays live and correct while you drag — which is how the entry's accessibility
    requirement (the numeric route must remain fully usable on its own) is met.
  - Drawn white over a dark halo. A single-colour line disappears into roughly half
    the gradients it is meant to control.
  - Hit-tested BEFORE the selection chrome, because the handles live inside the shape
    where nothing else is grabbable; ends win over stops, since a stop at 0 or 1 sits
    underneath an end. One undo step per gesture via the standard drag baseline.
  - LINEAR only. Radial's on-canvas control is a different shape (centre + radius) and
    was not what was asked for; it is not started and not implied.
- NOT verified: owner has not exercised any of it. Highest-value checks: export a
  NON-SQUARE shape with a 45° gradient to SVG and compare it with the canvas (that is
  the divergence above — it should now match, and it did not before); re-import an
  SVG whose gradient has a partial line and confirm the ramp keeps its offset; and
  confirm an existing document with gradients opens looking exactly as it did.
- Repro/Detail: Owner request 2026-08-11: adjust a linear gradient directly on the
  object "instead of trying to eye up a correct rotation degree."
- Hypothesis: this is the already-open ROADMAP Phase 8 box — *"(later) on-canvas
  gradient handles."* The conventional control is a draggable line with a start
  handle, an end handle, and the stops living on that line, so angle, length, and
  offset are all set by direct manipulation. Note the model implication: today
  `GradientFill` stores an ANGLE for linear gradients, which cannot express a start
  offset or length. Expressing the handle line faithfully means storing two points
  (as CSS/SVG gradients do) rather than an angle, with a backward-compatible decode
  from the existing angle. Decide that before building the UI, because it is a model
  change, and check what SVG export currently emits in objectBoundingBox units.
  Accessibility: a direct-manipulation control cannot be the only route — the
  numeric angle/position fields must remain and stay in sync.
- Acceptance: selecting an object with a linear gradient shows an on-canvas handle
  line; dragging its ends sets direction and extent, and stops can be dragged along
  it; the inspector fields update live and remain fully usable on their own. Shift
  constrains the angle. Old documents load with identical appearance. Canvas and
  SVG/PNG/PDF export agree. One undo step per gesture.

### FEAT-033 — Advanced multi-point gradient edited directly on the object
- Type: feature
- Priority: P1 — selected for v2.7 on 2026-10-18
- Area: color · canvas · export
- Status: done — owner accepts initial Mesh and latest radial/Mesh handle updates
  October 19, 2026. Editable Mesh Paint, numeric controls/point actions,
  shape position/radius handles and shared export/strict own-import implemented
  October 18. Owner accepted initial editable functionality October 19; requested
  point selection, persistent popup, radial handles and navigation refinements are
  locally checked and owner-accepted October 19. `GRADIENT-EDITING-v2.7.md` supplements
  `MESH-FILL-VERIFICATION-v2.7.md` with scope, limits and fresh receipts.
- Native naming/selected state checked against Apple accessibilityLabel and
  accessibilityTraits.isSelected: https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)-1d7jv
  and https://developer.apple.com/documentation/swiftui/accessibilitytraits/isselected .
  Actual full keyboard/VoiceOver/display/stress evidence remains a release gate.
- Current owner scope 2026-10-18 supersedes the previous release deferrals:
  include Mesh in v2.7's visual launch story. Preserve the August 19 choice of
  a base color plus layered radial color points. First deliverable: agree the
  shared native/CSS/SVG compositing and re-import contract, prove it on bounded
  fixtures, then add numeric and on-object editing. This is not a Bézier patch
  mesh. Dated work, dependencies and acceptance: `VISUAL-FEATURES-v2.7.md`.
- Repro/Detail: Owner request 2026-08-11: an "advanced" gradient where points are
  added directly on the object, each color's radius is definable, more can be added,
  and the flow of placing and resizing points on the object is smooth. Owner cannot
  recall which program does this.
- Hypothesis: the described interaction is Illustrator's FREEFORM GRADIENT (points
  mode), where colour stops are placed anywhere in the object and each has a spread
  radius. This is a significantly bigger piece of work than FEAT-032 and should not
  be bundled with it. The honest constraint to settle FIRST, before any UI: freeform
  gradients have NO equivalent in SVG or CSS — Illustrator itself rasterizes them on
  SVG export. Given the project's own decision test, that matters more here than the
  canvas experience: a fill that can only export as a raster image is a fidelity
  regression, and this tool exists so things survive the round trip. Options worth
  evaluating before committing: approximate with layered radial gradients (exports
  faithfully, limited), emit an SVG mesh gradient (SVG 2 meshes were dropped from
  the spec and are not supported by browsers — verify current status), or accept
  rasterization with an explicit, visible warning at export. Recommend deciding the
  export contract before writing the editor.
- **OWNER DIRECTION 2026-08-19 — the export question is answered, and it is option
  one: layered radial gradients.** The owner found the CSS "mesh gradient" technique
  (example: csshero.org/mesher) and confirmed it as the intended approach: a solid
  `background-color` plus a stack of `radial-gradient(at X% Y%, hsla(...) 0px,
  transparent 50%)` layers, one per colour point. That is exactly the
  "approximate with layered radial gradients (exports faithfully, limited)" option
  above, promoted from something to evaluate to the chosen direction — which means
  this feature no longer starts from an unanswered question.
  **Why this matters for the fidelity test:** a freeform-looking gradient built this
  way is REAL CSS, not a raster, so it survives the round trip. Each point maps to one
  radial-gradient layer with a position and a radius, which is very close to the
  owner's original description of "points placed on the object, each colour's radius
  definable."
  **Still to verify before any UI, and NOT yet checked:** (a) the SVG story — the same
  idea should express as overlapping shapes with `<radialGradient>` fading to
  transparent, but that has not been confirmed against the exporter or against how
  other tools import it; (b) whether canvas rendering of N stacked radial gradients
  stays interactive (the noise/dissolve tiling work is the precedent to reuse if not);
  (c) how the layer stack round-trips back IN through the CSS/SVG importers, since
  reading it back as one editable freeform fill is the harder half.
  **Scheduled for v2.4 by the owner** (2026-08-19): *"it can be next version since
  we're improving quite a bit in this next release already."* FEAT-032 ships first.
- Current acceptance: editable base and color points with position/radius/color/
  opacity, add/remove/reorder and drag plus numeric keyboard alternatives; one
  Undo per gesture; save/reopen/duplicate/component-state/library behavior; native
  canvas/PNG/PDF and CSS/SVG agreement on non-square, transformed, clipped and
  translucent fixtures; bounded stress performance. EXP-authored round-trip must
  retain points. Arbitrary third-party gradient stacks are not silently guessed
  to be a single mesh. Full gate and source paths: `VISUAL-FEATURES-v2.7.md`.

### FEAT-034 — "Add to Design Language" from the gradient and font controls
- Type: feature
- Priority: P2
- Area: color · type · design-language
- Status: **done — gradient surface delivered by FEAT-045; Inspector font surface
  owner-verified 2026-10-01 with the v2.6 convenience bundle**
- Implementation 2026-10-01: Type section save button shares the existing canvas
  action with menu/context/panel routes; native name sheet, sensible default,
  Cancel without edits, one Undo step, existing document type-style library.
  Current category model remains unfiled; historical candidate status below is
  superseded by the shared category redesign.
- Verification: native save button/name-field AX labels, named 24pt library entry,
  one-step Undo/Redo and saved fixture; model/build pass. Accessible naming checked
  against https://www.w3.org/WAI/ARIA/apg/patterns/button/ (button name/activation).
  Full VoiceOver/FKA and appearance passes not claimed. Shared owner gate:
  `CONVENIENCE-UPDATE-2026-10-01.md`.
- Repro/Detail: Owner request 2026-08-11: an add-to-Design-Language button on the
  gradient control, so adding a gradient does not require opening the Design
  Language panel — while keeping that route too. Owner: "can be the same 'save' icon
  even." Then, immediately after: "oh, and fonts too."
- Hypothesis: this is a consistency fix more than a feature. Colors already have
  multiple ways in (FEAT-001 landed document-model save/pick/recents in the color
  popover, Session 167); gradients and fonts do not, so the app teaches one pattern
  and then breaks it. Reuse the existing save affordance and the same
  `DesignLanguage` entry shape (id, name, status candidate/official/archived, value,
  provenance) rather than inventing per-type flows. Naming is the interaction worth
  getting right: prompt inline for a name with a sensible default, and do not silently
  create unnamed entries that the Design Language panel then has to explain.
- Acceptance: a gradient and a font/type style can each be added to the document's
  Design Language directly from their inspector control, with the same icon and
  interaction as the color path; the entry appears in the Design Language panel with
  a name and candidate status; the panel route still works; one undo step; the
  control is keyboard reachable and its VoiceOver label states what will be saved.

### FEAT-035 — Give the font dropdown the same visual definition as other dropdowns
- Type: feature
- Priority: P2
- Area: inspector · chrome · a11y
- Status: **done — measured and owner verified 2026-08-21.**
- Implementation 2026-08-21: custom popup triggers now share one hover-aware chrome
  and an opaque boundary token. Measured boundary contrast against the dark panel,
  dark raised, light panel, and light raised surfaces is respectively 5.11:1,
  4.82:1, 5.37:1, and 4.89:1. The same opaque token is retained under Increase
  Contrast and the focus ring remains system-owned. Visual verification in both
  appearances and Increase Contrast is owner-verified; measurements and inventory are
  recorded in `docs/ACCESSIBILITY-CONTROL-AUDIT.md`.
- Repro/Detail: Owner report 2026-08-11: since the new font dropdown shipped
  (`FontFamilyPicker`, FEAT-008a), it "fades in too much with the background."
  Owner's framing: style it up to be as defined as the other dropdowns, OR bring the
  other dropdowns up to match — "just with slightly more definition to see easily,
  whichever is easier."
- Hypothesis: the custom popover trigger is drawn as a borderless/plain control
  while the native `Menu`/`Picker` controls around it get the system's bordered
  treatment, so it reads as text rather than as a control. Recommend the second
  option the owner offered — one consistent, slightly more defined treatment across
  ALL dropdowns — because "which control is interactive?" is an affordance problem,
  not a font-picker problem, and fixing only the outlier leaves the rest quietly
  under-defined. Fold this into the FEAT-010 panel pass so it is decided once. This
  is also a real accessibility item, not taste: WCAG 2.1 AA §1.4.11 Non-text Contrast
  requires a 3:1 contrast ratio for the visual boundary of user-interface components
  against adjacent colors. Measure the current boundary contrast before and after,
  in light and dark, and record the numbers — do not eyeball it.
- Acceptance: every dropdown in the inspector shares one boundary treatment whose
  contrast against its background measures at least 3:1 in light mode, dark mode,
  and Increase Contrast; the font picker is no longer the outlier; the measured
  ratios are recorded in this entry. Hover/focus/pressed states are visible and
  keyboard focus rings are unaffected.

### FEAT-036 — Replace the text-case dropdown with an icon control
- Type: feature
- Priority: P3
- Area: inspector · type · a11y
- Status: **done — owner verified 2026-08-21.**
- Implementation 2026-08-21: Case is now one exclusive segmented icon control for
  As typed, Uppercase, Lowercase, Capitalize each word, and Sentence case. Each
  segment has an independent accessible name and supplemental help, the selection
  is indicated structurally as well as by colour, and all four arrow keys move the
  selection. Keyboard, VoiceOver, larger interface type, and Increase Contrast are
  owner-verified.
- Repro/Detail: Owner request 2026-08-11: change the "case" dropdown to the standard
  icons, noting "we've got a good pattern for tooltips as well."
- Hypothesis: a segmented control of the conventional case glyphs (AA / aa / Aa,
  plus none) is the familiar pattern and saves horizontal space in a panel that
  FEAT-010 says is already cramped — so this helps that problem too. The
  accessibility requirement is firm and worth stating because icon-only controls are
  where tools usually fail: each segment needs a programmatic accessible NAME
  (`accessibilityLabel`), and a tooltip is NOT an accessible name. Tooltips help
  sighted mouse users only; they do nothing for a screen-reader or keyboard user and
  are not exposed reliably. So: real labels first, tooltips as an addition (see
  FEAT-037). Also confirm the icons remain distinguishable in Increase Contrast and
  at larger UI type sizes, and that the control is not conveying its state by color
  alone (WCAG 2.1 AA §1.4.1 Use of Color).
- Acceptance: text case is set from an icon segmented control with correct
  accessible names on every segment; the active segment is indicated by more than
  color; the control is keyboard operable with arrow keys; it survives Increase
  Contrast and larger type sizes; tooltips supplement rather than replace the labels.

### FEAT-037 — Tooltip audit across every inspector and tool control
- Type: feature
- Priority: P2
- Area: chrome · inspector · a11y
- Status: **done — code/inventory complete and owner verified 2026-08-21.**
- Implementation 2026-08-21: the committed inventory is
  `docs/ACCESSIBILITY-CONTROL-AUDIT.md`. Ambiguous abbreviations and icon actions in
  the tools strip, top bar, transform, align/distribute, layout, paint, effect,
  typography, grid, and point-selection surfaces now have stable programmatic names.
  The shared rich-tip presenter opens from hover or keyboard focus, is hoverable,
  persists across the pointer gap, and dismisses with Escape. Follow-up 2026-08-21:
  registered control bounds now give adjacent fields priority over an overlapping
  bubble—the prior tip closes immediately when the pointer reaches another control,
  while non-control tooltip text remains hoverable. This implements the code side of
  WCAG 2.1 SC 1.4.13; it has NOT yet been verified with VoiceOver,
  Accessibility Inspector, keyboard-only traversal, or the appearance settings.
- Repro/Detail: Owner request 2026-08-11: audit all the settings labels and add
  tooltips to "even the things we think are common sense." Owner's example is the
  right one — *"'R' for rotate, sure, but 'resize' also starts with an R. So does
  'rectangle'. We assume nothing."*
- Hypothesis: an inventory pass, not an engineering one — enumerate every abbreviated
  label, icon-only button, and unlabelled field across the inspector, tools strip,
  and panels, and give each a tooltip plus a verified accessible name. Two rules to
  hold while doing it, both from the spec rather than preference: (1) a tooltip is
  never the accessible name — screen readers do not reliably expose `help(_:)`
  content, so `accessibilityLabel` must carry the meaning independently; (2) tooltip
  behavior must satisfy WCAG 2.1 AA §1.4.13 Content on Hover or Focus — dismissable
  without moving the pointer, hoverable (the pointer can move onto the tooltip
  without it vanishing), and persistent until dismissed or invalid. macOS's native
  `help(_:)` tooltips do not fully satisfy 1.4.13 on their own; check what the system
  actually provides before promising conformance, and record what was NOT verified.
  Deliverable is a checklist table (control → tooltip text → accessible name → done)
  so the work is resumable across sessions.
- Acceptance: every abbreviated or icon-only control has both a tooltip and a
  distinct accessible name; ambiguous single letters are spelled out ("Rotate", not
  "R"); the audit table is committed to the repo and complete; tooltip behavior is
  measured against §1.4.13 with the result stated honestly, including any gap left by
  the platform. Verified with VoiceOver, keyboard-only, and Increase Contrast.

### FEAT-038 — User-configurable tooltip verbosity
- Type: feature
- Priority: P3
- Area: chrome · settings · a11y
- Status: **done — owner verified at all three levels 2026-08-21.**
- Implementation 2026-08-21: Settings ▸ General now offers Full, Standard, and
  Minimal tooltip detail, persisted app-wide. Minimal means shorter visible copy,
  not fewer reachable controls. The complete description remains the accessibility
  hint at every level, and holding Option temporarily reveals the full explanation.
  The accessible name never changes. Live verification at all three levels remains.
- Repro/Detail: Owner request 2026-08-11, by analogy: like a game's advisor setting,
  where you pick "new to the game" and see all tips, or "familiar with the franchise,
  new to this version" and see only version-specific ones. Owner was unsure how to
  express it; the analogy is clear enough to build from.
- Hypothesis: a small enum in Settings — e.g. Full / Standard / Minimal — with each
  tooltip tagged by level, so the audit table from FEAT-037 gains a column rather
  than needing separate copy. Build it on top of FEAT-037; it is meaningless before
  the audit exists. Two constraints that must not be traded away: (1) lowering
  verbosity may only remove information available elsewhere, never information that
  exists ONLY in the tooltip — otherwise the setting removes an accessibility
  affordance rather than reducing noise; (2) the accessible name is not part of this
  setting and never varies by level, because it is the only thing some users get.
  Worth confirming with the owner whether "Minimal" should mean shorter tooltips or
  fewer tooltips — those are different products, and shorter is likely safer.
- Acceptance: a Settings control chooses tooltip verbosity; the choice persists;
  every level leaves every control's accessible name intact and every piece of
  information reachable somewhere; the default is the level a new user benefits from
  most. Verified with VoiceOver at each level. Blocked by FEAT-037.

### FEAT-039 — EPS import (research first — the platform path is not obvious)
- Type: feature
- Priority: P3
- Area: import · research
- Status: open — research, not committed
- Repro/Detail: Owner request 2026-08-11: "import EPS files (is this possible?)" —
  the question mark is the owner's own, and it is the right instinct.
- Hypothesis / honest constraint: EPS is encapsulated PostScript, a full programming
  language, not a data format — which is why support for it keeps disappearing rather
  than improving. macOS's own EPS handling has been retreating for years: the
  `pstopdf` command-line converter was removed in macOS Ventura, and `NSEPSImageRep`
  is long-deprecated and was never a general-purpose interpreter. So there is very
  likely no supported native path on the macOS 26 SDK, which means the realistic
  options are (a) Ghostscript, which is AGPL — a licensing decision with real
  consequences for a shipped app and one the owner must make, not one to be assumed;
  (b) handling only the common case where an EPS carries an embedded PDF or a
  preview, which covers many Illustrator-authored EPS files and nothing else;
  (c) declining, and documenting why. THIS IS FROM MEMORY AND MUST BE VERIFIED
  against current Apple documentation and the macOS 26 SDK before any of it is
  treated as settled — do not quote these specifics to the owner as confirmed. Note
  that most workflows that "need EPS" are satisfied by PDF or SVG import, which is
  worth checking with the owner before spending anything here. The existing PDF
  importer work is the natural comparison point.
- Acceptance: first deliverable is a verified written finding — what the macOS 26
  SDK actually supports, what Ghostscript would cost in licensing terms, and what
  fraction of real EPS files the embedded-preview path would handle — with sources.
  No implementation commitment until the owner reads it and decides.

### FEAT-040 — Data import (parking lot)
- Type: feature
- Priority: P3
- Area: import · model · research
- Status: parking lot — not scoped
- Repro/Detail: Owner note 2026-08-11: "data import? might be a future addition. Not
  sure on it, but park it."
- Hypothesis: parked deliberately with no design, because the request has at least
  three very different readings and picking one now would be guessing: (a) populating
  repeated component instances from a CSV/JSON table (Figma's "Contents" / Sketch's
  Data plugin — realistic content instead of lorem ipsum, and a genuinely good fit
  for a fidelity tool since it makes the exported artifact more representative);
  (b) importing design tokens as data into the Design Language; (c) charts/data
  visualization, which is a different product. When this comes off the parking lot,
  the first question is which of these the owner meant. (a) is the one that fits the
  project's stated purpose.
- Acceptance: none yet — parked. Revisit by asking the owner which reading they
  meant before any design work.

### FEAT-043 — Line-height unit switch converts the value; arrows step by the unit
- Type: feature
- Priority: P1
- Area: type · inspector
- Status: **done — owner verified 2026-08-19** ("that's fixed and works well").
- Repro/Detail: Owner request 2026-08-19, while verifying Wave 2: *"if the line
  height unit selector, when changed, would adjust the value to match instead of
  just changing the unit. For example, if I've got large text, so the line height is
  64px, switching to × or ems is DRASTICALLY different. Also, especially with the
  ×/no units, I'd love if arrow keys up/down move by decimal point instead of
  forcing whole point stepping."*
- Both halves were true. `lineHeightUnitBinding` wrote the new unit and left
  `lineHeight` alone, so 64px became 64× — with TextKit's `lineHeightMultiple` that
  is a line box thousands of points tall. And the field used the app-wide default
  `numericStepping` step of 1, which is the right step for points and useless for a
  multiplier that lives between roughly 0.8 and 2.
- Fix applied 2026-08-19:
  1. `TextContent.renderedLineHeightPoints` and
     `TextContent.lineHeightValue(for:in:)` in `UI/Typography.swift` — conversion
     lives next to `paragraphStyle(scale:)`, the code that defines what each unit
     MEANS, so the two cannot drift. The unit binding now reads the rendered height
     in points, sets the unit, and writes the converted number back, rounded to 3
     decimals so the displayed 1.40 is not secretly 1.3999 when an arrow steps it.
  2. **`.multiple` divides by the font's NATURAL line height, not by the font
     size.** `NSParagraphStyle.lineHeightMultiple` multiplies the natural line
     height; CSS's unitless `line-height` multiplies the font size. They are not the
     same number, and since this app lays out through TextKit, TextKit's definition
     is the one that has to be inverted. Uses the same
     `NSLayoutManager.defaultLineHeight(for:)` as the existing fixed-line-height
     leading correction, so "natural" means one thing in this file.
  3. `lineHeightStep` — 0.1 for × and em, 1 for px, keeping the app-wide modifier
     relationship (Shift 10×, Option 0.1×), so ×/em give 0.1 / 1.0 / 0.01.
  4. The field's hover/VoiceOver help now states both behaviours.
- **Switching TO Auto is the deliberate exception** and is documented in the code:
  Auto is not a free-floating unit, it IS a value (the font's natural line height),
  so selecting it changes the rendering by definition. The authored number is kept
  untouched there, so switching back off Auto lands on exactly what Auto was
  drawing rather than on a stale number.
- Acceptance: set 64px on large type, switch to × — the text does not move and the
  field shows the equivalent multiplier; switch to em and back to px and land on 64
  again (± rounding). Arrow keys move × and em by 0.1, Shift by 1, Option by 0.01;
  px still moves by 1. Every unit change is one undo step. Exported CSS and the
  `.design` round trip are unchanged in meaning.
- NOT verified: owner has not exercised it; no VoiceOver pass on the revised help
  text; conversion uses the FIRST run's font, consistent with how `.em` already
  renders, so a mixed-size selection converts against the first run — correct but
  worth a look with genuinely mixed text.

### FEAT-041 — Shape tracing / auto-trace (parking lot, with eyes open)
- Type: feature
- Priority: P3
- Area: canvas · vector · research
- Status: parking lot — not scoped
- Repro/Detail: Owner request 2026-08-11, with an accurate assessment attached:
  "how hard would it be to add a 'trace shape'? I can imagine it's a beast since
  Adobe has had this in Illustrator for 7 billion years and it still sucks. Maybe
  include a future parking-lot exploration."
- Hypothesis: the owner's read is correct and worth recording so it does not get
  re-litigated optimistically later. Raster-to-vector tracing is a genuinely hard
  problem with no clean answer — the well-trodden path is Potrace (bitmap → bezier;
  GPL, which carries the same licensing question as FEAT-039) for bilevel images, or
  a colour-quantize-then-trace-each-layer pipeline for full colour, which is where
  quality falls apart. Even a good implementation produces output a designer must
  clean up, which sits awkwardly against "the tool should get out of the way."
  Before any work, the project's own decision test should be applied honestly: does
  tracing make the exported artifact more faithful, or does it just make the canvas
  more impressive? A traced logo is an approximation of something that usually exists
  as a real vector somewhere — so the highest-value version of this request might be
  better PDF/SVG/AI import rather than tracing at all. Worth asking the owner what
  they actually reach for tracing to accomplish.
- Acceptance: none yet — parked. If revisited, start with the question above, not
  with an algorithm.

### FEAT-019 — Notes checkboxes should round-trip as GFM task lists
- Type: feature
- Priority: P3
- Area: export · notes
- Status: done — owner-verified 2026-10-01
- Implementation 2026-10-01: export-time normalization makes bare notes markers
  GFM list items, preserves checked states and existing task syntax, and leaves
  fenced/indented code untouched. Saved notes/editor continuation are unchanged.
  Spec: https://github.github.com/gfm/#task-list-items-extension- (section 5.3).
  Fresh package fixture failed before the change and passes afterward, alongside
  existing semantic HTML goldens. Shared owner gate:
  `CONVENIENCE-UPDATE-2026-10-01.md`.
- Repro/Detail: the notes editor writes checkboxes as `[ ] ` / `[x] ` at the start of a
  line and styles them in place (checked lines strike through). The Handoff Package
  emits notes as live Markdown inside a blockquote, but GitHub-flavoured Markdown needs
  `- [ ] ` to render a task list — a bare `[ ] ` renders as literal text. So checkboxes
  are the one notes affordance that does not survive the round trip.
- Hypothesis: either write `- [ ] ` in the editor (and style the leading `- ` as part of
  the marker so it still reads as a checkbox, not a bullet-plus-brackets), or normalize
  `[ ] ` to `- [ ] ` at package-write time. Prefer the editor, so what is stored is what
  is exported — the model stays a plain String either way.
- Acceptance: a checklist typed in artboard notes renders as a real task list in the
  Handoff Package's orientation Markdown; existing notes with bare `[ ] ` still render
  acceptably; the notes editor's checkbox styling and Return-continuation are unchanged.

### FEAT-020 — Select All Artboards command
- Type: feature
- Priority: P2
- Area: chrome · canvas
- Status: **done — owner verified 2026-08-16 through the contextual Select All
  Artboards → Clean Up workflow.**
- Repro/Detail: Arrange ▸ Clean Up (and artboard Align/Distribute) require 2+ boards
  SELECTED, by deliberate design — they never fall back to acting on the whole page, so
  a stray keystroke cannot rearrange a document. The gap is that tidying a whole page
  therefore means selecting every board by hand, and Select All targets nodes.
- Hypothesis: add `selectAllArtboardsAction:` on `CanvasNSView` (document scope only),
  with an Edit-menu item near Select All, a canvas context-menu entry on empty canvas,
  and a `validateMenuItem` case requiring a non-empty artboard list. Full
  command-coverage wiring per CLAUDE.md; no Inspector control needed (no parameters).
  ⇧⌘A is the conventional neighbour to ⌘A if it is free.
- Resolution: a separate command was unnecessary. The existing Select All behavior is
  contextual: with an artboard selection active, it selects all artboards on the
  current page. The owner confirmed that selection followed by Clean Up works well.
- Acceptance: one command selects every artboard on the active page; Clean Up and
  artboard Align/Distribute then work page-wide in one further step; the command is
  disabled on a page with no artboards and in component-source scope.

### FEAT-012 — Anchored relationships: endpoints as instance paths, stored at the nearest common ancestor
- Type: feature (model)
- Priority: P1 — blocks BUG-008 acceptance, and everything downstream of Chunk I
- Area: model · inspector · export · handoff · import
- Status: done (owner verified 2026-07-28). All five chunks I-a…I-e are written
  and build clean. I-d was confirmed
  in a real export (`tab-test3.exph`: three `aria-controls` resolving to the panel
  with depth-2 chain ids), and I-c's participant display was owner-verified on
  2026-07-24. On 2026-07-27 the anchored, graph, semantic-contract, deterministic
  package, and SVG suites all passed, followed by the full signed Debug app,
  Quick Look, and helper build. The owner-facing duplicate independence,
  save/reopen, Quick Look, relationship, and export matrix passed 2026-07-28.
- DISCOVERABILITY finding, owner 2026-07-24: they first selected the individual tab
  and saw nothing, because a nested tab is not selectable and the participants only
  appear on an ANCESTOR. Selecting the enclosing group shows every participant
  (`participants(from:)` recurses through groups), and selecting the Tab Bar shows
  it plus its tabs — but neither is signposted. Nothing is broken; the affordance is
  just invisible until someone tells you. Candidates when the F2 / panel-IA pass
  lands: surface the anchor's participants when a NON-roled layer inside the anchor
  is selected, rather than showing only `unroledSelectionNote`; or make the Layers
  row for a nested roled component reveal its relationships. Do NOT solve this by
  making nested layers selectable — they exist once per placement, which is the
  whole reason FEAT-012 exists. Both are deliberately runtime-INVISIBLE: the
  exporter still reads the legacy `Node.relationships`, and the switch-over happens
  in I-d. That is what makes it safe to have written them ahead of a build.
- Origin: owner tried to author the APG tabs pattern and could not. Structure was
  a Tab Bar component (role `tablist`) whose children are Tab components (role
  `tab`), placed in an artboard group beside a Tab Panel component (role
  `tabpanel`). Widening the target picker was the obvious-looking fix and is the
  WRONG one — recorded so nobody tries it again.
- VERIFIED against the WAI-APG Tabs pattern, 2026-07-24
  (https://www.w3.org/WAI/ARIA/apg/patterns/tabs/):
  - "Each element that serves as a tab has role `tab` and is contained within the
    element with role `tablist`." The owner's nesting is CORRECT; do not advise
    restructuring it.
  - "Each element with role `tab` has the property `aria-controls` referring to
    its associated `tabpanel` element", and "each element with role `tabpanel` has
    the property `aria-labelledby` referring to its associated `tab` element." So
    the link is tab-to-panel, individual to individual — never tablist-to-panel.
  NOT VERIFIED: whether a single `tabpanel` shared by several tabs conforms. The
  APG describes a 1:1 pairing and says nothing explicit about the shared case;
  this was NOT resolved and FEAT-013 depends on it. Do not assert either way.
- Root cause: a relationship is stored ON THE SUBJECT NODE. The subject here (a
  tab) lives inside the Tab Bar SOURCE, and anything stored in a source applies to
  every placement of it — so all placements of Tab Bar would point at one panel.
  The link has to vary per PLACEMENT, so it cannot live in the source. This is a
  storage problem, not a picker-scope problem. Widening the neighborhood would
  only let someone author a link that cannot export correctly.
- DECISION (owner delegated the mechanism 2026-07-24: "just find the most stable
  and scaleable method"): **a relationship lives at the nearest node that contains
  BOTH of its ends, and addresses each end by instance PATH rather than raw id.**
  For the owner's file the anchor is the artboard group holding Tab Bar and Tab
  Panel; the tab end is `[TabBarInstance, TabOne]`, the panel end is
  `[TabPanelInstance]`. Place that group twice and each copy resolves to its own
  ids — no cross-placement leak, no duplicate DOM ids.
  Why this over the alternatives:
  - It makes the NEIGHBOURHOOD rule fall out instead of being a separate
    constraint bolted on: the neighborhood IS the anchor's subtree. One concept.
  - It is the same machinery Chunk I already needs for "stable instance paths"
    (nested overrides, visibility, DOM ids, import reports), so it is not new
    surface area — it is the planned surface area, reached from the front door.
  - Roles-on-plain-groups (FEAT-014) was considered FIRST and REJECTED as the fix.
    It would not have helped this case at all: the owner's roles are already on
    components, correctly. Logged separately on its own merits.
- CHUNKS, in dependency order. Each is meant to land and be verified on its own.
  - **I-a — `RelationshipEndpoint` path type.** `[UUID]`, innermost-last. Tolerant
    decode so a legacy single `targetID` becomes a one-element path and behaves
    exactly as today. Resolution + validation helpers on `Document`. NO UI and NO
    behavior change: this chunk should be invisible at runtime, which is what
    makes it safe to verify.
    DONE (needs owner build): `RelationshipEndpoint` (an `instanceChain` outermost
    first + a non-optional `nodeID`, so an endpoint cannot be malformed the way a
    bare `[UUID]` could); `NodeRelationship.target` replaces the stored `targetID`,
    which survives as a get/set accessor so every existing call site compiles and
    behaves identically; decode accepts either form; encode writes BOTH, so a v2.1
    file still opens in a v2.0 build and degrades to sibling behavior instead of
    failing to decode. `Document.resolveEndpoint(_:in:)` walks a path, descending
    through component instances via `resolvedChildren` and treating plain groups as
    transparent — a path never names a group, so links survive regrouping — with
    the same depth cap the dependency walker uses so a damaged document terminates.
  - **I-b — Anchored storage + migration.** Move relationships off the subject node
    onto the anchor. Add the anchor container, decide it by nearest-common-ancestor
    at author time, and migrate existing node-stored relationships (subject and
    target already share a parent today, so every existing one migrates to that
    parent without ambiguity). Repair anchors on move, regroup, ungroup, delete,
    and component-source deletion — the same paths that already repair
    `nestedStateOverrides`.
    DONE (needs owner build): `AnchoredRelationship` (kind + subject endpoint +
    target endpoint). THREE anchor stores, because three things can contain both
    ends — `Node.anchoredRelationships` (groups),
    `ComponentSource.anchoredRelationships`, and `Document.anchoredRelationships`
    as the top-level fallback. Authoring will never create the document-root case
    (the neighborhood rule requires a group), but migration can, so it exists
    rather than silently dropping a legacy link. A subject may name the ANCHOR
    ITSELF, which is how a component's own relationships are expressed — the
    element carrying the role hosts the instance, so it IS the anchor — needing no
    special case in the data, only `endpointNamesAnchor(_:anchorID:)`.
    `migrateRelationshipsToAnchors()` runs at decode and is ADDITIVE: the legacy
    `Node.relationships` and `a11y.rootRelationships` are left intact and still
    encoded, so a wrong migration is recoverable rather than destroying a document
    the first time it is saved. Idempotent, with dedupe on (kind, subject, target)
    and NOT on `id` — `id` is freshly minted each run and would have defeated the
    check, a bug that would only surface as slow duplication over many open/save
    cycles. `nearestCommonAncestorGroup` considers GROUPS only: a legacy
    relationship could only ever address a sibling, so it never crossed an instance
    boundary, and treating instances as containers would invent nesting the stored
    data does not have.
    STILL TO DO in I-b: anchor REPAIR on move, regroup, ungroup, delete, and
    component-source deletion. Deferred on purpose — nothing reads the anchored
    form until I-d, so a stale anchor cannot affect anything yet, and repair is far
    easier to write against the authoring UI I-c adds than against nothing.
  - **I-c — Authoring UI.** The subject picker must now reach INTO nested instances
    (selecting one tab inside Tab Bar), and the target picker likewise, both scoped
    to the anchor's subtree. Keeps FEAT-011 wording and the role annotation already
    shipped. This is where the owner can finally test the tabs pattern.
    DONE (needs owner build): the inspector no longer authors "the selected node's
    relationships" — it authors the ANCHOR's, and lists a block per PARTICIPANT.
    A participant is anything roled that the selection can reach: the selection
    itself, the component root in source scope, and every roled component nested
    inside the selection. That is what makes one tab inside a placed Tab Bar
    authorable even though it cannot be selected — which was the blocking problem.
    `relationshipEndpoints(in:chain:depth:)` builds the pickable ends: groups are
    transparent (a path never names one, so a link survives regrouping), and
    component instances contribute themselves plus ONLY their roled descendants.
    That last rule is deliberate — an unroled layer inside a component is that
    component's private business, and linking to one from outside couples two
    components at a level that breaks the moment either is edited, while a
    component's roled parts are its public semantic surface and the only thing ARIA
    has any use for out here. A target that no longer resolves stays SELECTABLE as
    "Missing layer" instead of silently reverting to None.
    `Document.hasRelationshipParticipant(in:)` now backs the Object-menu item, the
    canvas context menu, AND the inspector, replacing three separate copies of the
    same test — the arrangement that lets a menu and a panel drift apart.
    NOT YET: export still reads the legacy `Node.relationships`, so links authored
    this way persist and round-trip but do NOT appear in exported HTML until I-d.
    Verify I-c on authoring and persistence only.
  - **I-d — Export.** Resolve paths to emitted DOM ids. Note
    `SemanticHTMLIdentity.nodeDOMID(_:instanceID:)` takes ONE instance id, so ids
    collide at nesting depth 2+ — this chunk must widen it to a path and therefore
    CLOSES the roadmap's "replace ambiguous raw descendant ids with stable instance
    paths" item. Handoff Package and Quick Look ride the same resolution.
    DONE (needs owner build): `nodeDOMID(_:chain:)` composes an id from the whole
    instance chain, outermost first. Depth-1 output is UNCHANGED, so existing
    exports keep their ids and only the previously-colliding depth-2+ cases move.
    `render`, `collectDOMIDs`, and BOTH CSS emitters (`append`, `appendState`) now
    carry the chain — the CSS half matters as much as the HTML: a selector minted
    from a single instance id stops matching its element at depth 2, which would
    have been a silent styling bug rather than a loud one.
    Relationships are now READ FROM ANCHORS, not from `Node.relationships`.
    `anchoredAttributes(...)` resolves one anchor's entries into attributes keyed by
    the DOM id of the element that must carry them, and `render` passes that map
    down so a subject simply looks itself up. Anchors encountered: the document root,
    any group holding entries, and every component source. Reading only the anchored
    form is what makes a DELETE actually delete — emitting both would let a stale
    legacy entry resurrect an attribute the designer removed. Nothing is lost,
    because migration writes an anchored twin at decode.
    The BUG-008 prohibition moved to the point of EMISSION, where the host's role is
    known: `aria-labelledby` on a roleless element is dropped with a
    `prohibitedRelationship` issue, while the two GLOBAL properties are emitted.
    The now-dead legacy `relationshipAttributes` was deleted rather than left in
    place, so there is exactly one read path.
    NOT DONE: I-e's headless checks.
  - **I-e — Fidelity + checks.** Headless coverage for: same group placed twice
    resolving independently; anchor repaired on regroup/ungroup/delete; an endpoint
    whose path no longer resolves reported as `unresolvedRelationship` rather than
    silently dropped; no duplicate ids at depth 2.
    DONE (needs owner build): the REPAIR half, which was the urgent part —
    `CanvasView.ungroup` used to replace a group node with its children and take
    its `anchoredRelationships` with it, destroying authored semantics on an
    ordinary edit with no warning. Entries are now HOISTED to whatever still
    contains both ends: the enclosing group, or the scope root via
    `commitNodes(appendingRootAnchors:)` so the whole thing stays ONE undo step.
    Endpoints need no rewriting, because a path names component instances only and
    never groups. GROUPING needs no repair at all for the same reason — a pleasant
    consequence of the path design, now covered by a check so nobody "fixes" it.
    Explicit DELETE drops relationships naming the removed subtree at either end
    (`Document.removingAnchors(referencing:)`), collected over the whole subtree so
    deleting a group also clears links to layers inside it. Deliberately keyed to a
    specific id set rather than "prune anything unresolved" — a mid-edit tree can be
    briefly unresolvable and a general sweep would eat real work.
    `scripts/AnchoredRelationshipCheck.swift` + `verify_anchored_relationships.sh`
    cover: groups transparent to paths, duplicate independence (BUG-010),
    delete precision, ungroup hoisting, depth-2 id uniqueness with depth-1 output
    unchanged, and migration being lossless AND idempotent.
    NOT DONE: MOVE repair (dragging a node out of its anchor's subtree still strands
    the link — it now reports as orphaned rather than vanishing, which is the
    important half), and the UI to see and clear orphaned entries (BUG-012's
    follow-up).
- Acceptance: author `tab → controls → tabpanel` across two sibling components in
  one group; place that group twice; both copies export correct, distinct,
  non-colliding `aria-controls` / `aria-labelledby`; regroup and ungroup without
  losing links; save/reopen; no cross-placement leakage.

### FEAT-013 — Relationships that vary by component state
- Type: feature (model)
- Priority: P3 — NOT needed for the tabs file after all (see resolved question below); depends on FEAT-012
- Area: model · export · handoff · a11y
- Status: LOGGED 2026-07-24, NOT STARTED
- Origin: owner's Tab Panel is ONE `tabpanel` component holding three text areas
  with two hidden — and confirmed the hiding is deliberate: those are component
  STATES, not three separate panels. That is a coherent model, but it means the
  panel's accessible name has to change with the active state: `aria-labelledby`
  should name whichever tab is currently selected.
- Why it fits EXP rather than fighting it: states are already override-diffs
  against the base, and the exporter already emits `data-state` per active state.
  A relationship that lives in the state diff says exactly the right thing in
  handoff — "in state Tab Two, this panel is named by Tab Two" — without EXP ever
  storing behavior or shipping JS. That is the whole thesis of the file format.
- OPEN QUESTION — NOW RESOLVED, 2026-07-24, and the answer is that FEAT-013 is NOT
  the fix for tabs. Verified against the APG Tabs pattern
  (https://www.w3.org/WAI/ARIA/apg/patterns/tabs/): "Each element that CONTAINS THE
  CONTENT PANEL FOR A TAB has role `tabpanel`", and "when the user activates one of
  the other tab elements, the previously displayed tab panel is HIDDEN, the tab
  panel associated with the activated tab BECOMES VISIBLE." So the pattern has one
  panel PER TAB, all present, with visibility toggling between them — which is
  exactly what a real tabs widget renders.
  That reframes the owner's structure rather than blocking it. Their tab panel
  component holds three text areas with two hidden, modelled as three component
  STATES. Semantically those three areas already ARE three tabpanels; the "states"
  are the visibility toggle the pattern describes. The right structure is three
  roled panels (three instances of a Panel component, each with its own text
  override — supported today at the top level), one per tab, 1:1. That exports
  statically with no dynamic attributes and needs nothing from FEAT-013.
  The reason one shared panel does not work is concrete: `aria-labelledby` on the
  panel must name the ACTIVE tab, so with three tabs it would have to change at
  runtime. Not expressible statically, and EXP ships no JS.
- STILL WORTH BUILDING, for a different reason: a relationship that legitimately
  varies by state — a disclosure whose description differs when expanded, an input
  whose helper text becomes an error message. Those are genuinely per-state and
  have no structural workaround. Re-scope this entry to those cases; do NOT justify
  it with tabs.
- Acceptance: a relationship can be authored per state; the base and each state
  round-trip; export emits the base attribute plus per-state guidance; the handoff
  reads as a sentence a developer can implement; nothing is emitted that implies
  EXP is producing behavior.

### FEAT-014 — Let a plain group carry an ARIA role
- Type: feature (model)
- Priority: P2
- Area: model · inspector · export · a11y
- Status: LOGGED 2026-07-24, NOT STARTED
- Detail: `Node` has no `a11y` at all — only `ComponentSource` does. So a role can
  ONLY be carried by a component instance, which is an EXP artifact, not an ARIA
  one: in ARIA any element may carry a role. The practical cost is that a designer
  must componentize a wrapper just to say "this is a list" or "this is a region",
  and every group that is not a component exports as an unroled `<div>` whose
  implicit role is `generic` — which is exactly the population BUG-008 had to
  suppress relationship offers on.
- Explicitly NOT the fix for FEAT-012. It was considered first and rejected: the
  owner's roles were already on components and correctly placed, so this would
  have changed nothing about their blocked case. Recorded here on its own merits.
- Design question to settle first: precedence when an INSTANCE node carries a role
  and its source also does. Options are node-overrides-source, source-wins, or
  forbid the combination. Pick one deliberately and write it down — an ambiguous
  precedence rule here would rot quietly for years.
- Acceptance: a group can be given any curated role; the inspector offers the same
  picker it offers a component; export emits the role on the group element; the
  containment advice and relationship rules treat it exactly like a roled instance;
  old files decode unchanged.

### BUG-008 — Relationship authoring offers ARIA kinds on layers that cannot carry them
- Type: bug
- Priority: P1 (soon)
- Area: model · inspector · export · a11y
- Status: done (owner verified 2026-07-27). Shipped together
  with FEAT-011 as the owner sequenced. What landed:
  - `NodeRelationship.Kind.isProhibitedWithoutRole` — true for `labelledby` ONLY.
    The doc comment spells out why the other two are not the same case, so nobody
    "tidies" the three into one rule later.
  - `A11ySemantics.rootRelationships` — the component's OWN relationships, stored
    on the SOURCE (tolerant decode; absent in every pre-v2.1 file). Owner chose
    the "component root row in the source editor" option over authoring on a
    placed instance, so these are part of the component CONTRACT and two uses
    cannot drift apart.
  - Inspector: `layerRelationshipKinds` now reads the selected layer's OWN
    effective export role (`effectiveExportRole(of:)` — an instance carries its
    source's role, everything else has none), not the enclosing source's. The
    Relationships section splits into "This component" and "This layer"; the
    layer block appears only when that layer has a role of its own or already has
    authored relationships. A note under a roleless layer distinguishes the
    prohibited case from the merely-pointless one.
  - Exporter: `relationshipAttributes(hostRole:authored:)` drops a prohibited
    naming attribute and raises a `prohibitedRelationship` fidelity issue;
    root relationships are emitted on the instance-hosting element, resolved
    per-instance so two uses never cross-link.
  - `Document.flattened` carries root `controls`/`describedby` onto the group
    that replaces a deleted source's instance (retargeted via the existing
    id map) and drops root naming, which is invalid on a roleless group.
  - Menu validation updated in BOTH `MainWindow` and `CanvasView` so the Object ▸
    Relationships… item and the panel can never disagree.
  - Document-scope authoring + the NEIGHBOURHOOD rule (added same day, after the
    owner pointed out that a tab and its panel are two PLACED instances, so
    nothing was testable without it). Relationships now render on the canvas for
    any layer with a role of its own. Targets come from the nearest enclosing
    GROUP and there is NO artboard fallback — owner call: an artboard fallback
    quietly reintroduces the long-list problem and makes the rule change with
    context, whereas "things you connect live in a group together" is one rule
    that always holds, and it is how the owner already works ("I put them in
    groups already because I don't want to accidentally move the tab titles away
    from the tab content"). An ungrouped selection gets an INSTRUCTION naming
    ⌘G, not an empty dropdown; already-authored links are kept and still export,
    and the note says so. Targets walk into groups but NOT into component
    instances, since a layer inside another component is not addressable from
    outside — its id is minted per instance at export. The picker annotates each
    target with its role ("Panel One — Tab Panel") so choosing is not guesswork.
  Real-world acceptance was initially blocked by FEAT-012 because the required
  tab → panel link crosses a component boundary and varies per placement. That
  path is now built, and the owner verified this bug's acceptance behavior on
  2026-07-27. Widening the picker globally remains explicitly not the fix.
- Repro/Detail: Owner report 2026-07-24. Editing a component categorized Tab
  Panel, EVERY layer inside it offers Labelled By and Described By — a decorative
  rectangle, a background group, any text layer.
- VERIFIED against WAI-ARIA 1.2 / MDN — 2026-07-24, EXTENDED 2026-07-24 (2nd session):
  1. ARIA roles do NOT inherit. Each element has its own role, explicit or
     implicit; nothing cascades to descendants. So deriving a layer's available
     relationship kinds from its CONTAINER's role has no basis in the spec.
  2. An unroled group/rectangle exports as `<div>`, whose implicit role is
     `generic`. MDN on the generic role: "Because the generic role is nameless,
     the aria-labelledby and aria-label attributes are prohibited," and
     aria-labelledby lists `generic` among the roles it is NOT supported on. So
     the offer is not merely noisy — the attribute is invalid there. The same
     sentence also prohibits `aria-roledescription` and
     `aria-brailleroledescription` on `generic`; EXP emits neither, so nothing to
     do there. https://developer.mozilla.org/en-US/docs/Web/Accessibility/ARIA/Reference/Roles/generic_role
  3. None of EXP's curated roles are in the naming-prohibited list
     (caption, code, deletion, emphasis, generic, insertion, mark, paragraph,
     presentation/none, strong, subscript, suggestion, superscript, term, time),
     so every category EXP offers does support naming. Only the NO-ROLE case is
     the problem.
  4. tabpanel + aria-labelledby is CORRECT and expected — the WAI-APG tabs
     pattern labels the panel by its tab, and `SemanticHTMLContract` already
     lists `.labelledByRelationship` as a requirement for tabpanel. Do not
     remove it.
  5. CORRECTION — `aria-controls` IS global. This entry previously assumed it was
     not, and planned to enforce a supported-roles list. There is no such list to
     enforce. MDN: "The global `aria-controls` property…"; Associated roles:
     "Used in **ALL** roles."
     https://developer.mozilla.org/en-US/docs/Web/Accessibility/ARIA/Reference/Attributes/aria-controls
  6. `aria-describedby` IS global and carries NO role prohibition. MDN: "The
     global `aria-describedby` attribute…"; Associated roles: "Used in **all**
     roles. Usable in all HTML elements as well."
     https://developer.mozilla.org/en-US/docs/Web/Accessibility/ARIA/Reference/Attributes/aria-describedby
  7. CONSEQUENCE — the three kinds are NOT the same kind of problem, and the fix
     must not flatten them into one rule:
     - `labelledby` on an unroled layer is a CONFORMANCE violation. Authors MUST
       NOT set a prohibited property (WAI-ARIA 1.2 §5.2.5). Suppress the offer and
       never emit the attribute.
     - `describedby` and `controls` on an unroled layer are spec-VALID. They are
       merely pointless: a `generic` element is nameless and, per MDN, is exposed
       to accessibility APIs only "so that assistive technologies can gather
       certain properties such as layout and bounds" — so a description hung on it
       has no named thing to attach to, and `aria-controls` only means anything on
       an element a user can actually operate. Treat these as a QUALITY default
       (do not offer them on unroled layers, do not invent them) rather than as a
       prohibition. UI copy and fidelity issues MUST NOT call them invalid.
  NOT VERIFIED — stated explicitly so it is not mistaken for settled:
  - WAI-ARIA 1.2 §6.5 "Global States and Properties" was NOT read verbatim; the
    W3C TR fetch truncated before that section. The globality claims in 5 and 6
    rest on MDN, which cites https://w3c.github.io/aria/#aria-controls and
    #aria-describedby. Re-read the spec text before relying on this for any
    stricter rule than "do not offer by default."
  - No screen-reader behavior was tested. Whether VoiceOver/NVDA/JAWS actually
    announce a description on a generic div is an implementation question, not a
    spec one; nothing above depends on the answer.
  - MDN's generic-role line "If a global ARIA state and property is set, `generic`
    or `none` will be ignored, and the implicit role of the element will be used"
    was read but NOT resolved. It concerns an EXPLICITLY authored
    `role="generic"`/`role="none"`, and EXP emits neither. Do not build on it.
- Root cause / modeling gap: `availableRelationshipKinds` reads
  `document.model.source(for: sid)?.a11y.role` — the CONTAINER's role — and
  offers those kinds on every node in the source. But the exporter puts
  `source.a11y.role` on the element hosting the INSTANCE, so every layer inside a
  source is an unroled div. Meanwhile `relationshipControls` only renders in
  `.source` scope. Net effect: the kinds are offered exactly where they are
  invalid, and there is currently NO conformant place to author the component's
  own relationships, because the element that carries the role is the instance
  and that is not selectable from inside the component.
- Proposed fix: derive kinds from the node's OWN effective export role —
  a `.instance` node uses its source's role, any other layer has no role and so
  offers nothing — and give the component's own relationships a home (either
  author them on a placed instance in document scope, or add an explicit
  "component root" row in the source editor that stands for the instance
  element). Keep already-authored relationships visible and editable regardless,
  so nothing is stranded. Emit nothing for a layer with no role.
  Per finding 7, the SUPPRESSION reason differs by kind and the code should say
  so: `labelledby` is suppressed because it is prohibited, `describedby` and
  `controls` because they are meaningless on a nameless container. No
  supported-roles gate is needed for `aria-controls` — it is global (finding 5).
- Design constraint — RELATIONSHIP SCOPE ("neighborhood", not global). Owner
  call 2026-07-24: once a component can point at something outside itself, the
  target list must NOT be the whole document. Scope it to the nearest meaningful
  container — the enclosing artboard, or an enclosing group — because a real
  document with hundreds of components would otherwise produce novel-length
  dropdowns that are unusable for everyone and actively hostile with a screen
  reader or keyboard. This also matches the DOM reality: `aria-labelledby` and
  friends are id references resolved within a document, and EXP already reports
  an `unresolvedRelationship` fidelity issue when a target lands outside the
  exported artboard (`SemanticHTMLExporter.relationshipAttributes`) — so
  artboard-scoping the PICKER simply stops people authoring links the exporter
  is going to reject anyway.
  Today `relationshipTargets` collects from `relationshipSourceNodes`, i.e. the
  current source's own children, so the scaling problem does not exist yet — it
  appears the moment this fix opens targets up. Decide the scope rule in the
  SAME change, not after. Sketch: default to the enclosing artboard, narrow to
  the enclosing group when one exists, show the container's name in the picker
  so the boundary is visible, and keep an already-authored out-of-scope target
  selectable-but-flagged rather than silently dropping it.
- Acceptance: no relationship kind is offered on a layer that would export as an
  unroled div; a Tab Panel component can still be labelled by its tab; existing
  authored relationships survive and remain editable; the semantic export emits
  no `aria-labelledby` on a `generic` host; the target picker is scoped to the
  artboard/group rather than the document and stays usable at 100+ components;
  headless check covers each case.

### FEAT-011 — Plain-language relationship UI (translate ARIA out of the interface)
- Type: feature
- Priority: P2
- Area: inspector · a11y · content design
- Status: WRITTEN 2026-07-24, NOT YET BUILT OR OWNER-VERIFIED. Shipped inside the
  BUG-008 change as sequenced. `NodeRelationship.Kind.friendlyLabel(for:)` and
  `.friendlyHelp(for:)` carry the wording; `label` is now documented as
  internal-only (undo action names, diagnostics) and no longer reaches the
  inspector. Owner chose HELP-TIP-ONLY for the raw attribute: the plain-language
  phrase is the primary label, the literal `aria-*` name appears in the hover tip
  and the VoiceOver hint, and nothing extra is added to the row — which also
  keeps FEAT-010's cramped-panel problem from getting worse.
  Wording that shipped: Tab ▸ controls = "Opens this panel"; button/link/menuitem/
  option ▸ controls = "Opens or changes"; otherwise "Operates". Tab Panel ▸
  labelledby = "Named by its tab"; dialog/alertdialog = "Named by its title";
  otherwise "Gets its name from". describedby = "Helper or error text" on form
  controls, "Extra explanation" elsewhere.
  STILL TO REVIEW: the wording has NOT been read back against every WAI-APG
  pattern — only tab/tabpanel and the dialog naming case were checked, since
  those are the ones a rename could make factually wrong. The generic phrasings
  are content-design judgment, not verified spec claims.
- Repro/Detail: Owner insight 2026-07-24, and it is a good one: "I was confusing
  labelled by as only being relevant to form elements... I bet others would be
  confused as well." Working inside tab-one's content, the expected mental model
  was "link/connect this to the tab nav item" — not "labelled by." The owner has
  a11y training and still finds Described By hard to hold onto; most designers do
  not think in ARIA vocabulary at all.
- Detail: keep the functionality and the emitted attributes exactly as they are —
  change only the words, and make them context-aware. The ARIA token should be
  secondary/on-hover for people who want it, not the primary label.
  Sketch, to be refined:
  - `controls` on a Tab → "Opens this panel" (aria-controls)
  - `labelledby` on a Tab Panel → "Named by its tab" (aria-labelledby)
  - `labelledby` generally → "Gets its name from…" with the hint that the target
    is the visible text a screen reader will read as this thing's name
  - `describedby` → "Extra explanation" / "Has helper text…" — framed as the
    hint, error, or helper text read AFTER the name, which is the part that is
    hard to remember
  Show the role-specific phrasing when the role is known, fall back to the
  generic phrasing otherwise, and keep the literal attribute in the help tip so
  the mapping stays learnable rather than hidden.
- Acceptance: no ARIA attribute name appears as a primary label; each phrasing is
  correct for the role in context; the underlying attribute is discoverable on
  hover and in the handoff; VoiceOver reads the friendly label; wording reviewed
  against the WAI-APG pattern for each role so nothing is renamed into being
  wrong.
- Note on standards language: the ADA does not specify ARIA. The applicable
  technical standards are WCAG 2.1 AA (DOJ Title II rule, Section 508,
  EN 301 549) plus WAI-ARIA 1.2 and ARIA in HTML. Use those names in docs and
  UI copy rather than "ADA compliant."
- SEQUENCING — ships WITH the component-classification work, not after it. Owner
  call 2026-07-24: roll this in as soon as work starts on adjusting and verifying
  the component classification / role authoring surfaces (BUG-008 and the
  remaining Chunk I containment items). The reasoning is sound — those changes
  are already rewriting when and where each relationship kind is offered, so
  rewording them at the same time costs almost nothing extra, whereas doing it
  later means touching the same views twice and shipping one release where the
  offers are correct but still unreadable to most designers. Treat FEAT-011 as
  part of that work's definition of done, not as a follow-up ticket.

### FEAT-009 — Per-corner radius ("Advanced") for Auto Padding / Auto Layout groups
- Type: feature
- Priority: P2
- Area: model · inspector · canvas · export
- Status: open
- Repro/Detail: Owner request 2026-07-24. An auto-padding group draws its own
  background with a single `cornerRadius`. Rectangles already support four
  independent corners; auto groups should match, behind the same "Advanced"
  disclosure so the simple case stays one field.
- Hypothesis: mostly mirroring work — the pattern already exists end to end.
  `RectangleShape` has `cornerRadii: CornerRadii?` plus
  `effectiveRadii { cornerRadii ?? CornerRadii(all: cornerRadius) }`, and the
  inspector already has the disclosure (`cornersAdvancedOpen`, the `cornerField`
  helper, and the "Matching all four snaps back to the single Corner field."
  hint) in `shapeControls`. Add the same optional field + `effectiveRadii` to
  `AutoPadding` with a tolerant decode, then update the draw and emit sites:
  `CanvasView.swift:~4892` (`pad.cornerRadius * z`), `PanelDock.swift:~793`
  (component preview thumbnail), `ExportRenderer.swift:~284/291` (SVG `rx`, plus
  the inset stroke radius), and `SemanticHTMLExporter.swift:~1025`
  (`border-radius`). Reuse whatever rounded-path builder the rectangle per-corner
  drawing already uses rather than writing a second one.
  `AutoLayoutEngine.swift:~210` (`pad.cornerRadius = style.corner`) converts a
  background child into auto padding — decide there whether a per-corner
  rectangle promotes its four radii.
- Acceptance: four corners settable and independent; matching all four collapses
  back to the single field; canvas, component preview, SVG, and semantic HTML all
  render the same shape; old documents decode unchanged; one undo step per edit;
  fields keyboard reachable with correct VoiceOver labels.

### FEAT-010 — Inspector/panel responsiveness pass + user type-size preference
- Type: feature
- Priority: P2
- Area: chrome · inspector · a11y
- Status: **done — shared polish pass owner-verified 2026-08-21; first
  effects-field slice owner-verified 2026-08-16.**
- Repro/Detail: Owner report 2026-07-24 with screenshot. At the right panel's
  DEFAULT width, the left edge of most rows sits very close to — or slightly
  clipped by — the panel edge, and the right scrollbar crowds the controls.
  Wanted: panel layouts that flex instead of assuming one width. Controls should
  be able to drop below their label when horizontal space runs out rather than
  truncating, sections should reflow at narrow widths, and the whole thing needs
  to survive a user-chosen larger UI type size.
- Hypothesis: the rows are built as fixed `HStack`s with fixed-width `TextField`s
  (`.frame(width: 56)` is used throughout), so they cannot reflow. Likely shape:
  a shared adaptive row container that switches label-beside → label-above under
  a width threshold via `ViewThatFits` or a measured container width, plus
  auditing the fixed frames into min/ideal widths. The type-size preference
  should ride Dynamic Type / the existing `EXPType` scale rather than a bespoke
  multiplier, so it composes with the system accessibility settings EXP already
  promises to follow. Reserve gutter space for the scrollbar.
- Acceptance: no clipped labels or controls at the default panel width; panels
  remain usable when narrowed and when the user raises the UI type size; nothing
  truncates without an accessible full value; VoiceOver order stays correct in
  both the beside and above arrangements; verified in light/dark and increased
  contrast.
- Fit: owner suggested "another polish version soonish" — sequence it as its own
  polish release alongside the F2 panel/tool-discoverability pass rather than
  squeezing it into v2.1.

- **OWNER ADDITIONS 2026-08-11 — scope grows from "responsiveness" to
  "responsiveness + hierarchy."** Owner: *"I want to take a close look at the
  properties panel and get some polish and clearer hierarchy."* Three specifics:
  1. **The Flip buttons "always just get lost."** A discoverability failure, not a
     spacing one — flip is a common action with no visual weight and no obvious
     group to belong to. Likely wants to sit with the other transform controls
     (rotate, dimensions) rather than floating among unrelated rows.
  2. **"A lot of elements/buttons/alignment that doesn't feel intentional."** The
     panel has accumulated per-section layouts. The fix is a small set of shared row
     patterns applied everywhere, which is also the prerequisite for FEAT-023's
     effect-row rework and FEAT-035's dropdown treatment — do those three together
     so the panel is decided once rather than three times.
  3. **Multi-column controls crush their labels** — "the text ends up only having
     about 2 letters of space so breaks out into 3 or more lines." Concrete evidence
     for the fixed-`HStack`/`.frame(width: 56)` hypothesis already recorded above,
     and the strongest argument for the label-beside → label-above reflow.
- Related entries to land in the same pass: FEAT-035 (dropdown definition +
  §1.4.11 contrast), FEAT-036 (case control as icons, which also reclaims width),
  FEAT-037 (tooltip audit), FEAT-023 (effect row layout), and the already-logged
  ROADMAP refinement-backlog item *"Inspector 'Align' row layout — the Align-to
  dropdown sits too close to the distribute buttons; owner mis-clicked distribute
  when reaching for the dropdown."* That mis-click is the same class of problem as
  the Duplicate/Delete adjacency in FEAT-023: destructive or hard-to-undo controls
  placed next to the ones people reach for constantly.

- **FIRST SLICE 2026-08-16 — Noise/Dissolve Advanced fields.** Owner supplied a
  concrete screenshot: Frequency, Octaves, and Seed stayed at a fixed 40pt even when
  the panel widened, labels sat beside the fields, and Frequency displayed at most
  two decimals despite meaningful 0.001 differences. Replaced that one-off row with
  two flexible columns and labels above the controls; fields now consume the panel's
  available width, use full labels, and use monospaced digits. Frequency displays
  three decimals, accepts values down to 0.001, steps by 0.01, and Option-steps by
  0.001. Visible labels are hidden from accessibility because each field retains its
  full programmatic label, preventing duplicate VoiceOver stops. Full app Debug build
  passed; the owner confirmed the revised fields work much better. This does NOT close
  FEAT-010: the shared adaptive-row pattern, remaining
  inspector sections, type-size preference, appearance/contrast pass, and owner visual
  verification of those later slices remain.

- **SHARED PASS 2026-08-21.** Settings ▸ General now provides Compact, Standard,
  and Large interface type, applied consistently to docked panels, floating trays,
  the source editor, and Settings through SwiftUI dynamic type. Shared fields,
  segmented controls, and compact buttons scale with that choice. Flip is now a
  visible Horizontal / Vertical pair in the transform hierarchy. Shadow labels no
  longer collapse into abbreviations, the Align-to and Distribute groups remain
  spatially distinct, and FEAT-023/035/036/037/038 use the same shared control
  patterns instead of adding one-offs. The owner verified narrow widths, all three
  type sizes, light/dark, Increase Contrast, and VoiceOver order.

### FEAT-008 — Font picker: remember scroll position, plus "Fonts used" and "Recent fonts" filters
- Type: feature
- Priority: P1 for v2.3 discovery/design
- Area: inspector · chrome
- Status: **done — fully owner-verified 2026-08-21, including VoiceOver**
- Repro/Detail: Owner request 2026-07-24. Changing a font means scrolling the
  whole font list from the top every single time. Designers routinely have
  hundreds of families installed, so the list is long and the same handful of
  faces get used over and over.
  Wanted: (a) the picker reopens where it was — scrolled to, and highlighting,
  the currently applied font rather than the top of the list; (b) a **Fonts
  used** filter scoped to the current document, built from the faces actually
  referenced by text nodes, component sources, and type styles; (c) a **Recent
  fonts** filter persisted across sessions (app-level, not per document).
  ADDED 2026-07-24 after using (a): (d) **type-to-jump** — start typing a name and
  the list jumps to it, the behaviour every long list in macOS has and the thing
  that makes a few hundred families genuinely navigable; (e) a **search/filter
  field** over the same list. Owner's words: "some ideas for the improvements for
  v2.2 including some filtering, or start typing to jump to a font." Both belong on
  `FontFamilyPicker` alongside (b) and (c) — four filters over ONE list, not four
  controls. Owner also reported the shorter popover "scrolls better with more
  control" than the old full-length menu, so the fixed 320pt height is a deliberate
  keeper rather than an arbitrary number.
- Hypothesis: (a) is the cheap, high-value half and could ship on its own —
  scroll-to-current-selection on open is a small change and fixes the daily
  irritation. (b) reuses the same document walk the Design Language panel and
  the handoff type audit already do to enumerate faces in use. (c) needs a small
  UserDefaults MRU list, capped, deduped by family.
- Owner scope decision 2026-08-05: do not implement (b)–(e) for v2.2. The owner
  has additional font-filter ideas and wants to mock up and test the combined
  design before deciding whether it works or whether every mechanism should ship.
  v2.3 therefore begins with discovery/design, not with the four remaining ideas
  treated as an already-approved UI specification.
- Acceptance: opening the picker lands on the current font with it visibly
  marked; the two filters narrow the list and are reachable by keyboard with
  correct VoiceOver labels; filter choice persists sensibly between openings;
  an empty "Fonts used" or "Recent" state explains itself rather than showing a
  blank list. **Revalidate this acceptance contract against the owner's v2.3
  mockups before implementation; it is not frozen.**
- Fit: first-priority **v2.3 discovery/design**, followed by implementation only
  after the filter/navigation model is tested. It is not a v2.2 release gate.
- **(a) PULLED FORWARD into v2.1, WRITTEN 2026-07-24, needs owner build.** Owner
  call: keep v2.1 focused but take the cheap relief now.
  Implemented as `UI/FontFamilyPicker.swift`, a shared popover replacing the two
  `Menu`-of-`Button` call sites in the inspector (single text, and the
  multi-selection Type section).
  WHY NOT A PLAIN `Picker`: it would give scroll-to-selection and a checkmark for
  free, but menu items in a SwiftUI `Picker` do not reliably render in a custom
  face, and seeing each family SET IN ITSELF is most of the value of a typeface
  list in a design tool. Trading that away for free scrolling would have been a
  quiet regression in exactly the thing the control is for. A popover +
  `ScrollViewReader` keeps the previews AND scrolls.
  Details worth keeping: scrolls with `.center` anchor rather than `.top`, so the
  neighbouring faces are visible — picking a sibling face is the common next move;
  the checkmark column is reserved whether or not it is ticked, so names stay
  aligned and the list does not jitter; a multi-selection passes a fixed label and
  ticks nothing, which is honest about there being no single value; the System row
  is keyed on an EMPTY family, matching the model's meaning of `fontName == ""`
  ("no face chosen") rather than inventing a family called System.
  This is also where (b)–(e) belong — "Fonts used", "Recent fonts", type-to-jump
  and search are all filters/navigation over THIS list, not separate controls.
  BUG FIXED SAME DAY, owner-reported: on first open the rows ABOVE the selected
  font rendered as blank space until a real scroll brought them in. A `LazyVStack`
  only builds the rows it believes are visible, and the `onAppear` scroll ran
  before the popover had been laid out — so the surrounding rows were never built.
  Now scrolled twice: once immediately, then again via `DispatchQueue.main.async`
  after layout, when the visible window is known. The comment says why, because a
  duplicated-looking call is exactly what a future reader would "clean up."

- **OWNER MOCKUP/SPEC PASS DELIVERED 2026-08-11 — this is the discovery evidence
  v2.3 was waiting on.** The owner described the intended control directly, which
  resolves most of the open information-architecture question:
  - **Type-to-jump** confirmed as wanted — (d) above.
  - **A small left-hand filter rail, collapsible/hideable**, running down the side of
    the picker. This is the answer to "four filters over ONE list, not four
    controls": the rail is the single home for every filter, and the list to its
    right is the single result surface.
  - Rail contents: **font CATEGORY filters** (sans serif, serif, handwriting, etc.)
    — a NEW mechanism not previously in (a)–(e); **Fonts Used**, scoped to the
    current document, as one filter option among the categories rather than a
    separate control; and **Recent**, explicitly described as "more across the
    latest, not dependent on the document itself" — i.e. app-level MRU, confirming
    the (c) design.
  - So the shipped set is: scroll-to-current (done), type-to-jump, a hideable
    category/scope rail, Fonts Used, and Recent. A separate always-visible search
    field is NOT clearly needed if type-to-jump works well — treat (e) as optional
    and decide from use, not by default.
- Open questions this spec does NOT settle, to resolve before coding:
  1. **Where do categories come from?** macOS exposes font traits via
     `NSFontDescriptor` (`NSFontDescriptor.SymbolicTraits` has serif/monospace-ish
     signals) and `kCTFontTraitsAttribute`, but there is no reliable system-provided
     "handwriting" or "display" classification — the PANOSE/`sFamilyClass` data in
     the OS/2 table is often absent or wrong in real fonts. So category filtering
     will be partly heuristic. Verify what the macOS 26 SDK actually exposes before
     promising categories, and decide what an unclassifiable font does (an "Other"
     bucket is honest; silently hiding it is not).
  2. **Are rail filters exclusive or additive?** Category + Fonts Used together
     could mean intersection or replacement. Recommend single-select scopes
     (Recent / Fonts Used / All) with categories filtering within the chosen scope.
  3. **Rail keyboard model.** The rail is a second focusable region inside a
     popover, so Tab order, arrow-key behavior within the rail, and how focus moves
     to the list all need specifying. Per the APG, this is either a listbox-like
     single-select or a set of toggle buttons — pick one and follow that pattern
     rather than inventing. Verify against the ARIA Authoring Practices Guide and
     record the citation, per WORKING-AGREEMENT.
  4. **What does the hidden state remember?** If the rail is collapsed while a
     filter is active, the active filter must stay visible somewhere or the list
     silently lies about being complete.
  5. **Empty states** for each rail item (no recents yet; document uses one font;
     no fonts in this category), each explaining itself.
- Accessibility contract to write before implementation (not after): the rail's
  accessible name and role, per-item names, the announcement when filtering changes
  the result count, and the fact that no filter may be reachable by pointer only.

- **IMPLEMENTED 2026-08-21; UI REVISED FROM OWNER MOCKUPS SAME DAY.** The first
  owner run proved the data behavior but exposed the wrong visual/interaction shape:
  two labelled radio groups wrapped badly in the narrow rail, and combining scope +
  category made it too easy to facet-filter every font away. `FontFamilyPicker`
  still keeps one previewed list and the proven double scroll-to-current behavior,
  but the rail is now ONE mutually-exclusive set: All Fonts / Fonts Used / Recent /
  Sans Serif / Serif / Monospaced / Handwriting / Display / Symbol / Other. Picking
  any item replaces the prior filter; there is no second active set to disable or
  intersect. The icon-only toggle buttons carry count badges, hover states and full
  tooltips; a native radio-group accessibility representation supplies stable full
  names and exclusive checked state to VoiceOver. Filter and rail visibility persist.
  The show/hide switch and visible `Filters` label live in the leading header cell,
  immediately above the rail.
  - **Classification:** uses the macOS 26 SDK's
    `NSFontDescriptor.SymbolicTraits` family-class mask plus `monoSpace`; serif
    classes combine under Serif, Scripts map to Handwriting, Ornamentals to Display,
    Symbolic to Symbol, and missing/unknown metadata remains visible under Other.
    Classifications are cached once per process. The UI explicitly says these are
    the metadata supplied to macOS; no family-name guess is presented as fact.
  - **Fonts Used:** computed only when the popover opens (not during routine
    inspector redraws), across every canvas page, component source, state/instance
    typography override, and saved type style. It filters the installed catalog,
    so unavailable document fonts are not falsely offered as selectable choices.
  - **Recent:** app-level `UserDefaults` MRU, capped at 12 and deduped by family;
    System participates using the model's real empty-string identity.
  - **Search:** the ambiguous "Type a font name to jump" help string is now a real,
    live `Search` field. It filters case/diacritic-insensitively as the owner types,
    has a clear action, and its text column aligns with the font names below whenever
    the filter rail is visible. While the popover is open, the app-wide tool-letter
    monitor yields so A/F/T/etc. reach Search instead of switching canvas tools.
  - **Adaptive height (owner follow-up after approving the cleaner UI):** the fixed
    356-point popover was still unnecessarily short on a large display. It now uses
    62% of the active window's screen `visibleFrame` (menu bar and Dock excluded),
    bounded to 480–780 points. This gives smaller screens a useful minimum, lets a
    large monitor show many more families, and avoids a nearly full-screen picker.
  - **Empty/accessibility states:** distinct explanatory copy for no recents, no
    document fonts, and no category match; explicit rail/scope/category/list names;
    current-family selected state; debounced result-count announcements after search
    and filter changes; every filter and collapse action is keyboard reachable.
  - **Verified contract sources:** W3C APG Radio Group Pattern
    (`https://www.w3.org/WAI/ARIA/apg/patterns/radio/`) specifies one checked item,
    Tab into/out of the group, arrow-key movement/change, and group/item names.
    Apple's Segmented Controls HIG
    (`https://developer.apple.com/design/human-interface-guidelines/segmented-controls`)
    confirms a single choice for closely related options affecting one view; the
    Search Fields HIG (`https://developer.apple.com/design/human-interface-guidelines/search-fields`)
    recommends live search and an inline field above the list it filters. Apple's `NSFontDescriptor`
    documentation (`https://developer.apple.com/documentation/appkit/nsfontdescriptor`)
    documents symbolic traits/family classes; the installed Xcode 26.5 SDK headers
    were also checked directly for the exact classes used.
  - **Owner verification 2026-08-21:** the exclusive icon-filter UI is "much
    cleaner," and the subsequent display-aware height is verified as much better.
    Live VoiceOver announcements/focus order remain unverified. A full app +
    thumbnail + helper Debug build succeeds.

### FEAT-046 — Type tool remembers the last font, size, and color
- Type: feature
- Priority: P1
- Area: typography · canvas
- Status: **done — owner verified 2026-08-21**
- Repro/Detail: every new point-text or dragged text box previously restarted at
  System 16 pt black, even immediately after editing another treatment. The owner
  asked for the next text item to start with the last font/size/color used.
- Contract implemented: `AppState.rememberedTextStyle` is an app-wide tool default,
  persisted in `UserDefaults` and synchronized across document windows. Entering
  inline editing, moving the caret/selection onto a concrete rich-text run, changing
  font/size/color in the inspector, using whole-text formatting, or applying a saved
  Type Style updates the concrete values. Mixed rich-text selections update only
  the components that are unambiguous, so "Multiple" never erases a useful default.
  Point text and dragged paragraph boxes share the same creation helper. If a saved
  PostScript face is no longer installed, creation safely falls back to System;
  document files do not store this preference.
- Acceptance: edit text to a distinctive installed face, fractional size, and color;
  create both point text and a dragged text box and confirm both inherit all three.
  Repeat after switching documents and relaunching the app. Confirm a mixed-style
  selection does not reset the remembered values, and an unavailable font falls
  back to System rather than creating a broken face reference.
- Verification: full Debug build (app + thumbnail + helper) succeeds; the owner
  verified the resulting text-tool memory behavior 2026-08-21.

### FEAT-001 — Color: saved / recent colors + palettes (doc-linked, import/export)
- Type: feature
- Priority: P2
- Area: color · model
- Status: in progress (Session 167) — document model + panel save/pick/recents landed; import/export (FEAT-007/18e) still open
- Repro/Detail: Recent-colors strip and a saved-swatches area in the color popover;
  named colors that live ON the document (so they travel with the file) AND can be
  exported/imported to share between documents. This is the first slice of ROADMAP
  Phase 18's Design Language model: document-local assets, not app chrome tokens.
- Hypothesis: add a document-level `DesignLanguage` or `colorLibrary` with
  `recentPaints` plus named entries (`id`, `name`, `status: candidate/official/
  archived`, `value`, provenance). Backward-compatible decode. Surface a minimal
  save/pick flow in `ColorPopover` first; graduate to the Design Language panel in
  FEAT-006. Generation can reuse `ColorMath` (OKLCH) for perceptually-even ramps.
- Acceptance: pick from recents/saved; save and rename a swatch; mark candidate vs.
  official; export a small JSON from doc A and import into doc B; entries persist in
  the `.design` file.

### FEAT-002 — Color-mode-specific picker behavior
- Type: feature
- Priority: P3
- Area: color
- Status: in progress (Session 166) — HSB/HSL/OKLCH mode-aware controls + sRGB gamut warning landed; wide-gamut ColorValue not pursued
- Repro/Detail: Phase 8 can type/copy HSL/LCH/OKLCH, but the visual editor is still
  essentially HSB/SV + hue/alpha with sRGB storage. Owner wants truly model-aware
  authoring, especially HSL and OKLCH, with honest gamut handling.
- Hypothesis: redesign `ColorPopover` around editing modes. HSB/HSL/OKLCH each get
  controls that match their axes; OKLCH should also drive ramp/adjustment helpers.
  Before adding Display-P3, decide whether the model stays sRGB-with-warnings or
  grows a richer `ColorValue(colorSpace:components:)`.
- Acceptance: switching mode changes the picker's controls, not just its code field;
  OKLCH edits can warn when clamped to sRGB; copied values match the selected mode.

### FEAT-003 — In-app bug/feedback reporter (agent-ingestible)
- Type: feature
- Priority: P2
- Area: infra · chrome
- Status: open
- Repro/Detail: A Help ▸ "Report an Issue / Idea…" that opens a small form (title,
  type: bug/idea, description, optional screenshot) and auto-attaches CONTEXT:
  app version, macOS version, current tool, selection summary, doc stats (artboards/
  nodes/sources), and the last few undo action names. Writes a structured record.
- Hypothesis: capture to a Markdown/JSON file matching THIS backlog's entry format
  (so an agent can drop it straight into Bugs), saved to a chosen folder and/or opened
  as a prefilled GitHub issue / mail draft. Keep the payload PII-free (no doc content,
  just stats) unless the user opts to attach the file.
- Acceptance: one action produces a ready-to-triage entry with reproducible context;
  agents can read the folder and pick items up.

### FEAT-005 — Color contrast checker (WCAG-first, APCA advisory)
- Type: feature
- Priority: P2
- Area: color · inspector · a11y
- Status: in progress (Session 166) — ContrastMath (WCAG 2.x) + picker contrast strip landed; APCA and panel comparisons pending
- Repro/Detail: Designers need to check foreground/background contrast while choosing
  colors, saving library entries, and editing text/fills. This should be part of the
  color workflow, not a separate external chore.
- Hypothesis: add pure `ContrastMath` beside `ColorMath`: WCAG 2.x relative
  luminance/contrast ratio, AA/AAA thresholds for normal text, large text, and
  non-text UI components. Flatten alpha colors over the relevant artboard/background.
  APCA can appear as advisory/exploratory if useful, but not as the primary pass/fail.
- Acceptance: picker/panel can compare two colors, selected text vs. background, and
  library swatch pairs; labels are clear; suggestions can adjust OKLCH lightness to
  reach AA without silently changing the document.

### FEAT-006 — Design Language panel (colors + gradients first)
- Type: feature
- Priority: P2
- Area: color · chrome · model
- Status: in progress (Session 167) — panel live with sections + apply/save/promote/rename/copy; in-place value edit, reveal-uses, and menu-bar command pending
- Repro/Detail: The reserved Color panel should grow into a document-local "Design
  Language" panel, similar in spirit to Components/library panels: saved colors,
  gradients, candidates/maybes, official entries, and later type/spacing/effects.
- Hypothesis: add `PanelID.designLanguage` (or rename the reserved Color panel) using
  the existing host-agnostic panel pattern. Sections: Official Colors, Candidate
  Colors, Gradients, Recents. Actions: apply to selection, rename/edit, promote,
  archive, copy values, import/export, reveal uses.
- Acceptance: panel works docked/floating, reflects the document model live, and lets
  the owner move a candidate color/gradient into the official list.

### FEAT-007 — Palette inspiration/import providers
- Type: feature
- Priority: P3
- Area: color · import
- Status: in progress (Session 169) — import + local generators done (EXP JSON / CSS / paste / OKLCH ramp / harmonies / accessible pair); image extraction + remote providers still open
- Repro/Detail: Owner wants to browse/import palette inspiration from places like
  Adobe Color, Coolors, RandomA11y, and Figma palettes, with an easy way to add
  options to the document as candidates or official entries.
- Hypothesis: build a provider/import framework before any service-specific UI. Local
  providers first: OKLCH ramps, harmonies, accessible pairs, image extraction. Remote
  or web sources should use documented APIs, user-pasted URLs, or exported files only;
  avoid scraping private/undocumented endpoints. Research snapshot lives in ROADMAP
  Phase 18f.
- Acceptance: paste/import a palette representation into the document as candidates;
  local generation produces usable options; each imported option keeps a visible source
  label/provenance.

---

## ⚡ Performance

### PERF-013 — Whole-document saves repeatedly encode unchanged image payloads
- Type: perf
- Priority: P1 — early v2.8 storage work selected November 4, 2026
- Area: model · document I/O · compatibility
- Status: partial — opt-in package/native checklist owner-accepted November 9; physical-write/CPU measurement and catastrophic recovery qualification remain follow-ups, with no measured performance claim
- Repro/Detail: `ExpDocument.fileWrapper` encodes the entire Document as
  pretty-printed JSON on every save. ImageContent.data and preserved bridge
  resources are inline base64. Current stress document: 414,957,885 bytes;
  48 data fields carry 346,244,424 base64 bytes (83.4%), 325,531,020 unique.
  Historical system disk-write diagnostics are a lead, not attribution proof.
- Direction: prototype a self-contained package with a versioned storage codec,
  content-addressed assets and reuse of unchanged wrappers. Preserve standalone
  Document JSON interchange. Do not silently convert existing files on autosave.
  Storage layout/UTI and migration behavior must be proven before integration.
- Built: `.designpkg`/`tapps.exp-design.package`, storage envelope 1; separate
  package and legacy-copy File commands; existing JSON/default saves remain
  unchanged in format. Data references and SHA-256 assets keep the in-memory and
  standalone model at schema 6. Unchanged binary FileWrappers are reused. Package
  limits: model 128 MB, asset 512 MB, total assets 1 GB, 4,096 assets; unsafe,
  missing/damaged data and unknown required features/version are rejected.
- Evidence: `verify_native_document_storage.sh` passes codec/disk/move/corruption
  and actual immutable-v2.7 legacy-consumer checks. No physical-write reduction,
  native autosave/versions or interruption-recovery claim yet. Owner checklist:
  `TESTING-v2.8-RELEASE.md` section E.
- Acceptance: compatibility/recovery matrix in `IMPORT-FIDELITY-v2.8.md`, including
  legacy reads/writes/export, original-preserving upgrade, thumbnails, undo/Revert,
  interrupted/denied writes, corruption boundaries and moved/shared documents.
  Measure encoding time, memory and actual write volume on real image-heavy files;
  establish asset reuse without loss of fidelity. A size-only test is insufficient.
- Sources: [Apple FileDocument](https://developer.apple.com/documentation/swiftui/filedocument),
  [package save guidance](https://developer.apple.com/documentation/swiftui/filedocument/filewrapper(configuration:)).

### PERF-001 — Large / complex document performance (standing epic)
- Type: perf
- Priority: P2 (ongoing)
- Area: perf · canvas · model
- Status: open
- Repro/Detail: Keep interaction smooth (pan/zoom/drag ~60fps, fast open/save) as
  documents grow — many artboards, deep groups, many component instances, heavy paths.
- Hypothesis / levers: profile with Instruments (Time Profiler + Core Animation) on a
  stress doc; known areas — the CPU Core-Graphics canvas redraw, instance re-resolve
  cache (see the `exp-canvas-perf` memory note: culling + `resolveGeneration` invariants),
  background-blur readback (already deferred during gestures), SVG export walk. Possible
  moves: tighter dirty-rect invalidation, cache laid-out instances harder, move blur/
  compositing to a GPU/Metal layer (its own phase, see ROADMAP 16.5).
- Acceptance: a repeatable stress-test doc + before/after frame-time numbers; no
  interaction regressions.

### PERF-009 — Stress-document multi-selection repeatedly searches/publishes the full tree
- Type: perf
- Priority: P1
- Area: perf · canvas · inspector
- Status: built + source/native verification passed 2026-10-01; owner confirmed
  faster icon selection/move/fill; remaining acceptance checks pending
- Repro: `~/Desktop/test2/perf-tests-2.5/stresstest.design`; select all 169 named
  icons, move, change fill, deselect; seconds of beachball in public v2.5.
- Cause: each Inspector field repeatedly resolves every selected id/ancestor by
  searching the full tree; each dragged icon calls `updateNode`, separately
  publishing and reflowing the document on every mouse tick.
- Fix: revision/scope/page/component-state/document-keyed node indexes and shared
  selection reads; one batch mutation/reflow/publish per drag tick; one traversal
  for bulk style targets. Original source-state, nesting, transforms, and undo
  funnels preserved. No file format or settled-render fidelity change.
- Evidence: `PERF-STRESS-2026-10-01.md`; real-file optimized benchmark, full-tree
  move/fill JSON parity, cache invalidation/nesting checks, fresh Debug build,
  and native interaction/undo checks on a separate copy. See its limits before
  interpreting code-path timings as whole-app latency.
- Owner acceptance: rebuild in Xcode, repeat all reported gestures plus pinch,
  undo/redo and everyday nested selections; report any remaining stall for the
  next profile. This is the current document-mutation sequencing gate.

### PERF-010 — Full-wall drawing repeats observable camera reads and unused vector outlines
- Type: perf
- Priority: P1
- Area: perf · canvas
- Status: built + source/build checks passed 2026-10-01; owner confirms better,
  residual full-wall navigation issue resolved with PERF-012, owner-verified
- Repro: same stress document, zoom out until the complete wall is visible;
  navigation and selection movement remain delayed after PERF-009.
- Cause: per-anchor/control-point observable camera reads in path construction;
  a second path silhouette is built for every closed leaf even without effects.
- Fix: capture camera values once per path; build effect silhouettes only for
  drop shadow, inner shadow or active noise. Masks and background blur retain
  their existing clip construction. Preserve all curves, winding and detail.
- Evidence: `PERF-STRESS-2026-10-01.md`; running Debug app's main-thread sample,
  actual production-method geometry parity at five zooms, 2,729-path benchmark
  (ten passes 1,555.2 → 182.1ms), fresh Debug build, native overview render.
  Geometry timings are not full-frame/FPS measurements. Automated drag routing
  failed on both displays; after-patch pan/drag smoothness needs owner testing.
- Acceptance: rebuild in Xcode, pan/pinch around the full wall and move selections
  while zoomed out. Check effect/mask appearance and zoom back into vector detail.

### PERF-011 — Xcode's Metal API validation adds work to full-wall frame presentation
- Type: perf
- Priority: P1
- Area: perf · development run configuration
- Status: shared Run scheme corrected 2026-10-01; build/XML checks pass;
  owner still reports lag; isolated green SVG addressed by PERF-012
- Repro: after PERF-009/010, owner still sees small beachballs on full-wall pan/zoom
  in the Xcode-run Debug app. Current process has `MTL_DEBUG_LAYER=1`.
- Evidence: full-frame transaction flushing/raster worker dominate the active
  profile, including repeated `MTLDebugCommandBuffer` paths for image rectangles.
  Draw submission alone substantially understates this work. See
  `PERF-STRESS-2026-10-01.md` for samples, counts, scope and citations.
- Change: explicitly disable Metal API validation for the ordinary shared Run
  scheme (`enableGPUValidationMode="1"`). EXP doesn't issue its own Metal API
  commands; framework rendering was being instrumented. Normal Debug compilation
  and the main-thread checker remain; API validation can be enabled deliberately
  for a graphics investigation via Edit Scheme → Run → Diagnostics.
- Acceptance: Stop → Run from Xcode and repeat full-wall zoom/pan. Check the new
  process environment and smoothness. This does not change public runtime behavior,
  and is not evidence that all document rendering costs have been solved.

### PERF-012 — Large green wavy SVG submits tens of thousands of pattern tiles per frame
- Type: perf
- Priority: P1
- Area: perf · canvas · patterns
- Status: resolved — source/native checks pass; owner-verified 2026-10-01
- Repro: full-wall zoom/pan in `stresstest.design`; owner finds removing the large
  green wavy SVG eliminates the delay. Preserved fixture is `jagged-alternations`.
- Cause: six tall patterned paths overflow the import's root frame and submit
  60,099 tile-image draws through the original renderer on each redraw, including
  at tiny overview zoom. Framework raster/presentation work follows submission.
- Fix: canvas-only, destination-pixel-grid stamps for dense plain path fills;
  one image submission per fill, reused on integer-pixel pans. Exact original
  tile loop/lattice feeds each stamp. Revision/tile/path/winding/transform keys
  invalidate changed artwork; 32 MiB LRU and stamp-size caps bound allocations.
  High-zoom/large stamps and ancestors with masks/effects/opacity/blending,
  rotation/flips or component viewBox crops retain the existing renderer.
  Strokes, editable paths, persisted artwork and export renderer remain intact.
- Evidence: `PERF-STRESS-2026-10-01.md`; actual SVG twenty repeated render passes
  401.1→9.6ms, integer pan 391.2→9.5ms. Cold/zoom CPU work stays about 19ms/pass;
  screen submission is reduced to six fill images. No full-frame/FPS claim.
  Eighteen actual-artwork pixel comparisons (max rounding difference 3/255),
  transparent/asymmetric tiles and invalidation/fallback checks pass; fresh
  Debug build and native 2→4→2% zoom plus pan/return on a disposable copy pass.
- Owner acceptance 2026-10-01: “great. that is much better. we can mark that
  resolved.” The reported green SVG/full-wall navigation issue is closed.
  Detailed artwork/invalidation checks retain the source/native evidence above;
  no additional owner regression-test results or whole-app FPS claims are inferred.

### PERF-002 — Blend/opacity fidelity while dragging (conditional true-composite mode)
- Type: perf · feature
- Priority: P2
- Area: canvas · perf
- Status: needs-verify (Session 162 — implemented as the per-gesture TRUE/FAST
  decision in `CanvasNSView.shouldTrueCompositeDrag`: dragged subtree uses a
  non-normal blend mode AND `fullFrameEMA` (always-on rolling full-render cost)
  fits the budget from the user's performance mode → full live render for the
  gesture; else fast blit. The cheaper "re-render only the ABOVE region" middle
  option is NOT built — revisit if TRUE mode's budgets feel too conservative.)
- Repro/Detail: With the Session 161i drag-overlay blit, a shape with a blend
  mode (difference/overlay/…) reads as its plain color against anything baked
  into the ABOVE snapshot layer while it's being moved — it only composites
  truly against content BELOW it, and snaps to the correct look on mouseUp.
  Owner wants design-truth kept while moving when the doc can afford it.
- Hypothesis: conditional fidelity. During a drag, choose per-gesture between
  (a) TRUE mode — full live render every tick (the pre-161i path, correct
  compositing) and (b) FAST mode — the current below/above blit. Pick TRUE
  when the gesture is cheap enough: e.g. recent full-frame cost < ~20ms, or
  visible node count under a threshold, or the dragged node has a non-normal
  blend mode AND the scene is small; else FAST. The measured `frame` perf
  stats already exist to drive the decision. Cheaper middle option worth
  trying first: when ANY dragged node has a non-normal blend mode, re-render
  only the ABOVE layer's intersecting region live instead of blitting it.
- Acceptance: moving a difference/overlay shape over other content keeps its
  true composite on small/medium docs; huge docs degrade gracefully to FAST
  with no beachball; no regression to the 1.5–3.6ms drag frames in FAST mode.

### PERF-003 — Panning refinements (bigger/smarter snapshot)
- Type: perf
- Priority: P3
- Area: canvas · perf
- Status: owner-verified 2026-08-30 (partial — the repaired monotonic budget
  valve removed the reported lag; halo size + settle delay are user-tuned via
  PERF-004; adaptive/directional halo and tiled snapshots still open)
- Repro/Detail: 161j's 25% halo + containment recapture works, but long fast
  pans still hit periodic ~30–80ms recaptures, and the settle render redraws
  everything. Owner log 2026-08-30 exposed a regression in the old two-strike
  valve: a fast viewport-only retry cleared the strike, so the next gesture tried
  the expensive halo again; 0.4–6.4s captures could repeat indefinitely without
  reaching the second-strike fallback. The repaired state is monotonic for the
  canvas lifetime (halo → viewport-only → live rendering). Budget warnings are
  diagnostic-file-only unless hidden Testing Mode is on, matching the 2026-07-19
  console cleanup. Ideas queue: adaptive halo (grow toward pan direction/velocity),
  tile-based snapshot (recapture only newly exposed tiles), reuse the drag
  blit's below/above machinery for partial invalidation.
- Acceptance: flick-panning a huge doc shows no blank edges AND no visible
  hitch; Testing Mode shows recapture cost amortized under one frame.

### PERF-008 — Complex offscreen interaction snapshots can block simple gestures for seconds
- Type: perf · bug
- Priority: P1
- Area: canvas · path · text · drag · pan/zoom · perf
- Status: **owner-verified 2026-08-31** (the drag-snapshot safety removed the
  reproduced beachball; owner reports the interaction is “much better” and the
  lag bug appears resolved)
- Repro/Detail: After installing and using several decorative/grunge fonts, the
  owner saw pan/zoom `blit-capture` stalls from roughly 0.5s through 6.4s (and one
  later diagnostic at 13.7s). A subsequent v2.4 run recorded a 17.7s halo capture
  and an 11.6s viewport-only capture. The active regression document contains only
  a few live-text layers, so text count is not the predictor. Its exact faces
  provided one useful distinction: the sample system text has about 200 CoreText path
  elements total / 50 at its most detailed glyph; `PrequelDemo-Regular` measures
  4,350 / 1,161 and `ALoveofThunder` 3,892 / 1,180. Text layout was already cached,
  but a fresh gesture bitmap still asks TextKit/Core Graphics to rasterize those
  outlines synchronously on the main thread. The existing 400ms safety valve can
  react only after that uninterruptible first capture has completed.
  **Correction after the first patch:** fonts were only one trigger, not the whole
  cause. The owner created a new page in `branding-brainstorm.design` and dragging a
  group of plain color squares still beachballed. A live three-second `sample` caught
  the app at 99.5% CPU: 1,580/2,024 main-thread samples were inside
  `captureDragSnapshots`; 1,579 descended through `PathShape` stroke drawing into
  Core Graphics' antialiased `CGContextDrawPath` coverage rasterizer. Process CPU
  grew by about 30.7 seconds before that single capture returned. The simple dragged
  squares were not expensive—the drag accelerator synchronously rasterized static
  complex artwork into its below/above bitmaps before moving them.
- Fix: Before starting a gesture snapshot, inspect custom-font glyphs with
  `CTFontCreatePathForGlyph` and cache counts by PostScript face + glyph. A ≥600
  element glyph or ≥2,000 elements across a text layer takes the live interaction
  path. Apply the same structural rule to imported/outlined paths at ≥400 anchors.
  Drag preflight scans static subtrees but excludes the dragged top-level subtrees,
  which are painted live. Any over-budget pan capture now disables drag snapshots
  for that canvas too, since both use the same offscreen renderer. Each below/above
  drag layer also has its own 400ms post-return valve: if an unknown case evades the
  preflight, EXP stops before the second layer and never retries that canvas. These
  rules are structural rather than font/path-name lists. No document data, settled
  rendering, export, typography, or accessibility surface changes.
- Acceptance: In `branding-brainstorm.design`, repeatedly move the plain square
  group on the new page with no beachball or multi-second pause, then pan/pinch over
  the detailed font/path work with no capture stall. Moving artwork and the settled
  frame remain visually exact. On a small plain document, ordinary snapshot-fast
  pan/drag behavior remains available.

### PERF-004 — User-facing "Speed ↔ Detail" preference (Photoshop memory dial, humane edition)
- Type: feature
- Priority: P3
- Area: chrome · perf
- Status: needs-verify (Session 162 — Settings ▸ Canvas ▸ Performance:
  EXPSegmented "Speed focus / Balanced / Detail focus", persisted via the
  synced-prefs pattern (`AppState.CanvasPerformanceMode`,
  `exp.pref.performanceMode`). Drives: TRUE-drag budget 0/18/40ms, pan halo
  0.15/0.25/0.40, settle delay 0.12/0.08/0.05s. A11y label + hint on the
  control; plain-language footnote.)
- Repro/Detail: Owner idea: a single friendly setting (Settings ▸ Canvas) —
  a slider or segmented control from "Speed focus" to "Design detail focus" —
  instead of Photoshop's raw memory-% dial. It would set the thresholds used
  by PERF-002's conditional fidelity (and possibly halo size, mip cache
  budget, settle delay). Defaults = current behavior ("balanced").
- Hypothesis: implement AFTER PERF-002 proves out the thresholds; the setting
  is just exposing those constants. Follow the command-coverage rule for any
  user-facing control, and persist via the existing settings store.
- Acceptance: moving the control observably trades drag/pan fidelity against
  frame cost, survives relaunch, is fully keyboard/VoiceOver accessible.

### PERF-005 — Ruler pointer markers force a full canvas redraw per mouse move
- Type: perf
- Priority: P2
- Area: canvas · perf
- Status: done — owner-verified 2026-10-01
- Implementation 2026-10-01: retained, decorative, click-through CAShapeLayer
  marker overlay; plain ruler pointer motion no longer invalidates canvas artwork.
  Option measurement and pen hover retain their required canvas redraws.
  A native AppKit check exercises 500 updates with zero parent artwork redraws,
  exact positions, no animations and correct hiding/hit-testing; Debug build pass.
  Owner accepted the bundle; the detailed regression checklist remains in:
  `CONVENIENCE-UPDATE-2026-10-01.md`.
- Repro/Detail: With rulers shown, `mouseMoved` sets `needsDisplay = true` to
  update the two accent pointer lines — a FULL scene render per mouse twitch.
  On the image-heavy doc (frames ~60–80ms) this reads as constant sluggishness
  even when nothing is being edited (visible in the 162c/d logs as repeated
  frame lines a few per second while idle).
- Hypothesis: the clean fix is a RETAINED last-frame snapshot: let the settle
  render also capture the scene (the machinery exists — capturePanZoomSnapshot),
  keep it while the transform + model are unchanged, and let ruler-marker /
  hover-only updates blit it + redraw rulers/chrome. This generalizes the pan
  blit into "idle repaints are blits," which also covers selection flashes.
  Cheaper stopgap: draw pointer markers in an NSView overlay above the canvas
  so marker moves never touch the canvas at all.
- Acceptance: with rulers on, waving the mouse over a heavy doc produces no
  full renders (Testing Mode shows no frame lines from pointer movement);
  markers still track exactly.

### PERF-006 — instCacheHit/Miss counters flat at 0 — verify they still track
- Type: perf
- Priority: P3 (someday)
- Area: perf
- Status: open
- Renumbered 2026-08-11: filed as PERF-005 on 2026-07-09, but that ID was
  already held by the ruler-redraw entry filed 2026-07-02. First claim wins;
  this entry moved to PERF-006. Old references in PERF-TODO T5 and the
  ROADMAP Progress Log were updated.
- Repro/Detail: Both Testing Mode counters read 0 (max 0) across every sample
  in the 2026-07-09 v1.2.1 logs. The doc under test may simply contain no
  component instances — but if the counters are ALSO flat on an
  instance-heavy doc, the instrumentation (or the instance cache itself) has
  silently stopped tracking. Owner is keeping an eye out.
- Hypothesis: Doc had no instances (benign) OR counter increments were lost in
  a refactor (check the instance-cache hit/miss paths against the
  resolveGeneration invariants).
- Acceptance: Testing Mode on an instance-heavy doc shows nonzero hits/misses;
  or confirmed benign and this entry closed with a note.

### FEAT-004 — Wider zoom-out range for "the wall is everything" workflows
- Type: feature
- Priority: P2
- Area: canvas
- Status: **done — owner verified 2026-08-16.**
- Repro/Detail: Owner's process spreads branding, color tests, archives, and
  inspiration "miles" apart on the wall and zooms way out for the big picture.
  `AppState.minZoom` is 5% (a pre-original-perf-work constant) — potentially
  too tight for that. Owner suggestion: if a floor is still needed for
  performance, tie it to the Speed↔Detail performance setting.
- Hypothesis: lower `minZoom` to ~1% (0.01) and verify: extreme-zoom-out
  full renders scale with total node count (culling can't help when all is
  visible) but the pan/zoom blit covers gestures; check `rulerStep`,
  `pxSnap` UX (1 screen px = 100 doc px at 1%), and the zoom slider's log
  mapping still feel right. Only add a performance-mode-dependent floor if
  measured frames actually justify one.
- Acceptance: owner can zoom out far enough to see their whole wall on real
  documents without the app feeling broken; zoom slider/field/menu items all
  respect the new range.
- Owner verification 2026-08-16: 1% zoom-out is working.

## 🛠 Infrastructure

### INFRA-010 — Default-off native usage measurement and first-party collector
- Type: infra
- Priority: P1
- Area: native UI · launch services · privacy
- Status: locally implemented; native/owner and hosted enablement evidence tracked separately
- Scope: Settings → Privacy, content-free typed milestones for usable work, committed
  edits, successful export/handoff and active days; same-session activation within
  seven days. Independent of account/Pro/marketing permission. No pre-consent activity.
- Implementation: bounded persistent queue, cancellation/clear/new identity on withdrawal,
  guarded stale completions, capped retries, legacy/invalid consent fail-closed;
  ephemeral cookie/credential-free no-redirect transport. API rejects extra metadata;
  private PostgreSQL transactions/dedup, admission budget and operator retention job.
- Native Save/Auto Save stays uninstrumented: SwiftUI wrapper creation is not a
  successful write. Website events and aggregate storage remain outside this slice.
- Acceptance: known payload only, no request/storage before consent or after withdrawal;
  same-document/session order, cancelled/failed outputs excluded, restart/offline and
  expiry checks; verified host logs/retention/edge controls before collection enablement.
- Evidence/enablement checklist: `launch/USAGE-METRICS-v2.7.md`; 14 local DB/collector
  cases and actual URLSession → HTTP → PostgreSQL check pass. Production disabled.
- Sources: Apple privacy/VoiceOver naming and ephemeral URLSession documentation,
  plus ReferenceFileDocument/standard Save group APIs, linked in the evidence doc.
  Focused local checks do not close the full reader/appearance or hosted privacy gates.

### INFRA-009 — Repeatable keyboard, accessibility audit and real VoiceOver harness
- Type: infra
- Priority: P1
- Area: verification · native UI · website · accessibility
- Status: implemented and executed locally; native findings/setup gates remain open
- Owner authorizes 2026-10-17: automate repeatable checks and narrow human review.
- Implementation: `npm run test:a11y -- --interactive`, separate Xcode accessibility
  scheme/UI-test target, isolated app identity/sandbox and local fixtures, real
  PostgreSQL account/Pro services with captured mail, Chromium/WebKit key-event
  journeys and whole-page axe 4.14.0 scans. Reports include screenshots, ARIA trees,
  full scan JSON, deduplicated incomplete findings, XCTest/AX snapshots and indexed
  native audit findings. Real VoiceOver uses Apple's scripting interface and actual
  last phrases; setup is read-only, with no preference/TCC/SIP/clipboard changes.
- Local evidence: 72 web checks pass across four bounded variants; 40 incomplete
  contrast scan results stay needs-review. Native named controls and Open/Escape/
  Cmd-S smoke pass; focus assertion is skipped for missing AX permission. All 27
  visible native audit findings remain failures (BUG-069). Real VoiceOver is
  blocked because the local AppleScript-control option is not enabled.
- Regression discovered/fixed: the shared website version badge's overriding
  accessible name omitted visible version/date text. Native link content now
  supplies the accessible name; longer release detail remains as a title.
- Dependency hygiene: added only pinned development axe adapter; compatible
  website lockfile updates clear five existing transitive advisories. Both
  website build and 63 existing service checks pass. No release/push/deploy.
- Acceptance: reports never convert skipped/blocked/incomplete cases into passes;
  preserve owner documents/settings; extend matrix by changed shared controls.
  Full FKA/VoiceOver/canvas/export/Sanaa/real-display and hosted proof remain.
- Sources checked before accessible-name/focus changes:
  https://www.w3.org/WAI/WCAG21/Understanding/label-in-name.html (SC 2.5.3),
  https://www.w3.org/WAI/WCAG21/Understanding/focus-order.html (SC 2.4.3),
  https://www.w3.org/TR/wai-aria-1.2/#status,
  https://playwright.dev/docs/accessibility-testing,
  https://support.apple.com/guide/safari/keyboard-shortcuts-and-gestures-cpsh003/mac,
  https://support.apple.com/guide/voiceover/cpvougen/mac.
- October 17 permission follow-up: the exact runner enabled by the owner passes
  native zoom/Tab/Shift-Tab assertions. New per-run ad-hoc copies do not inherit
  that grant; stabilize runner path/signing identity before calling repeated focus
  runs unattended. VoiceOver Utility's system flag is present; removed the obsolete
  legacy-defaults requirement. Direct reader read/quit scripting works, but no
  spoken phrase is captured and editor traversal fails at reader startup/cursor
  movement. Investigate startup rather than requesting unsupported extra grants.
  Receipts: `output/a11y/permission-recheck-20261017/`.
- Handoff: `ACCESSIBILITY-VERIFICATION.md`.

### INFRA-008 — Optional support-the-developer page
- Type: feature
- Priority: P2
- Area: website · launch readiness
- Status: needs-verify
- Owner scope 2026-10-16: voluntary support like plugins.tapps.design/support,
  independent of free accounts and paid Pro/subscriptions.
- Implementation: static `/support.html`, clean deployment `/support` rewrite,
  low-pressure footer link; existing public Cash App/Venmo/PayPal profiles and
  visible handles. Optional copy controls; links usable with JavaScript disabled.
  System light/dark styles. No checkout, account gate, payment tracking or paid
  entitlement; copied plugin-specific “no Pro versions” promise is excluded.
- Verification: local browser copy success/failure with isolated clipboard stub,
  JavaScript-disabled provider links, 375px no overflow; light/mobile and dark/
  desktop visual review. No actual payment/provider profile validation or deployment.
- Remaining: owner copy/destination review, hosted route and formal AT proof.
- Sources: owner-selected reference's local support.astro/support.ts/SupportOptions
  inspected; live web reader unavailable. W3C labels/status and non-text contrast:
  https://www.w3.org/WAI/tutorials/forms/labels/
  https://www.w3.org/TR/wai-aria-1.2/#status
  https://www.w3.org/WAI/WCAG21/Understanding/non-text-contrast.html

### INFRA-007 — Fresh confirmation for Pro-interest record erasure
- Type: feature
- Priority: P1
- Area: privacy · website · launch readiness
- Status: needs-verify
- Implementation: withdrawal capability requests a separate fresh mailbox link;
  256-bit token stored hashed, expires in 15 minutes, explicit final POST performs
  atomic live-record DELETE. Withdrawal token alone cannot erase. A new consent
  cycle invalidates prior deletion capability; paused enrollment still permits
  privacy operations. Migration 002 is required after 001, before handler upgrade.
- Verification: 23 real PostgreSQL checks including seven erasure cases, plus 15
  existing release tests pass. Browser request → captured mail → visit → explicit
  deletion leaves row until button, then removes it; desktop/mobile reviewed.
- Remaining: hosted schema/delivery/link/AT proof, provider/log/backup retention
  and operating cleanup process. This does not erase unrelated release/account,
  document, provider-email or backup data; no universal-erasure claim.
- Handoff: `launch/ACCOUNTS-AND-PRIVACY-v2.7.md`.
- Sources consulted for fresh expiring/single-use capability and review-before-delete:
  https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html
  https://www.w3.org/WAI/WCAG21/Understanding/error-prevention-legal-financial-data.html

### INFRA-006 — Separate Pro-interest permission and single-use confirmation
- Type: feature
- Priority: P1
- Area: website · privacy · launch readiness
- Status: needs-verify
- Implementation: `/pro` discovery form, unselected payment preference and
  unchecked explicit Pro email permission; pending PostgreSQL record before mail;
  hashed 256-bit tokens, atomic confirmation, 24h expiry, duplicate cooldown,
  explicit POST confirmation/withdrawal. Pro records never enter the release list.
  Enrollment defaults off. Withdrawal remains available while enrollment is paused.
- Verification: 16 real PostgreSQL integration checks + 15 existing release checks
  pass; browser exercises required consent and actual local request/confirm/withdraw
  with captured mail; desktop/mobile visually reviewed. Production site build passes.
- Remaining: hosted provider/role/TLS/pooling + serverless function build, inbox/link
  behavior, cross-address abuse controls, deletion/retention/policy/contact details,
  owner visual acceptance and formal VoiceOver/FKA. No live send, deployment or
  public navigation promotion; no paid offer or analytics implementation.
- Handoff: `launch/PRO-INTEREST-v2.7.md`. PostgreSQL chosen for atomic single-use
  state; hosted vendor/account remains undecided. Runtime data stays private.
- Official sources checked 2026-10-16 before semantics/query implementation:
  https://www.postgresql.org/docs/current/sql-update.html
  https://node-postgres.com/features/queries
  https://resend.com/docs/api-reference/emails/send-email
  https://www.w3.org/WAI/tutorials/forms/labels/
  https://www.w3.org/TR/wai-aria-1.2/#status
  https://www.w3.org/TR/html-aria/
  https://www.w3.org/WAI/WCAG21/Understanding/labels-or-instructions.html

### INFRA-005 — Reliable release signup before Pro-interest enrollment
- Type: chore
- Priority: P1
- Area: website · privacy · launch readiness
- Status: needs-verify
- Detail: old endpoint could announce list success with disabled/failed contact
  storage, treated 409 as saved, sent owner mail before persistence, and logged
  addresses/provider details. Null payloads could throw.
- Implementation: require release contact storage/segment/topic; read existing
  contacts without altering opt-outs; verify existing topic and segment before
  repeat success; validate conflict via read-back. New contact properties capture
  release purpose/request time/version/source. Owner notification is optional and
  follows persistence. Bounded calls, safe logs, input/source/purpose validation;
  browser requires explicit `ok:true`. Free download link retained.
- Verification: `node --test tests/signup.test.mjs` passes 15 checks; local Chromium
  fixtures verify 503/empty-200 failure and valid-success redirect; website build
  and diff guard pass. No live contacts, sends or deployment.
- Acceptance remaining: authorized real contact/property/topic setup, rate-limit
  and concurrent-create behavior, confirmation, unsubscribe/deletion receipts.
  Separate Pro-interest permission/model/price/confirmation is the next slice.
  No full signup/privacy release gate is closed by local mocks.
- Handoff: `launch/DATA-FLOW-AND-SIGNUP-v2.7.md`; `website/DEPLOYMENT.md`.
- API contract sources checked 2026-10-16:
  https://resend.com/docs/api-reference/contacts/create-contact
  https://resend.com/docs/api-reference/contacts/get-contact
  https://resend.com/docs/api-reference/contacts/get-contact-topics
  https://resend.com/docs/api-reference/contacts/list-contact-segments

### INFRA-004 — Remove downloadable Apple font payloads from distribution
- Type: chore
- Priority: P1
- Area: distribution · typography · licensing
- Status: **needs-verify — owner visual acceptance 2026-10-16; full display/AT matrix and signed payload pending**
- Detail: the app registered five embedded SF Compact faces; the design-system
  export contained another 72 SF font binaries. Apple's downloadable font
  agreements prohibit embedding/redistribution; native system font APIs avoid
  that payload. Website guide font-face declarations referenced absent binaries.
- Source: https://developer.apple.com/fonts/ — SF/SF Compact agreements §2B.
- Implementation: system condensed `EXPType.layerFont`; remove registration,
  five app resources and 72 design-export resources; remove stale webfont
  declarations and align condensed CSS fallbacks. Existing document fonts and
  bundle identities unchanged. Historical released ZIPs remain immutable.
- Owner visual result 2026-10-16: system condensed replacement (left in supplied
  comparison) is disliked and harder to read. Typography acceptance FAILED; do
  not treat the source/build checks as closing this item. Original was SF Compact
  Display; replacement is system SF Pro condensed, a different design. Explore
  regular system width and OFL alternatives before another visual change.
- Barlow candidate 2026-10-16: owner likes Barlow and requested a trial. Bundled
  unmodified Barlow Semi Condensed Light/Medium with OFL.txt; process-scoped
  registration and explicit faces for ordinary/selected labels, still 12 pt.
  Native app builds; shipped resources register successfully in an isolated probe.
  At 12 pt, Light x-height is 6.048 pt versus original SF Compact Display Light
  6.123 pt (~1.2% shorter). Native font specimen rendered; owner acceptance pending.
  Logs: `/tmp/exp-v27-barlow-build.log`, `/tmp/exp-barlow-registration.log`,
  `/tmp/exp-barlow-specimen.log`. No website Barlow rollout in this trial.
- Runtime follow-up 2026-10-16: owner reports unchanged-looking actual rows.
  Running Xcode process confirms Barlow availability; actual SwiftUI seam and
  native sidebar probes resolve Barlow. Two installed/debug EXP processes and
  duplicate document-window titles found; development window temporarily marked
  `BARLOW DEV` for comparison. No conclusive screenshot/process attribution and
  no font-resolution fix claimed; visual acceptance remains pending.
- Final font selection 2026-10-16: owner prefers standard SF Pro at 12pt for
  readability on the 1x Cinema Display. Shared layer-title/rename seam now uses
  standard-width system font Regular/Medium; Barlow resources and registration
  removed. Apple recommends `.system`/native APIs for system fonts:
  https://developer.apple.com/documentation/technologyoverviews/fonts
  Clean Debug build passes with no embedded font binaries; actual SwiftUI label
  seam matches 12pt Regular/Medium reference pixels at 1x/2x. Logs:
  `/tmp/exp-v27-standard-font-build.log`, `/tmp/exp-standard-layer-font-probe.log`.
  Owner subsequently accepts actual appearance as “clean and clear.” Full
  display/appearance/AT matrix and signed release audit remain open.
- Acceptance: Debug build passes without embedded font payloads; distribution
  guard rejects known SF payload and passes new app/site/design trees. Owner
  compares normal/selected long layer names, light/dark, Large interface type,
  multi-window and source editor on both 1x (owner Cinema Display) and 2x screens;
  signed release archive inspected before release.
- Verification: `xcodebuild` Debug, `verify_appearance_style.sh`, website build,
  `verify_font_distribution.sh`, backlog-ID guard and diff check pass. Logs:
  `/tmp/exp-v27-launch-font-build.log`, `/tmp/exp-v27-launch-appearance.log`,
  `/tmp/exp-v27-launch-website.log`, `/tmp/exp-v27-font-payloads.log`.
  Unsigned Debug/source evidence is not signed archive, native visual or AT proof.

### INFRA-003 — Orphaned doc comment above `sendCanvasAction`
- Type: chore
- Priority: P3
- Area: infra
- Status: open
- Repro/Detail: in MainWindow.swift a `/// Right panel — the Inspector. X/Y/W/H are
  two-way...` doc comment sits directly above the `sendCanvasAction` function, which it
  does not describe. It documents the Inspector view further down the file; something
  was inserted between them. Harmless, but it is actively misleading in a file this
  large, and `sendCanvasAction` is a function people now arrive at while debugging
  command routing.
- Acceptance: the comment sits on the declaration it describes, or is removed if that
  declaration already carries its own; no behavior change.

### INFRA-001 — One-command "approve → Roadmap → website" triage sync
- Type: feature (workflow/tooling)
- Priority: P2
- Area: infra
- Status: open
- Repro/Detail: When the owner approves a bug/idea (here, in GitHub Issues, or from
  the in-app reporter), it should be easy to PROMOTE it: move it out of the queue and
  onto the ROADMAP — and have the public roadmap on expdesign.app update automatically.
- Hypothesis / approach:
  1. **Canonical source:** keep a machine-readable roadmap the site can read —
     e.g. `docs/roadmap.json` (or a curated "public" subset) with `{id, title, area,
     status: planned|in-progress|shipped, blurb}`. ROADMAP.md stays the human plan;
     roadmap.json is the feed. (Or generate roadmap.json FROM tagged ROADMAP entries.)
  2. **Promote step:** an agent/skill "promote <ID>" that (a) moves the BACKLOG/issue
     item into ROADMAP.md as a phase/task, (b) appends/updates its entry in
     roadmap.json with `status`, (c) closes the GitHub issue with a "→ roadmap" label,
     (d) adds a ROADMAP Progress Log line.
  3. **Website sync:** if the site is static and reads `roadmap.json` from the repo,
     a push (or the site's build hook) republishes automatically; if the site fetches
     at runtime, point it at the raw file / a small endpoint. NEEDS: confirm the
     site's stack + how it currently sources roadmap/changelog content.
- Acceptance: approving an item + running one command updates ROADMAP.md, roadmap.json,
  and the GitHub issue in sync; the website reflects it on its next deploy with no
  hand-editing.

### INFRA-002 — Point the reporters at the real repo (small setup)
- Type: chore
- Priority: P1 (once the GitHub repo exists)
- Area: infra
- Status: open
- Detail: Set `FeedbackConfig.githubRepo = "owner/repo"` in `UI/Feedback.swift` and
  replace `OWNER/REPO` in `.github/ISSUE_TEMPLATE/config.yml`. Then the in-app "Send
  Feedback" opens a prefilled New Issue instead of the website fallback.

---

## Notes
- **2026-11-17 — Team-research website accessibility / rollout follow-up:** new
  `/teams` form uses native labels, fieldset/legend, details/summary and status
  feedback. Sources checked: https://www.w3.org/WAI/tutorials/forms/labels/,
  https://www.w3.org/WAI/tutorials/forms/grouping/,
  https://www.w3.org/WAI/WCAG21/Understanding/status-messages.html,
  https://www.w3.org/WAI/ARIA/apg/practices/read-me-first/.
  Server-rendered structure checks pass; browser, keyboard and VoiceOver completion
  remain unverified because the environment blocked Chromium startup. Hosted
  collection stays off pending the checks in `launch/TEAM-RESEARCH-2026-11.md`.
- **v2.1 release alignment audit (2026-07-28):** every bug and bounded feature
  closed during the nested-component, pages, XD/Figma import, and Handoff cycle
  is marked `done` with owner verification. The website's generated known-issues
  feed therefore exposes BUG-004 as the only open item whose type is `bug`;
  longer-term feature and performance entries remain honestly open and are not
  release blockers unless promoted into a release gate.
- When an item ships, set `Status: done`, keep it here for one cycle for reference,
  then prune (or move a short line to ROADMAP's Progress Log).
- Big architectural features still get a real phase in ROADMAP.md; this list is for
  the smaller, pick-up-able queue.
