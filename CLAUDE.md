# Sidebar Icons: notes for coding agents

A macOS app that gives folders in Finder's sidebar Favorites their own icons. The app is built with
Xcode (`app/sidebar-icons.xcodeproj`); its logic is the `SidebarIconCore` package in `Packages/`.

## Workflow

This project uses Spec Kit (`.specify/`, `/speckit-*` skills). Work from the written artifacts in
`specs/` and `.specify/memory/constitution.md`, not from chat history.

## Rules

- **Public repository.** Never commit personal paths, user names, keychain profile names or personal
  images. Credentials (`SIGNING_IDENTITY`, `NOTARY_PROFILE`) live in the git-ignored
  `Secrets.xcconfig`. Refer to other projects' issues by full URL, never a bare `#123`.
- **The app relies on undocumented macOS behavior.** Every private or deprecated API use is
  registered in `PRIVATE_API.md` (Constitution Principle VI); a change that adds, changes or removes
  one updates that file in the same commit. Private calls stay behind the one adapter
  (Principle II).
- **No network access and no telemetry** in the app. The release build checks the executable links
  only system libraries.
- **Build with `just`**, not ad hoc `xcodebuild`: `just build` stamps the build id, and output goes to
  `build.noindex/`. Run `just test` and `just lint` before a commit that touches code or scripts, and `just dead-code` when you add or remove code (new findings fail; see `docs/dead-code-notes.md`).
- Never build a release, notarize, or publish without an explicit go-ahead; the `--go` stages of
  `scripts/release.sh` change things outside this Mac.
- Release notes: add a bullet to `docs/release-notes/UNRELEASED.md` in the same commit as any
  change a user would notice.

@docs/RELEASING.md
