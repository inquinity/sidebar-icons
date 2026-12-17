# Dead-code notes

Why findings are accepted in `docs/dead-code-baseline.txt` (written by `scripts/outskirts.sh --write-baseline`, never
edited by hand). Dated, newest first. A new finding fails `just dead-code`.

## 2026-11-30: triage of the first scan

Every baselined finding was reviewed. Of the 105: 6 were dead and removed (the unused `SymbolTemplateWriter.glyphIDs`,
`FolderIconProvider.entries()`, `AppModel.add(folder:image:)`, `FolderArtRequest.folderName`, `GlyphWeight.Measure.typical`
and `SVGShapes.commandCount`), 7 were false positives and now carry an `// outskirts:ignore` comment, and 92 stay in the
baseline for the reasons below. Remember what the scan does **not** cover: it indexes the app scheme only, so anything
used solely by `spike/SidebarIconSpike`, the `make-symbol-template` tool or the package tests looks unused.

- **Redundant public accessibility (the bulk, 76)**: `ConfigStore.swift`, `FinderRestarter.swift`,
  `AssetCatalogWriter.swift`, `AssetImporter.swift`, `ICNSConverter.swift`, `IconRegistryBundle.swift`,
  `OSTypeAllocator.swift`, `ContainerLocator.swift` (`ContainerError`), `FolderIconProvider.swift`,
  `LaunchServicesOverrideProvider.swift` and `SidebarIconProvider.swift`. The app does not use these across the module
  boundary, but narrowing them to `internal` would break the 13 test files that use a plain `import SidebarIconCore`
  (the other 31 use `@testable`), `spike/SidebarIconSpike` (it uses `LaunchServicesOverrideProvider`, `ContainerLocator`
  and the provider types) and the `make-symbol-template` tool. The package is deliberately a public library
  (`Package.swift` exports it as a product); keep the surface until a separate change decides to narrow it.
- **Persisted fields written but never read in production code**: `AppConfiguration.schemaVersion`,
  `LedgerStore.File.schemaVersion`, `OutsideChange.appliedAt` and `OutsideChange.macOSBuild`. They are Codable keys of
  `config.json` and the ledger, which are read back by the tests and
  by existing files on disk; removing one changes the on-disk format and the compatibility story, so they stay.
- **Written but read only by tests**: `MappingRow.osType` (`MappingManager.swift`) and
  `ResetReport.Failure.change` (`SidebarIconProvider.swift`); both are asserted in `ImportGlyphTests`,
  `SystemGlyphTests` and `ResetTests`.
- **The `SidebarIconProvider` protocol** (`SidebarIconProvider.swift`: `mechanism`, `status(for:)`, `apply(_:assets:)`,
  `reset()`) and its `LaunchServicesOverrideProvider` witnesses (`mechanism`, `status(for:)`, `apply(_:assets:glyphs:assetsCar:only:)`,
  `reset()`): the protocol is the seam Constitution Principle II requires, and the spike calls it through the
  providers. Unchanged from the first note.
- **Used only by the package tests**: `MappingManager.createGlyph(name:svg:folderArt:)` and `updateGlyph(_:svg:)` (with
  their private helper `drawingData(_:)`; the app uses the `drawing: Data` forms, but the svg-URL forms are in
  `specs/004-icon-groups/contracts/mapping-manager.md` and are exercised by `CreateGlyphTests`), `SidebarMapping.init(id:folderPath:iconAssetID:osType:enabled:)`
  (`SidebarMapping.swift`, the 0.2.0 full-colour convenience initialiser used throughout the tests),
  `IconRegistryBundle.write(_:assetsCar:hash:to:)` (the URL form, used by `IconRegistryBundleTests`; the app calls the
  `assetsCarData` form). Deleting any of them means rewriting tests for no gain in the shipped app.

## 2026-11-30: first outskirts scan

The first scan reported 105 findings, all baselined as known so the gate can start strict. They were then
reviewed one by one (the note above); the original grouping follows:

- **Redundant public accessibility** in `SidebarIconCore`: most of the package's API is `public` for historical
  reasons and used only inside it or by the app through `@testable`-free imports; check each before narrowing it.
- **Assign-only and unused properties** (for example `mechanism`, `folderPath`, `note`, `change`): some are
  read by the ledger or by tests, so confirm before deleting.
- **The `SidebarIconProvider` protocol** reports unused members because the single implementation is
  `LaunchServicesOverrideProvider`; the protocol is the seam Constitution Principle II requires, so these stay.
