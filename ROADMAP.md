# Roadmap

Where Sidebar Icons is going, and what each step needs. This file is for planning: move items
between sections, add dates and owners, and strike what you drop. Shipped changes are in
the [release notes](docs/release-notes/); the detailed work lives in `specs/NNN-feature/`.

## Where we are

**0.3.1** (2026-11-24, on macOS 27.2.1 build 26B131) is released, notarized and installed.

- Sidebar Favorites show outline-blue system glyphs, your own custom glyphs, or full-colour images.
- A Glyph Library window holds the custom glyphs; a wizard builds them from an SVG (needs Xcode).
- A folder can opt in to full-colour art as its own Finder icon, with backup and restore.
- Everything is undone by Remove, Off and Reset All.

## Constraints that shape every item

From the [constitution](.specify/memory/constitution.md) and [PRIVATE_API.md](PRIVATE_API.md):

- Apple frameworks only; no networking, telemetry, updater, daemon, login item or helper.
- Undocumented macOS behavior is isolated in one adapter and listed publicly. A new macOS build can
  break it, so every macOS release is a risk to plan for.
- Every outside change is recorded first and reversible.
- The app's text states what it does now, never history or what it doesn't do.
- Prove a risky mechanism with an experiment before building on it.

## Next: 1.0.0

1.0.0 means the install is stable. The bundle ID and App Group are settled (lowercase), and the
data format is one the app will keep reading. The gate comes from
[the 002 tasks](specs/002-mapping-manager-v1/tasks.md) ("1.0.0 gate"); status below is what the
0.3.x work covered. Tick items in the 002 file after confirming.

**Must be done**

- [x] F001 Refuse an already-mapped folder right after the folder is picked (after 0.3.1).
- [x] F002 Share one `lsregister -dump` per action (after 0.3.1). *Measure Refresh Finder on a Developer ID build.*
- [x] F003 After removing the last mapping with a failed clear, Refresh Finder retries it (after 0.3.1).
- [x] F015 The registry bundle is rewritten whenever the needed codes change (after 0.3.1).
- [x] F017 `MappingManager.load()` runs through `exclusive` (after 0.3.1).
- [x] F005 Re-point… on Off rows and on rows whose path now resolves elsewhere (0.3.0, 0.3.1).
- [x] F014 Refuse a data folder reached through a link (0.3.0, final security review M1).
- [x] F016, F021 Developer ID release builds; lowercase bundle ID and App Group.

**Decide: do, drop, or defer past 1.0.0** (record the reason in research.md)

- [x] F010 Glyph drawings: the wizard warns about heavy strokes and shows the glyph at sidebar size (after 0.3.1). Full-colour images: no check built, because thin-feature measures flag system glyphs too.
- [x] F011 The image picker accepts `.icns` (after 0.3.1).
- [x] F012 Decided: the 64-colour rule stays until a case it misses turns up.
- [x] F018 Decided: Refresh Finder sends SIGTERM at once. Finder ignores the polite quit, and the
      Apple Event path leaves no Automation record.
- [x] F019 Checked on macOS 27: the open panels add nothing to Recent Items and set no
      `lastuseddate` attribute, and SVG and PDF files with remote references trigger no fetch.
- [x] F020 Decided: dropped. The sidebar override has no Finder extension conflict, and the
      conflicts that can happen are already reported (see specs/003-release-build/plan.md).

**Release checklist for 1.0.0**

- [x] The 0.2.0-format message is retired (0.4.0): schema 1 is refused like any older schema.
- [x] Verify on every macOS build you intend to support: 26B131 is the one build supported, and it is in `verifiedBuilds`.
- [x] A full Reset All leftover audit on a Developer ID build: done on the notarized 0.4.0 (see specs/003-release-build/plan.md).
- [x] README, PRIVATE_API.md and the release notes reviewed against the shipped behavior (0.4.0, with an independent review).

## Candidates after 1.0.0

Rough size: S under a day, M a few days, L a week or more. Order is not a commitment.

| Idea | Why | Size | Notes |
|------|-----|------|-------|
| Follow a renamed or moved folder automatically | Today the row says "Folder missing" until you Re-point | M | Store a stable folder reference; ask before updating. Test how Finder's Favorites behave on rename first |
| One library for everything made | The Glyph Library holds custom glyphs only; images and folder art stay with each mapping | M | Reuse an image or art across folders. Needs a design call first |
| Re-use folder art across folders | Same art for several folders is common | S–M | Falls out of the unified library |
| Folder-icon sizes in the sheet | The sheet doesn't show the art already in use when you reopen it | S | Known; changing only small sizes means choosing the master again |
| Install packaging (disk image) | The zip is fine for one Mac | S | Only if the app leaves this machine |
| GitHub release page with the notarized zip | The tags are public, the builds are not | S | Publishes publicly; decide when |
| Group mappings, bulk Apply | Many folders at once | M | Only if the folder count grows |
| Support more macOS builds | One verified build today | S per build | Each new build needs the live checks |

## Parking lot

Ideas not yet worth sizing. Add freely.

- Icon packs (import a set of glyphs and art together).
- Per-folder light and dark art.
- A menu bar item for Refresh Finder.
- Export and import of the mapping list (as a file, never a service).

## Not planned

Out of bounds under the constitution, so they would need an amendment first:

- Networking, update checks, telemetry, accounts.
- Background daemons, login items, privileged helpers, or reading Finder's sidebar store files.
- Modifying a folder beyond the opt-in icon file and its custom-icon flag.

## How to use this file

1. Pick the next milestone and move its items to a dated section here.
2. Run `/speckit-specify` for each feature that needs a spec; link it from the item.
3. When a release ships, its notes are already in `docs/release-notes/UNRELEASED.md`; tick the items here.
