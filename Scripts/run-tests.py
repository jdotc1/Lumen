#!/usr/bin/env python3
"""Runs built tests side by side and says which failed.

  Scripts/run-tests.py fast    [scratch] [--report file]   what a merge must not break, in minutes
  Scripts/run-tests.py release [scratch] [--report file]   every test, once
  Scripts/run-tests.py release --only 'Matrix|Golden'      the tests of a tier whose name matches

Build first: swift build --build-tests --scratch-path <scratch>. A test that never reports, because its
process stopped, counts as failed. Durations are kept so the next run divides the work evenly.
"""
import argparse
import concurrent.futures
import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent.parent
AT_ONCE = 4
BATCH_SECONDS = 40
# Timed against a budget: these run by themselves, after the rest.
ALONE = re.compile(r"Timing|Performance|Perf[A-Z]")
# Left to a release: every window layout, and the audits that open every Catalog window.
RELEASE_ONLY = re.compile(r"/testWindowMatrixPart|^LumenCatalogTests\.|Timing|Performance|Perf[A-Z]")
CASE = re.compile(r"Test Case '-\[(\w+)\.(\w+) (\w+)\]' (passed|failed|skipped) \(([\d.]+) seconds\)")
STARTED = re.compile(r"Test Case '-\[(\w+)\.(\w+) (\w+)\]' started")


def expected(test, durations):
    """How long a test took last time; before its first run the average of its class, or of all tests."""
    if test in durations:
        return durations[test]
    if RELEASE_ONLY.search(test):
        return 60
    known = [s for name, s in durations.items() if name.startswith(test.split("/")[0] + "/")] or list(durations.values())
    return sum(known) / len(known) if known else 0.5


def known_durations(kept):
    """What this checkout measured, or in a new one what the other worktrees did."""
    if kept.exists():
        return json.loads(kept.read_text())
    durations = {}
    listing = subprocess.run(["git", "worktree", "list", "--porcelain"], cwd=ROOT, capture_output=True, text=True).stdout
    others = [Path(line[9:]) / ".build/test-output/durations.json" for line in listing.splitlines() if line.startswith("worktree ")]
    for other in sorted((path for path in others if path.is_file()), key=lambda path: path.stat().st_mtime):
        try:
            durations.update(json.loads(other.read_text()))
        except (OSError, ValueError):
            pass
    return durations


def batches(tests, durations):
    """Consecutive tests of one bundle, about BATCH_SECONDS together; the longest batches first."""
    result, bundle, total = [], None, 0.0
    for test in tests:
        seconds = expected(test, durations)
        if not result or test.split(".")[0] != bundle or total + seconds > BATCH_SECONDS:
            bundle, total = test.split(".")[0], 0.0
            result.append([])
        result[-1].append(test)
        total += seconds
    return sorted(result, key=lambda batch: -sum(expected(test, durations) for test in batch))


def run(batch, products, log):
    bundle = batch[0].split(".")[0]
    command = ["xcrun", "xctest", "-XCTest", ",".join(batch), str(products / f"{bundle}.xctest")]
    with log.open("w") as output:
        code = subprocess.run(command, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT).returncode
    text = log.read_text(errors="replace")
    outcomes = {f"{b}.{c}/{t}": (state, float(seconds)) for b, c, t, state, seconds in CASE.findall(text)}
    messages = [line[line.find("error:") + 7:] for line in text.splitlines() if ": error:" in line]
    failed = [test for test in batch if outcomes.get(test, ("missing", 0))[0] in ("failed", "missing")]
    if any(test not in outcomes for test in batch):
        # The process stopped, and took the tests after this one with it.
        during = next((f"{b}.{c}/{t}" for b, c, t in reversed(STARTED.findall(text)) if f"{b}.{c}/{t}" not in outcomes), "no test")
        reason = next((line for line in text.splitlines() if "uncaught exception" in line or "Fatal error:" in line), "the reason is in its crash report (Console, Crash Reports)")
        messages.insert(0, f"CRASHED in {during} (exit {code}): {reason}")
    if code and not failed:
        failed = [f"{bundle} (exit {code})"]
    return outcomes, failed, messages, log


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tier", choices=["fast", "release"])
    parser.add_argument("scratch", nargs="?", default=str(ROOT / ".build"))
    parser.add_argument("--report", type=Path, help="also write the outcome to this file")
    parser.add_argument("--only", type=re.compile, help="a regular expression for Bundle.Class/test")
    options = parser.parse_args()
    swift = ["--scratch-path", options.scratch]
    products = Path(subprocess.run(["swift", "build", *swift, "--show-bin-path"], cwd=ROOT, check=True,
                                   capture_output=True, text=True).stdout.strip())
    listed = subprocess.run(["swift", "test", "list", "--skip-build", *swift], cwd=ROOT, check=True,
                            capture_output=True, text=True).stdout.split()
    tests = [test for test in listed if re.fullmatch(r"\w+\.\w+/\w+", test)]
    if options.tier == "fast":
        tests = [test for test in tests if not RELEASE_ONLY.search(test)]
    if options.only:
        tests = [test for test in tests if options.only.search(test)]
    if not tests:
        sys.exit("error: no tests found; build them first")

    logs = ROOT / ".build/test-output/runs" / f"{options.tier}-{datetime.datetime.now():%Y%m%d-%H%M%S}"
    logs.mkdir(parents=True)
    kept = ROOT / ".build/test-output/durations.json"
    durations = known_durations(kept)
    together = batches([test for test in tests if not ALONE.search(test)], durations)
    alone = batches([test for test in tests if ALONE.search(test)], durations)
    print(f"{len(tests)} tests in {len(together) + len(alone)} batches, {AT_ONCE} at a time; logs in {logs.relative_to(ROOT)}", flush=True)

    start, outcomes, failures = time.time(), {}, []

    def finished(result):
        seen, failed, messages, log = result
        outcomes.update(seen)
        if failed:
            failures.append((failed, messages, log))
            print("FAILED " + ", ".join(failed) + "".join(f"\n  {line[:400]}" for line in messages[:1] if line.startswith("CRASHED")), flush=True)

    with concurrent.futures.ThreadPoolExecutor(AT_ONCE) as pool:
        for done in concurrent.futures.as_completed(
                [pool.submit(run, batch, products, logs / f"{n:02}.log") for n, batch in enumerate(together)]):
            finished(done.result())
    for n, batch in enumerate(alone, len(together)):
        finished(run(batch, products, logs / f"{n:02}.log"))

    durations.update({test: seconds for test, (_, seconds) in outcomes.items()})
    kept.write_text(json.dumps(durations, indent=0, sort_keys=True))
    states = [state for state, _ in outcomes.values()]
    lines = [f"{'FAIL' if failures else 'PASS'}: {states.count('passed')} passed, {states.count('skipped')} skipped, "
             f"{sum(len(failed) for failed, _, _ in failures)} failed in {time.time() - start:.0f} s"]
    for failed, messages, log in failures:
        lines += [f"  {test}" for test in failed] + [f"    {message[:400]}" for message in messages[:10]]
        lines.append(f"    log: {log.relative_to(ROOT)}")
    print("\n".join(lines))
    if options.report:
        options.report.write_text("\n".join(lines) + "\n")
    sys.exit(1 if failures else 0)


main()
