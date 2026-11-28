---

description: "Task list for Glyph Folder Icon (0.5.0)"
---

# Tasks: Glyph Folder Icon (0.5.0)

**Input**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md) (D1–D7),
[data-model.md](data-model.md), [contracts/manager-and-ui.md](contracts/manager-and-ui.md),
[quickstart.md](quickstart.md)

**Tests**: included, written first. Swift Testing in `GlyphFolderIconTests.swift`; Finder-visible
behaviour is checked with quickstart.md.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on unfinished tasks).
- **[Story]**: US1–US4 (spec.md).
- **(owner)**: needs the owner's approval or hands. **(live)**: needs live control of the Mac
  (ask first, announce with `say`).

## Path Conventions

Core: `Packages/SidebarIconCore/Sources/SidebarIconCore/`. Tests:
`Packages/SidebarIconCore/Tests/SidebarIconCoreTests/`. App: `app/SidebarIcons/`.

---

## Phase 1: Setup

- [x] T001 In the worktree, run `swift test --package-path Packages/SidebarIconCore` and record the
  baseline: every existing test passes before any change.

## Phase 2: Foundational (blocks every story)

- [x] T002 Write failing tests in `Tests/SidebarIconCoreTests/GlyphFolderIconTests.swift`: (a) a
  schema 2 `config.json` whose glyphs have no `folderArtFileName` still loads, `schemaVersion`
  stays 2, and every glyph's icon is nil (FR-009); (b) `AppConfiguration.problems` rejects a
  `folderArtFileName` that is not exactly `<id lowercase>.folder-art.<ext>` with `<ext>` in `png`,
  `pdf`, `svg`; (c) `ConfigStore.save` keeps the art file while the glyph names it and deletes it
  when the glyph is removed or the name becomes nil.
- [x] T003 Add `public var folderArtFileName: String?` to `CustomGlyph` in
  `Model/CustomGlyph.swift` (nil when the glyph has no folder icon; synthesized `Codable`, no
  schema change), with an `init` parameter defaulting to nil.
- [x] T004 In `Config/AppConfiguration.swift` `problems`, require `folderArtFileName` to equal
  `<glyph.id.uuidString.lowercased()>.folder-art.<ext>` with `<ext>` in `png`, `pdf`, `svg`, like
  the existing `templateFileName` rule, so a stored name can't point at another file in `Glyphs/`.
- [x] T005 In `Config/ConfigStore.swift` `save`, include each glyph's `folderArtFileName` in
  `keptGlyphFiles` and in the per-glyph file lists, so a replaced, removed or deleted icon's file
  is deleted through `deleteGlyphFiles` (plain names only). T002 passes.

**Checkpoint**: the model and store carry the field safely; nothing is user-visible yet.

---

## Phase 3: User Story 1 - Keep a folder icon with its glyph (Priority: P1) — MVP

**Goal**: add, replace, remove and keep an icon on a glyph, from New Drawing… and from the library
row.

**Independent Test**: quickstart steps 1–3 and 9.

### Tests for User Story 1

- [x] T006 [P] [US1] In `GlyphFolderIconTests.swift`, with `ManagerFixture` and `FakeActool`: (a)
  `createGlyph(name:svg:folderArt:)` stores `Glyphs/<id>.folder-art.png` and sets the name in the
  saved config; (b) art that fails `FolderArtBuilder.checkMaster` (for example a PNG under
  1024 px) throws `ManagerError.folderArtRefused` and creates no glyph and no file; (c)
  `setGlyphFolderIcon` adds, replaces (a `.pdf` after a `.png` removes the `.png`) and removes
  (nil) the icon; a refusal keeps the earlier icon; (d) `updateGlyph` keeps the icon and its
  file; (e) `deleteGlyph` removes the file; (f) a glyph whose art file was deleted by hand reports
  no icon from `glyphFolderIconURL(for:)` and nothing throws (D7).

### Implementation for User Story 1

- [x] T007 [US1] In `Manager/MappingManager.swift`, add `setGlyphFolderIcon(_ id: UUID, art: URL?)`
  (exclusive, `requireWritable`): check with `FolderArtBuilder.checkMaster`, take the type from
  `AssetImporter.detectFormat(of:)`, write `Glyphs/<id lowercase>.folder-art.<ext>` (refusing a
  linked `Glyphs/` folder as `storeGlyph` does), save the config with the new name, and let
  `ConfigStore.save` remove the old file. Add `glyphFolderIconURL(for:) -> URL?` (nil when none or
  the file is missing).
- [x] T008 [US1] In `Manager/MappingManager.swift`, give `createGlyph(name:svg:)`,
  `createGlyph(name:drawing:)` and `importGlyph(name:template:)` an optional `folderArt: URL? = nil`
  that is checked before anything is written and saved in the same config write as the glyph
  (`storeGlyph`); make `performUpdateGlyph` carry `folderArtFileName` over to the new version.
  T006 passes.
- [x] T009 [US1] In `app/SidebarIcons/AppModel.swift`, add `setGlyphFolderIcon(_:art:)` (a `run`
  wrapper with `alertOnFailure: false`, like the other glyph actions) and
  `glyphFolderIconURL(for:)`.
- [x] T010 [P] [US1] In `app/SidebarIcons/GlyphLibraryView.swift`, show a "Folder icon" label with a
  small folder badge on a row whose glyph has an icon ("Folder icon missing" when the file is
  gone), and add **Folder Icon…** to the button bar and the row's context menu: it chooses art with
  `FolderArtOptInView.chooseMaster()` and offers Remove when one is set; refusals show in the
  window's own error area.
- [x] T011 [US1] In `app/SidebarIcons/GlyphWizard.swift`, show the optional folder-art step when
  the wizard is opened from the Glyph Library for a new glyph (today it needs a `folderName`), and
  pass the chosen art to `createGlyph`; a refused art leaves the glyph uncreated and says why.

**Checkpoint**: User Story 1 works on its own; a glyph can carry, change and lose an icon.

---

## Phase 4: User Story 2 - Offer the icon when a folder uses the glyph (Priority: P2)

**Goal**: Add Folder offers the stored icon, unticked, through 004's existing folder-icon path.

**Independent Test**: quickstart steps 4–6.

### Tests for User Story 2

- [x] T012 [P] [US2] In `GlyphFolderIconTests.swift`: (a) `setFolderIcon(FolderArt(master: <glyph's
  stored file>), for:)` on a mapped folder copies the art into `Icons/` and sets the folder icon
  as in 004; (b) deleting the glyph afterwards leaves that folder's icon and `Icons/` copy intact;
  (c) a mapping to a glyph with an icon and no folder-icon setting leaves the folder untouched
  (no `Icon\r`, same modification date) (SC-003).

### Implementation for User Story 2

- [x] T013 [US2] In `app/SidebarIcons/CustomGlyphTab.swift`, when the selected glyph has a folder
  icon, show the tick "Also use <glyph>'s folder icon", off by default, with the 004 explanation
  text from `FolderArtOptInView`; when ticked, set `model.pendingFolderArt` to the stored file
  (`glyphFolderIconURL`), and clear it when unticked or when another style is chosen. Nothing is
  offered for a glyph without an icon.
- [x] T014 [US2] In `app/SidebarIcons/AppModel.swift`, confirm `applyStyle` and `cancelStyle`
  already carry `pendingFolderArt` through `startFolderIcon` (explanation, replace question,
  restore) for a glyph choice in both Add Folder and Change Icon…; fix only what a test shows
  lacking. T012 passes.

**Checkpoint**: Stories 1 and 2 work: a glyph's icon reaches a folder only by a ticked box.

---

## Phase 5: User Story 3 - The Add Folder art step also fills the glyph (Priority: P3)

**Goal**: art chosen in the Add Folder wizard is also saved on the new glyph.

**Independent Test**: quickstart step 1's counterpart from Add Folder.

- [x] T015 [US3] In `app/SidebarIcons/GlyphWizard.swift`, in the path where `folderName != nil`
  and `updating == nil`, pass the chosen art to `createGlyph(... folderArt:)` as well as setting
  `model.pendingFolderArt`; with the step skipped, pass nil (spec US3 scenarios 1 and 2).
- [x] T016 [P] [US3] In `GlyphFolderIconTests.swift`, add a test that a glyph created with art and
  then used by a mapping keeps its icon when the mapping is removed (the glyph's icon is the
  glyph's, not the mapping's).

---

## Phase 6: User Story 4 - Reset All leaves the Glyph Library alone (Priority: P2)

**Goal**: Reset All undoes everything applied and keeps every glyph, drawing and folder icon
(spec FR-011, FR-012; research D8; amends 004 FR-017).

**Independent Test**: quickstart step 7.

### Tests for User Story 4

- [x] T017 [P] [US4] In `Tests/SidebarIconCoreTests/ImportGlyphTests.swift`, replace
  `resetAllRemovesGlyphsAndBuild` with `resetAllKeepsTheLibraryAndRemovesTheBuild`: after Reset All
  the glyph is still in `manager.glyphs()`, its `Glyphs/` files (template, source, `Assets.car`)
  still exist, `Build/` and the registry bundles are gone, and the mapping is gone. Also check in
  `GlyphFolderIconTests.swift` that a glyph's folder icon file survives Reset All, that the glyph
  can be mapped to a folder again afterwards, and that the folder's own icon was still put back
  (004 FR-014).
- [x] T018 [P] [US4] Check that the other Reset tests (`MappingManagerResetTests`, `ResetTests`,
  `FolderIconProviderTests`, `ReviewFixTests`) still hold, and add a test for an unreadable
  configuration (schema 3): Reset All undoes the ledger, removes the unreadable `config.json` as
  today and leaves `Glyphs/` untouched (research D8 default; change if the owner decides
  otherwise).

### Implementation for User Story 4

- [x] T019 [US4] In `Manager/MappingManager.swift` `performResetAll`, replace `store.remove()` and
  `config = AppConfiguration()` with saving a configuration that keeps `glyphs` and has empty
  `mappings` and `assets` (when the configuration is readable), keep removing `Icons/`, `Build/`
  and `FolderIconBackups/`, and no longer remove `Glyphs/`. The registry bundles are removed as
  before; the next apply rebuilds from `Glyphs/Assets.car`. Update the success message to say the
  library was kept. For an unreadable configuration use the research D8 default. T017 and T018
  pass.
- [x] T020 [P] [US4] In `app/SidebarIcons/SidebarIconsApp.swift`, add to both variants of the Reset
  All confirmation that the Glyph Library is kept; in `app/SidebarIcons/AboutView.swift` keep
  "Reset All removes every change the app made" accurate (for example "...every change it made to
  your Favorites and folders; the Glyph Library is kept").
- [x] T021 [P] [US4] Amend `specs/004-icon-groups/spec.md` FR-017 and SC-005 with a note
  "amended by 005 FR-011: Reset All keeps the Glyph Library", and the `Glyphs/` rows of the 004
  `data-model.md` table so "Removed by" reads "glyph delete" only.
- [x] T022 [US4] Verify no other code path deletes the library on reset or error:
  `grep -rn "glyphsDirectory" Packages app` and read each hit.

**Checkpoint**: all four stories work; the library is separate from the applied state.

---

## Phase 7: Polish and cross-cutting

- [x] T023 [P] Add a row to the "Files the utility writes" table in
  `specs/004-icon-groups/data-model.md`: `Glyphs/<glyph id>.folder-art.<ext>`, "a glyph's folder
  icon art, copied as it is", removed by "glyph delete, replacing or removing the icon" (not Reset
  All, FR-010 and FR-011; the README links to this list).
- [x] T024 [P] Update `README.md` where it describes the Glyph Library (around "Import Glyph…") to
  mention Folder Icon…, and `folder-icon/README.md` so its instructions say New Glyph… with the
  drawing and the icon in one pass instead of "import each glyph.svg".
- [x] T025 [P] Add the 0.5.0 entry to `CHANGELOG.md` under Unreleased: glyphs can carry a folder
  icon, offered unticked in Add Folder; **Reset All now keeps the Glyph Library** (it deleted it in
  0.3.0 and 0.4.0); no change to the stored data of 0.4.0.
- [x] T026 Run the whole package test suite and a Debug build of the app (`xcodebuild -project
  app/sidebar-icons.xcodeproj -scheme sidebar-icons -configuration Debug build`); both must pass.
- [ ] T027 (live) Run quickstart.md's manual checks 1–9 on the Mac, announcing the use of live
  control with `say` first, and record the result and macOS build in `quickstart.md`.
- [x] T028 Independent review of the diff (findings first, then open questions, then a summary):
  a reviewer who did not write the change checks FR-001 to FR-010, the file-name rules (a stored
  name can't reach other files), that no folder changes without the tick, and the 0.4.0 config
  case; fix what it finds.
- [x] T029 Write the rollback note in `plan.md`: removing the feature means restoring 0.4.0;
  a 0.5.0 configuration opens in 0.4.0, which drops the field on its next save and leaves one
  unreferenced file per glyph in `Glyphs/` that Reset All removes (research D2).

---

## Phase 8: Release 0.5.0 (owner approval required before each outward step)

- [ ] T030 (owner) Approve merging `feat/glyph-folder-icon` into `main`.
- [ ] T031 (owner) Bump `MARKETING_VERSION` to 0.5.0, date the CHANGELOG entry, and update the
  README status line; commit as `release: prepare 0.5.0`; create the signed annotated tag `v0.5.0`.
- [ ] T032 Run `scripts/release.sh all` (check, build, notarize, verify).
- [ ] T033 (owner) Approve publishing: push `main` and `v0.5.0`, create the GitHub release with the
  zip and checksum, then update the tap's `Casks/sidebar-icons.rb` (version and `sha256`), run
  `brew style`, and push the tap.

---

## Dependencies and order

- Phase 2 blocks everything. US1 needs Phase 2; US2 needs US1 (the stored icon); US3 needs US1's
  `folderArt:` parameter. US4 needs only Phase 2 and can run in parallel with US2 and US3, but its
  check of a surviving icon (T017) needs US1.
- Within a story: tests, then core, then app.
- Parallel: T006 with T010 after T007–T009 exist; T012 with T013; T023, T024, T025 together.

## Implementation strategy

- **MVP**: Phases 1–3 (the glyph can carry its icon). Ship nothing until US2 is in, because the
  icon is useless to a folder without it; the four stories release together as 0.5.0.
- Stop and ask the owner at T027 (live control) and before every step of Phase 7.
