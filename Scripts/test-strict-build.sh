#!/bin/bash
# Tries strict-build.sh on a small package with a planted warning that Swift never turns into an error.
# Takes about half a minute. Run it after changing strict-build.sh.
set -euo pipefail
script="$(cd "$(dirname "$0")" && pwd)/strict-build.sh"
work=$(mktemp -d -t strict-build-test)
trap 'rm -rf "$work" "$work-copy"' EXIT
cd "$work"
mkdir -p Sources/Planted Tests/PlantedTests
cat > Package.swift <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "Planted", platforms: [.macOS(.v15)], targets: [
    .target(name: "Planted"), .testTarget(name: "PlantedTests", dependencies: ["Planted"]),
])
SWIFT
echo 'import XCTest' > Tests/PlantedTests/PlantedTests.swift
write() {  # the body of the view
  cat > Sources/Planted/Planted.swift <<SWIFT
import SwiftUI
public struct Planted: View {
    private var shift: CGFloat { 4 }
    public var body: some View {
        $1
    }
}
SWIFT
}
try() {  # what it shows, the status it must end with, words the output must hold, further options
  local what="$1" want="$2" words="$3" status=0; shift 3
  "$script" "$@" > output.txt 2>&1 || status=$?
  if [[ "$status" == "$want" ]] && grep -qF -- "$words" output.txt; then
    echo "ok    $what"
  else
    echo "FAIL  $what: ended with $status"; tail -5 output.txt; touch "$work/failed"
  fi
}
kept='Text("a").alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + shift }'
clean='let shift = shift; Text("a").alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + shift }'
write "$kept"
git init --quiet . && git add .
# On its own copy, at the same time as the rest.
cp -R . "$work-copy" && (cd "$work-copy" && try "it is found in a build folder of its own" 1 "error: Sources/Planted/Planted.swift:5:" --scratch-path other) &
swift build --build-tests -Xswiftc -warnings-as-errors > /dev/null 2>&1 \
  || { echo "error: the plain build should pass with this warning" >&2; exit 2; }
try "a warning that an earlier build printed is found" 1 "error: Sources/Planted/Planted.swift:5:"
try "it is found again when nothing changed" 1 "error: Sources/Planted/Planted.swift:5:"
write 'let unused = 1; Text("a")'
try "a warning that Swift turns into an error stops the build" 1 "error: "
write "$clean"
try "the build passes once the warning is gone" 0 "Build complete"
try "and passes again" 0 "Build complete"
# A minimum that Xcode's asset catalogs don't know yet, once with only that message and once with a planted one too.
mkdir -p Sources/Planted/Assets.xcassets && echo '{"info":{"author":"xcode","version":1}}' > Sources/Planted/Assets.xcassets/Contents.json
sed -i '' -e 's/\.macOS(\.v15)/.macOS("27.3.99")/' -e 's/\.target(name: "Planted")/.target(name: "Planted", resources: [.process("Assets.xcassets")])/' Package.swift
sed -i '' 's/6\.0/6.1/' Package.swift
try "the message about the minimum passes" 0 "only knows how to compile for macOS 27.3"
write "$kept"
try "a warning beside it is found" 1 "error: Sources/Planted/Planted.swift:5:"
wait
[[ ! -e "$work/failed" ]] || exit 1
