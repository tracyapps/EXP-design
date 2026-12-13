# EXP [design] v2.9.2 / build 22

Bug-fix and polish release for the color-mode tutorial: gradient mode
overrides, gradient stop / mesh color links, and the saved color & gradient
editor cleanup (2026-12-13 Progress Log entries).

Baseline: v2.9.1 shipped from source commit
`3c65e15f445a02a328f3cfc286072ae885a77bb2` (`release/v2.9.1`). This local repo
doesn't have that commit, and local `website/public/appcast.xml` is behind
production (stops at 2.8). Work from the live feed, never the local one.

## Release candidate

- [x] Release notes: `RELEASE-NOTES-v2.9.2.md`.
- [x] `scripts/set_release_version.sh 2.9.2 22` — all 6 build configurations.
- [x] Live feed fetched before release and saved to
  `../releases/v2.9.2/live-appcast-before-v2.9.2.xml`; identical to v2.9.1's
  `verified-live-appcast.xml` (8 items, newest 2.9.1). Seeded into a clean
  `../sparkle-releases-v2.9.2/appcast.xml`.
- [x] Local gate passed 2026-12-13: Sparkle preflight; design tokens (49),
  library token sync, interface accessibility, canvas pages, semantic HTML
  contract + package, SVG token bridge, effect export coverage, mesh fill,
  native document storage (incl. legacy v2.7 decoder), storage recovery,
  appearance style; website production build; universal Release build
  (app + thumbnail report 2.9.2 / 22, arm64 + x86_64); `git diff --check`.
- [ ] **Owner — scope check.** Confirms the only native changes since v2.9.1
  are this release's:

```sh
cd ~/_dev/apps/exp-design/"EXP [design]"
git fetch origin
base="$(mktemp -d)/v2.9.1"
git worktree add --detach "$base" 3c65e15f445a02a328f3cfc286072ae885a77bb2
diff -rq "$base/EXP [design]" "EXP [design]"
diff -rq "$base/EXPThumbnail" EXPThumbnail
diff -q "$base/EXP [design].xcodeproj/project.pbxproj" "EXP [design].xcodeproj/project.pbxproj"
git worktree remove "$base"
```

  Expected differences, nothing else: `Canvas/CanvasView.swift`,
  `Color/{DesignLanguageCode,DesignLanguageGuide,DesignLanguageIO,MeshPaintControls,PaintEditor}.swift`,
  `Export/SemanticHTMLExporter.swift`, `Model/{AppState,Document,Paint}.swift`,
  `UI/{ArtboardNotesOverlay,Controls,DLDimensionTokenEditor,DLSavedColorEditor,DLTokenDetails,DesignLanguageModes,DesignLanguagePanel,DesignLanguageSettings}.swift`,
  and `project.pbxproj` (version 2.9.2 / 22).

- [ ] **Owner — acceptance.** In a Release run: switch a page between Light
  and Dark with linked gradients; edit a swatch from the panel (opens on the
  page's mode); tabs, dots and Use Base in the editor; About shows 2.9.2 (22).

## Archive and notarize (owner, Xcode)

- [x] Product › Archive (scheme `EXP [design]`, Release).
- [x] Organizer › Distribute App › Direct Distribution; exported to
  `../releases/v2.9.2/EXP [design].app` (2026-12-13).
- [x] Verified: `verify_release_candidate.sh` and `verify_font_distribution.sh`
  pass; `stapler validate` passes; Gatekeeper reports "Notarized Developer ID"
  (Developer ID Application: tracy apps, 65LD7TZAL3). ZIP made with `ditto`
  and re-verified after extraction; `CodeResources` identical.
  `EXP-design-v2.9.2.zip` is **14,492,070 bytes**, SHA-256
  `b22ac3727ae4963fa2edb22cc80fb25404319bc8e7cefe9c045b59b3a1dadd38`.

## Sign and build the feed (owner Terminal — needs your Keychain)

```sh
cd ~/_dev/apps/exp-design/"EXP [design]"
SPARKLE_RELEASES_DIR=../sparkle-releases-v2.9.2 \
  scripts/generate_sparkle_appcast.sh 2.9.2 22 ../releases/v2.9.2/EXP-design-v2.9.2.zip
```

Claude then checks the new feed keeps all 8 older items byte for byte and
verifies the new signature against the app's `SUPublicEDKey`.

## Publish (owner — GitHub)

- [ ] Freeze source on `release/v2.9.2` from the v2.9.1 commit plus this
  release's files; draft the GitHub release with the exact ZIP; check the
  uploaded size/digest; then publish.
- [ ] Deploy the feed + `EXP-design-v2.9.2.html` to expdesign.app the same way
  as v2.9.1 (production commit `fe2df45`); verify the live appcast.
- [ ] Confirm an installed v2.9.1 updates through **Check for Updates**.
