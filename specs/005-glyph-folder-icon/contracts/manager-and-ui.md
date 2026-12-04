# Contract: Manager and UI for Glyph Folder Icons

## MappingManager (changed and new)

```text
createGlyph(name:, svg:, folderArt: URL? = nil)       changed: also stores the icon
createGlyph(name:, drawing:, folderArt: URL? = nil)   changed
importGlyph(name:, template:, folderArt: URL? = nil)  changed
setGlyphFolderIcon(_ id: UUID, art: URL?)             new; nil removes the icon
glyphFolderIconURL(for: CustomGlyph) -> URL?           new; nil when none or the file is missing
```

- Art is checked with `FolderArtBuilder.checkMaster` before anything is written. A refusal throws
  `ManagerError.folderArtRefused` and changes nothing (the glyph is not created, an earlier icon
  stays).
- `updateGlyph` keeps `folderArtFileName`.
- `deleteGlyph` leaves no art file behind. `resetAll` keeps every glyph and every file in
  `Glyphs/` (D8) and still undoes everything applied.
- Calls are exclusive and need a writable configuration, like the other glyph actions.

## UI (contracts/ui.md of 004, additions)

| Place | Change |
|-------|--------|
| Glyph Library row | A small folder badge and the text "Folder icon" when the glyph has one; "Folder icon missing" when the file is gone. |
| Glyph Library buttons and row menu | **Folder Icon…** (enabled with a selection): choose art, or Remove when one is set. |
| New Glyph ▸ From SVG Drawing… wizard opened from the library | The art step is shown, optional, and can be skipped. |
| Add Folder, Custom Glyph tab | When the selected glyph has an icon: a tick "Also use <glyph>'s folder icon", off by default, with the 004 explanation. Ticking sets `pendingFolderArt` to the stored file. |
| Reset All confirmation | Adds that the Glyph Library is kept; one sentence, in both variants of the text. |
| Add Folder wizard art step | Unchanged to the owner; the art is also saved on the glyph. |
