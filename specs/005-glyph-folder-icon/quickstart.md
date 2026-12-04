# Quickstart: Glyph Folder Icon

Run the unit tests, then the manual checks on a Mac with Xcode (macOS 27.2.1, 26B131 is the
verified build).

```bash
swift test --package-path Packages/SidebarIconCore
```

Expected: all tests pass, including `GlyphFolderIconTests`.

## Manual checks

Use the sample pair in [`folder-icon/`](../../folder-icon/README.md).

1. **Glyph with its icon**: Glyph Library → New Glyph ▸ From SVG Drawing…, name `dev.folder`, drawing
   `folder-icon/dev/glyph.svg`, art `folder-icon/dev/icon.png`. The row shows "Folder icon".
2. **Replace and remove**: select the row → Folder Icon… → choose another PNG; then Remove. The
   row's badge follows; the glyph's drawing does not change.
3. **Redraw keeps it**: add the icon again, then Replace Drawing… with the same SVG. The badge stays.
4. **Offered, ticked (0.5.2; unticked before)**: Add Folder for `~/dev`, Custom Glyph tab, choose `dev.folder`. The tick
   "Also use dev.folder's folder icon" is ticked. Untick it and Apply: the folder is
   unchanged (no `Icon\r`, modification date the same).
5. **Ticked**: repeat with the tick on. The 004 explanation and, for a folder with a custom icon,
   the replace question appear; the folder then shows the icon. Turn the folder icon off: the
   earlier icon returns.
6. **Delete**: delete the glyph (after choosing a replacement style). `Glyphs/` has no
   `.folder-art.` file left, and the folder that already had the icon still shows it.
7. **Reset All keeps the library**: with two glyphs (one with an icon) in use by mapped folders,
   click Reset All. The confirmation says the library is kept. Afterwards the folders and
   Favorites are back to normal, the Glyph Library still lists both glyphs, the icon is still
   attached, and mapping a folder to one of them works again.
8. **0.4.0 config**: copy a 0.4.0 `config.json` with glyphs in; the app opens with every glyph
   and no prompts.
9. **Refusal**: choose a PNG smaller than 1024 px as art; the app says why and changes nothing.

## Live check result (2026-11-28, Debug build, Xcode 27.2 27B52)

Checks 1–7 and 9 passed in the running app; check 8 was not run (it would overwrite the real
config; `ConfigStoreTests`/`GlyphFolderIconTests` cover it).

- 1–3: New Glyph with art shows "Folder icon"; Folder Icon… replaces, removes and re-adds it
  without touching the drawing; Replace Drawing… with the same SVG keeps the badge.
- 4: Add Folder offers "Also use <glyph>'s folder icon", unticked; applying unticked left `~/dev`
  alone (no `Icon\r`, same modification date). No tick is offered for a glyph with no icon.
- 5: Ticked, `~/dev` got `Icon\r`; Turn Off removed it and the Finder metadata.
- 6: Delete (with a folder using it) kept the folder's icon and fell back to the system glyph.
  The `.folder-art.` file removal sits in the container, which the shell cannot read; covered by
  `GlyphFolderIconTests`.
- 7: The confirmation says the library is kept. After Reset All the mappings and `~/dev` icon were
  gone, both glyphs and the icon badge remained, and mapping a folder worked again.
- 9: A 256 px PNG was refused with the reason and "Nothing was changed."

**Environment note**: if a glyph build fails with "Failed to write info plist component", a stale
`ibtoold` started by another process (for example `xcodebuild`) lacks access to the App Group
container. `pkill ibtoold` and retry. This also affects 0.4.0 and is not caused by this feature.
