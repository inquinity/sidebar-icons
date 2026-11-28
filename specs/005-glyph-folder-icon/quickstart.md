# Quickstart: Glyph Folder Icon

Run the unit tests, then the manual checks on a Mac with Xcode (macOS 27.2.1, 26B131 is the
verified build).

```bash
swift test --package-path Packages/SidebarIconCore
```

Expected: all tests pass, including `GlyphFolderIconTests`.

## Manual checks

Use the sample pairs in [`folder-icon/`](../../folder-icon/README.md).

1. **Glyph with its icon**: Glyph Library → New Glyph…, name `dev.folder`, drawing
   `folder-icon/dev/glyph.svg`, art `folder-icon/dev/icon.png`. The row shows "Folder icon".
2. **Replace and remove**: select the row → Folder Icon… → choose another PNG; then Remove. The
   row's badge follows; the glyph's drawing does not change.
3. **Redraw keeps it**: add the icon again, then New Drawing… with the same SVG. The badge stays.
4. **Offered, unticked**: Add Folder for `~/dev`, Custom Glyph tab, choose `dev.folder`. The tick
   "Also use dev.folder's folder icon" is unticked. Apply with it unticked: the folder is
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
