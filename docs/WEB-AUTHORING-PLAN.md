# Browser authoring for EXP [design]

December 7, 2026 · Deferred product option · Estimates begin when work is staffed

EXP will continue Mac-first. The browser can eventually give Windows, Linux, and Mac designers a way to open, edit and hand off EXP files. For Teams, browser inspection and review can address mixed-OS participation before browser authoring is needed. The immediate priority is the native editor audit and repair work. Use customer conversations to establish which teammates need to author documents and what they would need to do on day one.

## Milestones and timing

| Milestone | Planning range | Proof to continue |
| --- | --- | --- |
| **Browser review pilot** | Days for a local demo, several focused weeks for an invited pilot when Teams work starts | A Mac designer publishes a selected revision. A teammate on a different OS can inspect design tokens and modes, read artboard notes and semantics, and review the same version. Use the existing Guide and selected Handoff artifacts. This is the FEAT-092/086 route. |
| **Editor feasibility prototype** | 2–4 focused weeks from an authoring start | Open representative EXP files. Show pages, a layered artboard and a component instance. Select and move a layer, edit a token or text field, undo, save, and reopen on Mac. Test installed and missing fonts, keyboard layer navigation, and first interaction on medium and large scenes. Document fidelity gaps and choose a renderer on that evidence. |
| **Limited authoring alpha** | Roughly months 2–5 from start | Create and edit real documents with pages and artboards, basic shapes and text, layers, transforms, images, undo/redo, and common token bindings. Open and save supported EXP documents, including legacy fixtures. A designer on Windows runs the workflow independently and hands it off to the Mac client. |
| **Browser editor beta for everyday authoring** | Roughly months 6–12 from start | Complete the agreed design-to-dev workflow across platforms. Add the prioritized vector, component source/instance and state, layout, color mode, effect and handoff features. Verify snapshots and round trips, real document performance, accessible keyboard and screen-reader operation, and recovery from interrupted saves. Publish a feature compatibility list. |
| **Broader Mac feature coverage** | Re-estimate from the alpha and beta evidence | Schedule advanced typography, complex compositing, remaining import/export fidelity, large-document performance, and other features that pilots rely on. Simultaneous editing is its own product and engineering decision. |

These are rough solo-development ranges with focused time and access to real test documents. They include iteration, accessibility and cross-platform verification. Staffing, document fidelity, fonts, and the first pilot’s workflows determine the release schedule.

## Technical plan

- **Exchange EXP data.** Define a versioned contract from the existing `.design` model and Handoff exports. Legacy `.design` files are self-contained JSON. `.designpkg` keeps binary assets separate and content-addressed. The prototype can start with `.design`, with package/asset compatibility proven before broad editing. Preserve stable IDs, source/instance relationships, token links and modes, notes and semantics, and fields the current browser build cannot edit.
- **Share verified behavior.** Use existing Swift fixtures to pin down layout, token resolution, geometry, and file compatibility. Choose browser-native UI and rendering using fixture performance and fidelity. A shared Swift/WebAssembly module is an option for isolated, portable logic once the prototype shows a maintenance benefit. Text, fonts, drawing, hit-testing, selection, clipboard, focus and Undo still require browser-specific work.
- **Open and save safely.** Prototype local import/export first. During limited support, allow browser edits only for supported operations and preserve untouched data on save. Verify Mac → browser → Mac and browser → Mac → browser, including unknown fields, older files, assets and nested components. Use stable document IDs and revision checks for hosted writes. Define permissions, private storage and version recovery for a hosted editor.
- **Build accessible control paths from the start.** Give Layers and Properties keyboard and screen-reader affordances independent of the drawing surface. Check focus order, shortcuts in edit fields, numeric transforms and named alternatives to pointer gestures. Review WCAG and platform guidance during implementation. Test Chrome/Edge on Windows and Safari on Mac, with Linux browsers from the pilot and additional engines as support is committed.

## Team pitch wording

> EXP is Mac-first today. The first web milestone is a browser workspace where the whole team can inspect designs, review tokens and handoff details, and work from the same revision. Full browser editing is on the roadmap. Once we start that work, I’d plan for a limited authoring alpha in a few months and an everyday editor beta in roughly six to twelve months. We’ll set the beta scope around the editing tasks teams need across platforms.

Useful follow-up in the conversation: “Who on your team needs to create or edit designs on Windows or Linux, and what would they need to do in the browser on day one?”
