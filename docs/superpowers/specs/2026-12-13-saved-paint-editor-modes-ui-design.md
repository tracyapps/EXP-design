# Saved color/gradient editor — mode tabs & layout cleanup (approved 2026-12-13)

## Intent
The Design Language editor for a saved color or gradient should show every
mode at a glance, say plainly whether the current mode follows the base or
overrides it, and never move its buttons under the cursor.

## Decisions (owner-approved)
- Gradient/Details tabs use EXP's own segmented control (accent color); this
  also fixes the Typography editor, which shares the control.
- Mode tabs `[ Base | Light | Dark ]` replace the "Edit … For" pop-up. A mode
  with its own value shows a small accent dot after its name; VoiceOver reads
  "overridden"; tooltip says the same. Keep the name "Base" (matches the table).
- A status line replaces the "Uses the base … until …" caption:
  "Overridden in Dark" / "Linked to --x in Dark" / "Follows the base gradient";
  on Base it says which modes follow it. "Use Base Gradient/Color" sits beside
  it, always present, disabled when there is nothing to clear.
- Fixed dialog size: Gradient and Details occupy the same space, so the footer
  never moves. The paint editor fills the dialog width (no dead space).
- Gradient type (Linear/Radial/Mesh) is collapsed behind "Linear · Change
  type…" in this dialog; the current type stays visible. Inspector unchanged.
- Solid colors get the same mode tabs, status line and "Use Base Color".
- "Press Return…" hint only shows for solid colors.

## Approaches
One sensible way: reuse `EXPSegmented` (add an optional badge) and give
`PaintEditor` two opt-in options (fill width, collapsed type control), so the
Inspector is untouched.

## Left to the builder
Exact spacing; dialog width scales with the interface text size.
