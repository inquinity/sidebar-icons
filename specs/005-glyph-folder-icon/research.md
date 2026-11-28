# Research: Glyph Folder Icon

Decisions that shaped [plan.md](plan.md). Nothing here needed an experiment (constitution
Principle IV): the folder-icon mechanics were proven in 004.

## D1. Where the icon is stored

**Decision**: `Glyphs/<glyph id, lowercase>.folder-art.<ext>`, with `<ext>` one of `png`, `pdf`,
`svg`. The glyph records the file name in an optional `folderArtFileName`.

**Rationale**: it is next to the glyph's other files, as the owner asked. Keying it by the glyph's
id, not its drawing version, means a redraw (which makes a new `versionID` and new file names)
leaves it alone (FR-004). `ConfigStore.save` already deletes the `Glyphs/` files of removed glyph
versions by comparing file names; adding the art name to the kept set makes replace, remove and
delete clean up with no new code path. (Reset All no longer touches `Glyphs/`; see D8.)

**Alternatives**: an `IconAsset` in `Icons/` referenced from the glyph. It reuses the importer, but
`ConfigStore.save` prunes assets that no mapping references, so the pruning rule would have to
change, and the icon would live apart from the glyph.

## D2. No schema bump

**Decision**: `CustomGlyph.folderArtFileName: String?`. `CustomGlyph` uses synthesized `Codable`,
so a missing key decodes as nil and schema 2 stays.

**Rationale**: FR-009 and SC-004. 0.4.0 configs load unchanged.

**Rollback note**: a 0.5.0 configuration opened by 0.4.0 loads (it ignores the key); 0.4.0's next
save drops the field and leaves one unreferenced file in `Glyphs/`, which Reset All removes.

## D3. How the icon reaches a folder

**Decision**: when the owner ticks "Also use <glyph>'s folder icon" in Add Folder, the app sets
`pendingFolderArt` to the glyph's stored file. `applyStyle` then runs the existing
`startFolderIcon` path after the mapping exists.

**Rationale**: that path already gives the explanation sheet, the replace confirmation, the
recording, the fingerprint and the restore (FR-005, SC-003), and `setFolderIcon` copies the art
into `Icons/` as an `IconAsset`, so a folder's icon no longer depends on the glyph's file. Deleting
a glyph therefore never changes a folder that already has the icon (spec edge case).

**Alternatives**: a second code path that sets the icon directly. Rejected: it would duplicate the
safety rules of 004.

## D4. Which art, which checks

**Decision**: master art only, validated with `FolderArtBuilder.checkMaster` (004 FR-012); the type
comes from `AssetImporter.detectFormat(of:)` (content, not extension). Hand-tuned small sizes stay
a per-folder feature of Folder Icon….

**Rationale**: the owner wants a glyph and one icon; per-size overrides belong to a folder.

## D5. One manager call for the Library button

**Decision**: `MappingManager.setGlyphFolderIcon(_:art:)` (art nil removes). `createGlyph` and
`importGlyph` take an optional art URL so a new glyph and its icon are saved in one config write.

**Rationale**: a glyph and its icon are then never half-saved. If the art is refused, the call
throws before anything is written and the glyph is not created.

## D6. Add Folder wizard art step (FR-008)

**Decision**: `GlyphWizard` passes the chosen art to `createGlyph`, and keeps setting
`pendingFolderArt` for the folder.

**Rationale**: the folder gets its icon as before and the glyph keeps a copy.

## D7. A missing stored file

**Decision**: if `folderArtFileName` is set but the file is gone, the manager treats the glyph as
having no icon and the library row shows that; nothing throws.

**Rationale**: the container may be edited by hand; the spec requires a clear row, not a failure.

## D8. Reset All keeps the Glyph Library (amends 004 FR-017)

**Decision**: `MappingManager.performResetAll` stops deleting the library. After it undoes the
ledger (sidebar overrides, registrations, folder icons), it saves a configuration that keeps
`glyphs` and has no `mappings` and no `assets` (`ConfigStore.save` then prunes the unreferenced
copied images), instead of `store.remove()` and `config = AppConfiguration()`. It no longer removes
`Glyphs/` (drawings, templates, folder icons, `Assets.car`, `Assets.key`); it still removes
`Icons/` (applied art), `Build/` and `FolderIconBackups/`. The confirmation text says the library
is kept.

With no glyphs there is nothing to keep, so `config.json` is removed as in 0.4.0.

**Rationale**: the owner's rule: the library and the applied folders are separate, and library
items are deleted one at a time with Delete…. The combined car stays valid because it depends only
on the glyph set, which is unchanged, so the next Add Folder can use it.

**Open question (default chosen)**: when the configuration can't be read (schema newer than 2,
invalid), `ConfigStore.save` refuses to overwrite it. Reset All then undoes the ledger and removes
the unreadable `config.json` as today (004 FR-016 relies on this), but leaves `Glyphs/` alone. The
alternative is to leave an unreadable `config.json` in place too, which keeps glyphs recoverable
but leaves the "unreadable configuration" banner after a reset.

**Side effects to handle**: the test `resetAllRemovesGlyphsAndBuild` in `ImportGlyphTests.swift`
and the texts in `SidebarIconsApp.swift` (confirmation), `README.md` ("Undoing everything") and
`AboutView.swift` change with it.

## Review log (T028, independent review of the diff)

Fixed after the review:

- **Stale pending art**: `applyStyle` keeps the pending folder art only when it is the chosen glyph's
  own stored icon, and opening Add Folder or Change Icon… clears it, so a tick left over from a
  closed picker can't reach another glyph or folder.
- **Replacing with another file type** installed the new file after the save and deleted the old
  one in the save, so a failure in between lost the icon. A new file name is now installed before
  the save (a crash leaves an orphan), and the same name after it.
- **Staging files** (`*.folder-art.<ext>.new`) left by an interrupted action are removed at the next
  glyph action.
- **Art copy**: the chosen file's bytes are copied (a link is followed, never copied as a link) and
  the stored copy is checked again, so what is stored is what was checked.
- **Reset All** removes a `Glyphs/` that is a symbolic link (the link only), as it always did, so a
  refused linked folder can still be cleared.

Not changed, by decision:

- Reset All throwing when saving the kept configuration fails, after the ledger was undone, has the
  same shape as the old `store.remove()` failure and is not a regression.
- A 0.5.0 configuration opened by 0.4.0 loses the icon reference on its next save and leaves one
  unreferenced file (see the rollback note in plan.md).
- A glyph whose icon file is missing keeps showing "Folder icon missing" until the owner replaces or
  removes it; it is not silently cleared.
- `setFolderIcon` re-checks the stored art with `checkMaster` (004), which bounds a swapped file.
