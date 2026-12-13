# Build, test and release tasks (see docs/RELEASING.md). Requires `just` (brew install just).
# Build output goes to build.noindex/ and finished artifacts to dist/; both are git-ignored.

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

project := "app/sidebar-icons.xcodeproj"
scheme := "sidebar-icons"
name := "Sidebar Icons"

# List the available tasks.
default:
    @just --list

# Debug build, counted on the build-number odometer and stamped with the commit it was built from.
build:
    #!/usr/bin/env bash
    set -euo pipefail
    number="$(scripts/build-id --bump --number)"
    commit="$(scripts/build-id --commit)"
    xcodebuild -project {{ project }} -scheme {{ scheme }} -configuration Debug \
        -derivedDataPath build.noindex/DerivedData \
        CURRENT_PROJECT_VERSION="$number" SI_BUILD_COMMIT="$commit" build | tail -n 5
    printf 'Built %s\n' "$(scripts/build-id)"

# Unit tests of the SidebarIconCore package.
test *args:
    cd Packages/SidebarIconCore && swift test --scratch-path ../../build.noindex/package {{ args }}

# shellcheck every script, and check the shared files are current.
lint:
    shellcheck scripts/*.sh scripts/app-icon/*.sh scripts/ver scripts/build-num scripts/build-id scripts/conventions-check scripts/local-secret
    scripts/conventions-check

# Unused-code scan with outskirts (brew install tiny-earth-moon/tap/outskirts); new findings fail. See docs/dead-code-notes.md.
dead-code:
    scripts/outskirts.sh

# Print "<version> build <build number>".
version:
    @printf '%s build %s\n' "$(scripts/ver)" "$(scripts/build-num)"

# Remove build output; keeps dist/ and the files of a release in progress.
clean:
    rm -rf build.noindex/DerivedData build.noindex/DerivedData-dry-run build.noindex/DerivedData-scan build.noindex/package

# Preview the release notes `just release` would compose.
notes:
    scripts/compose-release-notes.sh --version "$(scripts/ver)" --name "{{ name }}"

# Raise the target version above the latest release (minor|major). Never lowers it.
bump segment:
    scripts/bump-version.sh {{ segment }}

# Prepare a release: next build number, composed notes, commit "Release <v> build <n>", signed tag v<v>. --dev: only the signed tag dev-<v>-<n>. Builds and pushes nothing.
release *args: _require-clean _require-notes
    #!/usr/bin/env bash
    set -euo pipefail
    dev=false
    for arg in {{ args }}; do
        case "$arg" in
            --dev) dev=true ;;
            *) echo "unknown argument: $arg (the only one is --dev)" >&2; exit 2 ;;
        esac
    done
    v="$(scripts/ver)"
    latest="$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' | sed 's/^v//' | sort -V | tail -n 1)"
    if [[ -n "$latest" ]]; then
        top="$(printf '%s\n%s\n' "$latest" "$v" | sort -V | tail -n 1)"
        if [[ "$latest" == "$v" || "$top" != "$v" ]]; then
            echo "target $v is not above the latest release v$latest: raise it with just bump <minor|major>" >&2; exit 1
        fi
    fi
    if [[ "$dev" == true ]]; then
        # A dev build changes nothing in the tree: the tag alone records its version and build number.
        existing="$(git tag --points-at HEAD --list "dev-$v-*")"
        if [[ -n "$existing" ]]; then
            echo "HEAD already carries the dev tag $existing: publish that, or commit something new" >&2; exit 1
        fi
        n="$(scripts/build-id --bump --number)"
        git tag -s "dev-$v-$n" -m "{{ name }} $v build $n (dev build)"
        printf '\nTagged dev-%s-%s (signed). Next: just publish check --dev, build, notarize, verify; then push, draft, publish, cask with --dev --go\n\n' "$v" "$n"
        scripts/release.sh check --dev
        exit 0
    fi
    n="$(scripts/bump-version.sh build)"
    notes="docs/release-notes/$v.md"
    scripts/compose-release-notes.sh --version "$v" --name "{{ name }}" > "$notes.tmp"
    mv "$notes.tmp" "$notes"
    scripts/compose-release-notes.sh --stub > docs/release-notes/UNRELEASED.md
    git add Version.xcconfig "$notes" docs/release-notes/UNRELEASED.md
    git commit -m "Release $v build $n"
    git tag -s "v$v" -m "{{ name }} $v"
    printf '\nTagged v%s (signed). Next: just publish check, build, notarize, verify; then push, draft, publish, cask with --go\n\n' "$v"
    scripts/release.sh check

# Run one release stage for the version in Version.xcconfig (see scripts/release.sh --help).
publish stage="check" *args:
    scripts/release.sh {{ stage }} {{ args }}

# (internal) fail before anything changes if the notes cannot be composed
_require-notes:
    @scripts/compose-release-notes.sh --check

# (internal) fail unless the working tree is clean
_require-clean:
    @[[ -z "$(git status --porcelain --untracked-files=no)" ]] || { echo "working tree is dirty: commit or stash first" >&2; exit 1; }
