# EXP [design] v2.9.2

Version 2.9.2 · build 22 · macOS 26.2 or later

## Gradients in color modes

- Gradients can have their own value in each color mode, just like solid
  colors. One design can switch Light and Dark, gradients included.
- Gradient stops, mesh color points and the mesh base can link to saved
  colors. A linked color follows its swatch in every mode and updates when
  you edit the swatch. Editing the color by hand unlinks that one stop.
- Exports keep those links: CSS writes `var(--name)` inside the gradient,
  design tokens write `{color.name}`, and Handoff CSS keeps the reference.

## Design Language editor

- The color and gradient editor shows every mode as a tab, with a dot on
  modes that have their own value. A status line says whether the mode
  follows the base, and Use Base stays in place, disabled when there is
  nothing to clear.
- The editor keeps one size when you switch tabs, so its buttons stay put.
  Gradient type sits behind Change type, and the editor fills the window.
- Choose Saved Color and Choose Saved Gradient show the swatch you picked.
- Editing a swatch from the Design Language panel opens the mode the panel
  is showing.
- The artboard color-mode menu fits its mode name and has a visible outline.
