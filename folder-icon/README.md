# Sample icon group

A sample input for the glyph wizard, described in
[icon-specification.md](../specs/004-icon-groups/icon-specification.md).

In the Glyph Library, choose **New Glyph ▸ From SVG Drawing…** (not From Symbol Template…, which takes symbol templates), enter
the glyph name `dev.folder`, choose [`dev/glyph.svg`](dev/glyph.svg) as the drawing, and choose
[`dev/icon.png`](dev/icon.png) at the folder-art step. The glyph then keeps the icon; give a folder
the glyph and tick "Also use … folder icon" to use it. To add the icon to an existing glyph, use
**Folder Icon…** on its row.

`glyph.svg` contains only filled paths in a square viewBox. Its colour is a placeholder; Finder
supplies the blue sidebar tint. `icon.png` is a 1024 px folder master; the wizard renders the
smaller sizes from it.
