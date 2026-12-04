#!/usr/bin/env bash
#
# Builds, notarizes, verifies and publishes a release of the Sidebar Icons app, one stage at a time
# (docs/RELEASING.md describes the procedure; `just release` prepares the tagged release commit first):
#
#   check -> build -> notarize -> verify -> push -> draft -> publish -> cask -> record
#
# The result of verify is dist/sidebar-icons-<version>.zip: the Developer ID signed, notarized and stapled
# app with LICENSE and PRIVATE_API.md, ready to copy to another Mac. The stages after it change something
# outside this Mac and do nothing without --go. The version and build number are in Version.xcconfig.
#
# The notary profile (a `xcrun notarytool store-credentials` keychain profile) comes from
# SIDEBARICONS_NOTARY_PROFILE or NOTARY_PROFILE in the local, git-ignored Secrets.xcconfig. The signing
# identity comes from SIDEBARICONS_SIGNING_IDENTITY, SIGNING_IDENTITY in Secrets.xcconfig, or the keychain's
# only "Developer ID Application" identity. The script never prints or logs either (a failed build's log
# excerpt has signing lines removed); it refuses to run with xtrace, which would show them.
#
# Usage: scripts/release.sh <stage> [--dry-run] [--go] [--tap DIR] [--help]

# shellcheck disable=SC2034  # the palette is shared by every script; not every colour is used
set -euo pipefail
set +x

# Define color codes for terminal output
COLOR_GREEN="\e[32m"         # Used for success messages and instructions
COLOR_RED="\e[31m"           # Used for error messages and warnings
COLOR_YELLOW="\e[33m"        # Used for help text, lists, and informational content
COLOR_MAGENTA="\e[35m"       # Available for general use
COLOR_CYAN="\e[36m"          # Available for general use
COLOR_BLUE="\e[34m"          # Available for general use; does not show on screen well
COLOR_BRIGHTYELLOW="\e[93m"  # Used for highlighting important actions and status
COLOR_RESET="\e[0m"          # Used to reset color formatting

# Function to print colored output
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET"
}

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# File and command names have no spaces; "Sidebar Icons" is only the name the app shows.
project="${repository_root}/app/sidebar-icons.xcodeproj"
scheme="sidebar-icons"
executable_name="sidebar-icons"
app_name="${executable_name}.app"
bundle_identifier="com.altmansoftwaredesign.sidebaricons"
team_identifier="45GJWJVQN2"
app_group="${team_identifier}.${bundle_identifier}"
release_repository="inquinity/sidebar-icons"
cask_name="sidebar-icons"
stages="check build notarize verify push draft publish cask record"
local_stages="check build notarize verify"

stage=""
dry_run=false
go=false
tap_directory=""
dry_run_note=""
temporary_directory=""
unmet_gates=0

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/release.sh <stage> [--dry-run] [--go] [--tap DIR] [--help]"
    print_colored "$COLOR_YELLOW" "Stages, in order (or \"all\" for ${local_stages}): ${stages}"
    print_colored "$COLOR_YELLOW" "  check     clean tree, signed tag on HEAD, release commit, notes, tests, lint, conventions, identity, notary profile"
    print_colored "$COLOR_YELLOW" "  build     Release build signed with Developer ID; signature, entitlement and linkage checks; zip and SHA-256"
    print_colored "$COLOR_YELLOW" "  notarize  submit the zip to Apple's notary service, wait (up to 30 minutes), staple, zip again"
    print_colored "$COLOR_YELLOW" "  verify    unpack a quarantined copy as another Mac would, check Gatekeeper accepts it, copy it to dist/"
    print_colored "$COLOR_YELLOW" "  push      (--go) push main and the tag to origin; refuses a tag that fails git tag -v"
    print_colored "$COLOR_YELLOW" "  draft     (--go) create the GitHub Release as a draft with the zip and its SHA-256 attached"
    print_colored "$COLOR_YELLOW" "  publish   (--go) check the draft's download against the recorded SHA-256, then make it public"
    print_colored "$COLOR_YELLOW" "  cask      (--go --tap DIR) bump the cask in the tap clone from the published asset, audit it, commit it (not pushed)"
    print_colored "$COLOR_YELLOW" "  record    commit the next revision as the new target version"
    print_colored "$COLOR_YELLOW" "  --dry-run with check: list every unmet gate; with build: sign ad hoc, contact nothing"
    print_colored "$COLOR_YELLOW" "Credentials: SIDEBARICONS_NOTARY_PROFILE / NOTARY_PROFILE and optionally SIDEBARICONS_SIGNING_IDENTITY /"
    print_colored "$COLOR_YELLOW" "SIGNING_IDENTITY, from the environment or the git-ignored Secrets.xcconfig. Never printed."
}

die() {
    print_colored "$COLOR_RED" "Error: $1" >&2
    exit 1
}

cleanup() {
    if [[ -n "$temporary_directory" && -d "$temporary_directory" ]]; then
        rm -rf "$temporary_directory"
    fi
}
trap cleanup EXIT

# --- Arguments -------------------------------------------------------------------------------------

while (($# > 0)); do
    case "$1" in
        --help|-h) usage; exit 0 ;;
        --dry-run|-n) dry_run=true; dry_run_note=" (dry run)"; shift ;;
        --go) go=true; shift ;;
        --tap) tap_directory="${2:?--tap needs the folder of the local tap clone}"; shift 2 ;;
        -*) usage; die "unknown option: $1" ;;
        *)
            [[ -z "$stage" ]] || die "only one stage at a time (got \"${stage}\" and \"$1\")"
            stage="$1"; shift ;;
    esac
done
[[ -n "$stage" ]] || { usage; exit 1; }
[[ " ${stages} all " == *" ${stage} "* ]] || die "unknown stage \"${stage}\" (stages: ${stages}, all)"
if "$dry_run" && [[ "$stage" != "check" && "$stage" != "build" ]]; then
    die "--dry-run applies to check and build only (the other stages need a real build)"
fi

cd "$repository_root"
temporary_directory="$(mktemp -d "${TMPDIR:-/tmp}/sidebar-icons-release.XXXXXX")"

# --- Version and paths -----------------------------------------------------------------------------

version="$(scripts/ver)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the version \"${version}\" in Version.xcconfig is not MAJOR.MINOR.REVISION"
tag="v${version}"
# The release commit holds the build number. Read it from HEAD, not the working tree.
build_number="$(git show HEAD:Version.xcconfig | awk -F' *= *' '$1 == "CURRENT_PROJECT_VERSION" { print $2; exit }')"
[[ "$build_number" =~ ^[0-9]+$ ]] || die "no build number in Version.xcconfig at HEAD"
release_subject="Release ${version} build ${build_number}"
notes_file="${repository_root}/docs/release-notes/${version}.md"
# Working files stay in build.noindex; verify copies the finished zip to dist/.
artifact_directory="${repository_root}/build.noindex/release/${version}"
"$dry_run" && artifact_directory="${artifact_directory}-dry-run"
payload="${artifact_directory}/payload"
derived_data="${repository_root}/build.noindex/DerivedData"
"$dry_run" && derived_data="${derived_data}-dry-run"
zip_name="sidebar-icons-${version}.zip"
zip_path="${artifact_directory}/${zip_name}"
procedure_log="${artifact_directory}/release.log"
mkdir -p "$artifact_directory"

log_result() {
    printf -- "- %s %s%s: %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$stage" "$dry_run_note" "$1" >>"$procedure_log"
    print_colored "$COLOR_GREEN" "$1"
}

require_command() {
    command -v "$1" >/dev/null || die "the command \"$1\" is needed"
}

require_file() {
    [[ -f "$1" ]] || die "${1#"${repository_root}"/} is missing: run the $2 stage first"
}

# gate <description> <command...>: must pass. Under --dry-run every unmet gate is listed instead of stopping.
gate() {
    local description=$1
    shift
    if "$@"; then
        print_colored "$COLOR_GREEN" "PASS  ${description}"
    elif "$dry_run"; then
        print_colored "$COLOR_RED" "FAIL  ${description}"
        unmet_gates=$((unmet_gates + 1))
    else
        die "gate not met: ${description}"
    fi
}

recorded_sha256() { awk '{print $1}' "${zip_path}.sha256"; }

# --- Credentials (never printed) ---------------------------------------------------------------------

# A value from the local, git-ignored Secrets.xcconfig, or nothing.
local_secret() {
    local secrets="${repository_root}/Secrets.xcconfig"
    [[ -f "$secrets" ]] || return 0
    awk -F' *= *' -v key="$1" '$1 == key { print $2; exit }' "$secrets"
}

resolve_signing_identity() {
    [[ -n "${SIDEBARICONS_SIGNING_IDENTITY:-}" ]] && return 0
    SIDEBARICONS_SIGNING_IDENTITY="$(local_secret SIGNING_IDENTITY)"
    if [[ -z "$SIDEBARICONS_SIGNING_IDENTITY" ]]; then
        local identities
        identities="$(security find-identity -v -p codesigning 2>/dev/null \
            | sed -n 's/.*"\(Developer ID Application: .*\)"$/\1/p' | sort -u)"
        [[ "$(grep -c . <<<"$identities")" == "1" ]] && SIDEBARICONS_SIGNING_IDENTITY="$identities"
    fi
    return 0
}

resolve_notary_profile() {
    [[ -n "${SIDEBARICONS_NOTARY_PROFILE:-}" ]] && return 0
    SIDEBARICONS_NOTARY_PROFILE="$(local_secret NOTARY_PROFILE)"
    return 0
}

signing_identity_usable() {
    resolve_signing_identity
    [[ -n "${SIDEBARICONS_SIGNING_IDENTITY:-}" ]] || return 1
    security find-identity -v -p codesigning 2>/dev/null | grep -qF "\"${SIDEBARICONS_SIGNING_IDENTITY}\""
}

notary_profile_usable() {
    resolve_notary_profile
    [[ -n "${SIDEBARICONS_NOTARY_PROFILE:-}" ]] || return 1
    xcrun notarytool history --keychain-profile "$SIDEBARICONS_NOTARY_PROFILE" >/dev/null 2>&1
}

# --- Gates -----------------------------------------------------------------------------------------

# No uncommitted change to tracked files, and no untracked file where Xcode or SwiftPM would build it
# (app/ is a file-system-synchronized group). Untracked files elsewhere (for example artwork) are allowed.
tree_is_clean() {
    [[ -z "$(git status --porcelain --untracked-files=no)" ]] \
        && [[ -z "$(git status --porcelain --untracked-files=all -- app Packages)" ]]
}

# A signed annotated tag on HEAD whose signature verifies.
tag_is_signed_on_head() {
    [[ "$(git cat-file -t "$tag" 2>/dev/null)" == "tag" ]] \
        && [[ "$(git rev-parse "${tag}^{commit}" 2>/dev/null)" == "$(git rev-parse HEAD)" ]] \
        && git tag -v "$tag" >/dev/null 2>&1
}

head_is_release_commit() { [[ "$(git log -1 --format=%s)" == "$release_subject" ]]; }

release_notes_exist() { [[ -s "$notes_file" ]]; }

dead_code_is_clean() {
    if just dead-code >"${temporary_directory}/dead-code.log" 2>&1; then return 0; fi
    tail -n 20 "${temporary_directory}/dead-code.log" >&2
    return 1
}

# Every script passes the linter, and the shared files are current.
lint_passes() {
    if just lint >"${temporary_directory}/lint.log" 2>&1; then return 0; fi
    tail -n 20 "${temporary_directory}/lint.log" >&2
    return 1
}

tests_pass() {
    if (cd Packages/SidebarIconCore && swift test) >"${temporary_directory}/test.log" 2>&1; then
        return 0
    fi
    tail -n 20 "${temporary_directory}/test.log" >&2
    return 1
}

# --- Stages ----------------------------------------------------------------------------------------

stage_check() {
    require_command xcodebuild
    gate "no uncommitted changes, and no untracked files in app/ or Packages/" tree_is_clean
    gate "${tag} is a signed tag on HEAD, and it verifies" tag_is_signed_on_head
    gate "HEAD is the release commit \"${release_subject}\"" head_is_release_commit
    gate "docs/release-notes/${version}.md exists" release_notes_exist
    gate "just lint passes (shellcheck, and the shared files are current)" lint_passes
    gate "swift test passes" tests_pass
    gate "just dead-code finds nothing new" dead_code_is_clean
    gate "a Developer ID Application signing identity is available" signing_identity_usable
    gate "the notary profile can sign in to Apple's notary service" notary_profile_usable
    if "$dry_run" && ((unmet_gates > 0)); then
        print_colored "$COLOR_RED" "${unmet_gates} gate(s) unmet."
        exit 1
    fi
    log_result "all gates met for ${version} at $(git rev-parse --short HEAD)"
}

stage_build() {
    require_command xcodebuild
    require_command codesign
    require_command ditto
    local signing_overrides=()
    if "$dry_run"; then
        # A real signature asks Apple's timestamp server; a dry run contacts nothing.
        print_colored "$COLOR_YELLOW" "Dry run: signing ad hoc."
        signing_overrides=(CODE_SIGN_IDENTITY=- OTHER_CODE_SIGN_FLAGS=)
    else
        tree_is_clean || die "the working tree is not clean: commit first, then run check again"
        tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run the check stage"
        signing_identity_usable || die "no usable Developer ID Application identity: set SIGNING_IDENTITY in Secrets.xcconfig"
        signing_overrides=(CODE_SIGN_IDENTITY="$SIDEBARICONS_SIGNING_IDENTITY")
    fi

    print_colored "$COLOR_BRIGHTYELLOW" "Building Sidebar Icons ${version} (Release)..."
    xcodebuild -project "$project" -scheme "$scheme" -configuration Release -derivedDataPath "$derived_data" \
        "${signing_overrides[@]}" clean build >"${temporary_directory}/build.log" 2>&1 \
        || { grep -vE 'Signing Identity|codesign .*--sign|CODE_SIGN_IDENTITY' "${temporary_directory}/build.log" | tail -n 30 >&2
             die "the Release build failed"; }
    local built="${derived_data}/Build/Products/Release/${app_name}"
    [[ -d "$built" ]] || die "the build produced no ${app_name}"

    rm -rf "$payload"
    mkdir -p "$payload"
    ditto "$built" "${payload}/${app_name}"
    cp LICENSE PRIVATE_API.md "$payload/"
    local app="${payload}/${app_name}"
    local executable="${app}/Contents/MacOS/${executable_name}"

    [[ "$(plutil -extract CFBundleShortVersionString raw -o - "${app}/Contents/Info.plist")" == "$version" ]] \
        || die "the app's Info.plist does not carry version ${version}"
    [[ "$(plutil -extract CFBundleVersion raw -o - "${app}/Contents/Info.plist")" == "$build_number" ]] \
        || die "the app's Info.plist does not carry build ${build_number}"
    [[ -z "$(plutil -extract SidebarIconsBuildCommit raw -o - "${app}/Contents/Info.plist" 2>/dev/null)" ]] \
        || die "the app carries a development build commit"
    [[ "$(plutil -extract CFBundleIdentifier raw -o - "${app}/Contents/Info.plist")" == "$bundle_identifier" ]] \
        || die "the app's bundle identifier is not ${bundle_identifier}"
    log_result "built ${app_name} ${version} for $(lipo -archs "$executable")"

    # Only system libraries, and none for networking or private frameworks (Constitution I).
    local libraries
    libraries="$(otool -L "$executable" | tail -n +2 | awk '{print $1}')"
    if grep -vE '^(/usr/lib/|/System/Library/Frameworks/)' <<<"$libraries" | grep -q .; then
        die "the app links a library outside /usr/lib and /System/Library/Frameworks"
    fi
    if grep -qE 'Network\.framework|CFNetwork|WebKit|NetworkExtension|libcurl|PrivateFrameworks' <<<"$libraries"; then
        die "the app links a networking or private framework"
    fi
    log_result "the app links only allowed system libraries"

    # No build folder, home folder or user name inside the executable. The strings go to a file first: with
    # pipefail, `strings | grep -q` reports failure when grep stops early (SIGPIPE), hiding a match.
    local needle executable_strings="${temporary_directory}/strings.txt"
    strings -a "$executable" >"$executable_strings"
    for needle in "$repository_root" "$HOME" "$(id -un)"; do
        if grep -F "$needle" "$executable_strings" >/dev/null; then
            die "the executable contains the build folder, the home folder or the user name"
        fi
    done
    log_result "no build folder, home folder or user name in the executable"

    codesign --verify --deep --strict "$app" || die "the app's signature does not verify"
    # Exactly the App Group entitlement: no get-task-allow, nothing else.
    local entitlements
    entitlements="$(codesign -d --entitlements - --xml "$app" 2>/dev/null | plutil -convert json -o - - 2>/dev/null || true)"
    [[ "$entitlements" == "{\"com.apple.security.application-groups\":[\"${app_group}\"]}" ]] \
        || die "the app's entitlements are not exactly the App Group ${app_group}: ${entitlements}"
    if ! "$dry_run"; then
        local details
        details="$(codesign -dvv "$app" 2>&1)"
        grep -q "Authority=Developer ID Application" <<<"$details" || die "the app is not signed with a Developer ID Application identity"
        grep -qE "flags=.*runtime" <<<"$details" || die "the app's signature lacks the hardened runtime"
        grep -q "^Timestamp=" <<<"$details" || die "the app's signature has no secure timestamp"
        grep -qx "TeamIdentifier=${team_identifier}" <<<"$details" || die "the app is not signed by team ${team_identifier} (its App Group needs that team)"
        log_result "signed with Developer ID Application, hardened runtime, secure timestamp; entitlements: App Group only"
    else
        log_result "signed ad hoc; entitlements: App Group only"
    fi

    make_zip
    # A new build voids an earlier notarization and verification: they are tied to a zip by its SHA-256.
    rm -f "${artifact_directory}/notarization.json" "${artifact_directory}/notarized.sha256" "${artifact_directory}/verified.sha256"
    log_result "${zip_name}: SHA-256 $(recorded_sha256)"
}

# The payload folder's contents, without extended attributes or resource forks.
make_zip() {
    rm -f "$zip_path" "${zip_path}.sha256"
    ditto -c -k --norsrc --noextattr --noqtn "$payload" "$zip_path"
    if zipinfo -1 "$zip_path" | grep -E '(^|/)(\._|\.DS_Store)' >/dev/null; then
        die "the zip holds resource-fork or Finder files"
    fi
    (cd "$artifact_directory" && shasum -a 256 "$zip_name" >"${zip_name}.sha256")
}

stage_notarize() {
    require_file "$zip_path" build
    notary_profile_usable || die "no usable notary profile: set NOTARY_PROFILE in Secrets.xcconfig to a notarytool keychain profile"
    local details
    details="$(codesign -dvv "${payload}/${app_name}" 2>&1)"
    if ! { grep -q "Authority=Developer ID Application" <<<"$details" && grep -qx "TeamIdentifier=${team_identifier}" <<<"$details"; }; then
        die "the payload is not the Developer ID build: run the build stage (without --dry-run) again"
    fi
    print_colored "$COLOR_BRIGHTYELLOW" "Submitting ${zip_name} to Apple's notary service (waiting up to 30 minutes)..."
    local result="${artifact_directory}/notarization.json"
    xcrun notarytool submit "$zip_path" --keychain-profile "$SIDEBARICONS_NOTARY_PROFILE" --wait --timeout 30m \
        --output-format json >"$result" || true
    local status submission
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || printf 'unknown')"
    submission="$(plutil -extract id raw -o - "$result" 2>/dev/null || printf 'unknown')"
    if [[ "$status" != "Accepted" ]]; then
        if [[ "$submission" != "unknown" ]]; then
            xcrun notarytool log "$submission" --keychain-profile "$SIDEBARICONS_NOTARY_PROFILE" || true
        fi
        die "notarization ended with status \"${status}\" (submission ${submission})"
    fi
    log_result "notarized: status Accepted, submission ${submission:0:8}…"

    # Staple the ticket so the app passes Gatekeeper offline, then zip again: the deliverable is the stapled app.
    local app="${payload}/${app_name}"
    [[ -d "$app" ]] || die "no payload folder: run the build stage again"
    local staple_attempt stapled=false
    for staple_attempt in 1 2 3 4 5 6; do
        if xcrun stapler staple "$app"; then stapled=true; break; fi
        # The ticket can take a little while to reach Apple's ticket service after "Accepted".
        ((staple_attempt < 6)) || break
        print_colored "$COLOR_YELLOW" "Stapling failed (try ${staple_attempt} of 6); the ticket may not be available yet..."
        sleep 20
    done
    "$stapled" || die "the ticket could not be stapled: run the notarize stage again later"
    xcrun stapler validate "$app" >/dev/null || die "the stapled ticket does not validate"
    codesign --verify --deep --strict "$app" || die "stapling broke the app's signature"
    make_zip
    recorded_sha256 >"${artifact_directory}/notarized.sha256"
    log_result "stapled the ticket and zipped again: SHA-256 $(recorded_sha256)"
}

stage_verify() {
    require_file "$zip_path" build
    require_file "${artifact_directory}/notarization.json" notarize
    [[ "$(cat "${artifact_directory}/notarized.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip is not the notarized and stapled one: run build and notarize again"
    (cd "$artifact_directory" && shasum -a 256 -c "${zip_name}.sha256" >/dev/null) || die "the zip no longer matches its SHA-256"
    local unpacked="${temporary_directory}/unpacked"
    ditto -x -k "$zip_path" "$unpacked"
    local app="${unpacked}/${app_name}"
    [[ -d "$app" ]] || die "the zip holds no ${app_name}"
    # Mark it as downloaded, as a browser or AirDrop would, so Gatekeeper treats it like a copy from elsewhere.
    xattr -rw com.apple.quarantine "0081;$(printf '%x' "$(date +%s)");sidebar-icons-release;" "$app"
    codesign --verify --deep --strict "$app" || die "the unpacked app's signature does not verify"
    xcrun stapler validate "$app" >/dev/null || die "the unpacked app has no valid notarization ticket"
    spctl --assess --type execute --verbose=2 "$app" 2>"${temporary_directory}/spctl.log" \
        || die "Gatekeeper rejects the unpacked app: $(tr '\n' ';' <"${temporary_directory}/spctl.log")"
    grep -q "Notarized Developer ID" "${temporary_directory}/spctl.log" \
        || die "Gatekeeper accepts the app but not as Notarized Developer ID"
    log_result "the quarantined copy: signature verifies, ticket stapled, Gatekeeper accepts it (Notarized Developer ID)"
    if command -v syspolicy_check >/dev/null; then
        syspolicy_check distribution "$app" >"${temporary_directory}/syspolicy.log" 2>&1 \
            || die "syspolicy_check distribution found: $(tr '\n' ';' <"${temporary_directory}/syspolicy.log" | cut -c1-300)"
        log_result "syspolicy_check distribution: no issues"
    fi
    recorded_sha256 >"${artifact_directory}/verified.sha256"
    mkdir -p "${repository_root}/dist"
    cp "$zip_path" "${repository_root}/dist/${zip_name}"
    (cd "${repository_root}/dist" && shasum -a 256 "$zip_name" >"${zip_name}.sha256")
    log_result "ready to copy: dist/${zip_name} (SHA-256 $(recorded_sha256))"
    print_colored "$COLOR_GREEN" "On the other Mac: unzip it, move \"${app_name}\" to /Applications, and open it."
}

# --- Publishing stages (each needs --go: they change something outside this Mac) -------------------

require_go() {
    # require_go <what would happen>
    if ! "$go"; then
        print_colored "$COLOR_YELLOW" "${stage} would: $1"
        die "${stage} changes something outside this Mac; run it again with --go"
    fi
}

# The zip must be the one that was notarized, stapled and verified.
require_verified_zip() {
    require_file "$zip_path" build
    grep -q "Accepted" "${artifact_directory}/notarization.json" 2>/dev/null || die "the zip is not notarized: run notarize and verify first"
    [[ "$(cat "${artifact_directory}/notarized.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip is not the one that was notarized and stapled: run build, notarize and verify again"
    [[ "$(cat "${artifact_directory}/verified.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip was not verified: run verify first"
}

release_is_draft() {
    gh release view "$tag" --repo "$release_repository" --json isDraft -q .isDraft 2>/dev/null
}

# The notes file without its title (GitHub shows the release title), plus the checksum.
render_release_notes() {
    local notes="${artifact_directory}/release-notes.md"
    [[ -s "$notes_file" ]] || die "docs/release-notes/${version}.md is missing: run just release first"
    {
        sed '1{/^# /d;}' "$notes_file" | sed '/./,$!d'
        printf "\nSHA-256 of %s: \`%s\`\n" "$zip_name" "$(recorded_sha256)"
    } >"$notes"
    printf "%s" "$notes"
}

stage_push() {
    require_go "push main and the tag ${tag} to origin"
    tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD that verifies: run just release first"
    [[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || die "not on main"
    git push origin main
    git push origin "$tag"
    log_result "pushed main and ${tag} to origin"
}

stage_draft() {
    require_go "create a DRAFT release ${tag} on ${release_repository} with ${zip_name} and its .sha256 (not public)"
    require_command gh
    require_verified_zip
    tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD that verifies"
    # Pre-releases until 1.0.0: the cask's livecheck skips them, and the README says so.
    local flags=()
    [[ "${version%%.*}" == "0" ]] && flags=(--prerelease)
    gh release create "$tag" "$zip_path" "${zip_path}.sha256" --repo "$release_repository" --draft --verify-tag \
        --title "Sidebar Icons ${version}" --notes-file "$(render_release_notes)" ${flags[@]+"${flags[@]}"}
    log_result "draft release ${tag} created"
}

stage_publish() {
    require_go "check the draft ${tag}'s download against the recorded SHA-256, then make the release PUBLIC"
    require_command gh
    [[ "$(release_is_draft)" == "true" ]] || die "there is no draft release ${tag} (not created, or already published): run draft first"
    local downloaded="${temporary_directory}/downloaded"
    gh release download "$tag" --repo "$release_repository" --pattern "$zip_name" --dir "$downloaded"
    [[ "$(shasum -a 256 "${downloaded}/${zip_name}" | awk '{print $1}')" == "$(recorded_sha256)" ]] \
        || die "the draft's ${zip_name} does not match the recorded SHA-256"
    gh release edit "$tag" --repo "$release_repository" --draft=false --verify-tag
    log_result "release ${tag} published"
}

# Bump version and sha256 in the existing cask, taking the checksum from the published asset downloaded
# back from the release (re-notarizing changes the file, so the local copy is not a safe source).
stage_cask() {
    require_go "write Casks/${cask_name}.rb in the tap clone given with --tap and commit it there (nothing is pushed)"
    require_command gh
    require_command brew
    [[ -n "$tap_directory" && -f "${tap_directory}/Casks/${cask_name}.rb" ]] || die "--tap must name the local clone of the tap (it has Casks/${cask_name}.rb)"
    [[ -z "$(git -C "$tap_directory" status --porcelain)" ]] || die "the tap clone has uncommitted changes: commit or stash them first"
    [[ "$(release_is_draft)" == "false" ]] || die "${tag} is not published: the cask must point at a public download"
    local downloaded="${temporary_directory}/cask-download" published_sha
    gh release download "$tag" --repo "$release_repository" --pattern "$zip_name" --dir "$downloaded"
    published_sha="$(shasum -a 256 "${downloaded}/${zip_name}" | awk '{print $1}')"
    [[ "$published_sha" == "$(recorded_sha256)" ]] || die "the published ${zip_name} does not match the recorded SHA-256"
    local cask="${tap_directory}/Casks/${cask_name}.rb"
    # shellcheck disable=SC2016  # the perl program is meant to be unexpanded
    VERSION="$version" SHA="$published_sha" perl -0pi -e 's/^(\s*version )"[^"]*"/$1"$ENV{VERSION}"/m; s/^(\s*sha256 )"[^"]*"/$1"$ENV{SHA}"/m' "$cask"
    if ! { grep -q "version \"${version}\"" "$cask" && grep -q "sha256 \"${published_sha}\"" "$cask"; }; then
        git -C "$tap_directory" checkout -- "Casks/${cask_name}.rb"
        die "the cask was not updated as expected; the tap clone is unchanged"
    fi
    # Audit a copy in a throwaway tap before anything is committed.
    local temporary_tap="inquinity-local/sidebar-icons-test" local_tap
    brew untap --force "$temporary_tap" >/dev/null 2>&1 || true
    brew tap-new --no-git "$temporary_tap" >/dev/null
    if brew help trust >/dev/null 2>&1; then brew trust --tap "$temporary_tap" >/dev/null; fi
    local_tap="$(brew --repository "$temporary_tap")"
    mkdir -p "${local_tap}/Casks"
    cp "$cask" "${local_tap}/Casks/${cask_name}.rb"
    # The tap's audit exceptions (for example the pre-release allowlist) apply to the throwaway tap too.
    if [[ -d "${tap_directory}/audit_exceptions" ]]; then
        cp -R "${tap_directory}/audit_exceptions" "${local_tap}/audit_exceptions"
    fi
    local audit_status=0
    brew audit --cask --strict --online "${temporary_tap}/${cask_name}" || audit_status=$?
    brew untap --force "$temporary_tap" >/dev/null 2>&1 || true
    if brew help trust >/dev/null 2>&1; then brew untrust --tap "$temporary_tap" >/dev/null 2>&1 || true; fi
    if ((audit_status != 0)); then
        git -C "$tap_directory" checkout -- "Casks/${cask_name}.rb"
        die "brew audit failed; the tap clone is unchanged"
    fi
    log_result "brew audit --cask --strict --online passed"
    git -C "$tap_directory" add "Casks/${cask_name}.rb"
    git -C "$tap_directory" commit -q -m "${cask_name} ${version}"
    log_result "committed ${cask_name} ${version} in the tap clone (not pushed)"
    print_colored "$COLOR_GREEN" "Review it, then push the tap yourself (a separate approval): git -C '${tap_directory}' push"
}

# Start the next revision as the new target. The build number stays; the next release changes it.
stage_record() {
    [[ "$(git log -1 --format=%s)" == "$release_subject" ]] || die "HEAD is not the release commit \"${release_subject}\""
    [[ -z "$(git status --porcelain --untracked-files=no)" ]] || die "the working tree is not clean"
    if [[ "$(scripts/ver)" == "$version" ]]; then
        scripts/bump-version.sh revision
    fi
    git add Version.xcconfig
    git diff --cached --quiet || git commit -q -m "chore: start $(scripts/ver)"
    log_result "started $(scripts/ver) in Version.xcconfig"
}

# --- Main ------------------------------------------------------------------------------------------

run_stage() {
    stage="$1"
    print_colored "$COLOR_BRIGHTYELLOW" "== ${stage} ${version}${dry_run_note}"
    "stage_$1"
}

if [[ "$stage" == "all" ]]; then
    for each_stage in $local_stages; do
        run_stage "$each_stage"
    done
else
    run_stage "$stage"
fi
