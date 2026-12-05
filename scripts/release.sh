#!/usr/bin/env bash
# Builds a release: archived with Developer ID by xcodebuild, notarized, stapled, zipped to dist/.
#
#   scripts/release.sh            the owner's release; needs DEVELOPER_ID and NOTARY_PROFILE
#   scripts/release.sh --dry-run  the same archive signed ad hoc, with every Apple step skipped
#
# DEVELOPER_ID is the certificate's name: "Developer ID Application: Emgee Labs LLC (TEAMID)".
# NOTARY_PROFILE names a keychain profile saved by `xcrun notarytool store-credentials`. Neither
# is a secret, and the script takes no Apple ID, password or API key. docs/release.md has the
# setup and the whole release sequence. Agents run only --dry-run.
#
# A release needs a clean tree and the tag v<CFBundleShortVersionString> at HEAD; a dry run warns
# instead, and needs no variables, network or keychain. Both stop if App/ holds a git-ignored file
# other than .DS_Store. Both archive under build/release/, so the app you build day to day under
# build/dd/ keeps its own signature. If Apple rejects the upload,
# `stapler staple` finds no ticket and the run stops. notarytool has already printed the
# submission id, which `xcrun notarytool log` takes. scripts/check.sh task runs the dry run with
# security, spctl, notarytool, stapler and altool refused.
set -euo pipefail
cd "$(dirname "$0")/.."
step() { printf '\n==> %s\n' "$*"; }

die() {
  echo "release.sh: $*" >&2
  exit 1
}

case "${1:-}" in
  --dry-run) dry_run=true ;;
  "") dry_run=false ;;
  *)
    echo "usage: scripts/release.sh [--dry-run]" >&2
    exit 2
    ;;
esac

complain() {
  if $dry_run; then echo "release.sh: warning: $*" >&2; else die "$*"; fi
}

step "Preflight"
if $dry_run; then
  echo "Dry run: signed ad hoc, and the Developer ID, notarization and stapling steps are skipped."
  sign_settings=(CODE_SIGN_IDENTITY=-)
  artifact_suffix=-dryrun
else
  artifact_suffix=
  if [[ ${DEVELOPER_ID:-} != "Developer ID Application:"* ]]; then
    die "set DEVELOPER_ID to your certificate's name, such as" \
      "\"Developer ID Application: Emgee Labs LLC (TEAMID)\" (docs/release.md)."
  fi
  if [[ -z ${NOTARY_PROFILE:-} ]]; then
    die "set NOTARY_PROFILE to the profile saved by \`xcrun notarytool store-credentials\`."
  fi
  identities="$(security find-identity -v -p codesigning)"
  if ! grep -qF -- "\"$DEVELOPER_ID\"" <<<"$identities"; then
    die "no valid signing identity named \"$DEVELOPER_ID\" in your keychain (docs/release.md)."
  fi
  sign_settings=(CODE_SIGN_IDENTITY="$DEVELOPER_ID" OTHER_CODE_SIGN_FLAGS=--timestamp)
fi

version="$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
if [[ ! $version =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
  die "CFBundleShortVersionString is \"$version\"; use one to three numbers, such as 1.2.0."
fi
if [[ -n $(git status --porcelain --untracked-files=all) ]]; then
  complain "the working tree has uncommitted changes. Commit or stash them first."
fi
# Xcode builds App/ without reading .gitignore, and Swift compiles into the binary, where the
# file list below can't see it. Xcode leaves .DS_Store out of the app.
ignored_in_app="$(git ls-files --others --ignored --exclude-standard -- App ':!:**/.DS_Store')"
if [[ -n $ignored_in_app ]]; then
  die "remove these git-ignored files from App/, or they go into the app:"$'\n'"$ignored_in_app"
fi
tag_commit="$(git rev-parse -q --verify "refs/tags/v$version^{commit}" || true)"
if [[ $tag_commit != "$(git rev-parse HEAD)" ]]; then
  complain "the tag v$version is not at HEAD. Tag the release commit with \`git tag -a v$version\`."
fi

artifact="dist/DrowsyDock-$version$artifact_suffix.zip"
step "Remove any earlier $artifact, so a run that fails from here leaves none"
rm -f "$artifact" "$artifact.sha256"

step "Archive"
archive=build/release/DrowsyDock.xcarchive
app="$archive/Products/Applications/DrowsyDock.app"
rm -rf "$archive"
xcodebuild -quiet -project DrowsyDock.xcodeproj -scheme DrowsyDock -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/release/dd \
  -archivePath "$archive" "${sign_settings[@]}" archive
scripts/verify-signature.sh "$app"
# Every file in App/ ships, git-ignored ones too, so the app may hold only these.
expected_files='Contents/Info.plist
Contents/MacOS/DrowsyDock
Contents/PkgInfo
Contents/Resources/AppIcon.icns
Contents/Resources/Assets.car
Contents/_CodeSignature/CodeResources'
bundle_files="$(cd "$app" && find . -type f | sed 's|^\./||' | LC_ALL=C sort)"
if [[ $bundle_files != "$expected_files" ]]; then
  diff <(echo "$expected_files") <(echo "$bundle_files") >&2 || true
  die "the app's files differ from the expected list (< expected, > found). Remove the stray" \
    "file from App/, or add a new resource to expected_files on purpose."
fi
if ! $dry_run; then
  signature="$(codesign -dv --verbose=2 "$app" 2>&1)"
  if ! grep -q '^Authority=Developer ID Application:' <<<"$signature" ||
    ! grep -q '^Timestamp=' <<<"$signature"; then
    die "the archived app isn't signed with a Developer ID and a secure timestamp."
  fi
fi

step "Notarize and staple"
if $dry_run; then
  echo "skipped (dry run): xcrun notarytool submit, xcrun stapler staple"
else
  ditto -c -k --keepParent "$app" build/release/notarize.zip
  xcrun notarytool submit build/release/notarize.zip --keychain-profile "$NOTARY_PROFILE" \
    --wait --timeout 2h
  xcrun stapler staple "$app"
fi

step "Package: the zip, then its checksum, so a zip without one is from an unfinished run"
mkdir -p dist
ditto -c -k --keepParent "$app" "$artifact"
(cd dist && shasum -a 256 "${artifact#dist/}" >"${artifact#dist/}.sha256")
echo "$artifact"
