# Release build (feature 003)

**Status**: Released 0.2.0 on this Mac (2026-11-22); work-Mac check pending | **Branch**: `003-release-build`

The owner needs Sidebar Icons on a work Mac, copied by hand until a Homebrew tap exists. This
covers 002 follow-ups F016 (Release build and signing) and F021 (lowercase identifiers).

## Decisions (owner, 2026-11-22)

- **Identifiers first (F021)**: lowercase bundle ID and App Group
  (`com.altmansoftwaredesign.sidebaricons`) before the first install outside development, so no
  Mac ever needs a migration. Version 0.2.0 (breaking: new container).
- **Notary profile**: reuse the keychain profile desktop-name-manager uses; its name lives in the
  git-ignored `Secrets.xcconfig` (`NOTARY_PROFILE`) and is never printed.
- **Package**: a zip of the stapled app plus `LICENSE` and `PRIVATE_API.md` (no DMG).
- **Work Mac**: macOS 27 on a build other than 26B131; the unverified-build banner shows there
  until that build is checked and added to `SidebarIconCoreInfo.verifiedBuilds`.

## Constitution Check

| Principle | Check | Result |
|-----------|-------|--------|
| I. Inspectable and Boring: "built locally from source with Xcode" | The owner builds the release from source with Xcode (through `scripts/release.sh`) on the owner's Mac and copies it to the owner's other Mac. Nothing is fetched, no updater, no new dependency | Pass |
| I. Signing: "Developer ID signing for every target"; team-prefixed App Group | Release is signed with the team's Developer ID Application certificate; the App Group is `45GJWJVQN2.com.altmansoftwaredesign.sidebaricons`; the script refuses any other team | Pass (settles F016) |
| II–VI | No change to the adapter, private API use, folders, side effects or the register | Pass |
| Future: Homebrew tap | Handing a prebuilt app to other people is distribution, not a local build; amend Principle I before adding the tap | Open (owner) |

## Design

- Release configuration: `CODE_SIGN_STYLE = Manual`, `CODE_SIGN_IDENTITY = "Developer ID
  Application"`, `OTHER_CODE_SIGN_FLAGS = --timestamp`, `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO`
  (no `get-task-allow`), hardened runtime, no provisioning profile (the team-prefixed App Group
  needs none on macOS). Debug keeps automatic development signing.
- `scripts/release.sh`, modelled on desktop-name-manager's: `check` (clean tree, annotated tag,
  CHANGELOG entry, tests, identity, notary profile) → `build` (signature, team, timestamp,
  entitlement, linkage and path-leak checks; zip; SHA-256) → `notarize` (refuses a non-Developer ID
  payload; `notarytool submit --wait`, staple with retries, zip again) → `verify` (quarantined copy:
  signature, stapled ticket, Gatekeeper "Notarized Developer ID", `syspolicy_check distribution`).
  Dry runs build into `<version>-dry-run`, never over a real release. Nothing is published or pushed.
- Run the real release from the main checkout after merging (its `Secrets.xcconfig` and
  `build.noindex/` are local and git-ignored), so removing the feature worktree loses nothing.

## Review (2026-11-22)

Independent code and security review: no blocking findings; ship with conditions. Fixed: the
path-leak check could pass on a match (SIGPIPE under `pipefail`); a dry run could replace a real
release, and notarize didn't check the signature first; errors inside `$(…)` were lost; signing
lines in a failed build's log excerpt; no team check; no test output on failure; CHANGELOG and
README wording; old identifiers in 002's plan. Not changed: a timed-out notarization is submitted
again rather than resumed (rare; `notarytool wait <id>` by hand).

## Verification

1. `scripts/release.sh all` succeeds for the tagged version.
2. On this Mac: install the zip's app in `/Applications`; it opens without a Gatekeeper prompt;
   add one mapping, Refresh Finder, Reset All; uninstall.
3. On the work Mac (owner): copy, unzip, move to `/Applications`, open; add, then Reset All.
4. Independent code and security review of the signing settings, entitlements and script.

## Results (2026-11-22, macOS 27.2.1 (26B131))

| Check | Result | Notes |
|-------|--------|-------|
| `scripts/release.sh all` for `v0.2.0` at `bcf00ee` | Pass | Gates met; Developer ID Application, hardened runtime, secure timestamp, App Group only; links only system libraries; no personal paths in the binary. Notarization Accepted (submission `48288fb9…`), ticket stapled; the quarantined copy passes Gatekeeper as Notarized Developer ID; `syspolicy_check distribution` clean. Zip SHA-256 `82c4aa42411d13ece023b3856cd9d9c4cf68bf4204025ac358a5c3953f8c3a1c` |
| Install on this Mac | Pass | From the zip into `/Applications`: `spctl` accepted (Notarized Developer ID), stapler validates; opens with no banner |
| Smoke test | Pass | Add `~/dev` → Applied (`S001`), icon in the sidebar; Refresh Finder restarted Finder once (13 s); Reset All → no overrides, no registry bundle, no icon types |
| Work Mac | Pending | Owner: copy, unzip, move to `/Applications`, open, add one mapping, Reset All; report the macOS build |

Finding for F018: from the hardened release app, Refresh Finder's polite quit went through an Apple
Events privacy check (TCC) with no prompt on screen, and the restart took the 5-second fallback to
SIGTERM before Finder came back (13 s in all). Finder restarts correctly; the polite quit appears not
to be allowed. Decision (F018): drop the polite quit. Finder ignores it, no Automation record is
created, and `FinderRestarter` now sends SIGTERM directly.

Finding for F019 (macOS 27, this Mac): the open panels add nothing to Finder's recent folders and set
no `com.apple.lastuseddate#PS` or Spotlight last-used date on a picked folder or image. A loopback
listener saw 0 requests while SVG files (image href, stylesheet, CSS `url()`, external entity,
`foreignObject`) and a PDF (URI actions) loaded through `NSImage` and `CGImageSource`. The app has no
sandbox, so Principle I rests on the renderer's behaviour; re-run the check on each new macOS build.

Finding for F020 (macOS 27, this Mac, a throwaway folder inside Dropbox): a synced folder dragged into
Favorites takes a sidebar glyph, and the Dropbox, OneDrive, Google Drive and iCloud entries in Locations
are untouched. Folder art wrote the hidden `Icon\r` and the custom-icon flag; Dropbox kept both for over
a minute, and Remove deleted the file, cleared the flag and restored the stock icon. Setting the folder
icon made the sidebar glyph fall back to the stock folder until Refresh Finder. Not checked: the file
on Dropbox's servers or on another device. Decision (F020): dropped. Finder Sync extensions only badge
items, Locations icons come from File Provider domains, and the conflicts that can happen are already
reported.

Reset All audit (0.4.0, the notarized Developer ID build, macOS 27.2.1 26B131): with a custom glyph, a
system glyph, a full-colour image and a folder icon all set, Reset All left: no mappings, an empty Glyph
Library, 0 `IconRegistry`/`sidebaricons.icon` entries in `lsregister -dump` (20 before the test with
the owner's own mappings, 32 with all styles set), no `Icon\r` and no custom-icon flag on the folder,
and every Favorite on its stock icon after Refresh Finder (about one second). Left behind: the
`com.apple.provenance` attribute macOS adds to a folder an app writes into, and the app's window-state
preferences file (removed by README "Undoing everything" step 3). Not checked from the shell: the
container's contents (protected from the shell by macOS); the app's own views were empty.

## Rollback

Nothing outside the repository changes except the notarization upload and the test install. On any
Mac: Reset All, quit, delete the app and its container. Reverting the branch restores 0.1.0.
