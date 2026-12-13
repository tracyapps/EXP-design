# Gradient stop color links — design (approved 2026-12-13)

## Intent
Let every gradient stop, mesh point and mesh base color link to a saved solid
color, the way a whole fill links to a saved style. The owner builds gradient
variables out of color-token variables in his own SCSS ("easier to manage in
the long run"); EXP should hold and export the same structure. Exactness is the
first goal; mode switching comes free (a stop linked to `--primary-purple`
follows it into Dark).

## Goals
- Link/unlink control beside each stop color (linear, radial), each mesh point
  color, and the mesh base — in the Inspector and in Design Language editors.
- Linked colors follow their swatch: in every color mode, and when the swatch
  is edited.
- Exports keep the reference: Guide `tokens.css`/SCSS write `var(--name)` inside
  the gradient; DTCG writes `{color.name}` for the stop color; semantic HTML
  writes `var(--exp-linked-name, #HEX)`.
- Works for gradients on layers, artboard backgrounds, and saved gradient swatches
  (including their per-mode overrides).

## Non-goals
- Linking other color fields (effects, strokes of text) — separate work.
- Library import of stop references.

## Anti-goals
- A stop that silently shows a different color than its swatch.
- Breaking older files or older builds.

## Rules
- Storage: the link lives ON the stop (`GradientStop.colorLink`,
  `MeshPoint.colorLink`, `MeshFill.baseLink`, all optional UUIDs). The stop's
  `color` is always kept as the resolved value, so every renderer and older
  builds draw correctly without knowing about links.
- Resolution: `DesignLanguage.paint(for:in:)` resolves links for the mode it was
  asked about. Every commit (`reconcileTokenBindings`) refreshes linked colors on
  layers/artboard backgrounds for their own mode, and on saved swatches to the
  base value.
- Editing a linked stop's color by hand unlinks that stop only (matches fill links).
- Deleting a swatch keeps the last color and removes the link.
- A link must point at a solid swatch; anything else is ignored (color kept).

## Approaches considered
1. **Link on the stop (chosen).** One mechanism for layers and saved gradients;
   survives stop reordering; composes with gradient mode overrides.
2. Layer binding keys per stop (`fill.stop.<id>`). Reuses node bindings but can't
   reach saved gradient swatches and is fragile when stops are added/reordered.

## Also in this change (owner request)
Artboard color-mode picker: width fits its mode name instead of a fixed 78pt,
and gets a subtle background + outline so its hit area is visible.

## Left to the builder
Exact link-menu presentation (follow the fill link menu); outline opacity values.
