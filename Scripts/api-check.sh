#!/bin/bash
# Fails when the public API breaks against the last release tag and CHANGELOG's newest entry doesn't
# own up to it under "### Breaking". Run before tagging; CI runs it too, when started by hand.
#
#   Scripts/api-check.sh [baseline-tag]
set -euo pipefail
cd "$(dirname "$0")/.."
# The last release before this commit: when HEAD is itself the release tag, the one before it.
if [[ -n "${1:-}" ]]; then baseline="$1"
elif git describe --tags --exact-match HEAD >/dev/null 2>&1; then baseline=$(git describe --tags --abbrev=0 HEAD^)
else baseline=$(git describe --tags --abbrev=0); fi
scratch="${LUMEN_SCRATCH:-${TMPDIR:-/tmp}/lumen-api-check}"
if ! manifest=$(git show "$baseline:Package.swift" 2>&1); then
  echo "error: cannot read Package.swift at baseline '$baseline': $manifest" >&2
  echo "FAIL: build failed (bad baseline ref)" >&2
  exit 1
fi
products=()
for product in LumenTokens LumenUI LumenIntents LumenConformance; do
  # Only products the baseline already had can break.
  grep -q "name: \"$product\"" <<<"$manifest" && products+=("$product")
done
if [[ ${#products[@]} -eq 0 ]]; then
  echo "error: no supported library products found in $baseline:Package.swift" >&2
  exit 1
fi
echo "API check against $baseline: ${products[*]}"
log=$(mktemp "${TMPDIR:-/tmp}/lumen-api-check.XXXXXX")
# Capture the Swift command's own exit status (a pipeline through grep would discard it).
status=0
swift package --scratch-path "$scratch" diagnose-api-breaking-changes "$baseline" --products "${products[@]}" >"$log" 2>&1 || status=$?
grep -E "breaking|API breakage|💔" "$log" || true
if [[ $status -eq 0 ]] || grep -q "API breakage" "$log"; then
  for product in "${products[@]}"; do
    grep -qE "breaking changes? detected in $product\b" "$log" \
      || { tail -n 20 "$log" >&2; echo "FAIL: $product was not compared (full log: $log)" >&2; exit 1; }
  done
fi
# The tool also counts `package` declarations, which no app can call.
breaks=
if grep -q "API breakage" "$log"; then
  breaks=$(Scripts/api-breaks.py "$log" "$scratch" "$(git rev-parse "$baseline^{commit}")") \
    || { echo "FAIL: could not tell which changes an app can meet (full log: $log)" >&2; exit 1; }
  [[ -n "$breaks" ]] || status=0
fi
# And it doesn't see a public declaration become a `package` one.
hidden=$(Scripts/api-hidden.py "$baseline") || { echo "FAIL: could not compare the source with $baseline" >&2; exit 1; }
if [[ -n "$hidden" ]] && [[ $status -eq 0 || -n "$breaks" ]]; then breaks+="${breaks:+$'\n'}$hidden"; fi
if [[ -n "$breaks" ]]; then
  printf 'An app can meet:\n%s\n' "$breaks"
  newest=$(awk '/^## /{n++} n==1' CHANGELOG.md)
  if grep -q "^### Breaking" <<<"$newest"; then
    echo "Breaking changes found; CHANGELOG's newest entry lists them under Breaking."
    echo "PASS: breaking changes are declared under ### Breaking"
  else
    echo "error: breaking API changes since $baseline, and CHANGELOG's newest entry has no ### Breaking section." >&2
    echo "FAIL: breaking changes (full log: $log)" >&2
    exit 1
  fi
elif [[ $status -ne 0 ]]; then
  tail -n 20 "$log" >&2
  echo "FAIL: build failed (swift exit $status; full log: $log)" >&2
  exit 1
else
  echo "PASS: no breaking changes"
fi
