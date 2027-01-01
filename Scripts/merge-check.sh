#!/bin/bash
# Checks one commit the way a merge into main should be checked: a build without warnings, then
# the fast tests. The window matrix and the Catalog audits stay for release.sh.
#
#   Scripts/merge-check.sh [commit]    check a commit (HEAD when omitted) and wait for the outcome
#   Scripts/merge-check.sh --install   check after every merge into main, in the background
#
# The commit is checked in a checkout of its own, .build/merge-checks/checkout, so work going on here
# neither changes the outcome nor is touched. Checks take turns. Each leaves one file,
# .build/merge-checks/<commit>.txt, whose first line starts with WAITING or RUNNING until it says PASS or
# FAIL. A failure shows a notification, and the next merge names a check that failed or never finished.
# A commit with exactly the files of one that passed isn't built again, whichever worktree it passed in.
set -uo pipefail
cd "$(dirname "$0")/.."
script="$PWD/Scripts/merge-check.sh"
results="$PWD/.build/merge-checks"
checkout="$results/checkout"
mkdir -p "$results"

install() {
  local hooks name
  hooks="$(git rev-parse --git-path hooks)"
  mkdir -p "$hooks"
  for name in post-merge post-commit; do
    [[ ! -e "$hooks/$name" ]] || grep -q merge-check.sh "$hooks/$name" \
      || { echo "error: $hooks/$name exists and is not this one" >&2; exit 1; }
  done
  cat > "$hooks/post-merge" <<'HOOK'
#!/bin/bash
# Installed by Scripts/merge-check.sh --install.
[[ "$(git symbolic-ref --short -q HEAD)" == main && -x Scripts/merge-check.sh ]] || exit 0
exec Scripts/merge-check.sh --after-merge
HOOK
  # Git finishes a merge that had conflicts with an ordinary commit, which runs only this hook.
  cat > "$hooks/post-commit" <<'HOOK'
#!/bin/bash
# Installed by Scripts/merge-check.sh --install.
git rev-parse -q --verify HEAD^2 >/dev/null || exit 0
[[ "$(git symbolic-ref --short -q HEAD)" == main && -x Scripts/merge-check.sh ]] || exit 0
exec Scripts/merge-check.sh --after-merge
HOOK
  chmod +x "$hooks/post-merge" "$hooks/post-commit"
  echo "Installed $hooks/post-merge and post-commit"
}

# Starts the check of HEAD in the background, after saying how the one before it ended.
after_merge() {
  local commit last
  commit=$(git rev-parse HEAD)
  last=$(ls -t "$results"/*.txt 2>/dev/null | head -1)
  if [[ -n "$last" ]]; then
    case "$(head -1 "$last")" in
      PASS*) ;;
      FAIL*) echo "The last check failed: $last" >&2 ;;
      *) if lockf -s -t 0 -k "$results/lock" true; then
           echo "The last check never finished: $last" >&2
         fi ;;
    esac
  fi
  # Git sets variables for its hooks that would point later git commands at the wrong place.
  unset $(git rev-parse --local-env-vars)
  echo "WAITING since $(date '+%F %T')" > "$results/$commit.txt"
  nohup "$script" "$commit" > "$results/$commit.log" 2>&1 < /dev/null &
  echo "Checking ${commit:0:10} in the background; the outcome goes to $results/$commit.txt"
}

# Runs while holding the lock, so one check at a time uses the checkout.
check() {
  local commit="$1" report="$results/$1.txt" build="$results/$1-build.log" outcome="$results/$1.new" name tree same
  tree=$(git rev-parse "$commit^{tree}")
  local -a run testrun
  read -r -a run <<<"$(git config --get lumen.run || true)"
  heavy() { ${run[@]+"${run[@]}"} "$@"; }
  read -r -a testrun <<<"$(git config --get lumen.testrun || git config --get lumen.run || true)"
  tests() { ${testrun[@]+"${testrun[@]}"} "$@"; }
  finish() { { cat "$outcome"; echo "commit $commit, checked $(date '+%F %T')"; echo "files $tree"; } > "$outcome.whole"; mv "$outcome.whole" "$report"; rm -f "$outcome"; }
  trap 'echo "FAIL: the check was stopped before it finished" > "$outcome"; finish; exit 1' INT TERM HUP
  for name in $(compgen -e); do
    case "$name" in LUMEN_*) unset "$name" ;; esac
  done
  # Only the holder of the lock can be running, so any other report that says so was left by a killed check.
  grep -l '^RUNNING' "$results"/*.txt 2>/dev/null | while read -r name; do
    echo "FAIL: the check was stopped before it finished" > "$name"
  done
  echo "RUNNING since $(date '+%F %T')" > "$report"
  rm -f "$outcome"
  same=$(git worktree list --porcelain | sed -n 's/^worktree //p' | while read -r one; do
    grep -lx "files $tree" "$one"/.build/merge-checks/*.txt 2>/dev/null
  done | while read -r one; do [[ "$(head -1 "$one")" != PASS* ]] || echo "$one"; done | head -1)
  if [[ -n "$same" ]]; then
    echo "PASS: the same files as $(basename "$same" .txt), which passed" > "$outcome"
  elif ! at_commit "$commit" > "$build" 2>&1; then
    { echo "FAIL: the commit could not be checked out"; tail -5 "$build"; } > "$outcome"
  elif ! (cd "$checkout" && heavy "${script%/*}/strict-build.sh") >> "$build" 2>&1; then
    { echo "FAIL: the build stopped"; grep -E 'error:' "$build" | sort -u | head -20; echo "    log: $build"; } > "$outcome"
  else
    (cd "$checkout" && tests Scripts/run-tests.py fast --report "$outcome")
    [[ -s "$outcome" ]] || echo "FAIL: the tests did not finish; see $results/$commit.log" > "$outcome"
  fi
  finish
  cat "$report"
  [[ "$(head -1 "$report")" != PASS* ]] || return 0
  osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title "Lumen merge check failed"' -e 'end run' "${commit:0:10}: see .build/merge-checks" >/dev/null 2>&1 || true
  return 1
}

# Puts the check's own checkout at the commit, keeping its build products.
at_commit() {
  if [[ -e "$checkout/.git" ]]; then
    git -C "$checkout" checkout --quiet --force --detach "$1" && git -C "$checkout" clean -fdq
  else
    git worktree prune && git worktree add --quiet --detach "$checkout" "$1"
  fi && [[ "$(git -C "$checkout" rev-parse HEAD)" == "$1" && -z "$(git -C "$checkout" status --porcelain)" ]]
}

case "${1:-}" in
  --install) install ;;
  --after-merge) after_merge ;;
  --locked) check "$2" ;;
  *)
    commit=$(git rev-parse --verify --quiet "${1:-HEAD}^{commit}") || { echo "error: no commit ${1:-HEAD}" >&2; exit 2; }
    exec lockf -k "$results/lock" "$script" --locked "$commit" ;;
esac; exit  # on one line, so a script replaced during a check is not read any further
