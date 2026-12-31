#!/bin/bash
# Builds the package in the current folder, tests included, and fails on any warning.
#
#   Scripts/strict-build.sh [swift build options, such as --scratch-path DIR]
#
# `-warnings-as-errors` alone lets some through: Swift keeps a few kinds as warnings, and the build passes.
# And a warning is printed only when its file is compiled, so the next build, with nothing to compile, is
# silent. So this reads what the build printed and marks each file with a warning as changed: it is
# compiled again, and says so again, until the warning is gone. A build folder that this script has not
# filled itself may hide older ones, so there it compiles everything, once.
#
# One message passes: Xcode 27.3 says for each asset catalog that it doesn't know the minimum of Package.swift,
# which stands for macOS 27.4. It goes once Xcode knows 27.4 and Package.swift says so.
set -uo pipefail
known='warning: The minimum deployment target is set to 27.3.99, but the platform only knows how to compile for macOS 27.3'
scratch=.build
next=
for argument in "$@"; do
  [[ -z "$next" ]] || scratch="$argument"
  next=
  case "$argument" in
    --scratch-path) next=1 ;;
    --scratch-path=*) scratch="${argument#*=}" ;;
  esac
done
log=$(mktemp -t strict-build) || exit 2
seen="$scratch/strict-build-seen"

printed() { sed $'s/\x1b\\[[0-9;]*m//g' "$log"; }
# Also when the build fails or is stopped: a file that was compiled by then would not say it again.
finish() {
  printed | sed -nE 's/^(.+\.[a-z]+):[0-9]+:[0-9]+: warning: .*/\1/p' | sort -u | while read -r file; do
    [[ ! -f "$file" ]] || touch "$file"
  done
  rm -f "$log"
}
trap finish EXIT
trap 'exit 130' INT TERM HUP

if [[ -d "$scratch" && ! -e "$seen" ]]; then
  git ls-files -z -- '*.swift' '*.c' '*.h' '*.m' | xargs -0 touch -c
fi
swift build "$@" --build-tests -Xswiftc -warnings-as-errors 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
[[ "$status" == 0 ]] || exit "$status"
touch "$seen"
warnings=$(printed | grep -E '(^|[[:space:]])warning: ' | grep -vF '`- warning: ' | grep -vE "$known\$" | sed "s|^$(pwd -P)/||" | sort -u)
[[ -n "$warnings" ]] || exit 0
echo "error: the build passed with warnings; correct them:"
sed 's/^/error: /' <<<"$warnings"
exit 1
