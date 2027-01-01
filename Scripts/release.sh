#!/bin/bash
# Maintainer script.
# Tags a Lumen release only after everything that could make it a bad one has passed: the API check
# against the previous release (with the changelog owning up to any break), a strict build, and the
# whole test suite with goldens. Theme changes stop for changelog review. The version is committed only
# once everything passed; a stop puts the file back. It tags this checkout and never pushes.
#
#   Scripts/release.sh 0.12.0
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?usage: Scripts/release.sh <version>}"
tag="v$version"
# Nothing left over in the caller's shell may skip, narrow, record or redirect a check.
for name in $(compgen -e); do
  case "$name" in LUMEN_SCRATCH) ;; LUMEN_*) unset "$name" ;; esac
done
# The strict build `merge-check.sh` keeps warm.
scratch="${LUMEN_SCRATCH:-.build/strict}"
git diff --quiet && git diff --cached --quiet || { echo "error: commit your changes first" >&2; exit 1; }
# An untracked file the build can see (a source, a resource, a golden) would be tested but not tagged.
untracked=$(git ls-files --others --exclude-standard -- Package.swift Package.resolved Sources Tests Examples Scripts)
[[ -z "$untracked" ]] || { printf 'error: untracked files the build or tests would use; commit or remove them:\n%s\n' "$untracked" >&2; exit 1; }
git rev-parse -q --verify "refs/tags/$tag" >/dev/null && { echo "error: $tag already exists" >&2; exit 1; }
grep -q "^## $version " CHANGELOG.md || { echo "error: CHANGELOG.md has no '## $version' entry" >&2; exit 1; }
grep -qF "from: \"$version\"" README.md || { echo "error: README.md doesn't tell apps to use $version" >&2; exit 1; }
! grep '^Not in [0-9]' README.md || { echo "error: README.md still lists what the last release lacks" >&2; exit 1; }
before=$(git status --porcelain --untracked-files=all)
# Heavy steps go through this checkout's own launcher, when it has one:
#   git config lumen.run "<command that queues or supervises what follows it>"
# and test runs, which compile nothing, through lumen.testrun where that is set.
read -r -a run <<<"$(git config --get lumen.run || true)"
heavy() { ${run[@]+"${run[@]}"} "$@"; }
read -r -a testrun <<<"$(git config --get lumen.testrun || git config --get lumen.run || true)"
tests() { ${testrun[@]+"${testrun[@]}"} "$@"; }
# Test the version that will be tagged, with one version declaration. Until every check has passed the
# change stays uncommitted, and any stop restores the file.
version_file=Sources/LumenUI/LumenAboutPanel.swift
finished=
restore() { [[ -n "$finished" ]] || git checkout --quiet HEAD -- "$version_file"; }
trap restore EXIT
trap 'exit 130' INT TERM HUP
python3 - "$version" "$version_file" <<'PYVERSION'
from pathlib import Path
import re
import sys
version = sys.argv[1]
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?", version):
    raise SystemExit("error: invalid release version")
path = Path(sys.argv[2])
source, count = re.subn(r'public static let version = "[^"]+"',
                        f'public static let version = "{version}"', path.read_text())
if count != 1:
    raise SystemExit("error: expected one LumenLibrary.version declaration")
path.write_text(source)
PYVERSION
previous=$(git describe --tags --abbrev=0)
echo "== App icon"
rm -rf "$scratch/icon-preview"
Scripts/icon-check.sh Design/LumenCatalog.icon LumenCatalog --preview-dir "$scratch/icon-preview"
echo "== API check against $previous"
heavy Scripts/api-check.sh "$previous"
echo "== Strict build"
heavy Scripts/strict-build.sh --scratch-path "$scratch"
# Docs gate: the documents name only what the code has, the component index matches the public symbol
# graph, and the reference pages build from it. Reuses the strict build's scratch path.
echo "== Docs (names, component index, reference pages)"
Scripts/doc-names.py
# Without what every view gets from SwiftUI, which is 99% of the graph and nothing of Lumen's.
heavy swift package --scratch-path "$scratch" dump-symbol-graph --minimum-access-level public --skip-synthesized-members >/dev/null
symbol_graphs="$scratch/out/symbolgraph"
Scripts/component-index.py --check --symbols "$symbol_graphs"
reference=".build/releases/$version"
Scripts/reference-site.sh "$symbol_graphs" "$reference"
# Before the suite, so a stop doesn't waste a full run. The helper exits 3 when theme values changed and
# the changelog lacked the report: it writes the report for review and nothing is tagged. Commit the
# reviewed changelog and run again; a changelog that already carries the report continues.
theme_report="$scratch/release-theme-values"
mkdir -p "$theme_report/current"
"$scratch/debug/lumen-theme" export "$theme_report/current" >/dev/null
git show "$previous:Docs/reference/builtin-themes.json" > "$theme_report/previous.json"
python3 Scripts/release-theme-values.py "$scratch/debug/lumen-theme" \
  "$theme_report/previous.json" "$theme_report/current/builtin-themes.json" CHANGELOG.md "$version"
echo "== Tests (goldens included)"
tests Scripts/run-tests.py release "$scratch"
# The suite writes only to ignored folders. Anything new here was neither reviewed nor tested.
after=$(git status --porcelain --untracked-files=all -- . ":!$version_file")
[[ "$after" == "$before" ]] || { echo "error: the checks changed the checkout:" >&2; diff <(echo "$before") <(echo "$after") >&2 || true; exit 1; }
if ! git diff --quiet -- "$version_file"; then
  git -c user.name=jdotc1 -c user.email=138259519+jdotc1@users.noreply.github.com \
    commit --quiet -m "Bump LumenUI version to $version" -- "$version_file"
fi
finished=1
git tag -a "$tag" -m "Lumen $version"
echo "Tagged $tag locally at $(git rev-parse --short HEAD). Nothing was pushed."
echo "Its reference pages are in $reference, to read before the release."
