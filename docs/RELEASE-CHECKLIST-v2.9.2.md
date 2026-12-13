# EXP [design] v2.9.2 / build 22

**Released and complete December 13, 2026.** The owner confirmed that an
installed v2.9.1 updated successfully to v2.9.2 through the app.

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
- [x] **Owner — scope check** (run inside `claude-release-publish.sh`: exactly
  the 18 files below plus the version bump; EXPThumbnail unchanged). Confirms the only native changes since v2.9.1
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

- [x] **Owner — acceptance.** In a Release run: switch a page between Light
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

- [x] Feed in `../sparkle-releases-v2.9.2/`: all 8 earlier items byte for byte,
  one new 2.9.2 item (length 14,492,070). The Ed25519 signature verifies
  against the app's `SUPublicEDKey`, the same updater key as v2.9.1.

## Publish (owner — GitHub)

- [x] Source frozen at `bab983d808cd8f39e1897387c721769b87e4caf2` on
  `release/v2.9.2` (v2.9.1 source + this release's files).
- [x] Published [v2.9.2](https://github.com/tracyapps/EXP-design/releases/tag/v2.9.2):
  GitHub reports the same size and SHA-256; the public download matches.
- [x] Feed commit `fed421f061be52af51bd3487f09ff3134daba217` on `main`; Vercel
  production deployment `dpl_jb3tD85HXrQVRA2SJV5BZv2XEiPe` is READY on
  expdesign.app. The live `appcast.xml` and `EXP-design-v2.9.2.html` match the
  staged files byte for byte (saved as `../releases/v2.9.2/verified-live-appcast.xml`).
- [x] The owner confirmed the v2.9.1 to v2.9.2 update succeeded through
  **Check for Updates**.
