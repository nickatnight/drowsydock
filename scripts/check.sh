#!/usr/bin/env bash
# Runs the checks from CONSTRAINTS.md.
#
#   scripts/check.sh fast   compile, format, the release script's syntax, no command called by
#                           full path, floor rules, the QA row mapping, no signing files or
#                           private keys, no tracked .xcconfig, only project.pbxproj and the
#                           shared DrowsyDock scheme in DrowsyDock.xcodeproj, no action or DTD in
#                           that scheme, and no object type, key or path value in the project
#                           outside dry_run_safe_isas, dry_run_safe_keys and dry_run_safe_paths
#                           (every edit)
#   scripts/check.sh task   fast + tests with coverage, the app built by xcodebuild, and the
#                           release dry run with the app in its zip checked (before every commit)
#
# The release dry run runs with shims that refuse security, spctl, notarytool, stapler and altool.
# A command called by its absolute path in a bin or sbin folder, Xcode's included, would get past
# the shims, so `fast` fails if release.sh or verify-signature.sh calls one that way. A path built
# at run time, or one in another folder, would still get past them. Nothing runs the real
# release's Apple steps.
#
# The Swift package lives in Packages/DrowsyDockKit, and every swift call runs from the root with
# --package-path. task writes the gated files' coverage to the package's .build/coverage/lcov.info,
# which CI uploads to Codecov. Codecov's patch status, a required check on main, is the coverage
# gate; nothing here gates it.
set -euo pipefail
cd "$(dirname "$0")/.."

step() { printf '\n==> %s\n' "$*"; }

calls_by_full_path() {
  local matches status=0
  matches="$(grep -HnE "(^|[[:space:];|&(\`\"'=])(/[[:alnum:]._-]+)*/(s)?bin/" "$@")" || status=$?
  if ((status > 1)); then
    echo "calls_by_full_path: grep failed with exit $status: $*" >&2
    exit 2
  fi
  ((status == 0)) || return 1
  grep -v '^[^:]*:1:#!' <<<"$matches"
}

found_or_abort() {
  local status=0
  "$@" || status=$?
  if ((status > 1)); then
    echo "Scan failed with exit $status: $*" >&2
    exit 2
  fi
  return "$status"
}

mode="${1:-}"
case "$mode" in
  fast | task) ;;
  *)
    echo "usage: scripts/check.sh fast|task" >&2
    exit 2
    ;;
esac

package=Packages/DrowsyDockKit
coverage_report=$package/.build/coverage/lcov.info
gated_targets=("$package/Sources/DrowsyDockCore" "$package/Sources/DockOverlayKit")
# An import may carry attributes (`@preconcurrency`, `@_exported`, `@_spi(Name)`), an access level
# (`internal import`) and a kind (`import class AppKit.NSColor`). HIServices holds the AX API, and
# Carbon and Quartz re-export AX and AppKit.
coverage_exempt_imports='^[[:space:]]*(@[[:alnum:]_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?(AppKit|ApplicationServices|Carbon|Cocoa|HIServices|IOKit|Quartz|ServiceManagement|SpriteKit|SwiftUI)([.[:space:]]|$)'

unified_log_imports='^[[:space:]]*(@[[:alnum:]_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?(os|OSLog)([.[:space:]]|$)'

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# Exiting from these traps runs the EXIT trap, so a killed run still deletes the working-tree copy.
trap 'exit 129' HUP
trap 'exit 143' TERM

# NUL-delimited, so names with blanks, quotes or backslashes survive. Listed once at the top
# level, where `set -e` stops the run if git fails.
git ls-files --cached --others --exclude-standard -z >"$work/files"

swift_files_under() {
  local dir file
  for dir in "$@"; do
    while IFS= read -r -d '' file; do
      if [[ $file == "$dir"/*.swift && -f $file ]]; then printf '%s\0' "$file"; fi
    done <"$work/files"
  done
}

is_gated() {
  local target
  for target in "${gated_targets[@]}"; do
    if [[ $1 == "$target"/* ]]; then
      ! found_or_abort grep -Eq "$coverage_exempt_imports" "$1"
      return
    fi
  done
  return 1
}

gated_files() {
  local file
  while IFS= read -r -d '' file; do
    if is_gated "$file"; then printf '%s\0' "$file"; fi
  done < <(swift_files_under "$package/Sources")
}

coverage_exempt_files_are_in_manual_qa() {
  local file name failed=0
  while IFS= read -r -d '' file; do
    if is_gated "$file"; then continue; fi
    name="$(basename "$file" .swift)"
    if ! found_or_abort grep -qF "\`$name\`" docs/manual-qa.md; then
      echo "Manual QA: $file is exempt from coverage but docs/manual-qa.md never names \`$name\`" >&2
      failed=1
    fi
  done < <(swift_files_under App "$package/Sources")
  return "$failed"
}

qa_rows_name_real_tests() {
  local failed=0 rows=0 row cell token class
  while IFS='|' read -r row cell; do
    rows=$((rows + 1))
    if [[ $cell != *'`'* ]]; then
      echo "Manual QA: row $row names no test" >&2
      failed=1
    fi
    while IFS= read -r token; do
      class="${token%%.*}"
      if [[ ! $token =~ ^[A-Za-z0-9]+Tests(\.test[A-Za-z0-9]+)?$ ]]; then
        echo "Manual QA: row $row names $token, not a test class or Class.testMethod" >&2
        failed=1
      elif ! compgen -G "$package/Tests/*/$class.swift" >/dev/null; then
        echo "Manual QA: row $row names test class $class, which has no file under" \
          "$package/Tests/" >&2
        failed=1
      elif [[ $token == *.* ]] &&
        ! found_or_abort grep -Eq "^[[:space:]]*func ${token#*.}\(" \
          "$package"/Tests/*/"$class.swift"; then
        echo "Manual QA: row $row names $token, which no test file defines" >&2
        failed=1
      fi
    done < <(grep -oE '`[^`]+`' <<<"$cell" | tr -d '`')
  done < <(sed -n '/^## Automated rows/,/^## Coverage/p' docs/manual-qa.md |
    awk -F'|' 'NF > 4 && $2 ~ /[0-9]/ {gsub(/ /, "", $2); print $2 "|" $4}')
  if ((rows == 0)); then
    echo "Manual QA: no automated rows found under \`## Automated rows\`" >&2
    failed=1
  fi
  return "$failed"
}

scan_swift_files() {
  local file files=()
  while IFS= read -r -d '' file; do
    files+=("$file")
  done < <(swift_files_under "$package/Sources" "$package/Tests")
  if ((${#files[@]} == 0)); then return 1; fi
  found_or_abort awk "$1" "${files[@]}"
}

unexplained_suppressions='
  function suppresses_a_check(line) {
    return line ~ /@preconcurrency|nonisolated\(unsafe\)|@unchecked Sendable/
  }
  function is_comment(line) { return line ~ /^[[:space:]]*\/\// }
  function is_format_directive(line) {
    return line ~ /^[[:space:]]*\/\/[[:space:]]*swift-format-ignore/
  }
  # A plain // comment with words in it. A /// doc comment, a directive or a MARK is not a reason.
  function is_reason(line) {
    return line ~ /^[[:space:]]*\/\/[^\/]/ && line !~ /swift-format-ignore/ &&
      line !~ /^[[:space:]]*\/\/[[:space:]]*MARK:/ && line ~ /[[:alpha:]]/
  }
  function has_trailing_reason(line) { return line ~ /(^|[^\/])\/\/[^\/]*[[:alpha:]]/ }
  function report() { print FILENAME ":" FNR ": " $0; found = 1 }
  FNR == 1 { previous = "" }
  is_format_directive($0) && !is_reason(previous) { report() }
  !is_comment($0) && suppresses_a_check($0) && !has_trailing_reason($0) && !is_reason(previous) {
    report()
  }
  { previous = $0 }
  END { exit !found }'

empty_catches='
  function is_empty_catch(line) {
    return line ~ /(^|[^[:alnum:]_])catch([[:space:]][^{]*)?\{[[:space:]]*\}/
  }
  function opens_catch_block(line) {
    return line ~ /(^|[^[:alnum:]_])catch([[:space:]][^{]*)?\{[[:space:]]*$/
  }
  function is_blank(line) { return line ~ /^[[:space:]]*$/ }
  function closes_block(line) { return line ~ /^[[:space:]]*\}/ }
  function report(line, text) { print FILENAME ":" line ": " text; found = 1 }
  FNR == 1 { catch_line = 0 }
  catch_line && is_blank($0) { next }
  catch_line && closes_block($0) { report(catch_line, catch_text) }
  { catch_line = 0 }
  is_empty_catch($0) { report(FNR, $0) }
  opens_catch_block($0) { catch_line = FNR; catch_text = $0 }
  END { exit !found }'

floor_rules() {
  local failed=0
  if found_or_abort grep -rnF 'try!' "$package/Sources"; then
    echo "Floor: try! outside tests" >&2
    failed=1
  fi
  if found_or_abort grep -rnE 'fatalError\("(TODO|not implemented)' "$package/Sources" \
    "$package/Tests"; then
    echo "Floor: unimplemented stub" >&2
    failed=1
  fi
  if scan_swift_files "$empty_catches"; then
    echo "Floor: empty catch" >&2
    failed=1
  fi
  if scan_swift_files "$unexplained_suppressions"; then
    echo "Floor: suppression without an explaining comment" >&2
    failed=1
  fi
  if found_or_abort grep -rnE "$unified_log_imports" "$package/Sources" \
    --exclude=MirroredLogger.swift ||
    found_or_abort grep -rnF 'NSLog(' "$package/Sources"; then
    echo "Logging: log through MirroredLogger, the only file that may import os" >&2
    failed=1
  fi
  if found_or_abort grep -rnE "$coverage_exempt_imports" "$package/Sources/DrowsyDockCore"; then
    echo "Boundary: DrowsyDockCore must not import system UI or hardware frameworks" >&2
    failed=1
  fi
  if ! found_or_abort grep -Eq '^  dependencies: \[\],?$' "$package/Package.swift"; then
    echo "Floor: Package.swift must declare empty package dependencies" >&2
    failed=1
  fi
  return "$failed"
}

# lcov paths may use the logical or the physical (symlink-resolved) checkout path; both reach awk
# through the environment, because `awk -v` expands backslash escapes.
write_coverage_report() {
  local bin_path bundle target objects=()
  gated_files | tr '\0' '\n' >"$work/gated-list"
  bin_path="$(swift build --package-path "$package" --show-bin-path)"
  # The native build system links every test target into one DrowsyDockKitPackageTests bundle;
  # Swift Build (the default from Swift 6.4) builds a bundle per test target. A bundle whose test
  # target was deleted stays in the build folder.
  for bundle in "$bin_path"/*.xctest; do
    target="$(basename "$bundle" .xctest)"
    if [[ ! -d $bundle || ($target != *PackageTests && ! -d $package/Tests/$target) ]]; then
      continue
    fi
    if ((${#objects[@]} > 0)); then objects+=(-object); fi
    objects+=("$bundle/Contents/MacOS/$target")
  done
  if ((${#objects[@]} == 0)); then
    echo "Coverage: no test bundle under $bin_path." >&2
    return 1
  fi
  mkdir -p "$(dirname "$coverage_report")"
  xcrun llvm-cov export -format=lcov -instr-profile "$bin_path/codecov/default.profdata" \
    "${objects[@]}" | LOGICAL="$PWD/" PHYSICAL="$(pwd -P)/" awk '
    function repo_relative(file) {
      if (index(file, physical) == 1) return substr(file, length(physical) + 1)
      if (index(file, logical) == 1) return substr(file, length(logical) + 1)
      return ""
    }
    BEGIN { logical = ENVIRON["LOGICAL"]; physical = ENVIRON["PHYSICAL"] }
    FILENAME == ARGV[1] { gated[$0] = 1; next }
    /^SF:/ {
      file = repo_relative(substr($0, 4))
      keep = (file in gated)
      if (keep) print "SF:" file
      next
    }
    keep { print }
    /^end_of_record$/ { keep = 0 }' "$work/gated-list" - >"$coverage_report"
  # Codecov skips a file that isn't in the upload, so a target no test links would pass unmeasured.
  # A file with no executable code (a protocol, a plain struct) never gets a record, so check
  # targets, not files.
  for target in "${gated_targets[@]}"; do
    if ! found_or_abort grep -q "^SF:$target/" "$coverage_report"; then
      echo "Coverage: $coverage_report has no file from $target." \
        "Link $target into a test target." >&2
      return 1
    fi
  done
}

refuse_release_only_tools() {
  local dir="$1" log="$2"
  mkdir "$dir"
  cat >"$dir/security" <<EOF
#!/bin/sh
echo "\${0##*/} \$*" >>"$log"
exit 1
EOF
  cp "$dir/security" "$dir/spctl"
  cat >"$dir/xcrun" <<EOF
#!/bin/sh
for arg in "\$@"; do
  case "\$arg" in notarytool | stapler | altool) echo "xcrun \$*" >>"$log"; exit 1 ;; esac
done
exec /usr/bin/xcrun "\$@"
EOF
  chmod +x "$dir"/*
}

step "Compile (Swift 6, warnings are errors)"
swift build --package-path "$package" --build-tests -Xswiftc -warnings-as-errors

step "Format"
swift format lint --strict --recursive App Packages

step "Release script (syntax, no command by full path; task runs the dry run)"
bash -n scripts/release.sh
if calls_by_full_path scripts/release.sh scripts/verify-signature.sh; then
  echo "Release script: a command named by its full path gets past the dry run's shims" >&2
  exit 1
fi

step "Floor rules"
floor_rules
coverage_exempt_files_are_in_manual_qa
qa_rows_name_real_tests

step "Signing files"
signing_files="$(git ls-files --cached --others --exclude-standard -- \
  ':(icase)*.p12' ':(icase)*.pfx' ':(icase)*.cer' ':(icase)*.der' ':(icase)*.p8' \
  ':(icase)*.pem' ':(icase)*.key' ':(icase)*.keychain' ':(icase)*.keychain-db' \
  ':(icase)*.mobileprovision' ':(icase)*.provisionprofile')"
if [[ -n $signing_files ]]; then
  echo "Secrets: signing material must never be committed:" >&2
  echo "$signing_files" >&2
  exit 1
fi
private_key_header='-{5}BEGIN[ A-Z0-9_-]*PRIVATE KEY( BLOCK)?-{5}'
if found_or_abort git grep --untracked -I -liE -e "$private_key_header"; then
  echo "Secrets: a PEM private key is in the tree (files above)" >&2
  exit 1
fi

step "Xcode project (only the types, keys and paths in dry_run_safe_isas, _keys and _paths; no .xcconfig, scheme action or scheme DTD)"
# xcodebuild also reads a per-user scheme from xcuserdata/, so the folder may hold only these two.
project=DrowsyDock.xcodeproj/project.pbxproj
scheme=DrowsyDock.xcodeproj/xcshareddata/xcschemes/DrowsyDock.xcscheme
project_files="$(git ls-files --cached --others --exclude-standard -- DrowsyDock.xcodeproj)"
if [[ $(LC_ALL=C sort <<<"$project_files") != "$project"$'\n'"$scheme" || ! -f $project ||
  ! -f $scheme ]]; then
  diff <(printf '%s\n' "$project" "$scheme") <(LC_ALL=C sort <<<"$project_files") >&2 || true
  echo "Xcode project: DrowsyDock.xcodeproj must hold $project and $scheme, and nothing" \
    "else (< expected, > found)." >&2
  exit 1
fi
objects="$(plutil -extract objects json -o - "$project")"
dry_run_safe_isas='PBXBuildFile|PBXFileReference|PBXFileSystemSynchronizedRootGroup'
dry_run_safe_isas+='|PBXFrameworksBuildPhase|PBXGroup|PBXNativeTarget|PBXProject'
dry_run_safe_isas+='|PBXResourcesBuildPhase|PBXSourcesBuildPhase|XCBuildConfiguration'
dry_run_safe_isas+='|XCConfigurationList|XCLocalSwiftPackageReference'
dry_run_safe_isas+='|XCSwiftPackageProductDependency'
dry_run_safe_keys='[0-9A-F]{24}|attributes|buildActionMask|buildConfigurationList'
dry_run_safe_keys+='|buildConfigurations|BuildIndependentTargetsInParallel|buildPhases|buildRules'
dry_run_safe_keys+='|buildSettings|children|defaultConfigurationIsVisible|defaultConfigurationName'
dry_run_safe_keys+='|dependencies|developmentRegion|explicitFileType|files'
dry_run_safe_keys+='|fileSystemSynchronizedGroups|hasScannedForEncodings|includeInIndex|isa'
dry_run_safe_keys+='|knownRegions|LastSwiftUpdateCheck|LastUpgradeCheck|mainGroup'
dry_run_safe_keys+='|minimizedProjectReferenceProxies|name|packageProductDependencies'
dry_run_safe_keys+='|packageReferences|path|preferredProjectObjectVersion|productName|productRef'
dry_run_safe_keys+='|productReference|productRefGroup|productType|projectDirPath|projectRoot'
dry_run_safe_keys+='|relativePath|runOnlyForDeploymentPostprocessing|sourceTree|targets'
dry_run_safe_keys+='|ALWAYS_SEARCH_USER_PATHS|ARCHS|ASSETCATALOG_COMPILER_APPICON_NAME'
dry_run_safe_keys+='|CODE_SIGN_IDENTITY|CODE_SIGN_INJECT_BASE_ENTITLEMENTS|CODE_SIGN_STYLE'
dry_run_safe_keys+='|ENABLE_HARDENED_RUNTIME|INFOPLIST_FILE|MACOSX_DEPLOYMENT_TARGET'
dry_run_safe_keys+='|ONLY_ACTIVE_ARCH|PRODUCT_BUNDLE_IDENTIFIER|PRODUCT_MODULE_NAME|PRODUCT_NAME'
dry_run_safe_keys+='|SDKROOT|SWIFT_OPTIMIZATION_LEVEL|SWIFT_TREAT_WARNINGS_AS_ERRORS|SWIFT_VERSION'
found_or_abort grep -oE '"isa":"[^"]*"' <<<"$objects" >"$work/isas" || true
found_or_abort grep -oE '"[^"]+":' <<<"$objects" >"$work/keys" || true
# A path value decides which files the build reads, so this step pins each one too.
path_keys='path|relativePath|projectDirPath|projectRoot|sourceTree|INFOPLIST_FILE'
found_or_abort grep -oE "\"($path_keys)\":[^,}]*" <<<"$objects" >"$work/paths" || true
dry_run_safe_paths='"path":"(App|DrowsyDock\.app)"|"relativePath":"Packages\\/DrowsyDockKit"'
dry_run_safe_paths+='|"(projectDirPath|projectRoot)":""|"sourceTree":"(<group>|BUILT_PRODUCTS_DIR)"'
dry_run_safe_paths+='|"INFOPLIST_FILE":"Resources\\/Info\.plist"'
if ! found_or_abort grep -qx '"isa":"PBXProject"' "$work/isas"; then
  echo "Xcode project: plutil's output for $project has no PBXProject, so the checks below" \
    "would pass without checking anything" >&2
  exit 1
fi
synchronized_trees="$(jq -r '.[] | select(.isa == "PBXFileSystemSynchronizedRootGroup") |
  .sourceTree' <<<"$objects")"
if [[ $synchronized_trees != '<group>' ]]; then
  echo "Xcode project: the App folder's sourceTree must be <group>, not $synchronized_trees" >&2
  exit 1
fi
# Xcode expands entities, so search the scheme as xmllint expands it, and refuse a DTD.
expanded_scheme="$(xmllint --noent --nonet "$scheme")"
xcconfigs="$(git ls-files '*.xcconfig')"
if found_or_abort grep -vxE "\"isa\":\"($dry_run_safe_isas)\"" "$work/isas" ||
  found_or_abort grep -vxE "\"($dry_run_safe_keys)\":" "$work/keys" ||
  found_or_abort grep -vxE "$dry_run_safe_paths" "$work/paths" ||
  found_or_abort grep -HnE '<!(DOCTYPE|ENTITY)' "$scheme" ||
  found_or_abort grep -nE 'ExecutionAction|PreActions|PostActions' <<<"$expanded_scheme" ||
  [[ -n $xcconfigs ]]; then
  echo "Xcode project: remove what is listed above${xcconfigs:+ and $xcconfigs}. To allow a new" \
    "object type, key or path on purpose, add it to dry_run_safe_isas, dry_run_safe_keys or" \
    "dry_run_safe_paths in scripts/check.sh." >&2
  exit 1
fi

if [[ $mode == fast ]]; then
  step "fast checks passed"
  exit 0
fi

step "Tests (with coverage)"
swift test --package-path "$package" --enable-code-coverage

step "Coverage report for Codecov"
write_coverage_report

step "Bundle"
dev_app=build/dd/Build/Products/Release/DrowsyDock.app
xcodebuild -quiet -project DrowsyDock.xcodeproj -scheme DrowsyDock -configuration Release \
  -destination 'generic/platform=macOS' -sdk macosx -derivedDataPath build/dd \
  CODE_SIGN_IDENTITY="${SIGN_IDENTITY:--}" build
scripts/verify-signature.sh "$dev_app"
plutil -lint Resources/Info.plist

step "Release dry run (scripts/release.sh --dry-run with Apple's services and the keychain refused, then the app in its zip)"
refuse_release_only_tools "$work/refuse" "$work/refused"
decoy_developer_id='Developer ID Application: Example (TEAMID)'
release_status=0
DEVELOPER_ID="$decoy_developer_id" PATH="$work/refuse:$PATH" scripts/release.sh --dry-run ||
  release_status=$?
if [[ -s $work/refused ]]; then
  echo "Release dry run: it called tools that only a real release may call:" >&2
  cat "$work/refused" >&2
  exit 1
fi
((release_status == 0)) || exit "$release_status"
release_version="$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
release_zip="dist/DrowsyDock-$release_version-dryrun.zip"
(cd dist && shasum -a 256 -s -c "${release_zip#dist/}.sha256")
mkdir "$work/release"
ditto -x -k "$release_zip" "$work/release"
scripts/verify-signature.sh "$work/release/DrowsyDock.app"
dry_run_signature="$(codesign -dv "$work/release/DrowsyDock.app" 2>&1)"
if ! grep -qx 'Signature=adhoc' <<<"$dry_run_signature" ||
  grep -q '^Timestamp=' <<<"$dry_run_signature"; then
  echo "Release dry run: the zipped app must be signed ad hoc with no timestamp" >&2
  exit 1
fi

step "task checks passed"
