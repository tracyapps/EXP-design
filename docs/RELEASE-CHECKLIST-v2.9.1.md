# EXP [design] v2.9.1 / build 21

The owner approved this patch after testing the large-document canvas,
duplication, the first color-picker click, and layer stepping. The owner
also visually verified the separate image assets and SVG masks in HTML.

## Distribution

- [x] Record the owner’s live test results and prepare patch release notes.
- [x] Set 2.9.1 / 21 in every project configuration. The full native app
  typecheck and Sparkle configuration preflight passed.
- [ ] Freeze the exact source used to archive v2.9.1.
- [x] The owner validated and exported the Developer ID app from Xcode. The
  app, thumbnail, and both helpers have matching Mach-O UUIDs in the archive
  and export. Deep signature, entitlement, font, and architecture checks
  passed. Gatekeeper and `stapler validate` hit macOS service errors in the
  restricted session, including on the previously validated v2.9 export.
- [x] Verify the final ZIP after extraction. Record the size and SHA-256, then
  sign the ZIP with Sparkle and verify the signature against the app’s key.
- [x] Retrieve the production appcast and preserve its seven existing items
  byte for byte. Verify the new enclosure against the signed ZIP and the
  published app’s unchanged updater key.
- [ ] Publish the exact ZIP at v2.9.1, verify the public download, and deploy
  the matching appcast and release notes.
- [ ] Confirm an installed v2.9 can update through **Check for Updates**.

The export is `../releases/v2.9.1/EXP [design].app`. Its ZIP is
14,031,286 bytes with SHA-256
`8ef3009aa27874af5df5b3112e47cb24f6811162a16887d659c8dc59f45b945d`.
The extracted app retains the export’s notarization ticket byte for byte.
