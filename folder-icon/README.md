# Finder icon groups

These are the inputs for the **Xcode available** workflow in [icon-specification.md](icon-specification.md). In the Glyph Library, choose **New Glyph…** (not Import Glyph…, which takes symbol templates), enter the glyph name, choose `glyph.svg` as the drawing, and choose its `icon.png` at the folder-art step. The glyph then keeps the icon; give a folder the glyph and tick "Also use … folder icon" to use it. To add the icon to an existing glyph, use **Folder Icon…** on its row.

| Folder | Glyph name | Filled-path sidebar SVG | 1024 px folder master |
| --- | --- | --- | --- |
| `~/dev` | `dev.folder` | [`dev/glyph.svg`](dev/glyph.svg) | [`dev/icon.png`](dev/icon.png) |
| `~/SharePoint` | `sharepoint.folder` | [`sharepoint/glyph.svg`](sharepoint/glyph.svg) | [`sharepoint/icon.png`](sharepoint/icon.png) |
| `~/mac-config` | `mac.settings` | [`mac-settings/glyph.svg`](mac-settings/glyph.svg) | [`mac-settings/icon.png`](mac-settings/icon.png) |

Each SVG contains only filled paths in a square viewBox. Its colour is a placeholder; Finder supplies the blue sidebar tint. The optional 16 and 32 pt folder images are omitted because the wizard renders them from each master.

The SharePoint master follows the folder already shown by Finder: a blue folder with the `cloud.fill` symbol. Finder stores that customization in `com.apple.icon.folder#S`, so there is no original image file to copy. The earlier linked-documents concept is preserved as `sharepoint-documents-*` in this directory. The older `dev-sidebar.svg` and `sharepoint-documents-sidebar.svg` files are previews from the first concept and are **not** the filled-path wizard inputs.

The supplied `apply-folder-icons.swift` tool is separate from the icon-group wizard. It applies the root-level `.icns` files to normal Finder folder views; it does not set Favorites sidebar icons. It now skips folders with existing custom icon metadata unless run with `--replace-existing`. Run `swift apply-folder-icons.swift --dry-run` to preview its action. The wizard should be used for the sidebar glyphs.
