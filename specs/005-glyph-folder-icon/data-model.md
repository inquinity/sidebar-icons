# Data Model: Glyph Folder Icon

Builds on [004's data model](../004-icon-groups/data-model.md). Only the changes are listed.

## CustomGlyph (changed)

| Field | Type | Rules |
|-------|------|-------|
| `folderArtFileName` | String? | **new**; nil when the glyph has no folder icon. Must equal `<id lowercase>.folder-art.<ext>` with `<ext>` in `png`, `pdf`, `svg`, so a stored name can never point at another file in `Glyphs/` (the same rule as `templateFileName`). |

Everything else on `CustomGlyph` is unchanged. `AppConfiguration.schemaVersion` stays 2.

## State changes

- **Add or replace**: the art is checked, copied to `Glyphs/<id>.folder-art.<ext>`, and the glyph
  is saved with the new name. A replaced file with a different extension is removed by the save.
- **Remove**: the glyph is saved with nil; the save deletes the file.
- **Redraw** (`updateGlyph`): `folderArtFileName` is carried over unchanged.
- **Delete glyph**: the save sees the glyph gone and deletes its art file.
- **Reset All** (changed from 0.4.0): mappings, assets, sidebar overrides and folder icons are
  undone and `Icons/`, `Build/` and `FolderIconBackups/` are removed, but `glyphs` stays in
  `config.json` and `Glyphs/` is kept whole, so every glyph, drawing and folder icon survives.

## Files the app writes (addition)

`Glyphs/<glyph id>.folder-art.png`, `.pdf` or `.svg`: the owner's folder art for that glyph, copied
as it is. Removed by: Delete…, replacing it with another type, or removing the icon. **Not** removed
by Reset All, which now keeps the whole of `Glyphs/` (the 004 table rows for `Glyphs/` change to
"glyph delete" only).
