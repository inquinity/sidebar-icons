# Implementation Plan: Glyph Folder Icon

**Branch**: `feat/glyph-folder-icon` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from [spec.md](spec.md); decisions D1 to D7 in [research.md](research.md).

## Summary

A custom glyph gets one optional folder icon, kept as a file in `Glyphs/` named after the glyph's
id, so it follows the glyph through redrawing and goes with it on delete and Reset All. The icon is
offered, unticked, when a folder is mapped to the glyph, and then flows through 004's existing
folder-icon path (`pendingFolderArt` → `startFolderIcon` → `setFolderIcon`), so the explanation,
replace confirmation, recording and restoration are not re-implemented. No schema bump: the field
is optional on `CustomGlyph`.

The same change fixes the library's separation from applied folders: Reset All no longer deletes
the Glyph Library (research D8, spec Story 4, amending 004 FR-017).

## Technical Context

**Language/Version**: Swift 6, SwiftUI and AppKit (macOS 27); the core in the local package
`Packages/SidebarIconCore`.

**Primary Dependencies**: none new (constitution Principle I).

**Storage**: `config.json` (schema 2, unchanged) plus one new optional file per glyph in
`Glyphs/`.

**Testing**: Swift Testing in `Packages/SidebarIconCore/Tests/SidebarIconCoreTests`, using
`ManagerFixture` and `FakeActool` as in `CreateGlyphTests`; manual checks in
[quickstart.md](quickstart.md).

**Target Platform**: macOS 27, arm64, as 0.4.0.

**Project Type**: desktop app with a core library.

**Constraints**: a 0.4.0 configuration loads unchanged; nothing in a user's folder changes unless
the folder-icon box is ticked (004 FR-011 to FR-015).

**Scale/Scope**: a handful of glyphs per owner; small files.

## Constitution Check

| Principle | Result |
|-----------|--------|
| I. Inspectable and Boring | Pass. No new dependency or tool. The one new file kind, `Glyphs/<glyph id>.folder-art.<png\|pdf\|svg>`, is added to the list of files the app writes (README and quickstart). |
| II. Public API first | Pass. No private API is touched; the private adapter is unchanged. |
| III. User data never modified | Pass (and improved: Reset All no longer destroys the owner's drawings). The folder icon is still set only by the existing opt-in path; the stored copy is in the app's container, and the owner's original file is never changed or needed again. |
| IV. Prove before building | Pass. Nothing here depends on unproven Finder behaviour; the folder-icon mechanics were proven in 004. |
| V. Explicit, reversible effects | Pass. Setting a folder icon from a glyph's art is the same explicit, recorded, undoable action as 004. Reset All still undoes every applied change, as the principle requires, and keeps the library. Delete… removes a glyph and its stored copy. |
| VI. Private API publicly documented | Pass. `PRIVATE_API.md` needs no entry. |

Re-checked after design: unchanged.

## Project Structure

### Documentation (this feature)

```text
specs/005-glyph-folder-icon/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/manager-and-ui.md
├── checklists/requirements.md
└── tasks.md            # from /speckit-tasks
```

### Source Code

```text
Packages/SidebarIconCore/Sources/SidebarIconCore/
├── Model/CustomGlyph.swift          # + folderArtFileName, folderArtURL helpers
├── Config/AppConfiguration.swift    # problems: validate the new file name
├── Config/ConfigStore.swift         # save: keep or delete the art file with the glyph
└── Manager/MappingManager.swift     # createGlyph / importGlyph take art; setGlyphFolderIcon;
                                     # performResetAll keeps glyphs and Glyphs/ (D8)
app/SidebarIcons/
├── AppModel.swift                   # glyph-icon actions; Add Folder tick feeds pendingFolderArt
├── GlyphLibraryView.swift           # row badge, Folder Icon… button and menu item
├── GlyphWizard.swift                # art step also from the library; pass art to createGlyph
├── SidebarIconsApp.swift            # Reset All confirmation says the library is kept
├── AboutView.swift                  # Reset All wording
└── CustomGlyphTab.swift             # "Also use <glyph>'s folder icon" tick
Packages/SidebarIconCore/Tests/SidebarIconCoreTests/
└── GlyphFolderIconTests.swift       # new
```

**Structure Decision**: extend the existing glyph code; no new modules.

## Complexity Tracking

None. Each deviation from the simplest path is in [research.md](research.md).

## Open question for the owner

When the configuration is unreadable, should Reset All remove it (default, as today) or leave it
(keeps any glyphs in it recoverable, keeps the banner)? See research D8.

## Rollback note (T029)

- **Remove the feature**: install 0.4.0 again (`brew reinstall --cask inquinity/tap/sidebar-icons`
  at that version, or the 0.4.0 zip). No data migration is needed in either direction: schema 2 is
  unchanged.
- **A 0.5.0 configuration opened by 0.4.0** loads (0.4.0 ignores the new key). Its next save drops
  `folderArtFileName` and leaves one unreferenced `Glyphs/<id>.folder-art.*` per glyph, which is
  harmless; delete the file or the container to remove it.
- **Folders that already show a glyph's icon** keep it: setting a folder icon copies the art into
  `Icons/` and records it in the ledger as in 004, so 0.4.0's Reset All and Remove still put them
  back. Reset All in 0.4.0 deletes the library again (its old behaviour).
- **Disable only the new Reset All behaviour**: restore `store.remove()`, `config = AppConfiguration()`
  and the `Glyphs/` folder in the removal list in `performResetAll`.
