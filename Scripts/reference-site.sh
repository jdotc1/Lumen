#!/bin/bash
# Builds the reference pages of Lumen's libraries as one web site, from a symbol graph. Publishes nothing.
#
#   Scripts/reference-site.sh <symbol-graph folder> <output folder>
#
# The symbol graph comes from
#   swift package dump-symbol-graph --minimum-access-level public --skip-synthesized-members
#
# Writes <output folder>/Lumen, a site that works at <any host>/Lumen/ (the address GitHub Pages gives a
# repository of that name), and the same site as <output folder>/Lumen-reference.zip. It fails when a comment
# documents a parameter or links to a name that doesn't exist, and when a page holds a path of this Mac.
set -euo pipefail
symbols="${1:?usage: Scripts/reference-site.sh <symbol-graph folder> <output folder>}"
output="${2:?usage: Scripts/reference-site.sh <symbol-graph folder> <output folder>}"
# Both are relative to where the caller is, which may be another checkout.
[[ "$symbols" == /* ]] || symbols="$PWD/$symbols"
[[ "$output" == /* ]] || output="$PWD/$output"
cd "$(dirname "$0")/.."
# Every library of the package, each after the ones it uses.
libraries=(LumenTokens LumenUI LumenIntents LumenConformance)
products=$(sed -nE 's/.*\.library\(name: "([^"]+)".*/\1/p' Package.swift | sort)
[[ "$products" == "$(printf '%s\n' "${libraries[@]}" | sort)" ]] \
  || { printf 'error: the libraries in Package.swift are not the ones this script documents:\n%s\n' "$products" >&2; exit 1; }
work=$(mktemp -d "${TMPDIR:-/tmp}/lumen-reference.XXXXXX")
trap 'rm -rf "$work"' EXIT
dependencies=()
archives=()
for library in "${libraries[@]}"; do
  [[ -s "$symbols/$library.symbols.json" ]] || { echo "error: no symbol graph for $library in $symbols" >&2; exit 1; }
  mkdir -p "$work/symbols/$library"
  find "$symbols" -maxdepth 1 \( -name "$library.symbols.json" -o -name "$library@*.symbols.json" \) \
    -exec cp {} "$work/symbols/$library/" \;
  xcrun docc convert --fallback-display-name "$library" --fallback-bundle-identifier "org.lumen.$library" \
    --additional-symbol-graph-dir "$work/symbols/$library" --hosting-base-path Lumen \
    --enable-experimental-external-link-support ${dependencies[@]+"${dependencies[@]}"} \
    --output-path "$work/$library.doccarchive" > "$work/$library.log" 2>&1 \
    || { echo "error: DocC stopped at $library" >&2; tail -20 "$work/$library.log" >&2; exit 1; }
  dependencies+=(--dependency "$work/$library.doccarchive")
  archives+=("$work/$library.doccarchive")
done
# DocC only warns about a name that isn't there. A parameter without a description is no fault.
faults=$(cat "$work"/*.log | grep -E -A1 '(warning|error):' | grep -v -e 'is missing documentation' -e '^--$' \
  | awk '/(warning|error):/ { fault = $0; next } fault { print fault, $2; fault = "" }' || true)
[[ -z "$faults" ]] || { printf 'error: comments that do not match the code:\n%s\n' "$faults" >&2; exit 1; }
xcrun docc merge "${archives[@]}" --synthesized-landing-page-name Lumen --synthesized-landing-page-kind "Design system" \
  --output-path "$work/Lumen"
# DocC has no page at the site's own address, only at Lumen/documentation/.
cat > "$work/Lumen/index.html" <<'PAGE'
<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Lumen</title>
<meta http-equiv="refresh" content="0; url=documentation/"></head>
<body><a href="documentation/">Lumen reference</a></body></html>
PAGE
# DocC's JSON writes a slash as \/.
paths=$(grep -rlE '\\?/(Users|Volumes|private|var\\?/folders)\\?/|file:\\?/' "$work/Lumen" | sed "s|^$work/||" | head -10 || true)
[[ -z "$paths" ]] || { printf 'error: pages with a path of this Mac:\n%s\n' "$paths" >&2; exit 1; }
[[ ! -e "$output/Lumen" || -f "$output/Lumen/documentation/index.html" ]] \
  || { echo "error: $output/Lumen exists and is not a reference site" >&2; exit 1; }
mkdir -p "$output"
rm -rf "$output/Lumen" "$output/Lumen-reference.zip"
mv "$work/Lumen" "$output/Lumen"
ditto -c -k --norsrc --keepParent "$output/Lumen" "$output/Lumen-reference.zip"
echo "$(find "$output/Lumen/documentation" -name index.html | wc -l | tr -d ' ') reference pages in $output/Lumen and Lumen-reference.zip. Nothing was published."
