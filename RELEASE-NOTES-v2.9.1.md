# EXP [design] v2.9.1

Version 2.9.1 · build 21 · macOS 26.2 or later

## Canvas and editing

- Smoother panning, zooming, and dragging in large documents. Fixed outlines
  that could appear around complex artwork at low zoom.
- Improved first-click handling in color controls and selection, and made
  Option-drag duplication more predictable.
- Bring Forward and Send Backward move layers one step within their artboard,
  group, or the Wall. The Arrange menu puts those commands within easier reach.
- Transparent areas of images let clicks through to the artwork beneath them.
  Drop shadows follow the image silhouette.

## HTML export and CodePen

- HTML and Handoff exports save raster images as separate files, with CSS
  positioning and SVG clips for masked artwork.
- Code exports optimize images for their placed size by default. Compare
  the original and optimized size before export, and choose original files
  when you need them.
- CodePen handoff adjusts image quality to fit its payload limit and explains
  when the artboard is still too large.
